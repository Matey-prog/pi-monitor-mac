# Автоматичні оновлення / Automatic updates

## Українська

Pi Monitor використовує Sparkle для macOS і публічний appcast у GitHub Releases. Підпис EdDSA перевіряє пакет і стрічку оновлень до встановлення. Застосунок не завантажує оновлення автоматично, поки користувач не ввімкне **Налаштування → Оновлення → Автоматично перевіряти й встановлювати оновлення**. Коли параметр вимкнено, фонові перевірки та автоматичне завантаження вимкнені; кнопку **Перевірити оновлення зараз** можна натиснути вручну.

Sparkle перевіряє наявність нової версії приблизно раз на добу, завантажує її у фоні та встановлює у безпечний момент — зазвичай після виходу із застосунку. Якщо Mac потребує дозволу для заміни Pi Monitor у `/Applications`, macOS може попросити підтвердження. Старі версії Pi Monitor без Sparkle не можуть оновити себе через цей механізм: першу версію з підтримкою оновлень потрібно встановити вручну.

### Підпис ключем EdDSA

В Xcode-проєкт внесено лише відкритий ключ. Приватний ключ Sparkle зберігається у Зв’язці ключів macOS облікового запису розробника й **не має потрапляти до Git, DMG чи GitHub**. Збережіть його резервну копію в захищеному зашифрованому сховищі. У разі переходу на інший Mac імпортуйте ключ туди через інструмент `generate_keys`; втрата ключа не дозволить підписувати наступні релізи.

Щоб переглянути відкритий ключ і переконатися, що пара ключів доступна:

```bash
SPARKLE_BIN="$(find "$HOME/Library/Developer/Xcode/DerivedData" -path '*/artifacts/sparkle/Sparkle/bin' -type d -print -quit)"
"$SPARKLE_BIN/generate_keys" -p
```

### Публікація релізу з appcast

1. Змініть `MARKETING_VERSION` і збільшіть `CURRENT_PROJECT_VERSION` у `project.yml`, згенеруйте Xcode-проєкт та зберіть новий DMG. Версія має бути більшою за попередню.
2. Після підготовки фінального DMG створіть каталог і скопіюйте туди DMG. Назва файла має бути сталою для цього релізу:

   ```bash
   mkdir -p release-artifacts/updates
   cp "/шлях/до/Pi Monitor 1.1.0 macOS Universal.dmg" \
     "release-artifacts/updates/Pi.Monitor.1.1.0.macOS.Universal.dmg"
   ```

3. Згенеруйте підписаний appcast. Виконайте це на Mac із доступом до приватного ключа у Зв’язці ключів:

   ```bash
   SPARKLE_BIN="$(find "$HOME/Library/Developer/Xcode/DerivedData" -path '*/artifacts/sparkle/Sparkle/bin' -type d -print -quit)"
   "$SPARKLE_BIN/generate_appcast" \
     --download-url-prefix "https://github.com/Matey-prog/pi-monitor-mac/releases/download/v1.1.0/" \
     --link "https://github.com/Matey-prog/pi-monitor-mac" \
     release-artifacts/updates
   ```

   Якщо команда запитує доступ до ключа Sparkle у Зв’язці ключів, дозвольте його. Вона створить `appcast.xml` і підпише метадані та DMG. Не редагуйте готовий appcast вручну: після змін підпис стане недійсним.

4. Створіть GitHub Release із тегом, наприклад `v1.1.0`, і завантажте **обидва** файли з `release-artifacts/updates`: DMG та `appcast.xml`. Ім’я `appcast.xml` має залишитися без змін. Перевірте, що реліз опублікований, а не збережений як чернетка.
5. Встановіть нову версію вручну поверх старої. Після цього перевірка й установлення наступних підписаних версій працюватимуть за налаштуванням користувача.

URL стрічки налаштований як `https://github.com/Matey-prog/pi-monitor-mac/releases/latest/download/appcast.xml`. Токен GitHub не потрібен для публічного репозиторію. Якщо репозиторій стане приватним або зміниться його власник/назва, оновіть `SUFeedURL` у `project.yml`, перебудуйте застосунок і опублікуйте новий інсталятор.

## English

Pi Monitor uses Sparkle for macOS and a public appcast hosted in GitHub Releases. EdDSA signatures validate the update archive and feed before installation. The app does not automatically check or download updates until the user enables **Settings → Updates → Automatically check for and install updates**. When disabled, background checks and automatic downloads are off; **Check for Updates Now** remains available for a manual check.

Sparkle checks for a newer version about once a day, downloads it in the background, and installs it at a safe time, usually after the app quits. macOS may ask for authorization if replacing Pi Monitor in `/Applications` requires it. Older Pi Monitor versions without Sparkle cannot update themselves through this mechanism; install the first update-enabled version manually.

### EdDSA signing key

Only the public key is included in the Xcode project. The Sparkle private key is stored in the developer account’s macOS Keychain and **must never be committed to Git or included in a DMG or GitHub release**. Keep a backup in secure encrypted storage. To move release signing to another Mac, import the key there with Sparkle’s `generate_keys` tool. Losing the key prevents signing future releases.

To print the public key and confirm that the key pair is available:

```bash
SPARKLE_BIN="$(find "$HOME/Library/Developer/Xcode/DerivedData" -path '*/artifacts/sparkle/Sparkle/bin' -type d -print -quit)"
"$SPARKLE_BIN/generate_keys" -p
```

### Publishing a release with an appcast

1. Update `MARKETING_VERSION` and increment `CURRENT_PROJECT_VERSION` in `project.yml`, regenerate the Xcode project, and build a new DMG. The version must be greater than the previous release.
2. After preparing the final DMG, create a directory and copy the DMG into it. Keep a stable filename for that release:

   ```bash
   mkdir -p release-artifacts/updates
   cp "/path/to/Pi Monitor 1.1.0 macOS Universal.dmg" \
     "release-artifacts/updates/Pi.Monitor.1.1.0.macOS.Universal.dmg"
   ```

3. Generate the signed appcast on a Mac that has access to the private key in Keychain:

   ```bash
   SPARKLE_BIN="$(find "$HOME/Library/Developer/Xcode/DerivedData" -path '*/artifacts/sparkle/Sparkle/bin' -type d -print -quit)"
   "$SPARKLE_BIN/generate_appcast" \
     --download-url-prefix "https://github.com/Matey-prog/pi-monitor-mac/releases/download/v1.1.0/" \
     --link "https://github.com/Matey-prog/pi-monitor-mac" \
     release-artifacts/updates
   ```

   Allow access to the Sparkle key in Keychain if prompted. The command creates `appcast.xml` and signs the feed metadata and DMG. Do not manually edit the generated appcast; changes invalidate its signature.

4. Create a GitHub Release with a tag such as `v1.1.0`, then upload **both** files from `release-artifacts/updates`: the DMG and `appcast.xml`. Keep the appcast filename unchanged. Confirm the release is published rather than saved as a draft.
5. Install the new version manually over the old one. Later signed updates will then follow the user’s preference.

The configured feed URL is `https://github.com/Matey-prog/pi-monitor-mac/releases/latest/download/appcast.xml`. A GitHub token is not needed for a public repository. If the repository becomes private or its owner/name changes, update `SUFeedURL` in `project.yml`, rebuild the app, and publish a new installer.
