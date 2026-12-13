import SwiftUI
import Charts


private enum ChartDateParser {
    private static let fractional: ISO8601DateFormatter = {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return formatter
    }()
    private static let standard: ISO8601DateFormatter = {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime]
        return formatter
    }()
    static func parse(_ value: String) -> Date? {
        fractional.date(from: value) ?? standard.date(from: value)
    }
}

private struct ChartSample: Identifiable {
    let id: String
    let date: Date
    let value: Double
}

struct PerformanceView: View {
    @ObservedObject var model: MonitorViewModel
    @EnvironmentObject private var settings: SettingsStore
    @State private var selectedHours = 1
    private let ranges = [(1, "1 година"), (6, "6 годин"), (24, "24 години")]
    private var language: String { settings.appLanguage.localizationCode }
    private func tr(_ key: String) -> String { L10n.string(key, language: language) }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    Picker("Період графіків", selection: $selectedHours) {
                        ForEach(ranges, id: \.0) { Text(tr($0.1)).tag($0.0) }
                    }.pickerStyle(.segmented)
                    if let error = model.historyError, model.history == nil {
                        ContentUnavailableView("Не вдалося завантажити історію", systemImage: "chart.xyaxis.line", description: Text(error))
                    } else if let history = model.history, history.points.isEmpty {
                        ContentUnavailableView("Історія поки порожня", systemImage: "chart.xyaxis.line", description: Text(tr(history.unavailable.first ?? "Нові вимірювання з’являться після запуску збору даних.")))
                    } else if let history = model.history {
                        let points = history.points
                        MetricHistoryChart(title: tr("Завантаження процесора"), symbol: "cpu", color: .blue, samples: samples(points, value: \.cpuUsagePercent), suffix: "%", language: language, domain: 100)
                        MetricHistoryChart(title: tr("Використання пам’яті"), symbol: "memorychip", color: .purple, samples: samples(points, value: \.memoryUsagePercent), suffix: "%", language: language, domain: 100)
                        MetricHistoryChart(title: tr("Температура процесора"), symbol: "thermometer.medium", color: .orange, samples: samples(points, value: \.cpuTemperatureCelsius, divisor: 1, temperature: true), suffix: settings.useCelsius ? " °C" : " °F", language: language)
                        MetricHistoryChart(title: tr("Завантаження мережі"), symbol: "arrow.down.circle", color: .teal, samples: samples(points, value: \.networkDownloadBytesPerSecond, divisor: 1024), suffix: " KB/s", language: language)
                        MetricHistoryChart(title: tr("Відвантаження мережею"), symbol: "arrow.up.circle", color: .indigo, samples: samples(points, value: \.networkUploadBytesPerSecond, divisor: 1024), suffix: " KB/s", language: language)
                    } else {
                        ProgressView("Завантаження історії…").frame(maxWidth: .infinity).padding(40)
                    }
                    Text("Історія зберігається на Raspberry Pi").font(.caption).foregroundStyle(.secondary).padding(.top, 4)
                }.padding()
            }
            .background(Color.platformGroupedBackground)
            .navigationTitle("Продуктивність")
            .task(id: selectedHours) { await model.loadHistory(hours: selectedHours) }
            .refreshable { await model.loadHistory(hours: selectedHours) }
        }
    }

    private func samples(_ points: [HistoryPoint], value: KeyPath<HistoryPoint, Double?>, divisor: Double = 1, temperature: Bool = false) -> [ChartSample] {
        points.compactMap { point in
            guard let raw = point[keyPath: value], let date = ChartDateParser.parse(point.capturedAt) else { return nil }
            let converted = temperature && !settings.useCelsius ? raw * 9 / 5 + 32 : raw
            return ChartSample(id: point.id, date: date, value: converted / divisor)
        }
    }
}

private struct MetricHistoryChart: View {
    let title: String
    let symbol: String
    let color: Color
    let samples: [ChartSample]
    let suffix: String
    let language: String
    var domain: Double?

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label(title, systemImage: symbol).font(.headline)
            if samples.isEmpty {
                Text("Немає даних за вибраний період").font(.caption).foregroundStyle(.secondary).frame(maxWidth: .infinity, minHeight: 110)
            } else {
                Chart(samples) { sample in
                    AreaMark(x: .value("Time", sample.date), y: .value(title, sample.value))
                        .foregroundStyle(color.opacity(0.12))
                    LineMark(x: .value("Time", sample.date), y: .value(title, sample.value))
                        .foregroundStyle(color).interpolationMethod(.catmullRom).lineStyle(StrokeStyle(lineWidth: 2.5))
                }
                .chartYScale(domain: domain.map { 0...$0 } ?? 0...(max(1, samples.map(\.value).max() ?? 1) * 1.15))
                .chartXAxis { AxisMarks(values: .automatic(desiredCount: 4)) { value in AxisValueLabel(format: .dateTime.hour().minute()) } }
                .chartYAxis { AxisMarks(position: .leading) { value in AxisGridLine(); AxisValueLabel { if let number = value.as(Double.self) { Text(String(format: "%.0f%@", number, suffix)) } } } }
                .frame(height: 150)
                .accessibilityLabel(String(format: L10n.string("Графік: %@", language: language), title))
            }
        }
        .padding(16).background(.regularMaterial, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
    }
}
