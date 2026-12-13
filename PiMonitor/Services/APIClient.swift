import Foundation

enum APIError: LocalizedError {
    case invalidAddress
    case missingToken
    case server(status: Int, message: String)
    case decoding
    case transport

    func userMessage(language: String) -> String {
        switch self {
        case .invalidAddress:
            return L10n.string("Введіть коректну адресу API, наприклад https://raspberrypi.example-tailnet.ts.net.", language: language)
        case .missingToken:
            return L10n.string("Введіть токен API в налаштуваннях.", language: language)
        case .server(let status, _):
            if status == 401 { return L10n.string("Токен API відхилено. Перевірте його в налаштуваннях.", language: language) }
            return String(format: L10n.string("Сервер повернув помилку (код %@).", language: language), String(status))
        case .decoding:
            return L10n.string("Не вдалося прочитати відповідь API. Перевірте версію сервера.", language: language)
        case .transport:
            return L10n.string("Немає з’єднання з API. Перевірте адресу та Tailscale.", language: language)
        }
    }

    var errorDescription: String? {
        switch self {
        case .invalidAddress: return "Введіть коректну адресу API, наприклад https://raspberrypi.example-tailnet.ts.net."
        case .missingToken: return "Введіть токен API в налаштуваннях."
        case .server(let status, _): return status == 401 ? "Токен API відхилено. Перевірте його в налаштуваннях." : "Сервер повернув помилку (код \(status))."
        case .decoding: return "Не вдалося прочитати відповідь API. Перевірте версію сервера."
        case .transport: return "Немає з’єднання з API. Перевірте адресу та Tailscale."
        }
    }
}

struct APIConfiguration {
    var baseAddress: String
    var token: String
    var timeout: TimeInterval = 12

    var baseURL: URL? {
        let value = baseAddress.trimmingCharacters(in: .whitespacesAndNewlines).trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        guard var components = URLComponents(string: value),
              ["http", "https"].contains(components.scheme?.lowercased() ?? ""),
              components.host != nil else { return nil }
        components.path = components.path.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        return components.url
    }
}

struct APIClient {
    let configuration: APIConfiguration
    private let decoder = JSONDecoder()

    private func get<T: Decodable>(_ path: String, query: [URLQueryItem] = []) async throws -> T {
        guard let baseURL = configuration.baseURL else { throw APIError.invalidAddress }
        guard !configuration.token.isEmpty else { throw APIError.missingToken }
        var url = baseURL.appending(path: path)
        if !query.isEmpty, var parts = URLComponents(url: url, resolvingAgainstBaseURL: false) {
            parts.queryItems = query
            guard let built = parts.url else { throw APIError.invalidAddress }
            url = built
        }
        var request = URLRequest(url: url, timeoutInterval: configuration.timeout)
        request.setValue("Bearer \(configuration.token)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        let data: Data
        let response: URLResponse
        do { (data, response) = try await URLSession.shared.data(for: request) }
        catch { throw APIError.transport }
        guard let http = response as? HTTPURLResponse else { throw APIError.transport }
        guard (200..<300).contains(http.statusCode) else {
            let body = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any]
            throw APIError.server(status: http.statusCode, message: body?["detail"] as? String ?? "")
        }
        do { return try decoder.decode(T.self, from: data) }
        catch { throw APIError.decoding }
    }

    func health() async throws -> HealthResponse { try await get("api/v1/health") }
    func system() async throws -> SystemMetrics { try await get("api/v1/system") }
    func history(hours: Int) async throws -> HistoryResponse {
        try await get("api/v1/history", query: [URLQueryItem(name: "hours", value: String(hours))])
    }
    func containers() async throws -> ContainersResponse { try await get("api/v1/containers") }
    func services() async throws -> ServiceAvailability { try await get("api/v1/services") }
    func info() async throws -> ServerInfo { try await get("api/v1/info") }
}
