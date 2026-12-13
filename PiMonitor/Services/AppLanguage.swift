import Foundation

enum AppLanguage: String, CaseIterable, Identifiable {
    case automatic
    case ukrainian
    case english

    var id: String { rawValue }

    var localizationCode: String {
        switch self {
        case .automatic:
            let preferred = Locale.preferredLanguages.first?.lowercased() ?? ""
            return preferred.hasPrefix("uk") ? "uk" : "en"
        case .ukrainian:
            return "uk"
        case .english:
            return "en"
        }
    }

    var locale: Locale { Locale(identifier: localizationCode) }

    var displayName: String {
        switch self {
        case .automatic: return L10n.string("Автоматично", language: localizationCode)
        case .ukrainian: return "Українська"
        case .english: return "English"
        }
    }
}

enum L10n {
    static func string(_ key: String, language: String) -> String {
        guard let path = Bundle.main.path(forResource: language, ofType: "lproj"),
              let bundle = Bundle(path: path) else { return key }
        return bundle.localizedString(forKey: key, value: key, table: "Localizable")
    }
}
