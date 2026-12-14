from __future__ import annotations

import asyncio
import hmac
import json
import logging
import os
import platform
import sqlite3
import time
from contextlib import asynccontextmanager
from datetime import datetime, timedelta, timezone
from pathlib import Path
from typing import Any, NamedTuple

import psutil
from fastapi import Depends, FastAPI, HTTPException, Query, Request, status
from fastapi.responses import JSONResponse
from fastapi.security import HTTPAuthorizationCredentials, HTTPBearer

APP_VERSION = "1.0.0"
DB_PATH = Path(os.getenv("HISTORY_DB", "/data/history.sqlite3"))
COLLECT_INTERVAL = max(5, int(os.getenv("COLLECT_INTERVAL_SECONDS", "15")))
CONTAINER_SNAPSHOT = Path(os.getenv("CONTAINER_SNAPSHOT", "/run/pi-monitor/containers.json"))
TOKEN = os.getenv("API_TOKEN", "")
LOG_LEVEL = os.getenv("LOG_LEVEL", "INFO").upper()
logging.basicConfig(level=LOG_LEVEL, format="%(asctime)s %(levelname)s %(name)s %(message)s")
log = logging.getLogger("pi_monitor")
security = HTTPBearer(auto_error=False)

# If host procfs is mounted read-only, read host metrics rather than container metrics.
HOST_PROC = os.getenv("HOST_PROC", "/host/proc")
if Path(HOST_PROC).exists():
    psutil.PROCFS_PATH = HOST_PROC


def utc_now() -> datetime:
    return datetime.now(timezone.utc)


def db_connect() -> sqlite3.Connection:
    DB_PATH.parent.mkdir(parents=True, exist_ok=True)
    conn = sqlite3.connect(DB_PATH, timeout=10)
    conn.row_factory = sqlite3.Row
    return conn


def init_db() -> None:
    with db_connect() as db:
        db.execute("""CREATE TABLE IF NOT EXISTS metrics (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            captured_at TEXT NOT NULL,
            cpu_percent REAL,
            cpu_temperature_celsius REAL,
            memory_total_bytes INTEGER,
            memory_used_bytes INTEGER,
            memory_percent REAL,
            swap_total_bytes INTEGER,
            swap_used_bytes INTEGER,
            swap_percent REAL,
            disk_total_bytes INTEGER,
            disk_used_bytes INTEGER,
            disk_percent REAL,
            uptime_seconds REAL,
            load_1 REAL, load_5 REAL, load_15 REAL,
            network_received_total_bytes INTEGER,
            network_sent_total_bytes INTEGER,
            network_download_bytes_per_second REAL,
            network_upload_bytes_per_second REAL,
            unavailable_json TEXT NOT NULL DEFAULT '[]'
        )""")
        db.execute("CREATE INDEX IF NOT EXISTS idx_metrics_captured_at ON metrics(captured_at)")


class NetworkCounters(NamedTuple):
    bytes_recv: int
    bytes_sent: int


def parse_proc_net_dev(contents: str) -> NetworkCounters:
    received = sent = 0
    for line in contents.splitlines()[2:]:
        if ":" not in line:
            continue
        _, values = line.split(":", 1)
        counters = values.split()
        if len(counters) >= 9:
            received += int(counters[0])
            sent += int(counters[8])
    return NetworkCounters(bytes_recv=received, bytes_sent=sent)


def read_network_counters() -> NetworkCounters:
    if os.getenv("HOST_PROC"):
        host_dev = Path(HOST_PROC) / "1/net/dev"
        return parse_proc_net_dev(host_dev.read_text(encoding="ascii"))
    counters = psutil.net_io_counters()
    if counters is None:
        raise OSError("Network counters unavailable")
    return NetworkCounters(bytes_recv=counters.bytes_recv, bytes_sent=counters.bytes_sent)


def read_metrics(previous_net: NetworkCounters | None = None,
                 previous_at: float | None = None) -> tuple[dict[str, Any], NetworkCounters | None, float]:
    unavailable: list[str] = []
    full_snapshot = read_container_snapshot()
    host_snapshot = full_snapshot.get("host", {}) if snapshot_is_fresh(full_snapshot) else {}
    if not host_snapshot:
        unavailable.append("Системний знімок хоста відсутній або застарів")
    try:
        cpu = psutil.cpu_percent(interval=0.15)
    except Exception as exc:
        log.warning("CPU metric unavailable: %s", exc)
        cpu = None
        unavailable.append("Завантаження процесора недоступне")
    temperature = host_snapshot.get("cpu_temperature_celsius")
    if temperature is None:
        unavailable.append("Температура процесора недоступна: датчик не знайдено")
    fan_rpm = host_snapshot.get("fan_rpm")
    if fan_rpm is None:
        unavailable.append("Оберти вентилятора недоступні: тахометричний датчик не знайдено")
    try:
        vm = psutil.virtual_memory()
        memory = {"total_bytes": vm.total, "used_bytes": vm.used, "percent": vm.percent}
    except Exception as exc:
        log.warning("RAM metric unavailable: %s", exc)
        memory = {"total_bytes": None, "used_bytes": None, "percent": None}
        unavailable.append("Дані оперативної пам’яті недоступні")
    try:
        sw = psutil.swap_memory()
        swap = {"total_bytes": sw.total, "used_bytes": sw.used, "percent": sw.percent}
    except Exception as exc:
        log.warning("Swap metric unavailable: %s", exc)
        swap = {"total_bytes": None, "used_bytes": None, "percent": None}
        unavailable.append("Дані swap недоступні")
    disk = {"total_bytes": None, "used_bytes": None, "percent": None}
    try:
        boot_time = psutil.boot_time()
        uptime = max(0.0, time.time() - boot_time)
    except Exception as exc:
        log.warning("Uptime unavailable: %s", exc)
        uptime = None
        unavailable.append("Час роботи системи недоступний")
    try:
        loads = list(os.getloadavg())
    except (AttributeError, OSError):
        loads = None
        unavailable.append("Середнє навантаження недоступне")
    try:
        net = read_network_counters()
    except Exception as exc:
        log.warning("Network counters unavailable: %s", exc)
        net = None
        unavailable.append("Лічильники мережі недоступні")
    elapsed = max(0.001, time.monotonic() - previous_at) if previous_at is not None else None
    down = max(0, net.bytes_recv - previous_net.bytes_recv) / elapsed if net and previous_net and elapsed else None
    up = max(0, net.bytes_sent - previous_net.bytes_sent) / elapsed if net and previous_net and elapsed else None
    if down is None or up is None:
        unavailable.append("Швидкість мережі з’явиться після наступного вимірювання")
    host_disk = host_snapshot.get("disk")
    if isinstance(host_disk, dict) and all(host_disk.get(key) is not None for key in ("total_bytes", "used_bytes", "percent")):
        disk = host_disk
    else:
        unavailable.append("Дані диска недоступні у системному знімку")
    return ({
        "captured_at": utc_now().isoformat(), "cpu_usage_percent": cpu,
        "cpu_temperature_celsius": temperature, "fan_rpm": fan_rpm,
        "memory": memory, "swap": swap, "disk": disk,
        "uptime_seconds": uptime,
        "load_average": {"1_minute": loads[0], "5_minutes": loads[1], "15_minutes": loads[2]} if loads else None,
        "network": {
            "received_total_bytes": net.bytes_recv if net else None,
            "sent_total_bytes": net.bytes_sent if net else None,
            "download_bytes_per_second": round(down, 2) if down is not None else None,
            "upload_bytes_per_second": round(up, 2) if up is not None else None,
        }, "unavailable": unavailable
    }, net, time.monotonic())


def store_metrics(metrics: dict[str, Any]) -> None:
    m, n, s, d = metrics["memory"], metrics["swap"], metrics["disk"], metrics["network"]
    load = metrics["load_average"] or {}
    with db_connect() as db:
        db.execute("""INSERT INTO metrics (
          captured_at,cpu_percent,cpu_temperature_celsius,memory_total_bytes,memory_used_bytes,memory_percent,
          swap_total_bytes,swap_used_bytes,swap_percent,disk_total_bytes,disk_used_bytes,disk_percent,uptime_seconds,
          load_1,load_5,load_15,network_received_total_bytes,network_sent_total_bytes,
          network_download_bytes_per_second,network_upload_bytes_per_second,unavailable_json)
          VALUES (?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?)""", (
            metrics["captured_at"], metrics["cpu_usage_percent"], metrics["cpu_temperature_celsius"],
            m["total_bytes"], m["used_bytes"], m["percent"], n["total_bytes"], n["used_bytes"], n["percent"],
            s["total_bytes"], s["used_bytes"], s["percent"], metrics["uptime_seconds"], load.get("1_minute"),
            load.get("5_minutes"), load.get("15_minutes"), d["received_total_bytes"], d["sent_total_bytes"],
            d["download_bytes_per_second"], d["upload_bytes_per_second"], json.dumps(metrics["unavailable"], ensure_ascii=False)))
        db.execute("DELETE FROM metrics WHERE captured_at < ?", ((utc_now() - timedelta(days=8)).isoformat(),))


async def collector() -> None:
    previous_net: NetworkCounters | None = None
    previous_at = None
    while True:
        try:
            metrics, previous_net, previous_at = await asyncio.to_thread(read_metrics, previous_net, previous_at)
            await asyncio.to_thread(store_metrics, metrics)
        except asyncio.CancelledError:
            raise
        except Exception:
            log.exception("Помилка збору історичних показників")
        await asyncio.sleep(COLLECT_INTERVAL)


@asynccontextmanager
async def lifespan(_: FastAPI):
    if len(TOKEN) < 32 or TOKEN.startswith("ЗАМІНІТЬ"):
        raise RuntimeError("API_TOKEN не задано або він закороткий; потрібен випадковий токен щонайменше з 32 символів")
    init_db()
    task = asyncio.create_task(collector())
    yield
    task.cancel()
    try:
        await task
    except asyncio.CancelledError:
        pass

app = FastAPI(title="Pi Monitor API", version=APP_VERSION, lifespan=lifespan, docs_url=None, redoc_url=None, openapi_url=None)


async def require_token(credentials: HTTPAuthorizationCredentials | None = Depends(security)) -> None:
    if (not credentials or credentials.scheme.lower() != "bearer" or not credentials.credentials.isascii()
            or not hmac.compare_digest(credentials.credentials, TOKEN)):
        raise HTTPException(status_code=status.HTTP_401_UNAUTHORIZED, detail="Невірний або відсутній токен API",
                            headers={"WWW-Authenticate": "Bearer"})


@app.get("/api/v1/health")
def health(_: None = Depends(require_token)) -> dict[str, Any]:
    return {"status": "ok", "api_version": APP_VERSION, "timestamp": utc_now().isoformat()}


@app.get("/api/v1/system")
def system(_: None = Depends(require_token)) -> dict[str, Any]:
    metrics, _, _ = read_metrics()
    return metrics


@app.get("/api/v1/history")
def history(hours: int = Query(1, ge=1, le=24), _: None = Depends(require_token)) -> dict[str, Any]:
    since = (utc_now() - timedelta(hours=hours)).isoformat()
    with db_connect() as db:
        rows = db.execute("SELECT captured_at,cpu_percent,cpu_temperature_celsius,memory_percent,network_download_bytes_per_second,network_upload_bytes_per_second,unavailable_json FROM metrics WHERE captured_at >= ? ORDER BY captured_at", (since,)).fetchall()
    points = [{"captured_at": row["captured_at"], "cpu_usage_percent": row["cpu_percent"],
               "memory_usage_percent": row["memory_percent"], "cpu_temperature_celsius": row["cpu_temperature_celsius"],
               "network_download_bytes_per_second": row["network_download_bytes_per_second"],
               "network_upload_bytes_per_second": row["network_upload_bytes_per_second"]} for row in rows]
    return {"range_hours": hours, "sample_interval_seconds": COLLECT_INTERVAL, "points": points,
            "unavailable": [] if points else ["За вибраний період ще немає вимірювань"]}




def iso_uptime(started: str | None, running: bool) -> float | None:
    if not started or started.startswith("0001-") or not running:
        return 0.0 if not running else None
    try:
        return max(0.0, (utc_now() - datetime.fromisoformat(started.replace("Z", "+00:00"))).total_seconds())
    except ValueError:
        return None


def read_container_snapshot() -> dict[str, Any]:
    try:
        payload = json.loads(CONTAINER_SNAPSHOT.read_text(encoding="utf-8"))
        if not isinstance(payload, dict) or not isinstance(payload.get("containers"), list):
            raise ValueError("Неправильна структура знімка контейнерів")
        return payload
    except (OSError, ValueError, json.JSONDecodeError):
        return {"docker_available": False, "captured_at": None, "host": {}, "containers": []}


def snapshot_is_fresh(snapshot: dict[str, Any], max_age_seconds: int = 60) -> bool:
    captured_at = snapshot.get("captured_at")
    if not captured_at:
        return False
    try:
        captured = datetime.fromisoformat(captured_at.replace("Z", "+00:00"))
        age = (utc_now() - captured).total_seconds()
        return 0 <= age <= max_age_seconds
    except (AttributeError, TypeError, ValueError):
        return False


@app.get("/api/v1/containers")
def containers(_: None = Depends(require_token)) -> dict[str, Any]:
    snapshot = read_container_snapshot()
    by_id = {item.get("id"): item for item in snapshot["containers"] if isinstance(item, dict)}
    services = [
        ("adguard", "AdGuard Home", "adguard"),
        ("home_assistant", "Home Assistant", "homeassistant"),
    ]
    result = []
    for key, title, default_name in services:
        item = by_id.get(key, {})
        available = bool(item.get("available", False))
        running = bool(item.get("running", False))
        result.append({"id": key, "display_name": title,
            "container_name": item.get("container_name", default_name),
            "status": item.get("status", "not_found"), "status_text": item.get("status_text"),
            "running": running, "uptime_seconds": item.get("uptime_seconds"),
            "health": item.get("health"), "available": available})
    fresh = snapshot_is_fresh(snapshot)
    if not snapshot.get("captured_at"):
        unavailable = ["Знімок стану Docker відсутній; перевірте pi-monitor-snapshot.service"]
    elif not fresh:
        unavailable = ["Знімок стану Docker застарів; перевірте pi-monitor-snapshot.timer"]
    elif not snapshot.get("docker_available"):
        unavailable = ["Docker Engine недоступний під час створення знімка"]
    else:
        unavailable = []
    return {"captured_at": snapshot.get("captured_at"), "containers": result, "unavailable": unavailable}


@app.get("/api/v1/services")
async def services(_: None = Depends(require_token)) -> dict[str, Any]:
    snapshot = read_container_snapshot()
    fresh = snapshot_is_fresh(snapshot)
    ssh_port = int(os.getenv("SSH_PORT", "22"))
    ssh_host = os.getenv("SSH_CHECK_HOST", "host.docker.internal")
    try:
        _, writer = await asyncio.wait_for(asyncio.open_connection(ssh_host, ssh_port), timeout=1.5)
        ssh_ok = True
        writer.close()
        await writer.wait_closed()
    except (OSError, asyncio.TimeoutError):
        ssh_ok = False
    cockpit = snapshot.get("cockpit", {})
    return {"ssh": {"available": ssh_ok, "host": ssh_host, "port": ssh_port},
            "docker": {"available": bool(snapshot.get("docker_available")) and fresh},
            "cockpit": {"available": bool(cockpit.get("available")) and fresh,
                        "status": cockpit.get("status") if fresh else "unknown"},
            "checked_at": utc_now().isoformat()}


def host_release_name() -> str:
    snapshot_host = read_container_snapshot().get("host", {})
    return snapshot_host.get("operating_system") or platform.platform()


def host_name() -> str:
    snapshot_host = read_container_snapshot().get("host", {})
    return snapshot_host.get("hostname") or platform.node()


@app.get("/api/v1/info")
def info(_: None = Depends(require_token)) -> dict[str, Any]:
    snapshot_host = read_container_snapshot().get("host", {})
    return {"hostname": host_name(), "model": snapshot_host.get("model"),
            "operating_system": host_release_name(),
            "architecture": platform.machine(), "python_version": platform.python_version(),
            "timezone": os.getenv("TZ", "Europe/Kyiv"), "api_version": APP_VERSION}


@app.exception_handler(Exception)
async def unexpected_error(request: Request, exc: Exception):
    log.exception("Необроблена помилка запиту %s", request.url.path, exc_info=exc)
    return JSONResponse(status_code=500, content={"detail": "Внутрішня помилка API"})
