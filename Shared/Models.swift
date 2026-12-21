import Foundation

enum ProviderKind: String, Codable, CaseIterable, Identifiable, Sendable {
    case priceEmpire
    case csFolder

    var id: String { rawValue }
    var displayName: String {
        switch self {
        case .priceEmpire: "PriceEmpire"
        case .csFolder: "CSFolder"
        }
    }

    var credentialAccount: String {
        switch self {
        case .priceEmpire: "priceempire-api-key"
        case .csFolder: "csfolder-personal-token"
        }
    }
}

struct Portfolio: Codable, Identifiable, Hashable, Sendable {
    let id: UUID
    var name: String
    var provider: ProviderKind
    var remoteID: String
    var currency: String
    var marketSource: String
    var createdAt: Date

    init(
        id: UUID = UUID(),
        name: String,
        provider: ProviderKind,
        remoteID: String,
        currency: String = "USD",
        marketSource: String = "buff163",
        createdAt: Date = Date()
    ) {
        self.id = id
        self.name = name
        self.provider = provider
        self.remoteID = remoteID
        self.currency = currency
        self.marketSource = marketSource
        self.createdAt = createdAt
    }
}

struct Holding: Codable, Hashable, Sendable, Identifiable {
    let id: String
    let marketHashName: String
    let quantity: Int
    let unitValueMinor: Int64?
    let acquiredAt: Date?
}

struct ValuationPoint: Codable, Hashable, Sendable, Identifiable {
    let date: Date
    let valueMinor: Int64
    let compositionHash: String?

    var id: String {
        "\(date.timeIntervalSince1970)-\(valueMinor)-\(compositionHash ?? "remote")"
    }
}

enum ChangeBasis: String, Codable, Sendable {
    case provider
    case fixedComposition
    case matchedSnapshot
}

struct ChangeValue: Codable, Hashable, Sendable {
    let percentage: Double
    let absoluteMinor: Int64
    let basis: ChangeBasis
}

struct CachedPortfolio: Codable, Hashable, Sendable {
    var portfolioID: UUID
    var valueMinor: Int64?
    var currency: String
    var lastSuccessfulUpdate: Date?
    var priceObservedAt: Date?
    var lastAttempt: Date?
    var lastError: String?
    var change24H: ChangeValue?
    var change7D: ChangeValue?
    var history: [ValuationPoint]
    var holdings: [Holding]
    var compositionHash: String?

    static func empty(for portfolio: Portfolio) -> CachedPortfolio {
        CachedPortfolio(
            portfolioID: portfolio.id,
            valueMinor: nil,
            currency: portfolio.currency,
            lastSuccessfulUpdate: nil,
            priceObservedAt: nil,
            lastAttempt: nil,
            lastError: nil,
            change24H: nil,
            change7D: nil,
            history: [],
            holdings: [],
            compositionHash: nil
        )
    }

    func isStale(at date: Date = Date()) -> Bool {
        guard let lastSuccessfulUpdate else { return true }
        if date.timeIntervalSince(lastSuccessfulUpdate) > AppConfiguration.staleInterval { return true }
        if let priceObservedAt, date.timeIntervalSince(priceObservedAt) > 48 * 60 * 60 { return true }
        return false
    }
}

struct SharedState: Codable, Sendable {
    var portfolios: [Portfolio] = []
    var selectedPortfolioID: UUID?
    var caches: [String: CachedPortfolio] = [:]
    var refreshStarted: [String: Date] = [:]

    var selectedPortfolio: Portfolio? {
        portfolios.first { $0.id == selectedPortfolioID } ?? portfolios.first
    }

    func cache(for id: UUID) -> CachedPortfolio? { caches[id.uuidString] }
    func isRefreshing(_ id: UUID, at date: Date = Date()) -> Bool {
        guard let started = refreshStarted[id.uuidString] else { return false }
        return date.timeIntervalSince(started) < 2 * 60
    }
}

struct RemotePortfolioDescriptor: Hashable, Sendable, Identifiable {
    let id: String
    let name: String
    let currency: String
    let marketSource: String
}

struct ProviderValuation: Sendable {
    let valueMinor: Int64
    let currency: String
    let fetchedAt: Date
    let priceObservedAt: Date?
    let holdings: [Holding]
    let history: [ValuationPoint]
    let change24H: ChangeValue?
    let compositionEvents: [Date]
    let compositionHistoryIsComplete: Bool
}

enum RefreshTrigger: Sendable {
    case manual
    case automatic
    case appOpen
}

enum RefreshOutcome: Sendable {
    case updated
    case skipped
    case alreadyInProgress
    case failed(String)
}
