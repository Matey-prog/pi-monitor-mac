# Pi Monitor for macOS

[Українська](#українська) · [English](#english)

## Українська

**Монітор Raspberry Pi для macOS.** Pi Monitor показує системні показники та стани вибраних Docker-контейнерів, будує графіки з історії на Raspberry Pi й відкриває Cockpit у вбудованому вікні. Модель Pi визначається автоматично, а назва пристрою з’являється в заголовку вікна. Серверна частина підходить для моделей Raspberry Pi, на яких працюють сумісна 64-бітна Linux ОС і Docker.

[English](#english) · [Встановлення](docs/INSTALL.md) · [Автооновлення](docs/UPDATES.md) · [GitHub: створення репозиторію](docs/GITHUB.md) · [API](docs/API.md) · [Безпека](docs/SECURITY.md) · [Усунення проблем](docs/TROUBLESHOOTING.md)

![macOS 14+](https://img.shields.io/badge/macOS-14%2B-111111?logo=apple&logoColor=white) ![Swift](https://img.shields.io/badge/Swift-5-orange?logo=swift&logoColor=white) ![SwiftUI](https://img.shields.io/badge/UI-SwiftUI-blue) ![Сервер](https://img.shields.io/badge/server-FastAPI-009688?logo=fastapi&logoColor=white)

### Що вміє

- Показує завантаження CPU, температуру, оберти вентилятора в RPM (якщо плата має тахометр), RAM, swap, диск, час роботи, load average та швидкість мережі.
- Будує графіки CPU, пам’яті, температури й мережі за 1, 6 або 24 години. Історію зберігає сервер у SQLite.
- Показує стани AdGuard Home і Home Assistant у Docker. Cockpit визначається як системна служба й відкривається окремою вебконсоллю.
- Перевіряє доступність SSH і Docker.
- Має український та англійський інтерфейси, автоматичний вибір мови, темну й світлу тему.
- Має необов’язкові автоматичні оновлення з підписаних GitHub Releases. Перевірка, завантаження й установлення вимкнені, доки користувач не ввімкне їх у налаштуваннях.
- Працює на macOS 14 або новішій.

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
- Raspberry Pi або сумісна плата з 64-бітною Linux ОС, Docker Engine і Docker Compose plugin. Модель визначається з Device Tree; якщо система не надає цієї інформації, застосунок показує загальну назву.
- Docker Engine і Docker Compose plugin на Pi.
- Tailscale на Raspberry Pi та Mac. HTTPS для Tailscale Serve вмикається в налаштуваннях DNS вашого tailnet.

### Перевірки

Стан перевірки коду: **14 грудня 2026 року**.

- macOS Release target успішно зібраний `xcodebuild` для arm64 та x86_64; у збірці є Sparkle 2.11.0.
- Перевірка API на ізольованих даних, зазначена нижче, стосується попередньої версії сервера: авторизація, формат відповідей, межі історії, контейнери, служби й інформація про сервер.
- RPM береться з Linux hwmon тахометричного датчика. Його доступність і показник на фізичному Raspberry Pi цією збіркою не перевірялися; якщо сенсор відсутній, API повертає `null`.
- Автоматичне оновлення стане доступним після публікації GitHub Release із підписаними `appcast.xml` та DMG. Реальне оновлення з GitHub тут не виконувалося.

### Налаштування, які треба змінити

- `server/.env`: створити власний `API_TOKEN`; не комітити файл.
- `server/app/container_snapshot.py`: звірити фактичні назви контейнерів AdGuard Home та Home Assistant із `docker ps --format '{{.Names}}'`.
- Pi Monitor → **Налаштування**: ввести HTTPS MagicDNS-адресу API та той самий API-токен.
- Якщо Cockpit має інший hostname або шлях, вказати його HTTPS-адресу в полі **Адреса Cockpit**.
- У Xcode: вибрати власний development Team; за потреби змінити Bundle Identifier.

Не відкривайте API-порт на WAN і не використовуйте Tailscale Funnel для цього сервера. Зовнішній доступ має залишатися всередині tailnet.

### Якщо Gatekeeper блокує запуск

DMG, створений зі збірки цього проєкту, наразі не підписаний Developer ID і не нотаризований Apple. Спершу перевірте, що завантажили його з довіреного репозиторію. Якщо macOS повідомляє про невідомого розробника або не може перевірити застосунок, у Finder натисніть на `Pi Monitor.app` правою кнопкою миші, виберіть **Відкрити**, а в наступному попередженні ще раз натисніть **Відкрити**. Або спробуйте запустити програму один раз, після чого відкрийте **Системні параметри → Конфіденційність і безпека → Безпека → Усе одно відкрити** та підтвердьте запуск.

Якщо macOS повідомляє, що застосунок пошкоджений, містить шкідливе ПЗ або завдасть шкоди комп’ютеру, не обходьте блокування: видаліть копію та отримайте чисту збірку з довіреного джерела. Не вимикайте Gatekeeper глобально. Повні кроки — в [інструкції встановлення](docs/INSTALL.md#якщо-gatekeeper-блокує-застосунок); також дивіться [довідку Apple](https://support.apple.com/en-us/102445).

### Ліцензія

Ліцензію не додано. До її вибору всі права на код залишаються за автором; не вважайте репозиторій відкритим для повторного використання без дозволу.

---

## English

**A Raspberry Pi monitor for macOS.** Pi Monitor displays system metrics and selected Docker container states, charts history stored on the Raspberry Pi, and opens Cockpit in an embedded window. It detects the Pi model automatically and shows it in the window title. The backend supports Raspberry Pi models that can run a compatible 64-bit Linux OS and Docker.

[Українська](#українська) · [Installation](docs/INSTALL.md) · [Automatic updates](docs/UPDATES.md) · [GitHub setup](docs/GITHUB.md) · [API documentation](docs/API.md) · [Security](docs/SECURITY.md) · [Troubleshooting](docs/TROUBLESHOOTING.md)

![macOS 14+](https://img.shields.io/badge/macOS-14%2B-111111?logo=apple&logoColor=white) ![Swift](https://img.shields.io/badge/Swift-5-orange?logo=swift&logoColor=white) ![SwiftUI](https://img.shields.io/badge/UI-SwiftUI-blue) ![Server](https://img.shields.io/badge/server-FastAPI-009688?logo=fastapi&logoColor=white)

### Features

- Displays CPU usage, temperature, fan speed in RPM (when the board exposes a tachometer), RAM, swap, disk, uptime, load average, and network throughput.
- Charts CPU, memory, temperature, and network history for 1, 6, or 24 hours. The API stores history in SQLite on the Raspberry Pi.
- Shows AdGuard Home and Home Assistant Docker states. Cockpit is detected as a system service and opens in an embedded web console.
- Checks SSH and Docker availability.
- Includes Ukrainian and English interfaces, automatic language selection, and light/dark appearance support.
- Optional automatic updates from signed GitHub Releases. Checking, downloading, and installation remain off until enabled in Settings.
- Requires macOS 14 or later.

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
- A Raspberry Pi or compatible board running a 64-bit Linux OS, Docker Engine, and the Docker Compose plugin. The model is read from Device Tree; if the OS does not expose it, the app displays a generic name.
- Docker Engine and the Docker Compose plugin on the Pi.
- Tailscale on the Raspberry Pi and Mac. Enable HTTPS for Tailscale Serve in your tailnet DNS settings.

### Verification

Code verification status: **December 14, 2026**.

- The macOS Release target built successfully with `xcodebuild` for arm64 and x86_64 and includes Sparkle 2.11.0.
- The isolated API checks listed below were performed on an earlier server version: authentication, response formats, history bounds, containers, services, and server information.
- Fan RPM comes from a Linux hwmon tachometer sensor. Its availability and actual reading were not verified on physical Raspberry Pi hardware; the API returns `null` when the sensor is absent.
- Automatic updates require publishing a GitHub Release with signed `appcast.xml` and DMG assets. A live update from GitHub was not performed.

### Values to configure

- `server/.env`: create your own `API_TOKEN`; never commit this file.
- `server/app/container_snapshot.py`: verify the actual AdGuard Home and Home Assistant names with `docker ps --format '{{.Names}}'`.
- Pi Monitor → **Settings**: enter the API HTTPS MagicDNS address and the matching API token.
- If Cockpit uses a different hostname or path, set its HTTPS address in **Cockpit address**.
- In Xcode: select your development Team and change the Bundle Identifier if needed.

Do not expose the API port on your WAN interface or use Tailscale Funnel for this server. Remote access should remain inside your tailnet.

### If Gatekeeper blocks the app

The DMG built from this project is currently not signed with Developer ID or notarized by Apple. First verify that it came from a repository you trust. If macOS reports an unidentified developer or says it cannot verify the app, in Finder right-click `Pi Monitor.app`, choose **Open**, then choose **Open** again in the warning. Alternatively, try launching it once, then open **System Settings → Privacy & Security → Security → Open Anyway** and confirm.

If macOS says the app is damaged, contains malware, or will damage your computer, do not bypass the block. Delete that copy and obtain a clean build from a trusted source. Do not disable Gatekeeper globally. See the [full installation guide](docs/INSTALL.md#if-gatekeeper-blocks-the-app) and [Apple's instructions](https://support.apple.com/en-us/102445).

### License

No license is included. All rights remain with the author until a license is chosen; do not assume the repository is available for reuse without permission.
