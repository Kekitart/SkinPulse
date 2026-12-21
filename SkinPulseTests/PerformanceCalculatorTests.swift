import XCTest
@testable import SkinPulse

final class PerformanceCalculatorTests: XCTestCase {
    private let now = Date(timeIntervalSince1970: 1_800_000_000)

    func testPositiveAndNegativePercentageUseRequiredFormula() throws {
        let positive = try XCTUnwrap(
            PerformanceCalculator.change(
                current: 11_000,
                previous: 10_000,
                basis: .matchedSnapshot
            )
        )
        XCTAssertEqual(positive.percentage, 10, accuracy: 0.0001)
        XCTAssertEqual(positive.absoluteMinor, 1_000)

        let negative = try XCTUnwrap(
            PerformanceCalculator.change(
                current: 9_000,
                previous: 10_000,
                basis: .matchedSnapshot
            )
        )
        XCTAssertEqual(negative.percentage, -10, accuracy: 0.0001)
        XCTAssertEqual(negative.absoluteMinor, -1_000)
    }

    func testZeroPreviousValueIsUnavailable() {
        XCTAssertNil(
            PerformanceCalculator.change(
                current: 100,
                previous: 0,
                basis: .matchedSnapshot
            )
        )
    }

    func testLocalSnapshotWithSameCompositionProducesSevenDayMetric() throws {
        let previous = ValuationPoint(
            date: now.addingTimeInterval(-7 * 86_400),
            valueMinor: 100_000,
            compositionHash: "same"
        )
        let result = try XCTUnwrap(
            PerformanceCalculator.metric(
                currentValue: 103_420,
                currentDate: now,
                lookback: 7 * 86_400,
                history: [previous],
                currentCompositionHash: "same",
                compositionEvents: [],
                compositionHistoryIsComplete: false
            )
        )
        XCTAssertEqual(result.percentage, 3.42, accuracy: 0.0001)
        XCTAssertEqual(result.basis, .matchedSnapshot)
    }

    func testCompositionChangeBlocksSnapshotMetric() {
        let previous = ValuationPoint(
            date: now.addingTimeInterval(-86_400),
            valueMinor: 100_000,
            compositionHash: "before"
        )
        let result = PerformanceCalculator.metric(
            currentValue: 120_000,
            currentDate: now,
            lookback: 86_400,
            history: [previous],
            currentCompositionHash: "after",
            compositionEvents: [],
            compositionHistoryIsComplete: false
        )
        XCTAssertNil(result)
    }

    func testRemoteHistoryAllowsPositiveAndNegativeScenariosWithoutLedgerEvents() throws {
        let dayBefore = ValuationPoint(
            date: now.addingTimeInterval(-86_400),
            valueMinor: 10_000,
            compositionHash: nil
        )
        let positive = try XCTUnwrap(
            PerformanceCalculator.metric(
                currentValue: 10_342,
                currentDate: now,
                lookback: 86_400,
                history: [dayBefore],
                currentCompositionHash: "current",
                compositionEvents: [],
                compositionHistoryIsComplete: true
            )
        )
        XCTAssertEqual(positive.percentage, 3.42, accuracy: 0.0001)
        XCTAssertEqual(positive.basis, .fixedComposition)

        let negative = try XCTUnwrap(
            PerformanceCalculator.metric(
                currentValue: 9_815,
                currentDate: now,
                lookback: 86_400,
                history: [dayBefore],
                currentCompositionHash: "current",
                compositionEvents: [],
                compositionHistoryIsComplete: true
            )
        )
        XCTAssertEqual(negative.percentage, -1.85, accuracy: 0.0001)
    }

    func testRemoteHistoryWithTradeInsideWindowIsUnavailable() {
        let previous = ValuationPoint(
            date: now.addingTimeInterval(-7 * 86_400),
            valueMinor: 10_000,
            compositionHash: nil
        )
        let result = PerformanceCalculator.metric(
            currentValue: 11_000,
            currentDate: now,
            lookback: 7 * 86_400,
            history: [previous],
            currentCompositionHash: "current",
            compositionEvents: [now.addingTimeInterval(-2 * 86_400)],
            compositionHistoryIsComplete: true
        )
        XCTAssertNil(result)
    }

    func testMissingHistoricalPointStaysUnavailable() {
        XCTAssertNil(
            PerformanceCalculator.metric(
                currentValue: 11_000,
                currentDate: now,
                lookback: 7 * 86_400,
                history: [],
                currentCompositionHash: "current",
                compositionEvents: [],
                compositionHistoryIsComplete: true
            )
        )
    }

    func testPositiveNegativeAndNeutralTonesCoverWidgetScenarios() {
        XCTAssertEqual(PerformanceTone(3.42), .positive)
        XCTAssertEqual(PerformanceTone(-1.85), .negative)
        XCTAssertEqual(PerformanceTone(nil), .neutral)
        XCTAssertEqual(PerformanceTone(0), .neutral)
    }
}
