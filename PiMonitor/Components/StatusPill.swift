import SwiftUI

struct StatusPill: View {
    let online: Bool
    @Environment(\.locale) private var locale

    private var language: String { locale.language.languageCode?.identifier == "uk" ? "uk" : "en" }
    private func tr(_ key: String) -> String { L10n.string(key, language: language) }

    var body: some View {
        Label(tr(online ? "Підключено" : "Немає з’єднання"), systemImage: online ? "checkmark.circle.fill" : "xmark.circle.fill")
            .font(.caption.weight(.semibold))
            .foregroundStyle(online ? .green : .red)
            .padding(.horizontal, 12).padding(.vertical, 8)
            .background((online ? Color.green : Color.red).opacity(0.12), in: Capsule())
            .accessibilityLabel(tr(online ? "Стан сервера: підключено" : "Стан сервера: немає з’єднання"))
    }
}
