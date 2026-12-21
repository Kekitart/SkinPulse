import Foundation
import UserNotifications

struct GrowthNotificationEvaluation: Equatable, Sendable {
    let settings: PortfolioNotificationSettings
    let shouldNotify: Bool
}

enum GrowthNotificationEvaluator {
    static let threshold = 10.0
    static let cooldown: TimeInterval = 60 * 60

    static func evaluate(
        _ current: PortfolioNotificationSettings,
        percentage: Double?,
        now: Date,
        deliveryAuthorized: Bool = true
    ) -> GrowthNotificationEvaluation {
        guard let percentage, percentage.isFinite else {
            return GrowthNotificationEvaluation(settings: current, shouldNotify: false)
        }

        var updated = current
        let isAboveThreshold = percentage > threshold
        let crossedThreshold = isAboveThreshold && !current.wasAboveThreshold
        updated.wasAboveThreshold = isAboveThreshold

        guard updated.isEnabled, deliveryAuthorized, crossedThreshold else {
            return GrowthNotificationEvaluation(settings: updated, shouldNotify: false)
        }
        if let lastNotificationAt = current.lastNotificationAt,
           now.timeIntervalSince(lastNotificationAt) < cooldown {
            // The threshold state is still updated, but a suppressed alert is
            // never queued for later delivery.
            return GrowthNotificationEvaluation(settings: updated, shouldNotify: false)
        }

        updated.lastNotificationAt = now
        return GrowthNotificationEvaluation(settings: updated, shouldNotify: true)
    }

    static func message(portfolioName: String, percentage: Double) -> String {
        let formatted = String(format: "%.2f", locale: Locale(identifier: "en_US_POSIX"), percentage)
        return "Портфель \(portfolioName) вырос на \(formatted)% за последние 24ч!"
    }
}

final class GrowthNotificationService: @unchecked Sendable {
    static let shared = GrowthNotificationService()

    private let store: SharedStore
    private let center: UNUserNotificationCenter

    init(store: SharedStore = .shared, center: UNUserNotificationCenter = .current()) {
        self.store = store
        self.center = center
    }

    func evaluateAfterRefresh(portfolio: Portfolio, change24H: ChangeValue?, now: Date = Date()) async {
        let authorization = await center.notificationSettings().authorizationStatus
        let deliveryAuthorized = authorization == .authorized
            || authorization == .provisional
            || authorization == .ephemeral

        let result = store.mutate { state -> (GrowthNotificationEvaluation, Date?) in
            let previous = state.notificationSettings(for: portfolio.id)
            let evaluation = GrowthNotificationEvaluator.evaluate(
                previous,
                percentage: change24H?.percentage,
                now: now,
                deliveryAuthorized: deliveryAuthorized
            )
            state.notificationStates[portfolio.id.uuidString] = evaluation.settings
            return (evaluation, previous.lastNotificationAt)
        }

        let evaluation = result.0
        guard evaluation.shouldNotify, let percentage = change24H?.percentage else { return }

        let content = UNMutableNotificationContent()
        content.title = "📈 SkinPulse"
        content.body = GrowthNotificationEvaluator.message(portfolioName: portfolio.name, percentage: percentage)
        content.sound = .default
        content.threadIdentifier = portfolio.id.uuidString
        content.userInfo = ["portfolioID": portfolio.id.uuidString]

        let identifier = Self.identifier(for: portfolio.id)
        center.removePendingNotificationRequests(withIdentifiers: [identifier])
        let request = UNNotificationRequest(identifier: identifier, content: content, trigger: nil)
        do {
            try await center.add(request)
        } catch {
            // A failed delivery does not start a cooldown or get retried later.
            store.mutate { state in
                guard var settings = state.notificationStates[portfolio.id.uuidString] else { return }
                settings.lastNotificationAt = result.1
                state.notificationStates[portfolio.id.uuidString] = settings
            }
        }
    }

    func removeNotifications(for portfolioID: UUID) {
        let identifier = Self.identifier(for: portfolioID)
        center.removePendingNotificationRequests(withIdentifiers: [identifier])
        center.removeDeliveredNotifications(withIdentifiers: [identifier])
    }

    private static func identifier(for portfolioID: UUID) -> String {
        "growth-\(portfolioID.uuidString)"
    }
}
