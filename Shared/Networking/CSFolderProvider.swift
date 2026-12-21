import Foundation

struct CSFolderProvider: PortfolioProvider {
    private let client = APIClient(baseURL: URL(string: "https://api.csfolder.com")!)

    func listPortfolios(apiKey: String) async throws -> [RemotePortfolioDescriptor] {
        var after: String?
        var result: [RemotePortfolioDescriptor] = []
        for _ in 0..<10 {
            var query = [URLQueryItem(name: "limit", value: "100")]
            if let after { query.append(URLQueryItem(name: "after", value: after)) }
            let response: CSFolderEnvelope<[CSFolderPortfolio]> = try await client.get(
                "v1/me/portfolios", apiKey: apiKey, query: query
            )
            result += response.data.map {
                // Portfolio history is specified in USD cents even when the
                // website's display currency differs.
                RemotePortfolioDescriptor(id: $0.portfolio_id, name: $0.name, currency: "USD", marketSource: $0.price_source)
            }
            guard let next = response.meta.next_page, !next.isEmpty else { return result }
            after = next
        }
        throw ProviderError.invalidResponse
    }

    func valuation(for portfolio: Portfolio, apiKey: String) async throws -> ProviderValuation {
        let from = Date().addingTimeInterval(-31 * 24 * 60 * 60).providerDateString
        let to = Date().providerDateString
        let historyQuery = [
            URLQueryItem(name: "from", value: from),
            URLQueryItem(name: "to", value: to)
        ]
        async let historyRequest: CSFolderEnvelope<[CSFolderHistoryPoint]> = client.get(
            "v1/me/portfolios/\(portfolio.remoteID)/history", apiKey: apiKey, query: historyQuery
        )
        async let holdingsRequest = holdings(portfolioID: portfolio.remoteID, apiKey: apiKey)
        async let transactionsRequest = transactions(portfolioID: portfolio.remoteID, apiKey: apiKey, from: from, to: to)
        let (historyResponse, holdings, transactions) = try await (historyRequest, holdingsRequest, transactionsRequest)
        let points = historyResponse.data.map {
            ValuationPoint(date: $0.day, valueMinor: $0.value_cents, compositionHash: nil)
        }.sorted { $0.date < $1.date }
        guard let latest = points.last else { throw ProviderError.missingValuation }
        let mappedHoldings = holdings.map {
            Holding(
                id: $0.holding_id,
                marketHashName: $0.market_hash_name,
                quantity: $0.quantity,
                unitValueMinor: nil,
                acquiredAt: $0.acquired_at
            )
        }
        let events = transactions.map(\.at) + holdings.map(\.acquired_at)
        return ProviderValuation(
            valueMinor: latest.valueMinor,
            currency: "USD",
            fetchedAt: Date(),
            priceObservedAt: latest.date,
            holdings: mappedHoldings,
            history: points,
            change24H: nil,
            compositionEvents: events,
            compositionHistoryIsComplete: true
        )
    }

    private func holdings(portfolioID: String, apiKey: String) async throws -> [CSFolderHolding] {
        var after: String?
        var result: [CSFolderHolding] = []
        for _ in 0..<10 {
            var query = [URLQueryItem(name: "limit", value: "100")]
            if let after { query.append(URLQueryItem(name: "after", value: after)) }
            let response: CSFolderEnvelope<[CSFolderHolding]> = try await client.get(
                "v1/me/portfolios/\(portfolioID)/holdings", apiKey: apiKey, query: query
            )
            result += response.data
            guard let next = response.meta.next_page, !next.isEmpty else { return result }
            after = next
        }
        throw ProviderError.invalidResponse
    }

    private func transactions(
        portfolioID: String,
        apiKey: String,
        from: String,
        to: String
    ) async throws -> [CSFolderTransaction] {
        var after: String?
        var result: [CSFolderTransaction] = []
        for _ in 0..<10 {
            var query = [
                URLQueryItem(name: "limit", value: "100"),
                URLQueryItem(name: "from", value: from),
                URLQueryItem(name: "to", value: to)
            ]
            if let after { query.append(URLQueryItem(name: "after", value: after)) }
            let response: CSFolderEnvelope<[CSFolderTransaction]> = try await client.get(
                "v1/me/portfolios/\(portfolioID)/transactions", apiKey: apiKey, query: query
            )
            result += response.data
            guard let next = response.meta.next_page, !next.isEmpty else { return result }
            after = next
        }
        throw ProviderError.invalidResponse
    }
}

struct CSFolderEnvelope<Value: Decodable>: Decodable {
    let data: Value
    let meta: CSFolderMeta
}

struct CSFolderMeta: Decodable {
    let next_page: String?
}

struct CSFolderPortfolio: Decodable {
    let portfolio_id: String
    let name: String
    let display_currency: String
    let price_source: String
}

struct CSFolderHistoryPoint: Decodable {
    let day: Date
    let value_cents: Int64
    let price_source: String?
}

struct CSFolderHolding: Decodable {
    let holding_id: String
    let item_id: Int
    let market_hash_name: String
    let quantity: Int
    let acquired_at: Date
}

struct CSFolderTransaction: Decodable {
    let transaction_id: String
    let type: String
    let item_id: Int
    let quantity: Int
    let at: Date
}
