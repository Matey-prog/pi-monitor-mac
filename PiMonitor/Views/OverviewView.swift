import SwiftUI

struct OverviewView: View {
    @ObservedObject var model: MonitorViewModel
    @EnvironmentObject private var settings: SettingsStore

    private var metrics: SystemMetrics? { model.metrics }
    private var language: String { settings.appLanguage.localizationCode }
    private func tr(_ value: String) -> String { L10n.string(value, language: language) }
    private func percent(_ value: Double?) -> String { value.map { String(format: "%.0f%%", $0) } ?? tr("Немає даних") }
    private func cpuPercent(_ value: Double?) -> String {
        guard let value else { return tr("Немає даних") }
        return value.formatted(.number.precision(.fractionLength(1)).locale(settings.locale)) + "%"
    }
    private func gigabytes(_ bytes: Int64?) -> String {
        guard let bytes else { return tr("Немає даних") }
        return String(format: tr("%.1f ГБ"), Double(bytes) / 1_073_741_824)
    }
    private func duration(_ seconds: Double?) -> String {
        guard let seconds else { return tr("Немає даних") }
        let days = Int(seconds) / 86_400, hours = (Int(seconds) % 86_400) / 3_600, minutes = (Int(seconds) % 3_600) / 60
        return days > 0
            ? String(format: tr("%d д %d год"), days, hours)
            : String(format: tr("%d год %d хв"), hours, minutes)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    HStack {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(model.deviceTitle).font(.title2.bold()).lineLimit(2).minimumScaleFactor(0.8)
                            Text("Огляд системи").foregroundStyle(.secondary)
                        }
                        Spacer()
                        StatusPill(online: model.isOnline)
                    }
                    if model.isLoading && metrics == nil {
                        ProgressView("Підключення до сервера…").frame(maxWidth: .infinity).padding(32)
                    } else if let error = model.errorMessage, metrics == nil {
                        ContentUnavailableView("Немає даних", systemImage: "wifi.exclamationmark", description: Text(error))
                            .frame(maxWidth: .infinity).padding(.vertical, 24)
                    }
                    if let m = metrics {
                        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                            MetricCard(title: tr("Завантаження процесора"), value: cpuPercent(m.cpuUsagePercent), detail: tr("Поточне використання"), symbol: "cpu", tint: .blue)
                            MetricCard(title: tr("Температура процесора"), value: m.cpuTemperatureCelsius.map { value in String(format: settings.useCelsius ? "%.1f °C" : "%.1f °F", settings.useCelsius ? value : value * 9 / 5 + 32) } ?? tr("Немає даних"), detail: tr(m.cpuTemperatureCelsius == nil ? "Датчик недоступний" : "Температура системи"), symbol: "thermometer.medium", tint: .orange)
                            MetricCard(title: tr("Швидкість вентилятора"), value: m.fanRPM.map { String(format: tr("%d об/хв"), $0) } ?? tr("Немає даних"), detail: tr(m.fanRPM == nil ? "Тахометричний датчик недоступний" : "Поточна швидкість обертання"), symbol: "fan", tint: .cyan)
                            MetricCard(title: tr("Використання пам’яті"), value: percent(m.memory.percent), detail: String(format: tr("%@ з %@"), gigabytes(m.memory.usedBytes), gigabytes(m.memory.totalBytes)), symbol: "memorychip", tint: .purple)
                            MetricCard(title: tr("Використання swap"), value: percent(m.swap.percent), detail: String(format: tr("%@ з %@"), gigabytes(m.swap.usedBytes), gigabytes(m.swap.totalBytes)), symbol: "arrow.left.arrow.right", tint: .indigo)
                            MetricCard(title: tr("Використання SSD"), value: percent(m.disk.percent), detail: String(format: tr("%@ з %@"), gigabytes(m.disk.usedBytes), gigabytes(m.disk.totalBytes)), symbol: "internaldrive", tint: .teal)
                            MetricCard(title: tr("Час роботи"), value: duration(m.uptimeSeconds), detail: tr("Від останнього запуску"), symbol: "clock", tint: .green)
                        }
                        VStack(alignment: .leading, spacing: 12) {
                            Label("Середнє навантаження", systemImage: "chart.line.uptrend.xyaxis").font(.headline)
                            if let load = m.loadAverage {
                                HStack { loadItem("1 хв", load.oneMinute); loadItem("5 хв", load.fiveMinutes); loadItem("15 хв", load.fifteenMinutes) }
                            } else { Text("Немає даних").foregroundStyle(.secondary) }
                        }.padding(16).frame(maxWidth: .infinity, alignment: .leading).background(.regularMaterial, in: RoundedRectangle(cornerRadius: 22))
                        if !m.unavailable.isEmpty {
                            VStack(alignment: .leading, spacing: 6) {
                                ForEach(m.unavailable, id: \.self) { Text("• \(tr($0))") }
                            }.font(.caption).foregroundStyle(.secondary).padding(.horizontal, 4)
                        }
                    }
                    if let updated = model.lastUpdated {
                        Text(String(format: tr("Оновлено о %@"), updated.formatted(Date.FormatStyle(date: .omitted, time: .shortened, locale: settings.locale)))).font(.caption).foregroundStyle(.tertiary).frame(maxWidth: .infinity)
                    }
                }
                .padding()
            }
            .background(Color.platformGroupedBackground)
            .navigationTitle("Огляд")
            .toolbar {
                ToolbarItem(placement: .automatic) {
                    Button { Task { await model.refresh(showProgress: true) } } label: { if model.isLoading { ProgressView() } else { Label("Оновити", systemImage: "arrow.clockwise") } }
                        .disabled(model.isLoading).accessibilityLabel("Оновити показники")
                }
            }
            .refreshable { await model.refresh(showProgress: true) }
        }
    }

    private func loadItem(_ title: String, _ value: Double?) -> some View {
        VStack(spacing: 4) { Text(value.map { String(format: "%.2f", $0) } ?? "—").font(.title3.bold().monospacedDigit()); Text(tr(title)).font(.caption).foregroundStyle(.secondary) }.frame(maxWidth: .infinity)
    }
}
