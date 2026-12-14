import Foundation
import Combine

@MainActor
final class SettingsStore: ObservableObject {
    @Published var apiAddress: String { didSet { UserDefaults.standard.set(apiAddress, forKey: "apiAddress") } }
    @Published var cockpitAddress: String { didSet { UserDefaults.standard.set(cockpitAddress, forKey: "cockpitAddress") } }
    @Published var refreshSeconds: Double { didSet { UserDefaults.standard.set(refreshSeconds, forKey: "refreshSeconds") } }
    @Published var useCelsius: Bool { didSet { UserDefaults.standard.set(useCelsius, forKey: "useCelsius") } }
    @Published var appLanguage: AppLanguage {
        didSet { UserDefaults.standard.set(appLanguage.rawValue, forKey: "appLanguage") }
    }
    @Published var automaticUpdatesEnabled: Bool {
        didSet { UserDefaults.standard.set(automaticUpdatesEnabled, forKey: "automaticUpdatesEnabled") }
    }
    @Published private(set) var token: String

    init() {
        apiAddress = UserDefaults.standard.string(forKey: "apiAddress") ?? ""
        cockpitAddress = UserDefaults.standard.string(forKey: "cockpitAddress") ?? ""
        let savedRefreshInterval = (UserDefaults.standard.object(forKey: "refreshSeconds") as? NSNumber)?.doubleValue
        refreshSeconds = savedRefreshInterval ?? 1
        useCelsius = UserDefaults.standard.object(forKey: "useCelsius") as? Bool ?? true
        appLanguage = AppLanguage(rawValue: UserDefaults.standard.string(forKey: "appLanguage") ?? "automatic") ?? .automatic
        automaticUpdatesEnabled = UserDefaults.standard.bool(forKey: "automaticUpdatesEnabled")
        token = KeychainStore.read() ?? ""
    }

    var locale: Locale { appLanguage.locale }

    var client: APIClient { APIClient(configuration: APIConfiguration(baseAddress: apiAddress, token: token)) }

    var cockpitURL: URL? {
        let configured = cockpitAddress.trimmingCharacters(in: .whitespacesAndNewlines)
        let address: String
        if configured.isEmpty {
            guard var components = URLComponents(string: apiAddress.trimmingCharacters(in: .whitespacesAndNewlines)),
                  components.scheme?.lowercased() == "https", components.host != nil else { return nil }
            components.path = "/pi-cockpit/"
            components.query = nil
            components.fragment = nil
            guard let derived = components.url?.absoluteString else { return nil }
            address = derived
        } else {
            address = configured
        }
        guard let components = URLComponents(string: address),
              components.scheme?.lowercased() == "https", components.host != nil else { return nil }
        return components.url
    }

    func saveToken(_ value: String) throws {
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty { try KeychainStore.delete() } else { try KeychainStore.write(trimmed) }
        token = trimmed
    }
}
