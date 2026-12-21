import Foundation

protocol PortfolioProvider: Sendable {
    func listPortfolios(apiKey: String) async throws -> [RemotePortfolioDescriptor]
    func valuation(for portfolio: Portfolio, apiKey: String) async throws -> ProviderValuation
}

enum ProviderFactory {
    static func make(_ kind: ProviderKind) -> any PortfolioProvider {
        switch kind {
        case .priceEmpire: PriceEmpireProvider()
        case .csFolder: CSFolderProvider()
        }
    }
}

struct FlexibleMinor: Decodable {
    let value: Int64?
    init(from decoder: Decoder) throws { value = try ProviderDecoding.minor(from: decoder) }
}

struct FlexibleDouble: Decodable {
    let value: Double?
    init(from decoder: Decoder) throws { value = try ProviderDecoding.double(from: decoder) }
}
