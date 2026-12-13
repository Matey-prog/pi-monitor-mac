import SwiftUI

struct ServicesView: View {
    @ObservedObject var model: MonitorViewModel
    @EnvironmentObject private var settings: SettingsStore
    @State private var showingCockpit = false
    private var language: String { settings.appLanguage.localizationCode }
    private func tr(_ key: String) -> String { L10n.string(key, language: language) }
    var body: some View {
        NavigationStack {
            List {
                Section("Контейнери Docker") {
                    ForEach(model.containersUnavailable, id: \.self) { warning in
                        Label(tr(warning), systemImage: "exclamationmark.triangle.fill").font(.footnote).foregroundStyle(.orange)
                    }
                    if model.containers.isEmpty {
                        ContentUnavailableView("Служби ще не завантажено", systemImage: "shippingbox", description: Text(model.servicesErrorMessage ?? tr("Оновіть список після підключення до API.")))
                            .listRowBackground(Color.clear)
                    }
                    ForEach(model.containers) { service in
                        VStack(alignment: .leading, spacing: 8) {
                            HStack {
                                Label(service.displayName, systemImage: "shippingbox.fill").font(.headline)
                                Spacer()
                                Text(service.available ? (service.running ? tr("Працює") : tr("Зупинено")) : tr("Не знайдено"))
                                    .font(.caption.weight(.semibold)).foregroundStyle(service.running ? .green : .secondary)
                            }
                            Text(String(format: tr("Контейнер: %@"), service.containerName)).font(.caption).foregroundStyle(.secondary)
                            HStack(spacing: 16) {
                                Text(String(format: tr("Стан: %@"), statusLabel(service.status)))
                                if let uptime = service.uptimeSeconds, service.running { Text(String(format: tr("Працює %@"), duration(uptime))) }
                                if let health = service.health { Text(String(format: tr("Перевірка: %@"), healthLabel(health))) }
                            }.font(.caption).foregroundStyle(.secondary)
                        }.padding(.vertical, 5).accessibilityElement(children: .combine)
                    }
                }
                Section("Cockpit") {
                    HStack {
                        Label("Керування Raspberry Pi", systemImage: "terminal.fill")
                        Spacer()
                        if let available = model.services?.cockpit.available {
                            Label(available ? tr("Доступний") : tr("Недоступний"),
                                  systemImage: available ? "checkmark.circle.fill" : "xmark.circle.fill")
                                .font(.caption).foregroundStyle(available ? .green : .red)
                        } else {
                            Text("Немає даних").font(.caption).foregroundStyle(.secondary)
                        }
                    }
                    Button { showingCockpit = true } label: {
                        Label("Відкрити Cockpit", systemImage: "terminal.fill")
                    }
                    .accessibilityLabel("Відкрити консоль керування Cockpit")
                    .disabled(settings.cockpitURL == nil || model.services?.cockpit.available != true)
                    Text("Відкриває повну вебконсоль Cockpit для адміністрування Raspberry Pi.")
                        .font(.footnote).foregroundStyle(.secondary)
                }
                Section("Доступність системи") {
                    availabilityRow("SSH", available: model.services?.ssh.available)
                    availabilityRow("Docker", available: model.services?.docker.available)
                }
                if let error = model.servicesErrorMessage {
                    Section { Label(error, systemImage: "exclamationmark.triangle").foregroundStyle(.orange).font(.footnote) }
                }
            }
            .navigationTitle("Служби")
            .toolbar { ToolbarItem(placement: .automatic) { Button { Task { await model.refreshServices() } } label: { Label("Оновити", systemImage: "arrow.clockwise") }.accessibilityLabel("Оновити служби") } }
            .refreshable { await model.refreshServices() }
            .task { await model.refreshServices() }
            .sheet(isPresented: $showingCockpit) {
                if let url = settings.cockpitURL {
                    CockpitConsoleView(url: url)
                }
            }
        }
    }
    private func availabilityRow(_ name: String, available: Bool?) -> some View {
        HStack { Text(name); Spacer(); if let available { Label(available ? tr("Доступний") : tr("Недоступний"), systemImage: available ? "checkmark.circle.fill" : "xmark.circle.fill").foregroundStyle(available ? .green : .red) } else { Text(tr("Немає даних")).foregroundStyle(.secondary) } }
    }
    private func duration(_ seconds: Double) -> String {
        let hours = Int(seconds) / 3600, minutes = (Int(seconds) % 3600) / 60
        return hours > 24 ? String(format: tr("%d д %d год"), hours / 24, hours % 24) : String(format: tr("%d год %d хв"), hours, minutes)
    }
    private func statusLabel(_ status: String) -> String {
        switch status {
        case "running": return tr("Працює")
        case "exited", "stopped": return tr("Зупинено")
        case "restarting": return tr("Перезапускається")
        case "paused": return tr("Призупинено")
        case "created": return tr("Створено")
        case "dead": return tr("Збій")
        case "not_found": return tr("Не знайдено")
        default: return tr("Невідомий стан")
        }
    }
    private func healthLabel(_ health: String) -> String {
        switch health { case "healthy": return tr("справний"); case "unhealthy": return tr("помилка"); case "starting": return tr("запускається"); default: return tr("невідомий стан") }
    }
}
