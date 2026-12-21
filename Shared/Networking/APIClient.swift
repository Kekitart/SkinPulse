import Foundation

struct APIClient: Sendable {
    let baseURL: URL
    let session: URLSession

    init(baseURL: URL, session: URLSession = .shared) {
        self.baseURL = baseURL
        self.session = session
    }

    func get<Response: Decodable>(
        _ path: String,
        apiKey: String,
        query: [URLQueryItem] = [],
        maxRetries: Int = 1
    ) async throws -> Response {
        var components = URLComponents(url: baseURL.appendingPathComponent(path), resolvingAgainstBaseURL: false)
        components?.queryItems = query.isEmpty ? nil : query
        guard let url = components?.url, url.scheme == "https" else { throw ProviderError.invalidConfiguration }
        return try await perform(url: url, apiKey: apiKey, maxRetries: maxRetries)
    }

    private func perform<Response: Decodable>(url: URL, apiKey: String, maxRetries: Int) async throws -> Response {
        var attempt = 0
        while true {
            try Task.checkCancellation()
            var request = URLRequest(url: url)
            request.httpMethod = "GET"
            request.timeoutInterval = 20
            request.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
            request.setValue("application/json", forHTTPHeaderField: "Accept")
            request.setValue("SkinPulse/1.0", forHTTPHeaderField: "User-Agent")
            request.cachePolicy = .reloadIgnoringLocalCacheData

            do {
                let (data, response) = try await session.data(for: request)
                guard let http = response as? HTTPURLResponse else { throw ProviderError.invalidResponse }
                if (200...299).contains(http.statusCode) {
                    return try ProviderDecoding.decoder.decode(Response.self, from: data)
                }
                let error = ProviderError.http(status: http.statusCode, data: data, headers: http.allHeaderFields)
                if attempt < maxRetries, case .rateLimited(let retryAfter) = error {
                    attempt += 1
                    try await Task.sleep(nanoseconds: UInt64(min(retryAfter ?? 1, 5) * 1_000_000_000))
                    continue
                }
                if attempt < maxRetries, case .serviceUnavailable = error {
                    attempt += 1
                    try await Task.sleep(nanoseconds: 1_000_000_000)
                    continue
                }
                throw error
            } catch let error as URLError {
                if error.code == .timedOut { throw ProviderError.timeout }
                throw ProviderError.network(error.localizedDescription)
            }
        }
    }
}

enum ProviderError: LocalizedError {
    case missingCredentials
    case invalidConfiguration
    case invalidResponse
    case invalidCredentials
    case forbidden(String)
    case notFound
    case rateLimited(TimeInterval?)
    case serviceUnavailable
    case timeout
    case network(String)
    case missingValuation
    case decoding(String)
    case httpStatus(Int, String)

    static func http(status: Int, data: Data, headers: [AnyHashable: Any]) -> ProviderError {
        let problem = try? ProviderDecoding.decoder.decode(ProviderProblem.self, from: data)
        let message = problem?.displayMessage ?? "HTTP \(status)"
        switch status {
        case 401: return .invalidCredentials
        case 403: return .forbidden(message)
        case 404: return .notFound
        case 429:
            let value = headers.first { String(describing: $0.key).lowercased() == "retry-after" }?.value
            let retryAfter = value.flatMap { Double("\($0)") }
            return .rateLimited(retryAfter)
        case 503: return .serviceUnavailable
        default: return .httpStatus(status, message)
        }
    }

    var errorDescription: String? {
        switch self {
        case .missingCredentials: "Добавьте API-ключ в настройках портфеля."
        case .invalidConfiguration: "Некорректная конфигурация API."
        case .invalidResponse: "Провайдер вернул некорректный ответ."
        case .invalidCredentials: "Ключ недействителен или срок его действия истёк."
        case .forbidden(let message): "Недостаточно прав или нужен другой тариф: \(message)"
        case .notFound: "Портфель не найден или токен не имеет к нему доступа."
        case .rateLimited(let delay): delay.map { "Лимит запросов исчерпан. Повторите через \(Int($0)) с." } ?? "Лимит запросов исчерпан. Повторите позже."
        case .serviceUnavailable: "Сервис временно недоступен. Сохранены последние действительные данные."
        case .timeout: "Время ожидания ответа истекло."
        case .network(let message): "Ошибка сети: \(message)"
        case .missingValuation: "Провайдер пока не вернул оценку стоимости."
        case .decoding(let message): "Не удалось разобрать ответ провайдера: \(message)"
        case .httpStatus(let status, let message): "Ошибка провайдера \(status): \(message)"
        }
    }
}

private struct ProviderProblem: Decodable {
    let title: String?
    let detail: String?
    let message: String?

    var displayMessage: String { detail ?? message ?? title ?? "Запрос отклонён" }
}

enum ProviderDecoding {
    static let decoder: JSONDecoder = {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .custom { decoder in
            let container = try decoder.singleValueContainer()
            let value = try container.decode(String.self)
            let fractional = ISO8601DateFormatter()
            fractional.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
            let regular = ISO8601DateFormatter()
            regular.formatOptions = [.withInternetDateTime]
            if let date = fractional.date(from: value) ?? regular.date(from: value) { return date }
            let day = DateFormatter()
            day.calendar = Calendar(identifier: .gregorian)
            day.locale = Locale(identifier: "en_US_POSIX")
            day.timeZone = TimeZone(secondsFromGMT: 0)
            day.dateFormat = "yyyy-MM-dd"
            if let date = day.date(from: value) { return date }
            throw DecodingError.dataCorruptedError(in: container, debugDescription: "Invalid date: \(value)")
        }
        return decoder
    }()

    static func minor(from decoder: Decoder) throws -> Int64? {
        let container = try decoder.singleValueContainer()
        if container.decodeNil() { return nil }
        if let value = try? container.decode(Int64.self) { return value }
        if let value = try? container.decode(Double.self) { return Int64(value.rounded()) }
        if let value = try? container.decode(String.self) { return Int64(value) ?? Double(value).map { Int64($0.rounded()) } }
        throw DecodingError.dataCorruptedError(in: container, debugDescription: "Expected monetary minor units")
    }

    static func double(from decoder: Decoder) throws -> Double? {
        let container = try decoder.singleValueContainer()
        if container.decodeNil() { return nil }
        if let value = try? container.decode(Double.self) { return value }
        if let value = try? container.decode(String.self) { return Double(value) }
        throw DecodingError.dataCorruptedError(in: container, debugDescription: "Expected number")
    }
}
