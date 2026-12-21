import Foundation

struct PriceEmpireProvider: PortfolioProvider {
    private let client = APIClient(baseURL: URL(string: "https://api.pricempire.com")!)

    func listPortfolios(apiKey: String) async throws -> [RemotePortfolioDescriptor] {
        try await summaries(apiKey: apiKey).map {
            RemotePortfolioDescriptor(
                id: $0.slug,
                name: $0.name,
                currency: $0.currency ?? "USD",
                marketSource: $0.provider_key ?? "buff163"
            )
        }
    }

    func valuation(for portfolio: Portfolio, apiKey: String) async throws -> ProviderValuation {
        async let summariesRequest = summaries(apiKey: apiKey)
        async let detailRequest: PriceEmpirePortfolioDetail = client.get(
            "v4/trader/portfolios/\(portfolio.remoteID)",
            apiKey: apiKey
        )
        let (summaries, detail) = try await (summariesRequest, detailRequest)
        guard let summary = summaries.first(where: { $0.slug == portfolio.remoteID }) else {
            throw ProviderError.notFound
        }
        guard let value = summary.value?.value else { throw ProviderError.missingValuation }
        let change = Self.providerChange(summary: summary, currentValue: value)
        let holdings = detail.items.map { item -> Holding in
            let quantity = max(item.stats?.holdings ?? 1, 1)
            let current = item.currentPrice?.value
                ?? item.stats?.currentValue?.value.map { $0 / Int64(quantity) }
            return Holding(
                id: item.market_hash_name,
                marketHashName: item.market_hash_name,
                quantity: quantity,
                unitValueMinor: current,
                acquiredAt: nil
            )
        }
        return ProviderValuation(
            valueMinor: value,
            currency: summary.currency ?? portfolio.currency,
            fetchedAt: Date(),
            priceObservedAt: nil,
            holdings: holdings,
            history: [],
            change24H: change,
            compositionEvents: [],
            compositionHistoryIsComplete: false
        )
    }

    private func summaries(apiKey: String) async throws -> [PriceEmpirePortfolioSummary] {
        try await client.get("v4/trader/portfolios", apiKey: apiKey)
    }

    private static func providerChange(summary: PriceEmpirePortfolioSummary, currentValue: Int64) -> ChangeValue? {
        if let percentage = summary.change24h_percentage?.value {
            let absolute: Int64
            if let reported = summary.change24h?.value {
                absolute = reported
            } else {
                let denominator = 1 + percentage / 100
                guard denominator != 0 else { return nil }
                let previous = Double(currentValue) / denominator
                absolute = Int64((Double(currentValue) - previous).rounded())
            }
            return ChangeValue(percentage: percentage, absoluteMinor: absolute, basis: .provider)
        }
        if let absolute = summary.change24h?.value {
            let previous = currentValue - absolute
            return PerformanceCalculator.change(current: currentValue, previous: previous, basis: .provider)
        }
        return nil
    }
}

struct PriceEmpirePortfolioSummary: Decodable {
    let name: String
    let slug: String
    let currency: String?
    let provider_key: String?
    let value: FlexibleMinor?
    let change24h: FlexibleMinor?
    let change24h_percentage: FlexibleDouble?
}

struct PriceEmpirePortfolioDetail: Decodable {
    let items: [PriceEmpirePortfolioItem]
}

struct PriceEmpirePortfolioItem: Decodable {
    let market_hash_name: String
    let currentPrice: FlexibleMinor?
    let stats: PriceEmpireItemStats?
}

struct PriceEmpireItemStats: Decodable {
    let holdings: Int?
    let currentValue: FlexibleMinor?
}
