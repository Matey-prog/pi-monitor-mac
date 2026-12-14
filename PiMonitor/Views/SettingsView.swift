import SwiftUI

struct SettingsView: View {
    @EnvironmentObject private var settings: SettingsStore
    @EnvironmentObject private var updater: AppUpdater
    @State private var apiAddressInput = ""
    @State private var tokenInput = ""
    @State private var isTesting = false
    @State private var testResult: ConnectionTestResult?
    @State private var saveFailed = false

    var body: some View {
        NavigationStack {
            Form {
                Section("Підключення до API") {
                    ExampleURLField(title: "Адреса API",
                                    example: "https://raspberrypi.example-tailnet.ts.net",
                                    text: $apiAddressInput,
                                    language: settings.appLanguage.localizationCode,
                                    onSubmit: saveAPIAddress)
                    Button("Зберегти адресу API", action: saveAPIAddress)
                    SecureField("Токен API", text: $tokenInput).apiSecretInputStyle()
                        .accessibilityLabel("Токен API")
                    Button("Зберегти токен") {
                        do { try settings.saveToken(tokenInput); tokenInput = ""; saveFailed = false }
                        catch { saveFailed = true }
                    }
                    Button { Task { await testConnection() } } label: {
                        if isTesting { ProgressView().frame(maxWidth: .infinity) }
                        else { Label("Перевірити з’єднання", systemImage: "network") }
                    }.disabled(isTesting)
                    if let testResult {
                        Label(testResult.message(language: settings.appLanguage.localizationCode),
                              systemImage: testResult.succeeded ? "checkmark.circle.fill" : "xmark.circle.fill")
                            .font(.footnote).foregroundStyle(testResult.succeeded ? .green : .red)
                    }
                    if saveFailed {
                        Text(L10n.string("Не вдалося зберегти токен у Зв’язці ключів.", language: settings.appLanguage.localizationCode))
                            .font(.footnote).foregroundStyle(.red)
                    }
                }
                Section("Cockpit") {
                    ExampleURLField(title: "Адреса Cockpit",
                                    example: "https://raspberrypi.example.ts.net/pi-cockpit/",
                                    text: $settings.cockpitAddress,
                                    language: settings.appLanguage.localizationCode,
                                    onSubmit: { settings.cockpitAddress = settings.cockpitAddress.trimmingCharacters(in: .whitespacesAndNewlines) })
                    Text("Залиште поле порожнім, щоб використовувати адресу API з шляхом /pi-cockpit/. Для віддаленого доступу потрібен HTTPS через Tailscale.")
                        .font(.footnote).foregroundStyle(.secondary)
                    if !settings.cockpitAddress.isEmpty && settings.cockpitURL == nil {
                        Text("Вкажіть коректну HTTPS адресу Cockpit.")
                            .font(.footnote).foregroundStyle(.red)
                    }
                }
                Section("Оновлення") {
                    Picker("Інтервал оновлення", selection: $settings.refreshSeconds) {
                        Text("0,5 секунди").tag(0.5)
                        Text("1 секунда").tag(1.0)
                        Text("5 секунд").tag(5.0)
                        Text("15 секунд").tag(15.0)
                        Text("30 секунд").tag(30.0)
                        Text("1 хвилина").tag(60.0)
                        Text("5 хвилин").tag(300.0)
                    }
                    Text("Цей інтервал застосовується на вкладці «Огляд». На інших вкладках автооновлення призупиняється, щоб прокручування залишалося плавним. Історію графіків сервер збирає окремо.")
                        .font(.footnote).foregroundStyle(.secondary)
                    Toggle("Автоматично перевіряти й встановлювати оновлення", isOn: $settings.automaticUpdatesEnabled)
                        .onChange(of: settings.automaticUpdatesEnabled) { _, enabled in
                            updater.setAutomaticUpdatesEnabled(enabled)
                        }
                    Text("Оновлення надходять із підписаних випусків GitHub. Автоматичне завантаження та встановлення вимкнені, доки ви не ввімкнете цей перемикач.")
                        .font(.footnote).foregroundStyle(.secondary)
                    Button("Перевірити оновлення зараз") { updater.checkForUpdates() }
                }
                Section("Одиниці вимірювання") {
                    Picker("Одиниця температури", selection: $settings.useCelsius) {
                        Text("Градуси Цельсія").tag(true)
                        Text("Градуси Фаренгейта").tag(false)
                    }
                }
                Section("Мова") {
                    Picker("Мова застосунку", selection: $settings.appLanguage) {
                        Text("Автоматично").tag(AppLanguage.automatic)
                        Text("Українська").tag(AppLanguage.ukrainian)
                        Text("English").tag(AppLanguage.english)
                    }
                }
                Section("Про застосунок") {
                    LabeledContent("Версія", value: Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0")
                    #if os(macOS)
                    LabeledContent("Мінімальна версія macOS", value: "14.0")
                    #endif
                }
                Section {
                    Text("Підключайтеся через захищену мережу Tailscale. Не відкривайте порт API в інтернеті.")
                        .font(.footnote).foregroundStyle(.secondary)
                }
            }
            .navigationTitle("Налаштування")
            .onAppear {
                apiAddressInput = settings.apiAddress
                tokenInput = ""
                updater.setAutomaticUpdatesEnabled(settings.automaticUpdatesEnabled)
            }
        }
    }

    private func saveAPIAddress() {
        settings.apiAddress = apiAddressInput.trimmingCharacters(in: .whitespacesAndNewlines)
        saveFailed = false
        testResult = nil
    }

    @MainActor private func testConnection() async {
        saveAPIAddress()
        let enteredToken = tokenInput.trimmingCharacters(in: .whitespacesAndNewlines)
        if !enteredToken.isEmpty {
            do {
                try settings.saveToken(enteredToken)
                tokenInput = ""
                saveFailed = false
            } catch {
                saveFailed = true
                testResult = nil
                return
            }
        }
        isTesting = true
        defer { isTesting = false }
        do {
            let result = try await settings.client.health()
            testResult = .connected(result.apiVersion)
        } catch {
            testResult = (error as? APIError).map(ConnectionTestResult.failed) ?? .failedUnknown
        }
    }
}

private enum ConnectionTestResult {
    case connected(String)
    case failed(APIError)
    case failedUnknown

    var succeeded: Bool {
        if case .connected = self { return true }
        return false
    }

    func message(language: String) -> String {
        switch self {
        case .connected(let version):
            return String(format: L10n.string("Підключено: API %@", language: language), version)
        case .failed(let error):
            return error.userMessage(language: language)
        case .failedUnknown:
            return L10n.string("Не вдалося підключитися до API.", language: language)
        }
    }
}

private struct ExampleURLField: View {
    let title: String
    let example: String
    @Binding var text: String
    let language: String
    let onSubmit: () -> Void

    private var localizedTitle: String { L10n.string(title, language: language) }

    var body: some View {
        LabeledContent {
            ZStack(alignment: .leading) {
                TextField("", text: $text, prompt: Text(""))
                    .apiAddressInputStyle()
                    .accessibilityLabel(localizedTitle)
                    .onSubmit(onSubmit)
                if text.isEmpty {
                    Text(example)
                        .foregroundStyle(Color.platformPlaceholder)
                        .padding(.leading, 8)
                        .allowsHitTesting(false)
                }
            }
        } label: {
            Text(localizedTitle)
        }
    }
}
