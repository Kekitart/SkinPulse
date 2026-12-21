import XCTest
@testable import SkinPulse

final class GrowthNotificationTests: XCTestCase {
    private let start = Date(timeIntervalSince1970: 1_800_000_000)

    func testThresholdUsesUnroundedActualPercentage() {
        for (percentage, expected) in [(5.0, false), (9.99, false), (10.0, false), (10.01, true), (23.23, true)] {
            let result = GrowthNotificationEvaluator.evaluate(
                PortfolioNotificationSettings(),
                percentage: percentage,
                now: start
            )
            XCTAssertEqual(result.shouldNotify, expected, "Unexpected decision for \(percentage)")
        }
    }

    func testRussianMessageHasExactlyTwoDecimalsAndPeriodSeparator() {
        XCTAssertEqual(
            GrowthNotificationEvaluator.message(portfolioName: "Main Inventory", percentage: 23.23),
            "Портфель Main Inventory вырос на 23.23% за последние 24ч!"
        )
        XCTAssertEqual(
            GrowthNotificationEvaluator.message(portfolioName: "My CS2 Collection", percentage: 12.455),
            "Портфель My CS2 Collection вырос на 12.46% за последние 24ч!"
        )
    }

    func testSameGrowthEventDoesNotNotifyAgain() {
        let first = GrowthNotificationEvaluator.evaluate(
            PortfolioNotificationSettings(),
            percentage: 15,
            now: start
        )
        XCTAssertTrue(first.shouldNotify)
        let second = GrowthNotificationEvaluator.evaluate(
            first.settings,
            percentage: 27,
            now: start.addingTimeInterval(45 * 60)
        )
        XCTAssertFalse(second.shouldNotify)
        XCTAssertEqual(second.settings.lastNotificationAt, start)
    }

    func testRearmAndRollingCooldownDoNotQueueOldAlert() {
        let first = GrowthNotificationEvaluator.evaluate(
            PortfolioNotificationSettings(),
            percentage: 15,
            now: start
        )
        let rearmed = GrowthNotificationEvaluator.evaluate(
            first.settings,
            percentage: 9.99,
            now: start.addingTimeInterval(20 * 60)
        )
        XCTAssertFalse(rearmed.settings.wasAboveThreshold)

        let suppressed = GrowthNotificationEvaluator.evaluate(
            rearmed.settings,
            percentage: 18,
            now: start.addingTimeInterval(30 * 60)
        )
        XCTAssertFalse(suppressed.shouldNotify)
        XCTAssertTrue(suppressed.settings.wasAboveThreshold)

        let notQueued = GrowthNotificationEvaluator.evaluate(
            suppressed.settings,
            percentage: 20,
            now: start.addingTimeInterval(61 * 60)
        )
        XCTAssertFalse(notQueued.shouldNotify)

        let rearmedAgain = GrowthNotificationEvaluator.evaluate(
            notQueued.settings,
            percentage: 10,
            now: start.addingTimeInterval(62 * 60)
        )
        let eligible = GrowthNotificationEvaluator.evaluate(
            rearmedAgain.settings,
            percentage: 10.01,
            now: start.addingTimeInterval(63 * 60)
        )
        XCTAssertTrue(eligible.shouldNotify)
    }

    func testDisabledAndUnauthorizedStatesUpdateThresholdWithoutNotifying() {
        let disabled = GrowthNotificationEvaluator.evaluate(
            PortfolioNotificationSettings(isEnabled: false),
            percentage: 20,
            now: start
        )
        XCTAssertFalse(disabled.shouldNotify)
        XCTAssertTrue(disabled.settings.wasAboveThreshold)
        XCTAssertNil(disabled.settings.lastNotificationAt)

        let unauthorized = GrowthNotificationEvaluator.evaluate(
            PortfolioNotificationSettings(),
            percentage: 20,
            now: start,
            deliveryAuthorized: false
        )
        XCTAssertFalse(unauthorized.shouldNotify)
        XCTAssertTrue(unauthorized.settings.wasAboveThreshold)
        XCTAssertNil(unauthorized.settings.lastNotificationAt)
    }

    func testMissingAndNonFiniteHistoryNeverNotifies() {
        let percentages: [Double?] = [nil, .nan, .infinity]
        for percentage in percentages {
            let result = GrowthNotificationEvaluator.evaluate(
                PortfolioNotificationSettings(),
                percentage: percentage,
                now: start
            )
            XCTAssertFalse(result.shouldNotify)
        }
    }
}
