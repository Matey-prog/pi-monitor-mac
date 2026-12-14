#!/usr/bin/env python3
"""Create a sanitized snapshot using fixed Docker and systemd targets."""
from __future__ import annotations
import json
import os
import subprocess
import tempfile
from datetime import datetime, timezone
from pathlib import Path

OUTPUT = Path(os.getenv("CONTAINER_SNAPSHOT_OUTPUT", "/opt/pi-monitor/server/runtime/containers.json"))
# Fixed names match this installation's `docker ps --format '{{.Names}}'` output.
TARGETS = (
    ("adguard", "AdGuard Home", "adguard"),
    ("home_assistant", "Home Assistant", "homeassistant"),
)
FORMAT = '{{.State.Status}}|{{.State.StartedAt}}|{{if .State.Health}}{{.State.Health.Status}}{{end}}'


def cockpit_status() -> str:
    """Check Cockpit's fixed systemd units; no user-provided command is run."""
    for unit in ("cockpit.socket", "cockpit.service"):
        try:
            result = subprocess.run(["/usr/bin/systemctl", "is-active", "--quiet", unit],
                                    capture_output=True, timeout=3, check=False)
        except (OSError, subprocess.TimeoutExpired):
            continue
        if result.returncode == 0:
            return "active"
    return "inactive"


def host_details() -> dict:
    disk = None
    try:
        usage = os.statvfs("/")
        total = usage.f_blocks * usage.f_frsize
        free = usage.f_bfree * usage.f_frsize
        used = max(0, total - free)
        disk = {"total_bytes": total, "used_bytes": used,
                "percent": round(used * 100 / total, 1) if total else None}
    except OSError:
        pass
    temperature = None
    try:
        raw_temperature = float(Path("/sys/class/thermal/thermal_zone0/temp").read_text(encoding="ascii").strip())
        temperature = round(raw_temperature / 1000.0 if raw_temperature > 1000 else raw_temperature, 1)
    except (OSError, ValueError):
        pass
    fan_rpm = None
    try:
        for sensor_path in sorted(Path("/sys/class/hwmon").glob("hwmon*/fan*_input")):
            try:
                rpm = int(sensor_path.read_text(encoding="ascii").strip())
            except (OSError, ValueError):
                continue
            if 0 <= rpm <= 100_000:
                fan_rpm = rpm
                break
    except OSError:
        pass
    operating_system = None
    try:
        for line in Path("/etc/os-release").read_text(encoding="utf-8").splitlines():
            if line.startswith("PRETTY_NAME="):
                operating_system = line.split("=", 1)[1].strip().strip('"')
                break
    except OSError:
        pass
    if not operating_system:
        operating_system = f"{os.uname().sysname} {os.uname().release}"
    try:
        hostname = Path("/etc/hostname").read_text(encoding="utf-8").strip() or os.uname().nodename
    except OSError:
        hostname = os.uname().nodename
    model = None
    for model_path in (Path("/proc/device-tree/model"), Path("/sys/firmware/devicetree/base/model")):
        try:
            candidate = model_path.read_bytes().decode("utf-8", errors="replace").replace("\x00", " ").strip()
            if candidate:
                model = candidate
                break
        except OSError:
            continue
    return {"hostname": hostname, "model": model, "operating_system": operating_system, "disk": disk,
            "cpu_temperature_celsius": temperature, "fan_rpm": fan_rpm}


def main() -> int:
    captured = datetime.now(timezone.utc).isoformat()
    host = host_details()
    try:
        result = subprocess.run(["/usr/bin/docker", "info", "--format", "{{.ServerVersion}}"],
                                capture_output=True, text=True, timeout=8, check=False)
        docker_available = result.returncode == 0
    except (OSError, subprocess.TimeoutExpired):
        docker_available = False
    records = []
    for identity, title, name in TARGETS:
        if not docker_available:
            records.append({"id": identity, "container_name": name, "available": False,
                            "running": False, "status": "not_found", "status_text": None,
                            "uptime_seconds": None, "health": None})
            continue
        try:
            inspect = subprocess.run(["/usr/bin/docker", "inspect", "--format", FORMAT, name],
                                     capture_output=True, text=True, timeout=5, check=False)
        except (OSError, subprocess.TimeoutExpired):
            inspect = None
        if inspect is None or inspect.returncode != 0:
            records.append({"id": identity, "container_name": name, "available": False,
                            "running": False, "status": "not_found", "status_text": None,
                            "uptime_seconds": None, "health": None})
            continue
        pieces = inspect.stdout.rstrip("\n").split("|", 2)
        status = pieces[0] if pieces else "unknown"
        started = pieces[1] if len(pieces) > 1 else ""
        health = pieces[2] if len(pieces) > 2 and pieces[2] else None
        uptime = None
        if status == "running" and started and not started.startswith("0001-"):
            try:
                started_at = datetime.fromisoformat(started.replace("Z", "+00:00"))
                uptime = max(0.0, (datetime.now(timezone.utc) - started_at).total_seconds())
            except ValueError:
                pass
        records.append({"id": identity, "display_name": title, "container_name": name,
                        "available": True, "running": status == "running", "status": status,
                        "status_text": status, "uptime_seconds": uptime, "health": health})
    cockpit = cockpit_status()
    payload = {"captured_at": captured, "docker_available": docker_available, "host": host,
               "containers": records, "cockpit": {"available": cockpit == "active", "status": cockpit}}
    OUTPUT.parent.mkdir(parents=True, exist_ok=True)
    fd, temp_name = tempfile.mkstemp(prefix="containers-", suffix=".json", dir=OUTPUT.parent)
    try:
        with os.fdopen(fd, "w", encoding="utf-8") as target:
            json.dump(payload, target, ensure_ascii=False)
            target.write("\n")
            target.flush()
            os.fsync(target.fileno())
        os.chmod(temp_name, 0o644)
        os.replace(temp_name, OUTPUT)
    finally:
        if os.path.exists(temp_name):
            os.unlink(temp_name)
    return 0 if docker_available else 1


if __name__ == "__main__":
    raise SystemExit(main())
