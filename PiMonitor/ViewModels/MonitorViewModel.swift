import Foundation
import Combine

@MainActor
final class MonitorViewModel: ObservableObject {
    @Published private(set) var metrics: SystemMetrics?
    @Published private(set) var history: HistoryResponse?
    @Published private(set) var containers: [ContainerEntry] = []
    @Published private(set) var containersUnavailable: [String] = []
    @Published private(set) var services: ServiceAvailability?
    @Published private(set) var serverInfo: ServerInfo?
    @Published private(set) var isLoading = false
    @Published private(set) var isOnline = false
    @Published private(set) var lastUpdated: Date?
    @Published private(set) var errorMessage: String?
    @Published private(set) var servicesErrorMessage: String?
    @Published private(set) var historyError: String?
    private var settings: SettingsStore
    private var cancellables = Set<AnyCancellable>()
    private var systemAPIError: APIError?
    private var servicesAPIError: APIError?
    private var historyAPIError: APIError?
    private var systemErrorKey: String?
    private var servicesErrorKey: String?
    private var historyErrorKey: String?
    private var consecutiveRefreshFailures = 0
    private var infoAddress: String?
    private var infoLastAttempt: Date?
    private var infoRequestInProgress = false

    var deviceTitle: String {
        let value = serverInfo?.model?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return value.isEmpty ? "Raspberry Pi" : value
    }

    init(settings: SettingsStore) {
        self.settings = settings
        settings.objectWillChange.sink { [weak self] _ in
            Task { @MainActor in
                self?.relocalizeErrors()
                self?.objectWillChange.send()
            }
        }.store(in: &cancellables)
    }

    private func relocalizeErrors() {
        let language = settings.appLanguage.localizationCode
        errorMessage = systemAPIError?.userMessage(language: language)
            ?? systemErrorKey.map { L10n.string($0, language: language) }
        servicesErrorMessage = servicesAPIError?.userMessage(language: language)
            ?? servicesErrorKey.map { L10n.string($0, language: language) }
        historyError = historyAPIError?.userMessage(language: language)
            ?? historyErrorKey.map { L10n.string($0, language: language) }
    }

    func automaticRefreshDelay(preferredInterval: Double) -> Double {
        guard consecutiveRefreshFailures > 0 else { return preferredInterval }
        let retryDelay = min(30, pow(2, Double(min(consecutiveRefreshFailures, 5))))
        return max(preferredInterval, retryDelay)
    }

    func refresh(showProgress: Bool = false) async {
        refreshServerInfoIfNeeded()
        let shouldShowProgress = showProgress || metrics == nil
        if shouldShowProgress { isLoading = true }
        defer { if shouldShowProgress { isLoading = false } }
        do {
            let result = try await settings.client.system()
            metrics = result
            isOnline = true
            lastUpdated = Date()
            consecutiveRefreshFailures = 0
            systemAPIError = nil
            systemErrorKey = nil
            relocalizeErrors()
        } catch {
            isOnline = false
            consecutiveRefreshFailures = min(consecutiveRefreshFailures + 1, 5)
            systemAPIError = error as? APIError
            systemErrorKey = systemAPIError == nil ? "Не вдалося отримати дані від сервера." : nil
            relocalizeErrors()
        }
    }

    private func refreshServerInfoIfNeeded() {
        let address = settings.apiAddress.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !address.isEmpty else {
            infoAddress = nil
            serverInfo = nil
            return
        }
        if address != infoAddress {
            infoAddress = address
            serverInfo = nil
            infoLastAttempt = nil
        }
        let hasModel = !(serverInfo?.model?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ?? true)
        guard !hasModel, !infoRequestInProgress,
              infoLastAttempt.map({ Date().timeIntervalSince($0) >= 30 }) ?? true else { return }

        infoRequestInProgress = true
        infoLastAttempt = Date()
        Task { [weak self] in
            guard let self else { return }
            defer { self.infoRequestInProgress = false }
            do {
                let result = try await self.settings.client.info()
                guard self.settings.apiAddress.trimmingCharacters(in: .whitespacesAndNewlines) == address else { return }
                self.serverInfo = result
            } catch {
                // Model information is supplementary; keep the metrics screen usable if this endpoint fails.
            }
        }
    }

    func loadHistory(hours: Int) async {
        do {
            history = try await settings.client.history(hours: hours)
            historyAPIError = nil
            historyErrorKey = nil
            relocalizeErrors()
        } catch {
            historyAPIError = error as? APIError
            historyErrorKey = historyAPIError == nil ? "Не вдалося завантажити історію." : nil
            relocalizeErrors()
        }
    }

    func refreshServices() async {
        do {
            async let containerTask = settings.client.containers()
            async let serviceTask = settings.client.services()
            let (containerResponse, serviceResponse) = try await (containerTask, serviceTask)
            containers = containerResponse.containers
            containersUnavailable = containerResponse.unavailable
            services = serviceResponse
            servicesAPIError = nil
            servicesErrorKey = nil
            relocalizeErrors()
        } catch {
            servicesAPIError = error as? APIError
            servicesErrorKey = servicesAPIError == nil ? "Не вдалося завантажити служби." : nil
            relocalizeErrors()
        }
    }
}
