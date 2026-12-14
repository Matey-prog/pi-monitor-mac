# Документація REST API

Базовий шлях: `/api/v1`. Усі відповіді — JSON у UTF‑8. Для всіх endpoint потрібен заголовок:

```http
Authorization: Bearer <API_TOKEN>
```

Без токена повертається HTTP `401` з `{"detail":"Невірний або відсутній токен API"}`. Токен порівнюється без витоку в журнал. Mac-застосунок підключається до API через HTTPS Tailscale Serve.

## `GET /api/v1/health`

Перевіряє працездатність застосунку API. Авторизація обов’язкова.

```json
{"status":"ok","api_version":"1.0.0","timestamp":"2026-12-11T12:00:00+00:00"}
```

Поля: `status` — `ok`; `api_version` — версія API; `timestamp` — час UTC у ISO 8601.

## `GET /api/v1/system`

Повертає останні виміряні показники системи. Значення, які неможливо отримати, дорівнюють `null`; поле `unavailable` пояснює причину.

```json
{
  "captured_at":"2026-12-11T12:00:00+00:00",
  "cpu_usage_percent":12.5,
  "cpu_temperature_celsius":48.2,
  "fan_rpm":2800,
  "memory":{"total_bytes":4294967296,"used_bytes":1200000000,"percent":27.9},
  "swap":{"total_bytes":1073741824,"used_bytes":0,"percent":0.0},
  "disk":{"total_bytes":1000204886016,"used_bytes":350000000000,"percent":35.0},
  "uptime_seconds":86400.0,
  "load_average":{"1_minute":0.2,"5_minutes":0.3,"15_minutes":0.4},
  "network":{"received_total_bytes":1200000,"sent_total_bytes":600000,"download_bytes_per_second":1234.0,"upload_bytes_per_second":456.0},
  "unavailable":[]
}
```

`memory`, `swap`, `disk` мають `total_bytes`, `used_bytes`, `percent`; дані диска та ОС знімає системний snapshot helper на host; `load_average` — середні значення за 1, 5 і 15 хвилин; `network` — накопичувальні байти отримання/надсилання й швидкість байтів за секунду відносно попереднього виміру. Швидкість мережі читається з host `/proc/1/net/dev` і може бути `null` у першому вимірюванні. Диск і температура надходять із санітизованого системного знімка; якщо він старший за 60 секунд або джерело недоступне, значення дорівнює `null` і причина додається до `unavailable`. Температуру helper читає з Linux thermal sysfs.

`fan_rpm` — швидкість обертання першого доступного вентилятора з `/sys/class/hwmon/hwmon*/fan*_input`, в обертах за хвилину. Значення `null` та пояснення в `unavailable` повертаються, якщо ядро або пристрій не надає тахометричних даних. Підтримка залежить від плати, драйвера ядра й вентилятора.

## `GET /api/v1/history?hours=1`

Повертає збережені SQLite точки для останніх 1, 6 або 24 годин. Допустиме ціле `hours`: від 1 до 24; застосунок запитує 1, 6 і 24. Інші значення повертають HTTP `422`. Збір відбувається у фоні з інтервалом `COLLECT_INTERVAL_SECONDS`; старші за 8 днів точки автоматично видаляються.

```json
{
  "range_hours":1,
  "sample_interval_seconds":15,
  "points":[{
    "captured_at":"2026-12-11T12:00:00+00:00",
    "cpu_usage_percent":12.5,
    "memory_usage_percent":27.9,
    "cpu_temperature_celsius":48.2,
    "network_download_bytes_per_second":1234.0,
    "network_upload_bytes_per_second":456.0
  }],
  "unavailable":[]
}
```

Кожне поле точки може дорівнювати `null`, якщо показник не зчитано. Якщо точок ще немає — `points` порожній, а `unavailable` повідомляє про відсутність історії.

## `GET /api/v1/containers`

Повертає стани контейнерів AdGuard Home і Home Assistant зі знімка `runtime/containers.json`, який оновлює systemd timer. Cockpit повертається окремо в `/api/v1/services` як системна служба.

```json
{
  "captured_at":"2026-12-11T12:00:00+00:00",
  "containers":[{
    "id":"adguard",
    "display_name":"AdGuard Home",
    "container_name":"adguard",
    "status":"running",
    "status_text":"running",
    "running":true,
    "uptime_seconds":3600.0,
    "health":"healthy",
    "available":true
  }],
  "unavailable":[]
}
```

`captured_at` — час створення знімка; якщо він відсутній або старший за 60 секунд, `unavailable` пояснює проблему. `containers` містить записи для AdGuard Home (`adguard`) і Home Assistant (`homeassistant`). `available=false` означає, що контейнер з відповідною сталою назвою не знайдено. `health` може бути `null`, якщо healthcheck контейнером не заданий. Відсутній або несправний знімок пояснюється в `unavailable`.

## `GET /api/v1/services`

Перевіряє TCP доступність SSH, свіжість знімка Docker і стан Cockpit через фіксовані systemd units `cockpit.socket` та `cockpit.service`. Це перевірка порту, не автентифікація SSH; довільні команди з API не запускаються.

```json
{
  "ssh":{"available":true,"host":"host.docker.internal","port":22},
  "docker":{"available":true},
  "cockpit":{"available":true,"status":"active"},
  "checked_at":"2026-12-11T12:00:00+00:00"
}
```

Docker вважається доступним, якщо останній знімок не старший 60 секунд та Docker Engine відповів під час його створення.

## `GET /api/v1/info`

Повертає загальну інформацію, без секретів:

```json
{
  "hostname":"raspberrypi",
  "model":"Raspberry Pi 5 Model B Rev 1.0",
  "operating_system":"Raspberry Pi OS ...",
  "architecture":"aarch64",
  "python_version":"3.12.8",
  "timezone":"Europe/Kyiv",
  "api_version":"1.0.0"
}
```

Поле `model` містить назву з Device Tree. Якщо ядро або плата не надає її, значення буде `null`; клієнт у такому разі покаже загальну назву `Raspberry Pi`.

## Помилки

- `401` — токен відсутній або невірний.
- `422` — параметр запиту поза допустимими межами або некоректний.
- `500` — неочікувана внутрішня помилка; клієнт отримує загальне повідомлення без трасування.

OpenAPI, Swagger UI та ReDoc маршрути вимкнені. Застосунок не викликає Docker API і не надсилає команди.
