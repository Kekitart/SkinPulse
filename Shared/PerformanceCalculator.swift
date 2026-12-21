import Foundation
import CryptoKit

enum PerformanceCalculator {
    static func compositionHash(for holdings: [Holding]) -> String {
        let canonical = holdings
            .map { "\($0.id)|\($0.quantity)" }
            .sorted()
            .joined(separator: ";")
        let digest = SHA256.hash(data: Data(canonical.utf8))
        return digest.map { String(format: "%02x", $0) }.joined()
    }

    static func change(current: Int64, previous: Int64, basis: ChangeBasis) -> ChangeValue? {
        guard previous > 0, current >= 0 else { return nil }
        let percentage = ((Double(current) / Double(previous)) - 1) * 100
        guard percentage.isFinite else { return nil }
        return ChangeValue(percentage: percentage, absoluteMinor: current - previous, basis: basis)
    }

    static func metric(
        currentValue: Int64,
        currentDate: Date,
        lookback: TimeInterval,
        history: [ValuationPoint],
        currentCompositionHash: String?,
        compositionEvents: [Date],
        compositionHistoryIsComplete: Bool,
        tolerance: TimeInterval = 36 * 60 * 60
    ) -> ChangeValue? {
        let target = currentDate.addingTimeInterval(-lookback)
        let candidates = history.filter {
            $0.date <= currentDate && abs($0.date.timeIntervalSince(target)) <= tolerance
        }
        guard let previous = candidates.min(by: {
            abs($0.date.timeIntervalSince(target)) < abs($1.date.timeIntervalSince(target))
        }) else { return nil }

        if let previousHash = previous.compositionHash {
            guard let currentCompositionHash, previousHash == currentCompositionHash else { return nil }
        } else {
            // Remote valuation totals are valid performance inputs only when the
            // provider ledger proves that the composition did not change.
            guard compositionHistoryIsComplete,
                  !compositionEvents.contains(where: { $0 > previous.date && $0 <= currentDate })
            else { return nil }
        }

        let basis: ChangeBasis = previous.compositionHash == nil ? .fixedComposition : .matchedSnapshot
        return change(current: currentValue, previous: previous.valueMinor, basis: basis)
    }

    static func mergedHistory(
        existing: [ValuationPoint],
        incoming: [ValuationPoint],
        now: Date = Date(),
        retention: TimeInterval = 120 * 24 * 60 * 60
    ) -> [ValuationPoint] {
        var unique: [String: ValuationPoint] = [:]
        for point in existing + incoming where now.timeIntervalSince(point.date) <= retention {
            unique[point.id] = point
        }
        return Array(Array(unique.values).sorted { $0.date < $1.date }.suffix(500))
    }
}
