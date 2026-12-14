# Pi Monitor — повне встановлення / complete installation

[Українська](#українська) · [English](#english)

## Українська

Ця інструкція налаштовує API на Raspberry Pi, приватне з’єднання Tailscale та Mac-застосунок. Підходять моделі, для яких доступні сумісна 64-бітна Linux ОС і Docker. Команди для Pi виконуються у його SSH-терміналі, команди Xcode — на Mac.

### 1. Перевірте Raspberry Pi

```bash
uname -m
cat /etc/os-release
python3 --version
sudo docker --version
sudo docker compose version
sudo docker ps
```

На Raspberry Pi OS 64-bit очікується `aarch64`. Якщо `docker ps` уже показує ваші контейнери, залиште робочий Docker Engine на місці й не видаляйте його. Якщо `docker compose version` завершується помилкою, встановіть Docker Compose plugin з джерела вашого Docker Engine. Для офіційного Docker APT-репозиторію пакет називається `docker-compose-plugin`; назва `docker-compose-v2` у вашому попередньому джерелі пакетів відсутня. Якщо Docker ще не встановлено, скористайтеся наступним підрозділом.

#### Чиста інсталяція Docker Engine та Compose plugin на Debian Trixie

Виконуйте цей блок лише на новому Pi без Docker Engine. Docker офіційно підтримує Debian Trixie та ARM64. Не видаляйте `docker.io` з уже налаштованого сервера, перш ніж перевірити вплив на наявні контейнери.

```bash
sudo apt update
sudo apt install -y ca-certificates curl
sudo install -m 0755 -d /etc/apt/keyrings
sudo curl -fsSL https://download.docker.com/linux/debian/gpg -o /etc/apt/keyrings/docker.asc
sudo chmod a+r /etc/apt/keyrings/docker.asc
sudo tee /etc/apt/sources.list.d/docker.sources >/dev/null <<EOF
Types: deb
URIs: https://download.docker.com/linux/debian
Suites: $(. /etc/os-release && echo "$VERSION_CODENAME")
Components: stable
Architectures: $(dpkg --print-architecture)
Signed-By: /etc/apt/keyrings/docker.asc
EOF
sudo apt update
sudo apt install -y docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin
sudo systemctl enable --now docker
sudo docker run --rm hello-world
sudo docker compose version
```

Це додає офіційний Docker repository, встановлює Engine і Compose plugin та запускає тестовий контейнер. Команди Docker нижче використовують `sudo`; не додавайте користувача до групи `docker`, якщо не хочете надати йому фактично root-рівень доступу.

### 2. Встановіть Tailscale на Raspberry Pi

Для Raspberry Pi OS на базі Debian Trixie використайте офіційний stable repository Tailscale:

```bash
sudo mkdir -p --mode=0755 /usr/share/keyrings
curl -fsSL https://pkgs.tailscale.com/stable/debian/trixie.noarmor.gpg \
  | sudo tee /usr/share/keyrings/tailscale-archive-keyring.gpg >/dev/null
curl -fsSL https://pkgs.tailscale.com/stable/debian/trixie.tailscale-keyring.list \
  | sudo tee /etc/apt/sources.list.d/tailscale.list
sudo apt-get update
sudo apt-get install -y tailscale
sudo systemctl enable --now tailscaled
sudo tailscale up
```

Під час першого підключення команда покаже URL. Відкрийте його на Mac, увійдіть у потрібний обліковий запис Tailscale та підтвердьте додавання Raspberry Pi до tailnet. Потім перевірте:

```bash
tailscale status
tailscale ip -4
```

Якщо Pi працює на іншому Debian-випуску, замініть `trixie` у двох URL на кодове ім’я вашого Debian-випуску з `/etc/os-release` і звірте його зі [сторінкою Tailscale Packages](https://pkgs.tailscale.com/stable/).

### 3. Увімкніть MagicDNS і HTTPS для tailnet

1. Відкрийте [Tailscale Admin Console](https://login.tailscale.com/admin/dns) → **DNS**.
2. Увімкніть **MagicDNS**, якщо він ще не активний.
3. Увімкніть **HTTPS Certificates**. Tailscale Serve потребує сертифікат для імені `*.ts.net`.
4. Зважте на примітку Tailscale: hostname пристрою та tailnet DNS name для сертифіката додаються до публічного Certificate Transparency log. Сам сервіс при цьому залишається доступним лише для пристроїв tailnet і правил доступу.

### 4. Скопіюйте сервер на Pi

На Mac відкрийте Terminal у корені `PiMonitorMac-GitHub`. У перших двох рядках замініть заповнювачі: `PI_USER` — це ім’я облікового запису для SSH на Raspberry Pi, а `PI_HOST` — hostname Pi або його IP-адреса (наприклад, результат `tailscale ip -4`).

```bash
PI_USER="ІМЯ_КОРИСТУВАЧА_НА_PI"
PI_HOST="ІМЯ_ХОСТА_АБО_IP_PI"
ssh "$PI_USER@$PI_HOST" 'mkdir -p "$HOME/PiMonitor/server"'
rsync -av --exclude='.env' server/ "$PI_USER@$PI_HOST:PiMonitor/server/"
```

`rsync` передає лише каталог backend і навмисно пропускає `.env`. На Pi підготуйте захищений шлях `/opt` і скопіюйте файли:

```bash
sudo install -d -o "$USER" -g "$(id -gn)" -m 0750 /opt/pi-monitor/server
sudo cp -a "$HOME/PiMonitor/server/." /opt/pi-monitor/server/
sudo chown -R root:"$(id -gn)" /opt/pi-monitor/server
sudo chmod -R g+rX,o-rwx /opt/pi-monitor/server
cd /opt/pi-monitor/server
```

Власник root з доступом групі дозволяє адмініструвати конфігурацію через `sudo`, не роблячи її доступною іншим локальним користувачам. Compose-команди надалі запускайте через `sudo`.

### 5. Задайте назви контейнерів і API-токен

Звірте назви контейнерів. Для стандартної конфігурації вони мають бути `adguard` та `homeassistant`:

```bash
sudo docker ps -a --format '{{.Names}}'
```

Якщо назви відрізняються, відредагуйте фіксований перелік `TARGETS`:

```bash
sudo nano /opt/pi-monitor/server/app/container_snapshot.py
```

Cockpit не є Docker-контейнером: його стан знімається з systemd units окремо.

Створіть секретний токен і файл `.env`:

```bash
cd /opt/pi-monitor/server
sudo cp config.example.env .env
sudo chmod 600 .env
openssl rand -hex 32
sudo nano .env
```

Замініть `API_TOKEN` у `.env` результатом `openssl rand -hex 32`. Зберігайте його в менеджері паролів і введіть той самий токен у застосунку на Mac. Не надсилайте токен у чат, не додавайте його до Git і не розміщуйте у скриншотах. Для цієї конфігурації решту значень зазвичай можна залишити: `API_PORT=8000`, `SSH_PORT=22`, `COLLECT_INTERVAL_SECONDS=15`.

### 6. Увімкніть знімок Docker без Docker socket у API

Створіть каталог для знімка та згенеруйте перший JSON:

```bash
sudo install -d -o root -g root -m 0755 /opt/pi-monitor/server/runtime
sudo python3 /opt/pi-monitor/server/app/container_snapshot.py
sudo cat /opt/pi-monitor/server/runtime/containers.json
```

Створіть systemd oneshot-службу з фіксованим скриптом і таймером:

```bash
sudo tee /etc/systemd/system/pi-monitor-snapshot.service >/dev/null <<'UNIT'
[Unit]
Description=Pi Monitor container snapshot
After=docker.service
Requires=docker.service

[Service]
Type=oneshot
User=root
Group=root
ExecStart=/usr/bin/python3 /opt/pi-monitor/server/app/container_snapshot.py
NoNewPrivileges=true
PrivateTmp=true
ProtectHome=true
ProtectSystem=strict
ReadWritePaths=/opt/pi-monitor/server/runtime
CapabilityBoundingSet=
RestrictAddressFamilies=AF_UNIX
UNIT

sudo tee /etc/systemd/system/pi-monitor-snapshot.timer >/dev/null <<'UNIT'
[Unit]
Description=Refresh Pi Monitor container snapshot every 15 seconds

[Timer]
OnBootSec=5s
OnUnitActiveSec=15s
AccuracySec=1s
Unit=pi-monitor-snapshot.service

[Install]
WantedBy=timers.target
UNIT

sudo systemctl daemon-reload
sudo systemctl enable --now pi-monitor-snapshot.timer
sudo systemctl start pi-monitor-snapshot.service
sudo systemctl status pi-monitor-snapshot.timer --no-pager
```

Таймер запускає тільки заздалегідь визначений Python-файл. API контейнер читає `runtime/containers.json` як read-only файл; Docker socket у Compose не монтується.

### 7. Запустіть API

```bash
cd /opt/pi-monitor/server
sudo docker compose config
sudo docker compose up -d --build
sudo docker compose ps
sudo docker compose logs --tail=50 pi-monitor-api
```

API прив’язаний лише до `127.0.0.1:8000`. Дані історії записуються в окремий Docker volume `history` і не втрачаються при перезапуску контейнера.

### 8. Опублікуйте API лише у tailnet через Tailscale Serve

На Raspberry Pi виконайте:

```bash
sudo tailscale serve --bg 8000
sudo tailscale serve status
```

Якщо Tailscale запропонує увімкнути HTTPS для tailnet, перейдіть за запропонованим URL і завершіть налаштування. У виводі запишіть HTTPS адресу виду `https://raspberrypi.<tailnet>.ts.net`. Не налаштовуйте Tailscale Funnel, переадресацію маршрутизатора чи публічний порт 8000. Serve передає tailnet HTTPS-запити на локальний `127.0.0.1:8000`.

### 9. Налаштуйте Cockpit (необов’язково)

Перевірте, що Cockpit встановлений і socket активний:

```bash
dpkg -l cockpit
sudo systemctl enable --now cockpit.socket
sudo systemctl status cockpit.socket --no-pager
```

Якщо він відсутній, установіть пакет `cockpit` з репозиторію Raspberry Pi OS: `sudo apt update && sudo apt install -y cockpit`.

Обмежте Cockpit loopback-адресою та задайте шлях і origin. У `Origins` замініть приклад на MagicDNS hostname свого Pi:

```bash
sudo install -d -m 0755 /etc/systemd/system/cockpit.socket.d
sudo tee /etc/systemd/system/cockpit.socket.d/listen.conf >/dev/null <<'UNIT'
[Socket]
ListenStream=
ListenStream=127.0.0.1:9090
UNIT

sudo install -d -m 0755 /etc/cockpit
sudo tee /etc/cockpit/cockpit.conf >/dev/null <<'CONF'
[WebService]
Origins = https://raspberrypi.example-tailnet.ts.net
UrlRoot = /pi-cockpit/
CONF

sudo systemctl daemon-reload
sudo systemctl restart cockpit.socket
sudo tailscale serve --bg --set-path=/pi-cockpit https+insecure://127.0.0.1:9090
sudo tailscale serve status
```

У `tailscale serve status` перевірте, що збереглися обидва шляхи: `/` для API та `/pi-cockpit` для Cockpit. `https+insecure` використовується лише між локальним Tailscale Serve і локальним Cockpit із його локальним сертифікатом. Зовнішній клієнт підключається до MagicDNS HTTPS сертифіката Tailscale. Не відкривайте `9090` в LAN/WAN. Докладніше — у [документі безпеки](SECURITY.md).

### 10. Перевірте API на Pi

Команда попросить токен приховано. Він не додається до аргументів процесу `curl`:

```bash
read -rsp 'API token: ' API_TOKEN; echo
curl --fail-with-body --config - http://127.0.0.1:8000/api/v1/health <<EOF
header = "Authorization: Bearer ${API_TOKEN}"
EOF
unset API_TOKEN
```

Очікується JSON із `"status":"ok"`. Для перевірки HTTPS із Mac повторіть цю перевірку з адресою `https://raspberrypi.<tailnet>.ts.net/api/v1/health`. Не використовуйте URL із токеном у query string.

### 11. Встановіть Tailscale на Mac

1. Відкрийте [офіційну сторінку завантаження Tailscale для macOS](https://tailscale.com/download/mac). Рекомендований варіант — standalone installer з сайту Tailscale; Mac App Store також підтримується.
2. Запустіть установник, відкрийте Tailscale та пройдіть системний крок встановлення VPN/Network Extension.
3. Увійдіть тим самим обліковим записом tailnet, який використали для Raspberry Pi.
4. Перевірте, що Pi показаний як під’єднаний. У Terminal на Mac можна виконати `tailscale status` або `ping raspberrypi`.

Tailscale для macOS потребує macOS Ventura 13 або новішої; Pi Monitor вимагає macOS 14 або новішу.

### 12. Зберіть та запустіть Mac-застосунок

1. Встановіть Xcode з Mac App Store або Apple Developer і відкрийте `PiMonitorMac.xcodeproj`.
2. У схемах Xcode виберіть **PiMonitorMac**. Це єдина схема застосунку в експорті.
3. У project navigator виберіть target **PiMonitorMac** → **Signing & Capabilities**.
4. Увімкніть **Automatically manage signing** і виберіть свій **Team**. Bundle Identifier за замовчуванням — `ua.pimonitor.mac`; змініть його лише за потреби.
5. Виберіть **My Mac** і натисніть **Run**. Мінімальна версія системи — macOS 14.

Збірка з Terminal:

```bash
xcodebuild -project PiMonitorMac.xcodeproj \
  -scheme PiMonitorMac \
  -configuration Release \
  -destination 'platform=macOS' \
  -derivedDataPath /tmp/PiMonitorMacDerivedData \
  build
```

Якщо редагуєте `project.yml`, згенеруйте Xcode-проєкт знову командою `xcodegen generate` (встановити XcodeGen можна через `brew install xcodegen`). Не редагуйте вручну згенерований `PiMonitorMac.xcodeproj`, якщо плануєте потім повторно генерувати його.

#### Якщо Gatekeeper блокує застосунок

Ці кроки використовуйте лише для збірки, джерело якої ви перевірили й якому довіряєте. DMG, створений зі збірки цього проєкту, наразі не підписаний Developer ID і не нотаризований Apple. Для запуску з Xcode зазвичай достатньо відкрити проєкт і натиснути **Run**. Якщо Gatekeeper блокує зібраний або отриманий окремо `.app` повідомленням про невідомого розробника чи неможливість перевірити застосунок:

1. У Finder знайдіть **Pi Monitor.app**. Натисніть на ньому правою кнопкою миші або Control-клік і виберіть **Відкрити**.
2. У попередженні ще раз виберіть **Відкрити**. Такий виняток застосовується лише до цього застосунку.
3. Якщо кнопки немає, спробуйте відкрити застосунок один раз, потім перейдіть у **Системні параметри → Конфіденційність і безпека**, прокрутіть до розділу **Безпека** та натисніть **Усе одно відкрити** біля повідомлення про Pi Monitor. Підтвердьте дію ще раз. Ця кнопка доступна обмежений час після спроби запуску.

Якщо macOS повідомляє, що застосунок **пошкоджений**, **містить шкідливе ПЗ** або **завдасть шкоди комп’ютеру**, не обходьте блокування. Видаліть цю копію й отримайте перевірену збірку або зберіть застосунок із довіреного вихідного коду. Не вимикайте Gatekeeper глобально та не виконуйте команди, які масово знімають атрибут карантину. Докладніше — в [інструкції Apple](https://support.apple.com/en-us/102445).

### 13. Підключіть застосунок до API

1. У Pi Monitor відкрийте **Налаштування**.
2. Введіть повну HTTPS MagicDNS адресу, наприклад `https://raspberrypi.example-tailnet.ts.net`. Не додавайте `/api/v1` у поле.
3. Вставте той самий `API_TOKEN`, який записали в `/opt/pi-monitor/server/.env`.
4. Натисніть **Перевірити з’єднання**. Новий токен зберігається в Keychain перед перевіркою.
5. Перевірте вкладки **Огляд**, **Продуктивність** та **Служби**. Для Cockpit натисніть **Відкрити Cockpit**; Linux login виконується окремо у вебконсолі.

### Оновлення

Оновіть backend-файли на Pi, не перезаписуючи `.env`, і перебудуйте контейнер:

```bash
cd /opt/pi-monitor/server
sudo docker compose config
sudo docker compose up -d --build
sudo systemctl restart pi-monitor-snapshot.timer
sudo systemctl start pi-monitor-snapshot.service
```

На Mac виконайте `git pull`, відкрийте Xcode-проєкт і зберіть нову версію. Дані історії знаходяться в Docker volume; не видаляйте його під час звичайного оновлення.

Щоб застосунок отримував подальші версії з GitHub, встановіть першу збірку з підтримкою Sparkle вручну та ввімкніть **Налаштування → Оновлення → Автоматично перевіряти й встановлювати оновлення**. Старі збірки без Sparkle цей перемикач не мають. Розробникам: для підготовки підписаного GitHub-релізу використовуйте [інструкцію автооновлень](UPDATES.md).

### Видаліть API з Pi

Якщо ви вирішили прибрати Pi Monitor, зупиніть лише його unit і Compose service. Це не видаляє сусідні Docker-контейнери:

```bash
sudo tailscale serve off
sudo systemctl disable --now pi-monitor-snapshot.timer
sudo rm -f /etc/systemd/system/pi-monitor-snapshot.timer /etc/systemd/system/pi-monitor-snapshot.service
sudo systemctl daemon-reload
cd /opt/pi-monitor/server
sudo docker compose down
```

Команда `docker compose down` зберігає названий volume історії; не додавайте `-v`, якщо хочете зберегти історію.

---

## English

This guide configures the API on a Raspberry Pi, a private Tailscale connection, and the Mac app. Raspberry Pi models are supported when a compatible 64-bit Linux OS and Docker are available. Run Pi commands in an SSH terminal on the Pi and Xcode commands on the Mac.

### 1. Check the Raspberry Pi

```bash
uname -m
cat /etc/os-release
python3 --version
sudo docker --version
sudo docker compose version
sudo docker ps
```

For 64-bit Raspberry Pi OS, `uname -m` should report `aarch64`. If `docker ps` already lists your containers, keep the working Docker Engine and do not remove it. If `docker compose version` fails, install the Compose plugin from the repository used by your Docker Engine. For Docker's official APT repository, the package is named `docker-compose-plugin`; `docker-compose-v2` is not available in your current package source. If Docker is not installed, use the following subsection.

#### Clean Docker Engine and Compose plugin installation on Debian Trixie

Run this only on a new Pi without Docker Engine. Docker officially supports Debian Trixie and ARM64. Do not remove `docker.io` from an already configured server before checking the effect on existing containers.

```bash
sudo apt update
sudo apt install -y ca-certificates curl
sudo install -m 0755 -d /etc/apt/keyrings
sudo curl -fsSL https://download.docker.com/linux/debian/gpg -o /etc/apt/keyrings/docker.asc
sudo chmod a+r /etc/apt/keyrings/docker.asc
sudo tee /etc/apt/sources.list.d/docker.sources >/dev/null <<EOF
Types: deb
URIs: https://download.docker.com/linux/debian
Suites: $(. /etc/os-release && echo "$VERSION_CODENAME")
Components: stable
Architectures: $(dpkg --print-architecture)
Signed-By: /etc/apt/keyrings/docker.asc
EOF
sudo apt update
sudo apt install -y docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin
sudo systemctl enable --now docker
sudo docker run --rm hello-world
sudo docker compose version
```

This adds Docker's official repository, installs the Engine and Compose plugin, and runs a test container. The commands below use `sudo` for Docker; do not add your account to the `docker` group unless you intend to grant it effectively root-level access.

### 2. Install Tailscale on the Raspberry Pi

For Raspberry Pi OS based on Debian Trixie, use Tailscale's official stable repository:

```bash
sudo mkdir -p --mode=0755 /usr/share/keyrings
curl -fsSL https://pkgs.tailscale.com/stable/debian/trixie.noarmor.gpg \
  | sudo tee /usr/share/keyrings/tailscale-archive-keyring.gpg >/dev/null
curl -fsSL https://pkgs.tailscale.com/stable/debian/trixie.tailscale-keyring.list \
  | sudo tee /etc/apt/sources.list.d/tailscale.list
sudo apt-get update
sudo apt-get install -y tailscale
sudo systemctl enable --now tailscaled
sudo tailscale up
```

On the first connection, the command prints a URL. Open it on the Mac, sign in to the Tailscale account you intend to use, and approve adding the Pi to your tailnet. Then verify:

```bash
tailscale status
tailscale ip -4
```

If the Pi runs a different Debian release, replace `trixie` in both URLs with its codename from `/etc/os-release` and check the [Tailscale Packages page](https://pkgs.tailscale.com/stable/).

### 3. Enable MagicDNS and HTTPS for the tailnet

1. Open the [Tailscale Admin Console](https://login.tailscale.com/admin/dns) and select **DNS**.
2. Enable **MagicDNS** if it is not already active.
3. Enable **HTTPS Certificates**. Tailscale Serve needs a certificate for the `*.ts.net` name.
4. Note Tailscale's disclosure: the device hostname and tailnet DNS name used for the certificate are added to a public Certificate Transparency log. The service itself remains reachable only to tailnet devices allowed by your access rules.

### 4. Copy the server to the Pi

On the Mac, open Terminal in the `PiMonitorMac-GitHub` directory. Replace the first two placeholders: `PI_USER` is the SSH account name on the Raspberry Pi, and `PI_HOST` is the Pi's hostname or IP address (for example, the result of `tailscale ip -4`).

```bash
PI_USER="PI_SSH_USERNAME"
PI_HOST="PI_HOSTNAME_OR_IP"
ssh "$PI_USER@$PI_HOST" 'mkdir -p "$HOME/PiMonitor/server"'
rsync -av --exclude='.env' server/ "$PI_USER@$PI_HOST:PiMonitor/server/"
```

`rsync` transfers only the backend directory and intentionally excludes `.env`. On the Pi, prepare a protected location under `/opt` and copy the files:

```bash
sudo install -d -o "$USER" -g "$(id -gn)" -m 0750 /opt/pi-monitor/server
sudo cp -a "$HOME/PiMonitor/server/." /opt/pi-monitor/server/
sudo chown -R root:"$(id -gn)" /opt/pi-monitor/server
sudo chmod -R g+rX,o-rwx /opt/pi-monitor/server
cd /opt/pi-monitor/server
```

Root ownership with group read access lets you administer the configuration using `sudo` without exposing it to other local users. Run Compose commands with `sudo` from now on.

### 5. Set container names and the API token

Check the actual container names. The default configuration expects `adguard` and `homeassistant`:

```bash
sudo docker ps -a --format '{{.Names}}'
```

If the names differ, edit the fixed `TARGETS` list:

```bash
sudo nano /opt/pi-monitor/server/app/container_snapshot.py
```

Cockpit is a system service, not a Docker container; its status is collected separately through systemd.

Create a private API token and environment file:

```bash
cd /opt/pi-monitor/server
sudo cp config.example.env .env
sudo chmod 600 .env
openssl rand -hex 32
sudo nano .env
```

Replace `API_TOKEN` in `.env` with the output of `openssl rand -hex 32`. Store it in a password manager and enter the same token in the Mac app. Do not send it in chat, commit it to Git, or include it in screenshots. For this setup, the other values can normally stay as supplied: `API_PORT=8000`, `SSH_PORT=22`, and `COLLECT_INTERVAL_SECONDS=15`.

### 6. Enable Docker snapshots without mounting the Docker socket in the API

Create the snapshot directory and generate the first JSON file:

```bash
sudo install -d -o root -g root -m 0755 /opt/pi-monitor/server/runtime
sudo python3 /opt/pi-monitor/server/app/container_snapshot.py
sudo cat /opt/pi-monitor/server/runtime/containers.json
```

Create a systemd oneshot service that runs the fixed script, plus its timer:

```bash
sudo tee /etc/systemd/system/pi-monitor-snapshot.service >/dev/null <<'UNIT'
[Unit]
Description=Pi Monitor container snapshot
After=docker.service
Requires=docker.service

[Service]
Type=oneshot
User=root
Group=root
ExecStart=/usr/bin/python3 /opt/pi-monitor/server/app/container_snapshot.py
NoNewPrivileges=true
PrivateTmp=true
ProtectHome=true
ProtectSystem=strict
ReadWritePaths=/opt/pi-monitor/server/runtime
CapabilityBoundingSet=
RestrictAddressFamilies=AF_UNIX
UNIT

sudo tee /etc/systemd/system/pi-monitor-snapshot.timer >/dev/null <<'UNIT'
[Unit]
Description=Refresh Pi Monitor container snapshot every 15 seconds

[Timer]
OnBootSec=5s
OnUnitActiveSec=15s
AccuracySec=1s
Unit=pi-monitor-snapshot.service

[Install]
WantedBy=timers.target
UNIT

sudo systemctl daemon-reload
sudo systemctl enable --now pi-monitor-snapshot.timer
sudo systemctl start pi-monitor-snapshot.service
sudo systemctl status pi-monitor-snapshot.timer --no-pager
```

The timer runs only the predefined Python script. The API container reads `runtime/containers.json` as a read-only file; the Docker socket is not mounted in Compose.

### 7. Start the API

```bash
cd /opt/pi-monitor/server
sudo docker compose config
sudo docker compose up -d --build
sudo docker compose ps
sudo docker compose logs --tail=50 pi-monitor-api
```

The API binds only to `127.0.0.1:8000`. Historical data is stored in a separate Docker volume named `history` and survives API container restarts.

### 8. Publish the API only inside the tailnet with Tailscale Serve

On the Pi, run:

```bash
sudo tailscale serve --bg 8000
sudo tailscale serve status
```

If Tailscale asks to enable HTTPS for the tailnet, follow its URL and complete setup. Note the HTTPS address shown, for example `https://raspberrypi.<tailnet>.ts.net`. Do not configure Tailscale Funnel, router port forwarding, or a public port 8000. Serve forwards tailnet HTTPS requests to local `127.0.0.1:8000`.

### 9. Configure Cockpit (optional)

Check that Cockpit is installed and its socket is active:

```bash
dpkg -l cockpit
sudo systemctl enable --now cockpit.socket
sudo systemctl status cockpit.socket --no-pager
```

If it is missing, install the Raspberry Pi OS package: `sudo apt update && sudo apt install -y cockpit`.

Bind Cockpit to loopback and set its URL path and origin. Replace the example in `Origins` with your Pi's MagicDNS hostname:

```bash
sudo install -d -m 0755 /etc/systemd/system/cockpit.socket.d
sudo tee /etc/systemd/system/cockpit.socket.d/listen.conf >/dev/null <<'UNIT'
[Socket]
ListenStream=
ListenStream=127.0.0.1:9090
UNIT

sudo install -d -m 0755 /etc/cockpit
sudo tee /etc/cockpit/cockpit.conf >/dev/null <<'CONF'
[WebService]
Origins = https://raspberrypi.example-tailnet.ts.net
UrlRoot = /pi-cockpit/
CONF

sudo systemctl daemon-reload
sudo systemctl restart cockpit.socket
sudo tailscale serve --bg --set-path=/pi-cockpit https+insecure://127.0.0.1:9090
sudo tailscale serve status
```

In `tailscale serve status`, confirm both paths remain configured: `/` for the API and `/pi-cockpit` for Cockpit. `https+insecure` is used only between local Tailscale Serve and Cockpit's local certificate. External clients still use Tailscale's MagicDNS HTTPS certificate. Do not expose port `9090` on LAN/WAN. See the [security guide](SECURITY.md) for details.

### 10. Test the API on the Pi

The command prompts for the token without echoing it. It is not placed in `curl`'s process arguments:

```bash
read -rsp 'API token: ' API_TOKEN; echo
curl --fail-with-body --config - http://127.0.0.1:8000/api/v1/health <<EOF
header = "Authorization: Bearer ${API_TOKEN}"
EOF
unset API_TOKEN
```

Expect JSON containing `"status":"ok"`. To verify HTTPS from the Mac, repeat the check using `https://raspberrypi.<tailnet>.ts.net/api/v1/health`. Do not put the token in a URL query string.

### 11. Install Tailscale on the Mac

1. Open the [official Tailscale for macOS download page](https://tailscale.com/download/mac). The standalone installer from Tailscale is recommended; the Mac App Store version is also supported.
2. Run the installer, open Tailscale, and complete the system prompt to install its VPN/Network Extension.
3. Sign in with the same tailnet account used on the Raspberry Pi.
4. Confirm the Pi appears as connected. In Terminal, you can run `tailscale status` or `ping raspberrypi`.

Tailscale for macOS requires macOS Ventura 13 or newer. Pi Monitor requires macOS 14 or newer.

### 12. Build and run the Mac app

1. Install Xcode from the Mac App Store or Apple Developer and open `PiMonitorMac.xcodeproj`.
2. Select the **PiMonitorMac** scheme in Xcode. It is the only app scheme in this export.
3. Select the **PiMonitorMac** target in the project navigator, then open **Signing & Capabilities**.
4. Enable **Automatically manage signing** and select your **Team**. The default Bundle Identifier is `ua.pimonitor.mac`; change it only if needed.
5. Select **My Mac** and click **Run**. The minimum supported OS version is macOS 14.

Build from Terminal:

```bash
xcodebuild -project PiMonitorMac.xcodeproj \
  -scheme PiMonitorMac \
  -configuration Release \
  -destination 'platform=macOS' \
  -derivedDataPath /tmp/PiMonitorMacDerivedData \
  build
```

If you edit `project.yml`, regenerate the Xcode project with `xcodegen generate` (install XcodeGen with `brew install xcodegen`). Do not manually edit the generated `PiMonitorMac.xcodeproj` if you plan to regenerate it later.

#### If Gatekeeper blocks the app

Use these steps only for a build whose source you have checked and trust. The DMG built from this project is currently not signed with Developer ID or notarized by Apple. To run from Xcode, it is usually enough to open the project and click **Run**. If Gatekeeper blocks a built or separately obtained `.app` with an unidentified developer or malware-verification warning:

1. Find **Pi Monitor.app** in Finder. Control-click or right-click it and choose **Open**.
2. Select **Open** again in the warning dialog. This creates an exception for this app only.
3. If that option is unavailable, try opening the app once, then go to **System Settings → Privacy & Security**, scroll to **Security**, and click **Open Anyway** next to the Pi Monitor notice. Confirm the action in the follow-up dialog. This button is available for a limited time after the launch attempt.

If macOS says the app **is damaged**, **contains malware**, or **will damage your computer**, do not bypass the block. Delete that copy and obtain a verified build or build the app from source you trust. Do not disable Gatekeeper globally or run commands that remove quarantine attributes broadly. See [Apple's instructions](https://support.apple.com/en-us/102445).

### 13. Connect the app to the API

1. Open **Settings** in Pi Monitor.
2. Enter the full HTTPS MagicDNS API address, for example `https://raspberrypi.example-tailnet.ts.net`. Do not append `/api/v1` to the field.
3. Enter the same `API_TOKEN` saved in `/opt/pi-monitor/server/.env`.
4. Click **Test Connection**. A newly entered token is saved in Keychain before the connection test.
5. Check **Overview**, **Performance**, and **Services**. Click **Open Cockpit** to launch the embedded web console; sign in to Linux separately in Cockpit.

### Updates

Update the backend files on the Pi without overwriting `.env`, then rebuild the container:

```bash
cd /opt/pi-monitor/server
sudo docker compose config
sudo docker compose up -d --build
sudo systemctl restart pi-monitor-snapshot.timer
sudo systemctl start pi-monitor-snapshot.service
```

On the Mac, run `git pull`, open the Xcode project, and build the new version. Historical data is kept in the Docker volume; do not delete it during a normal update.

To receive later versions from GitHub, manually install the first Sparkle-enabled build and enable **Settings → Updates → Automatically check for and install updates**. Older builds without Sparkle do not have this switch. Developers: use the [automatic update guide](UPDATES.md) to prepare a signed GitHub release.

### Remove the API from the Pi

If you choose to remove Pi Monitor, stop only its unit and Compose service. This does not remove neighboring Docker containers:

```bash
sudo tailscale serve off
sudo systemctl disable --now pi-monitor-snapshot.timer
sudo rm -f /etc/systemd/system/pi-monitor-snapshot.timer /etc/systemd/system/pi-monitor-snapshot.service
sudo systemctl daemon-reload
cd /opt/pi-monitor/server
sudo docker compose down
```

`docker compose down` keeps the named history volume. Do not add `-v` if you want to retain the history.
