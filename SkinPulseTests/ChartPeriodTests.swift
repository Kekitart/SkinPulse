import XCTest
@testable import SkinPulse

final class ChartPeriodTests: XCTestCase {
    private let reference = Date(timeIntervalSince1970: 1_800_000_000)

    private func point(hoursAgo: Double, value: Int64 = 10_000) -> ValuationPoint {
        ValuationPoint(
            date: reference.addingTimeInterval(-hoursAgo * 3_600),
            valueMinor: value,
            compositionHash: "same"
        )
    }

    func testDayAndWeekUseOnlyRealPointsInsideSelectedWindow() {
        let history = [point(hoursAgo: 8 * 24), point(hoursAgo: 6 * 24), point(hoursAgo: 20), point(hoursAgo: 2)]
        let day = ChartPeriod.day.points(from: history, referenceDate: reference)
        let week = ChartPeriod.week.points(from: history, referenceDate: reference)
        XCTAssertEqual(day.map(\.valueMinor), [10_000, 10_000])
        XCTAssertEqual(day.map(\.date), day.map(\.date).sorted())
        XCTAssertEqual(week.count, 3)
        XCTAssertFalse(week.contains { $0.date < reference.addingTimeInterval(-7 * 86_400) })
    }

    func testFuturePointsAndPeriodSpilloverAreExcluded() {
        let future = ValuationPoint(
            date: reference.addingTimeInterval(3_600),
            valueMinor: 11_000,
            compositionHash: "same"
        )
        let history = [point(hoursAgo: 25), point(hoursAgo: 23), future]
        let day = ChartPeriod.day.points(from: history, referenceDate: reference)
        XCTAssertEqual(day.count, 1)
        XCTAssertFalse(day.contains(future))
    }

    func testPersistedPeriodRawValuesRemainStable() {
        XCTAssertEqual(ChartPeriod.day.rawValue, "day")
        XCTAssertEqual(ChartPeriod.week.rawValue, "week")
        XCTAssertEqual(ChartPeriod.day.shortTitle, "24H")
        XCTAssertEqual(ChartPeriod.week.shortTitle, "7D")
    }

    func testSelectionUsesNearestRealValuationPoint() {
        let points = [
            point(hoursAgo: 4, value: 10_000),
            point(hoursAgo: 2, value: 12_500),
            point(hoursAgo: 1, value: 11_000)
        ]
        let touchedDate = reference.addingTimeInterval(-(2 * 3_600 + 10 * 60))
        let selected = ChartSelection.nearestPoint(to: touchedDate, in: points)
        XCTAssertEqual(selected?.valueMinor, 12_500)
        XCTAssertNil(ChartSelection.nearestPoint(to: touchedDate, in: []))
    }
}
