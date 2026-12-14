import Foundation

struct MetricAmount: Codable {
    let totalBytes: Int64?
    let usedBytes: Int64?
    let percent: Double?
    enum CodingKeys: String, CodingKey { case totalBytes = "total_bytes", usedBytes = "used_bytes", percent }
}

struct LoadAverage: Codable {
    let oneMinute: Double?
    let fiveMinutes: Double?
    let fifteenMinutes: Double?
    enum CodingKeys: String, CodingKey { case oneMinute = "1_minute", fiveMinutes = "5_minutes", fifteenMinutes = "15_minutes" }
}

struct NetworkMetrics: Codable {
    let receivedTotalBytes: Int64?
    let sentTotalBytes: Int64?
    let downloadBytesPerSecond: Double?
    let uploadBytesPerSecond: Double?
    enum CodingKeys: String, CodingKey {
        case receivedTotalBytes = "received_total_bytes", sentTotalBytes = "sent_total_bytes"
        case downloadBytesPerSecond = "download_bytes_per_second", uploadBytesPerSecond = "upload_bytes_per_second"
    }
}

struct SystemMetrics: Codable, Identifiable {
    var id: String { capturedAt }
    let capturedAt: String
    let cpuUsagePercent: Double?
    let cpuTemperatureCelsius: Double?
    let fanRPM: Int?
    let memory: MetricAmount
    let swap: MetricAmount
    let disk: MetricAmount
    let uptimeSeconds: Double?
    let loadAverage: LoadAverage?
    let network: NetworkMetrics
    let unavailable: [String]
    enum CodingKeys: String, CodingKey {
        case capturedAt = "captured_at", cpuUsagePercent = "cpu_usage_percent"
        case cpuTemperatureCelsius = "cpu_temperature_celsius", fanRPM = "fan_rpm", memory, swap, disk
        case uptimeSeconds = "uptime_seconds", loadAverage = "load_average", network, unavailable
    }
}

struct HealthResponse: Codable {
    let status: String
    let apiVersion: String
    let timestamp: String
    enum CodingKeys: String, CodingKey { case status, apiVersion = "api_version", timestamp }
}

struct HistoryPoint: Codable, Identifiable {
    var id: String { capturedAt }
    let capturedAt: String
    let cpuUsagePercent: Double?
    let memoryUsagePercent: Double?
    let cpuTemperatureCelsius: Double?
    let networkDownloadBytesPerSecond: Double?
    let networkUploadBytesPerSecond: Double?
    enum CodingKeys: String, CodingKey {
        case capturedAt = "captured_at", cpuUsagePercent = "cpu_usage_percent"
        case memoryUsagePercent = "memory_usage_percent", cpuTemperatureCelsius = "cpu_temperature_celsius"
        case networkDownloadBytesPerSecond = "network_download_bytes_per_second"
        case networkUploadBytesPerSecond = "network_upload_bytes_per_second"
    }
}

struct HistoryResponse: Codable {
    let rangeHours: Int
    let sampleIntervalSeconds: Int
    let points: [HistoryPoint]
    let unavailable: [String]
    enum CodingKeys: String, CodingKey {
        case rangeHours = "range_hours", sampleIntervalSeconds = "sample_interval_seconds", points, unavailable
    }
}

struct ContainerEntry: Codable, Identifiable {
    var id: String { serviceID }
    let serviceID: String
    let displayName: String
    let containerName: String
    let status: String
    let statusText: String?
    let running: Bool
    let uptimeSeconds: Double?
    let health: String?
    let available: Bool
    enum CodingKeys: String, CodingKey {
        case serviceID = "id", displayName = "display_name", containerName = "container_name"
        case status, statusText = "status_text", running, uptimeSeconds = "uptime_seconds", health, available
    }
}

struct ContainersResponse: Codable {
    let capturedAt: String?
    let containers: [ContainerEntry]
    let unavailable: [String]
    enum CodingKeys: String, CodingKey { case capturedAt = "captured_at", containers, unavailable }
}

struct Availability: Codable {
    let available: Bool
    let status: String?
}
struct ServiceAvailability: Codable {
    let ssh: Availability
    let docker: Availability
    let cockpit: Availability
    let checkedAt: String
    enum CodingKeys: String, CodingKey { case ssh, docker, cockpit, checkedAt = "checked_at" }
}

struct ServerInfo: Codable {
    let hostname: String
    let model: String?
    let operatingSystem: String
    let architecture: String
    let pythonVersion: String
    let timezone: String
    let apiVersion: String

    enum CodingKeys: String, CodingKey {
        case hostname, model, architecture, timezone
        case operatingSystem = "operating_system", pythonVersion = "python_version", apiVersion = "api_version"
    }
}
