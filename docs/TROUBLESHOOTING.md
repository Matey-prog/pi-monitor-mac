# Усунення несправностей

## Connection refused — з’єднання відхилено

**Опис.** На локальному порту немає сервера або API контейнер не запущений.

**Діагностика на Pi:**

```bash
cd /opt/pi-monitor/server
sudo docker compose ps
sudo docker compose logs --tail=80 pi-monitor-api
sudo ss -lntp | grep ':8000'
curl -i http://127.0.0.1:8000/api/v1/health
```

**Очікувано.** Контейнер має стан `Up`, локальна адреса — `127.0.0.1:8000`; curl без токена отримає `401`, що означає, що сервер відповідає.

**Рішення.** Якщо контейнер зупинений, прочитайте журнал, перевірте `.env` і виконайте `sudo docker compose up -d --build`. Якщо порт зайнятий, змініть `API_PORT` у `.env`, перезапустіть Compose та змініть ціль Tailscale Serve, наприклад `sudo tailscale serve --bg 8001`.

## Timeout — перевищено час очікування

**Опис.** Mac не дістається до MagicDNS або пристрій не підключений до tailnet.

**Діагностика:**

```bash
sudo tailscale status
tailscale serve status
curl -v https://назва-пристрою.ваш-tailnet.ts.net/api/v1/health
```

**Очікувано.** Raspberry Pi та Mac у списку tailnet, Serve показує HTTPS і проксі до локального порту, curl повертає HTTP `401` без токена.

**Рішення.** Перевірте активність VPN на обох пристроях, ім’я MagicDNS, tailnet ACL, статус `tailscaled` і локальну відповідь на `127.0.0.1:8000`. Не вирішуйте timeout відкриттям порту на WAN.

## Локальний порт відхиляє з’єднання, хоча `HostConfig.PortBindings` задано

**Опис.** `docker inspect` показує бажане прив’язування порту, але `docker port` порожній, а `docker compose ps` показує лише `8000/tcp`. Причина може бути в тому, що сервіс під’єднаний лише до мережі Compose з `internal: true`: Docker не публікує host port для такого bridge.

**Рішення.** У `docker-compose.yml` у розділі `networks` приберіть `internal: true` (залиште звичайну bridge мережу), після чого пересоздайте API-контейнер:

```bash
sudo docker compose config -q
sudo docker compose up -d --force-recreate pi-monitor-api
sudo docker compose ps
sudo docker port pi-monitor-api
curl -i http://127.0.0.1:8000/api/v1/health
```

Переконайтеся, що порт відображається як `127.0.0.1:8000->8000/tcp`. Сам bind на loopback зберігає API недоступним напряму з LAN/WAN.

## Unauthorized — HTTP 401

**Опис.** API відповідає, але Bearer token відсутній або не збігається.

**Діагностика:**

```bash
sudo grep '^API_TOKEN=' /opt/pi-monitor/server/.env
```

Не публікуйте вивід команди. Перевірте `.env` командою `sudo nano /opt/pi-monitor/server/.env`, права `sudo stat -c '%a %U' .../.env` (очікується `600 root`) і чи збережено той самий секрет у налаштуваннях Pi Monitor на Mac.

**Рішення.** Введіть правильний токен у застосунку та натисніть «Зберегти токен». Якщо токен загублено, створіть новий `openssl rand -hex 32`, замініть `API_TOKEN`, застосуйте `sudo docker compose up -d`, після чого оновіть токен у Pi Monitor на Mac.

## JSON decoding error — помилка читання відповіді

**Опис.** Версії клієнта та API не узгоджені або проксі повернув HTML/помилку замість JSON.

**Діагностика:**

```bash
curl -i -H 'Authorization: Bearer ВАШ_ТОКЕН' https://назва-пристрою.ваш-tailnet.ts.net/api/v1/system
sudo docker compose logs --tail=100 pi-monitor-api
```

**Очікувано.** HTTP `200`, `Content-Type: application/json` і поля, описані в [API.md](API.md).

**Рішення.** Перевірте базову адресу (без `/api/v1` наприкінці), перезапустіть Tailscale Serve, оновіть API та застосунок сумісними версіями. Нульові чи відсутні дані передаються як JSON `null`, а не вилучаються з відповіді.

## Docker permission denied — відмовлено в доступі Docker

**Опис.** Системна служба не змогла прочитати Docker Engine і оновити знімок.

**Діагностика:**

```bash
sudo systemctl status docker pi-monitor-snapshot.timer --no-pager
sudo journalctl -u pi-monitor-snapshot.service -n 50 --no-pager
sudo docker info --format '{{.ServerVersion}}'
sudo cat /opt/pi-monitor/server/runtime/containers.json
```

**Очікувано.** Docker повертає версію, знімок містить `"docker_available":true`, контейнери `adguard` і `homeassistant`, а також окреме поле стану Cockpit.

**Рішення.** Запустіть `sudo systemctl enable --now docker`, перевірте шлях `/usr/bin/docker`, права каталогу runtime та запустіть `sudo systemctl start pi-monitor-snapshot.service`. Не додавайте API-контейнеру доступ до Docker socket.

## Docker показує «Не знайдено» або немає health status

**Опис.** Ім’я контейнера відрізняється від заданого або Docker-образ не має healthcheck.

**Діагностика:**

```bash
sudo docker ps --format '{{.Names}}'
sudo docker inspect --format '{{.State.Status}} {{if .State.Health}}{{.State.Health.Status}}{{end}}' adguard
sudo docker inspect --format '{{.State.Status}} {{if .State.Health}}{{.State.Health.Status}}{{end}}' homeassistant
sudo systemctl is-active cockpit.socket cockpit.service
```

**Очікувано.** Імена Docker збігаються з фіксованим списком у `app/container_snapshot.py`. Для цієї конфігурації це `adguard` і `homeassistant`. Cockpit перевіряється окремо через systemd. Порожній health status є нормальним для контейнера без healthcheck.

**Рішення.** Якщо імена контейнерів інші, оновіть `TARGETS`, потім скопіюйте змінений скрипт на Pi та виконайте `sudo systemctl start pi-monitor-snapshot.service`. Перевірте результат у `/opt/pi-monitor/server/runtime/containers.json`; після оновлення API перезавантажте застосунок.

## Cockpit не відкривається в Pi Monitor

**Опис.** Кнопка Cockpit недоступна або вбудована консоль не завантажується.

**Діагностика на Raspberry Pi:**

```bash
sudo systemctl is-active cockpit.socket
sudo ss -lntp | grep ':9090'
sudo tailscale serve status
sudo grep -E '^(Origins|UrlRoot)\s*=' /etc/cockpit/cockpit.conf
curl -kI https://127.0.0.1:9090/ping
```

**Очікувано.** Socket активний; Cockpit слухає `127.0.0.1:9090`; Serve має маршрут `/pi-cockpit`; конфігурація містить правильний HTTPS MagicDNS origin і `UrlRoot = /pi-cockpit/`; локальний `/ping` відповідає HTTP `200`.

**Рішення.** Увімкніть `cockpit.socket`, перевірте шлях і origin у `/etc/cockpit/cockpit.conf`, додайте маршрут командою `sudo tailscale serve --bg --set-path=/pi-cockpit https+insecure://127.0.0.1:9090` і переконайтеся, що Mac під’єднаний до того самого tailnet. У Pi Monitor можна залишити адресу Cockpit порожньою, щоб застосунок утворив її з адреси API, або вказати повну HTTPS адресу в налаштуваннях. Для входу використовуйте Linux-обліковий запис, який має необхідні права.

## `PermissionError` для `/app/app/__init__.py`

**Опис.** API завершується під час імпорту, бо файли коду в образі недоступні непривілейованому UID `10001`.

**Рішення на Pi.** У `Dockerfile` рядок `COPY app ./app` має бути замінено на:

```dockerfile
COPY --chown=10001:10001 app ./app
```

Після зміни перебудуйте лише образ API без кешу та пересоздайте контейнер:

```bash
sudo docker compose build --no-cache pi-monitor-api
sudo docker compose up -d --force-recreate pi-monitor-api
sudo docker compose logs --tail=50 pi-monitor-api
curl -i http://127.0.0.1:8000/api/v1/health
```

У журналі має з’явитися повідомлення Uvicorn про запуск. Локальна відповідь `401 Unauthorized` на останній команді очікувана: endpoint вимагає токен, але така відповідь підтверджує, що API вже слухає порт.

## API недоступний через Tailscale

**Опис.** Локальна перевірка працює, але HTTPS ім’я не відкривається з Mac.

**Діагностика:**

```bash
sudo tailscale status
sudo tailscale serve status
sudo ss -lntp | grep ':8000'
```

**Очікувано.** API має слухати тільки `127.0.0.1:8000`, а Serve — пересилати HTTPS до порту 8000.

**Рішення.** Повторно задайте `sudo tailscale serve --bg 8000`, перевірте, що Tailscale VPN активний на Mac, адресу MagicDNS і ACL. Перевірте також дату/час на пристроях. Не вводьте `http://` адресу для зовнішньої мережі.

## Показник «Немає даних»

**Опис.** Ядро або система не надає потрібне джерело показника у контейнері.

**Діагностика:**

```bash
cat /sys/class/thermal/thermal_zone0/temp
sudo docker compose logs --tail=100 pi-monitor-api
```

**Очікувано.** На Pi temperature sysfs зазвичай повертає міліградуси. За відсутності thermal zone API залишає температуру `null`.

**Рішення.** Перевірте read-only mounts `/sys`, `/proc` і `/` у Compose та доступність файлу на host. Не змінюйте показник на штучне значення: `null` із поясненням означає, що даних немає.
