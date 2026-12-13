# Pi Monitor for macOS

[Українська](#українська) · [English](#english)

## Українська

**Мінімонітор Raspberry Pi 5 для macOS.** Pi Monitor показує системні показники та стани вибраних Docker-контейнерів, будує графіки з історії на Raspberry Pi й відкриває Cockpit у вбудованому вікні. Застосунок підключається до приватного API через Tailscale та зберігає API-токен у Keychain.

[English](#english) · [Встановлення](docs/INSTALL.md) · [GitHub: створення репозиторію](docs/GITHUB.md) · [API](docs/API.md) · [Безпека](docs/SECURITY.md) · [Усунення проблем](docs/TROUBLESHOOTING.md)

![macOS 14+](https://img.shields.io/badge/macOS-14%2B-111111?logo=apple&logoColor=white) ![Swift](https://img.shields.io/badge/Swift-5-orange?logo=swift&logoColor=white) ![SwiftUI](https://img.shields.io/badge/UI-SwiftUI-blue) ![Сервер](https://img.shields.io/badge/server-FastAPI-009688?logo=fastapi&logoColor=white)

### Що вміє

- Показує завантаження CPU, температуру, RAM, swap, диск, час роботи, load average та швидкість мережі.
- Будує графіки CPU, пам’яті, температури й мережі за 1, 6 або 24 години. Історію зберігає сервер у SQLite.
- Показує стани AdGuard Home і Home Assistant у Docker. Cockpit визначається як системна служба й відкривається окремою вебконсоллю.
- Перевіряє доступність SSH і Docker.
- Має український та англійський інтерфейси, автоматичний вибір мови, темну й світлу тему.
- Працює на macOS 14 або новішій. Це репозиторій лише macOS-клієнта; коду й Xcode target для iPhone тут немає.

### Як влаштовано

```text
PiMonitorMac-GitHub/
├── PiMonitorMac.xcodeproj/   # Xcode-проєкт, лише macOS target
├── PiMonitor/                # SwiftUI-застосунок і ресурси
├── server/                   # FastAPI, Dockerfile і Docker Compose
├── docs/                     # встановлення, API, безпека, GitHub
├── project.yml               # вихідна конфігурація XcodeGen
└── README.md                 # Ukrainian and English
```

API-контейнер не має доступу до Docker socket і не запускає довільні команди. Окремий systemd таймер створює обмежений знімок станів контейнерів; сервер читає його як JSON. Додаткові деталі — у [документі безпеки](docs/SECURITY.md).

### Швидкий запуск

1. Розгорніть API на Raspberry Pi за [повною інструкцією](docs/INSTALL.md). Вона включає Docker Compose, Tailscale на Pi та Mac, приватний HTTPS через Tailscale Serve й налаштування Cockpit.
2. На Mac встановіть [Tailscale](https://tailscale.com/download/mac), увійдіть у той самий tailnet і переконайтеся, що Pi доступний.
3. Відкрийте `PiMonitorMac.xcodeproj` у Xcode, виберіть схему **PiMonitorMac**, задайте свій Team у **Signing & Capabilities** та натисніть **Run**.
4. У Pi Monitor відкрийте **Налаштування**, введіть HTTPS MagicDNS-адресу API та токен. Натисніть **Перевірити з’єднання**.

Точні кроки для публікації цього каталогу як окремого GitHub-репозиторію — у [docs/GITHUB.md](docs/GITHUB.md).

### Вимоги

- Mac із macOS 14 або новішою.
- Xcode з macOS SDK.
- Raspberry Pi OS 64-bit на Raspberry Pi 5 для серверної частини.
- Docker Engine і Docker Compose plugin на Pi.
- Tailscale на Raspberry Pi та Mac. HTTPS для Tailscale Serve вмикається в налаштуваннях DNS вашого tailnet.

### Перевірки

Стан перевірки коду: **13 грудня 2026 року**.

- macOS Release target зібраний для Apple Silicon через `xcodebuild`.
- iOS target у цьому експорті відсутній; цей репозиторій його не збирає.
- FastAPI API перевірено локально на ізольованих тестових даних: успішна та відхилена авторизація, JSON системних показників, межі параметра історії, контейнери, служби й інформація про сервер.
- Реальний Raspberry Pi, його tailnet і фізичний Mac іншого користувача тут не перевірялися. Перед використанням перевірте з’єднання у своєму tailnet.

### Налаштування, які треба змінити

- `server/.env`: створити власний `API_TOKEN`; не комітити файл.
- `server/app/container_snapshot.py`: звірити фактичні назви контейнерів AdGuard Home та Home Assistant із `docker ps --format '{{.Names}}'`.
- Pi Monitor → **Налаштування**: ввести HTTPS MagicDNS-адресу API та той самий API-токен.
- Якщо Cockpit має інший hostname або шлях, вказати його HTTPS-адресу в полі **Адреса Cockpit**.
- У Xcode: вибрати власний development Team; за потреби змінити Bundle Identifier.

Не відкривайте API-порт на WAN і не використовуйте Tailscale Funnel для цього сервера. Зовнішній доступ має залишатися всередині tailnet.

### Ліцензія

Ліцензію не додано. До її вибору всі права на код залишаються за автором; не вважайте репозиторій відкритим для повторного використання без дозволу.

---

## English

**A Raspberry Pi 5 monitor for macOS.** Pi Monitor displays system metrics and selected Docker container states, charts history stored on the Raspberry Pi, and opens Cockpit in an embedded window. The app connects to a private API over Tailscale and stores the API token in Keychain.

[Українська](#українська) · [Installation](docs/INSTALL.md) · [GitHub setup](docs/GITHUB.md) · [API documentation](docs/API.md) · [Security](docs/SECURITY.md) · [Troubleshooting](docs/TROUBLESHOOTING.md)

![macOS 14+](https://img.shields.io/badge/macOS-14%2B-111111?logo=apple&logoColor=white) ![Swift](https://img.shields.io/badge/Swift-5-orange?logo=swift&logoColor=white) ![SwiftUI](https://img.shields.io/badge/UI-SwiftUI-blue) ![Server](https://img.shields.io/badge/server-FastAPI-009688?logo=fastapi&logoColor=white)

### Features

- Displays CPU usage, temperature, RAM, swap, disk, uptime, load average, and network throughput.
- Charts CPU, memory, temperature, and network history for 1, 6, or 24 hours. The API stores history in SQLite on the Raspberry Pi.
- Shows AdGuard Home and Home Assistant Docker states. Cockpit is detected as a system service and opens in an embedded web console.
- Checks SSH and Docker availability.
- Includes Ukrainian and English interfaces, automatic language selection, and light/dark appearance support.
- Requires macOS 14 or later. This repository contains the macOS client only; it does not include an iPhone app or iOS Xcode target.

### Project layout

```text
PiMonitorMac-GitHub/
├── PiMonitorMac.xcodeproj/   # Xcode project, macOS target only
├── PiMonitor/                # SwiftUI app and resources
├── server/                   # FastAPI, Dockerfile, and Docker Compose
├── docs/                     # installation, API, security, GitHub setup
├── project.yml               # XcodeGen project definition
└── README.md                 # Ukrainian and English
```

The API container has no Docker socket access and cannot run arbitrary commands. A separate systemd timer creates a limited container status snapshot; the API reads it as JSON. See the [security guide](docs/SECURITY.md) for details.

### Quick start

1. Deploy the API on the Raspberry Pi using the [complete installation guide](docs/INSTALL.md). It covers Docker Compose, Tailscale on the Pi and Mac, private HTTPS through Tailscale Serve, and Cockpit setup.
2. Install [Tailscale](https://tailscale.com/download/mac) on the Mac, sign in to the same tailnet, and confirm that the Pi is reachable.
3. Open `PiMonitorMac.xcodeproj` in Xcode, select the **PiMonitorMac** scheme, choose your Team under **Signing & Capabilities**, and click **Run**.
4. In Pi Monitor, open **Settings**, enter the API HTTPS MagicDNS address and token, then select **Test Connection**.

Exact steps for publishing this directory as a separate GitHub repository are in [docs/GITHUB.md](docs/GITHUB.md).

### Requirements

- A Mac running macOS 14 or later.
- Xcode with the macOS SDK.
- Raspberry Pi OS 64-bit on a Raspberry Pi 5 for the server.
- Docker Engine and the Docker Compose plugin on the Pi.
- Tailscale on the Raspberry Pi and Mac. Enable HTTPS for Tailscale Serve in your tailnet DNS settings.

### Verification

Code verification status: **December 13, 2026**.

- The macOS Release target was built for Apple Silicon with `xcodebuild`.
- There is no iOS target in this export; this repository does not build an iPhone app.
- The FastAPI endpoints were exercised locally with isolated test data: accepted and rejected authentication, system metrics JSON, history parameter bounds, containers, services, and server info.
- The physical Raspberry Pi, its tailnet, and another user's Mac were not available for live verification. Test connectivity in your own tailnet before relying on the monitor.

### Values to configure

- `server/.env`: create your own `API_TOKEN`; never commit this file.
- `server/app/container_snapshot.py`: verify the actual AdGuard Home and Home Assistant names with `docker ps --format '{{.Names}}'`.
- Pi Monitor → **Settings**: enter the API HTTPS MagicDNS address and the matching API token.
- If Cockpit uses a different hostname or path, set its HTTPS address in **Cockpit address**.
- In Xcode: select your development Team and change the Bundle Identifier if needed.

Do not expose the API port on your WAN interface or use Tailscale Funnel for this server. Remote access should remain inside your tailnet.

### License

No license is included. All rights remain with the author until a license is chosen; do not assume the repository is available for reuse without permission.
