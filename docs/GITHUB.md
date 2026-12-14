# Створення GitHub-репозиторію Pi Monitor for macOS

Каталог `PiMonitorMac-GitHub` уже є окремим експортом для GitHub: у ньому один Xcode target `PiMonitorMac`, код macOS-застосунку, потрібний API-сервер і документація.

## Варіант 1 — через GitHub у браузері та Terminal

1. Увійдіть у GitHub і відкрийте [github.com/new](https://github.com/new).
2. У **Repository name** введіть `pi-monitor-mac`.
3. Додайте опис, наприклад: `Native macOS dashboard for monitoring a Raspberry Pi over Tailscale.`
4. На першій публікації залиште репозиторій **Private**. За потреби його можна зробити публічним пізніше.
5. Не позначайте **Add a README file**, не додавайте GitHub `.gitignore` і не вибирайте ліцензію. Усі потрібні файли вже є локально; порожній віддалений репозиторій не створить конфлікт історій.
6. Натисніть **Create repository**. Скопіюйте URL репозиторію з нової сторінки.
7. На Mac відкрийте Terminal і виконайте команди нижче. Замініть `ACCOUNT` на свій GitHub username або вставте HTTPS URL, скопійований на попередньому кроці.

```bash
cd "/Volumes/Мій диск/Основний проєкт/PiMonitorMac-GitHub"
git init -b main
git add .
git diff --cached --check
git status --short
```

Перед commit перевірте список: мають бути `PiMonitorMac.xcodeproj`, `PiMonitor/`, `server/`, `docs/` і `README.md` з обома мовними версіями. Не повинно бути `.env`, токенів, `runtime/containers.json`, `DerivedData`, сторонніх Xcode-проєктів або файлів користувацького Xcode стану.

Потім створіть перший commit і надішліть його:

```bash
git commit -m "Initial macOS release"
git remote add origin https://github.com/ACCOUNT/pi-monitor-mac.git
git push -u origin main
```

Під час першого push GitHub може відкрити сторінку авторизації або попросити підтвердити вхід через браузер. Введіть дані лише у вікні GitHub; не вставляйте пароль або токен у чат чи README.

## Варіант 2 — GitHub CLI

Якщо GitHub CLI ще не встановлено:

```bash
brew install gh
gh auth login
```

У майстрі оберіть GitHub.com, HTTPS і вхід через браузер. Після входу опублікуйте готову папку:

```bash
cd "/Volumes/Мій диск/Основний проєкт/PiMonitorMac-GitHub"
git init -b main
git add .
git diff --cached --check
git status --short
git commit -m "Initial macOS release"
gh repo create pi-monitor-mac --private --source=. --remote=origin --push
```

Щоб зробити публічний репозиторій одразу, замініть `--private` на `--public`. Перевірте staged-файли перед commit у будь-якому разі.

## Оновлення репозиторію

Після змін у Mac-експорті:

```bash
cd "/Volumes/Мій диск/Основний проєкт/PiMonitorMac-GitHub"
git status --short
git add .
git diff --cached --check
git diff --cached --stat
git commit -m "Describe the macOS change"
git push
```

Оновлення API на Raspberry Pi робиться окремо за [інструкцією встановлення](INSTALL.md); GitHub push не оновлює сервер автоматично.

---

# Create the Pi Monitor for macOS GitHub repository

`PiMonitorMac-GitHub` is a curated GitHub export: it contains one Xcode target, `PiMonitorMac`, the macOS app, its required API server, and documentation.

## Option 1 — GitHub website and Terminal

1. Sign in to GitHub and open [github.com/new](https://github.com/new).
2. Enter `pi-monitor-mac` as the repository name.
3. Add a description such as `Native macOS dashboard for monitoring a Raspberry Pi over Tailscale.`
4. Keep the first repository **Private**. You can make it public later if desired.
5. Leave **Add a README file** unchecked, do not add GitHub's `.gitignore`, and do not choose a license. The local folder already contains these files; an empty remote avoids unrelated commit histories.
6. Select **Create repository** and copy its URL from the new repository page.
7. In Terminal on the Mac, run the commands below. Replace `ACCOUNT` with your GitHub username or paste the HTTPS URL from that page.

```bash
cd "/Volumes/Мій диск/Основний проєкт/PiMonitorMac-GitHub"
git init -b main
git add .
git diff --cached --check
git status --short
```

Review the staged file list before committing. It should include `PiMonitorMac.xcodeproj`, `PiMonitor/`, `server/`, `docs/`, and `README.md` containing both languages. It must not include `.env`, tokens, `runtime/containers.json`, `DerivedData`, unrelated Xcode projects, or Xcode user-state files.

Create and push the initial commit:

```bash
git commit -m "Initial macOS release"
git remote add origin https://github.com/ACCOUNT/pi-monitor-mac.git
git push -u origin main
```

GitHub may open a browser or ask you to confirm sign-in during the first push. Enter credentials only in GitHub's own authentication flow; never put a password or token in chat or a README.

## Option 2 — GitHub CLI

Install GitHub CLI if needed and authenticate in its browser flow:

```bash
brew install gh
gh auth login
```

Choose GitHub.com, HTTPS, and browser sign-in in the prompts. Then publish the folder:

```bash
cd "/Volumes/Мій диск/Основний проєкт/PiMonitorMac-GitHub"
git init -b main
git add .
git diff --cached --check
git status --short
git commit -m "Initial macOS release"
gh repo create pi-monitor-mac --private --source=. --remote=origin --push
```

To create a public repository from the start, use `--public` instead of `--private`. Review staged files before committing either way.

## Push later updates

```bash
cd "/Volumes/Мій диск/Основний проєкт/PiMonitorMac-GitHub"
git status --short
git add .
git diff --cached --check
git diff --cached --stat
git commit -m "Describe the macOS change"
git push
```

Updating GitHub does not deploy the backend to the Raspberry Pi. Update the API separately using the [installation guide](INSTALL.md).

For app releases, upload the versioned DMG and the Sparkle-signed `appcast.xml` as GitHub Release assets. The release feed, EdDSA signing key, automatic-update toggle, and one-time manual upgrade from the pre-Sparkle version are covered in [the update guide](UPDATES.md).
