import XCTest
@testable import SkinPulse

final class SharedStoreTests: XCTestCase {
    private var suiteName: String!

    override func setUp() {
        super.setUp()
        suiteName = "SkinPulseTests.\(UUID().uuidString)"
    }

    override func tearDown() {
        UserDefaults(suiteName: suiteName)?.removePersistentDomain(forName: suiteName)
        suiteName = nil
        super.tearDown()
    }

    func testSelectionPersistsAndNavigationWraps() {
        let store = SharedStore(suiteName: suiteName)
        let first = Portfolio(name: "Main", provider: .priceEmpire, remoteID: "main")
        let second = Portfolio(name: "Trades", provider: .csFolder, remoteID: "abc")
        store.mutate { state in
            state.portfolios = [first, second]
            state.selectedPortfolioID = first.id
        }
        XCTAssertEqual(store.load().selectedPortfolio?.id, first.id)
        XCTAssertEqual(store.selectAdjacentPortfolio(currentID: first.id, direction: 1), second.id)
        XCTAssertEqual(store.selectAdjacentPortfolio(currentID: second.id, direction: 1), first.id)
        XCTAssertEqual(store.selectAdjacentPortfolio(currentID: first.id, direction: -1), second.id)
    }

    func testFailedRefreshCacheMutationDoesNotEraseValidValue() {
        let store = SharedStore(suiteName: suiteName)
        let portfolio = Portfolio(name: "Main", provider: .priceEmpire, remoteID: "main")
        store.mutate { state in
            state.portfolios = [portfolio]
            var cache = CachedPortfolio.empty(for: portfolio)
            cache.valueMinor = 123_456
            cache.lastSuccessfulUpdate = Date()
            state.caches[portfolio.id.uuidString] = cache
        }
        store.mutate { state in
            var cache = state.caches[portfolio.id.uuidString]!
            cache.lastError = "Network unavailable"
            state.caches[portfolio.id.uuidString] = cache
        }
        XCTAssertEqual(store.load().cache(for: portfolio.id)?.valueMinor, 123_456)
        XCTAssertEqual(store.load().cache(for: portfolio.id)?.lastError, "Network unavailable")
    }

    func testNotificationSettingsAreIndependentAndPersistent() {
        let store = SharedStore(suiteName: suiteName)
        let first = Portfolio(name: "Main", provider: .priceEmpire, remoteID: "main")
        let second = Portfolio(name: "Trades", provider: .csFolder, remoteID: "trades")
        let timestamp = Date(timeIntervalSince1970: 1_800_000_000)
        store.mutate { state in
            state.portfolios = [first, second]
            state.notificationStates[first.id.uuidString] = PortfolioNotificationSettings(
                isEnabled: false,
                lastNotificationAt: timestamp,
                wasAboveThreshold: true
            )
            state.notificationStates[second.id.uuidString] = PortfolioNotificationSettings(isEnabled: true)
        }

        let restored = SharedStore(suiteName: suiteName).load()
        XCTAssertFalse(restored.notificationSettings(for: first.id).isEnabled)
        XCTAssertEqual(restored.notificationSettings(for: first.id).lastNotificationAt, timestamp)
        XCTAssertTrue(restored.notificationSettings(for: first.id).wasAboveThreshold)
        XCTAssertTrue(restored.notificationSettings(for: second.id).isEnabled)
        XCTAssertNil(restored.notificationSettings(for: second.id).lastNotificationAt)
    }

    func testAppearanceSettingsPersistForAppAndWidget() {
        let store = SharedStore(suiteName: suiteName)
        XCTAssertFalse(store.appearance.liquidGlassEnabled)
        XCTAssertEqual(store.appearance.chartPeriod, .day)

        store.setLiquidGlassEnabled(true)
        var appearance = store.appearance
        appearance.chartPeriod = .week

        let restored = SharedStore(suiteName: suiteName)
        XCTAssertTrue(restored.appearance.liquidGlassEnabled)
        XCTAssertEqual(restored.appearance.chartPeriod, .week)
    }
}
