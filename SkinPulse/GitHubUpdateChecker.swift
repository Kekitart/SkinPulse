import Foundation

struct GitHubRelease: Codable, Equatable, Sendable {
    let tagName: String
    let name: String?
    let body: String?
    let htmlURL: URL
    let draft: Bool
    let prerelease: Bool

    enum CodingKeys: String, CodingKey {
        case tagName = "tag_name"
        case name, body
        case htmlURL = "html_url"
        case draft, prerelease
    }
}

struct AppVersion: Equatable, Comparable, Sendable {
    let components: [Int]

    init?(_ rawValue: String) {
        var value = rawValue.trimmingCharacters(in: .whitespacesAndNewlines)
        if value.lowercased().hasPrefix("v") { value.removeFirst() }
        if let separator = value.firstIndex(of: "-") {
            value = String(value[..<separator])
        }
        let parts = value.split(separator: ".", omittingEmptySubsequences: false)
        guard !parts.isEmpty else { return nil }
        let parsed = parts.compactMap { Int($0) }
        guard parsed.count == parts.count, parsed.allSatisfy({ $0 >= 0 }) else { return nil }
        var normalized = parsed
        while normalized.count > 1 && normalized.last == 0 {
            normalized.removeLast()
        }
        components = normalized
    }

    static func < (lhs: AppVersion, rhs: AppVersion) -> Bool {
        let count = max(lhs.components.count, rhs.components.count)
        for index in 0..<count {
            let left = index < lhs.components.count ? lhs.components[index] : 0
            let right = index < rhs.components.count ? rhs.components[index] : 0
            if left != right { return left < right }
        }
        return false
    }
}

enum GitHubUpdateError: LocalizedError {
    case noStableRelease
    case rateLimited
    case invalidResponse
    case invalidVersion

    var errorDescription: String? {
        switch self {
        case .noStableRelease: "В репозитории пока нет опубликованного stable-релиза."
        case .rateLimited: "GitHub временно ограничил запросы. Попробуйте позже."
        case .invalidResponse: "GitHub вернул неожиданный ответ."
        case .invalidVersion: "Не удалось сравнить номера версий. Используйте тег вида v1.01."
        }
    }
}

enum GitHubUpdateChecker {
    static let repositoryOwner = "Kekitart"
    static let repositoryName = "SkinPulse"
    static let automaticInterval: TimeInterval = 24 * 60 * 60

    static func latestStableRelease() async throws -> GitHubRelease {
        let url = URL(string: "https://api.github.com/repos/\(repositoryOwner)/\(repositoryName)/releases/latest")!
        var request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 15)
        request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        request.setValue("2026-03-10", forHTTPHeaderField: "X-GitHub-Api-Version")
        request.setValue("SkinPulse-iOS", forHTTPHeaderField: "User-Agent")

        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse else { throw GitHubUpdateError.invalidResponse }
        switch http.statusCode {
        case 200:
            break
        case 404:
            throw GitHubUpdateError.noStableRelease
        case 403, 429:
            throw GitHubUpdateError.rateLimited
        default:
            throw GitHubUpdateError.invalidResponse
        }

        let release = try JSONDecoder().decode(GitHubRelease.self, from: data)
        guard !release.draft, !release.prerelease else { throw GitHubUpdateError.noStableRelease }
        return release
    }
}
