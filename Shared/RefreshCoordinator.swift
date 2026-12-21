import Foundation

actor PortfolioRefreshCoordinator {
    static let shared = PortfolioRefreshCoordinator()

    private let store: SharedStore
    private let keychain: KeychainStore
    private var active: Set<UUID> = []

    init(store: SharedStore = .shared, keychain: KeychainStore = KeychainStore()) {
        self.store = store
        self.keychain = keychain
    }

    func refresh(portfolioID: UUID, trigger: RefreshTrigger) async -> RefreshOutcome {
        let snapshot = store.load()
        guard let portfolio = snapshot.portfolios.first(where: { $0.id == portfolioID }) else {
            return .failed("Портфель был удалён.")
        }
        if active.contains(portfolioID) { return .alreadyInProgress }
        if trigger != .manual && snapshot.isRefreshing(portfolioID) { return .alreadyInProgress }
        if trigger != .manual,
           let updated = snapshot.cache(for: portfolioID)?.lastSuccessfulUpdate,
           Date().timeIntervalSince(updated) < AppConfiguration.automaticMinimumFetchInterval {
            return .skipped
        }

        let gate = RefreshGate()
        guard gate.acquire(url: store.lockFileURL()) else { return .alreadyInProgress }
        active.insert(portfolioID)
        store.mutate { $0.refreshStarted[portfolioID.uuidString] = Date() }
        defer {
            active.remove(portfolioID)
            gate.release()
            store.mutate { $0.refreshStarted.removeValue(forKey: portfolioID.uuidString) }
        }

        do {
            let apiKey = try keychain.read(account: portfolio.provider.credentialAccount)
            let valuation = try await ProviderFactory.make(portfolio.provider).valuation(for: portfolio, apiKey: apiKey)
            var latestChange24H: ChangeValue?
            store.mutate { state in
                var cache = state.cache(for: portfolioID) ?? .empty(for: portfolio)
                let compositionHash = PerformanceCalculator.compositionHash(for: valuation.holdings)
                let currentDate = valuation.priceObservedAt ?? valuation.fetchedAt
                let currentPoint = ValuationPoint(
                    date: currentDate,
                    valueMinor: valuation.valueMinor,
                    compositionHash: compositionHash
                )
                let history = PerformanceCalculator.mergedHistory(
                    existing: cache.history,
                    incoming: valuation.history
                )
                let change24H = valuation.change24H ?? PerformanceCalculator.metric(
                    currentValue: valuation.valueMinor,
                    currentDate: currentDate,
                    lookback: 24 * 60 * 60,
                    history: history,
                    currentCompositionHash: compositionHash,
                    compositionEvents: valuation.compositionEvents,
                    compositionHistoryIsComplete: valuation.compositionHistoryIsComplete
                )
                let change7D = PerformanceCalculator.metric(
                    currentValue: valuation.valueMinor,
                    currentDate: currentDate,
                    lookback: 7 * 24 * 60 * 60,
                    history: history,
                    currentCompositionHash: compositionHash,
                    compositionEvents: valuation.compositionEvents,
                    compositionHistoryIsComplete: valuation.compositionHistoryIsComplete
                )
                cache.valueMinor = valuation.valueMinor
                cache.currency = valuation.currency
                cache.lastSuccessfulUpdate = valuation.fetchedAt
                cache.priceObservedAt = valuation.priceObservedAt
                cache.lastAttempt = valuation.fetchedAt
                cache.lastError = nil
                cache.change24H = change24H
                cache.change7D = change7D
                cache.history = PerformanceCalculator.mergedHistory(existing: history, incoming: [currentPoint])
                cache.holdings = valuation.holdings
                cache.compositionHash = compositionHash
                state.caches[portfolioID.uuidString] = cache
                latestChange24H = change24H
            }
            await GrowthNotificationService.shared.evaluateAfterRefresh(
                portfolio: portfolio,
                change24H: latestChange24H
            )
            return .updated
        } catch {
            let message = (error as? LocalizedError)?.errorDescription ?? error.localizedDescription
            store.mutate { state in
                var cache = state.cache(for: portfolioID) ?? .empty(for: portfolio)
                cache.lastAttempt = Date()
                cache.lastError = message
                state.caches[portfolioID.uuidString] = cache
            }
            return .failed(message)
        }
    }
}
