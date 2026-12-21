import Foundation

enum AppConfiguration {
    static let fallbackAppGroup = "group.com.example.SkinPulse"
    static let widgetKind = "SkinPulsePortfolioWidget"
    static let automaticRefreshInterval: TimeInterval = 30 * 60
    static let automaticMinimumFetchInterval: TimeInterval = 15 * 60
    static let staleInterval: TimeInterval = 6 * 60 * 60

    static var appGroupID: String {
        Bundle.main.object(forInfoDictionaryKey: "SkinPulseAppGroup") as? String ?? fallbackAppGroup
    }

    static var keychainAccessGroup: String? {
        Bundle.main.object(forInfoDictionaryKey: "SkinPulseKeychainAccessGroup") as? String
    }
}
