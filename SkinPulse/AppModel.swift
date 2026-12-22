import Foundation
import Combine
import WidgetKit
import UserNotifications
import UIKit

@MainActor
final class AppModel: ObservableObject {
    @Published private(set) var state: SharedState
    @Published var isRefreshing = false
    @Published var errorMessage: String?
    @Published private(set) var notificationAuthorization: UNAuthorizationStatus = .notDetermined
    @Published private(set) var liquidGlassEnabled: Bool
    @Published private(set) var isCheckingForUpdates = false
    @Published private(set) var availableUpdate: GitHubRelease?
    @Published private(set) var updateStatusMessage: String?
    @Published private(set) var updateCheckFailed = false
    @Published private(set) var lastUpdateCheck: Date?

    private let store: SharedStore
    private let keychain: KeychainStore
    private let notificationRequestKey = "SkinPulse.hasRequestedNotificationAuthorization"
    private let updateLastCheckKey = "SkinPulse.lastStableUpdateCheck"
    private let updateCacheKey = "SkinPulse.cachedStableRelease"

    init(store: SharedStore = .shared, keychain: KeychainStore = KeychainStore()) {
        self.store = store
        self.keychain = keychain
        state = store.load()
        liquidGlassEnabled = store.appearance.liquidGlassEnabled
        lastUpdateCheck = UserDefaults.standard.object(forKey: updateLastCheckKey) as? Date
        if let data = UserDefaults.standard.data(forKey: updateCacheKey),
           let cached = try? JSONDecoder().decode(GitHubRelease.self, from: data) {
            updateState(with: cached)
        }
    }

    private func updateState(with release: GitHubRelease) {
        let currentRaw = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String
            ?? AppConfiguration.releaseLabel
        guard let current = AppVersion(currentRaw), let latest = AppVersion(release.tagName) else {
            availableUpdate = nil
            updateStatusMessage = GitHubUpdateError.invalidVersion.errorDescription
            updateCheckFailed = true
            return
        }
        availableUpdate = latest > current ? release : nil
        updateStatusMessage = availableUpdate == nil
            ? "У вас актуальная stable-версия."
            : "Доступна версия \(release.tagName)."
        updateCheckFailed = false
    }

    func checkForUpdates(manual: Bool) async {
        guard !isCheckingForUpdates else { return }
        if !manual, let lastUpdateCheck {
            let elapsed = Date().timeIntervalSince(lastUpdateCheck)
            if elapsed >= 0, elapsed < GitHubUpdateChecker.automaticInterval { return }
        }

        isCheckingForUpdates = true
        updateCheckFailed = false
        defer { isCheckingForUpdates = false }
        do {
            let release = try await GitHubUpdateChecker.latestStableRelease()
            updateState(with: release)
            let now = Date()
            lastUpdateCheck = now
            UserDefaults.standard.set(now, forKey: updateLastCheckKey)
            if let data = try? JSONEncoder().encode(release) {
                UserDefaults.standard.set(data, forKey: updateCacheKey)
            }
        } catch {
            updateCheckFailed = true
            updateStatusMessage = (error as? LocalizedError)?.errorDescription ?? error.localizedDescription
        }
    }

    func setLiquidGlassEnabled(_ enabled: Bool) {
        store.setLiquidGlassEnabled(enabled)
        liquidGlassEnabled = enabled
        WidgetCenter.shared.reloadTimelines(ofKind: AppConfiguration.widgetKind)
    }

    func reload() {
        state = store.load()
        WidgetCenter.shared.reloadTimelines(ofKind: AppConfiguration.widgetKind)
    }

    func select(_ id: UUID) {
        store.selectPortfolio(id)
        reload()
    }

    func select(url: URL) {
        guard url.scheme == "skinpulse", url.host == "portfolio" else { return }
        let raw = url.lastPathComponent
        guard let id = UUID(uuidString: raw) else { return }
        select(id)
    }

    func save(portfolio: Portfolio, credential: String?, notificationsEnabled: Bool = true) throws {
        if let credential, !credential.isEmpty {
            try keychain.save(credential, account: portfolio.provider.credentialAccount)
        }
        store.mutate { state in
            if let index = state.portfolios.firstIndex(where: { $0.id == portfolio.id }) {
                state.portfolios[index] = portfolio
            } else {
                state.portfolios.append(portfolio)
            }
            var notificationSettings = state.notificationSettings(for: portfolio.id)
            notificationSettings.isEnabled = notificationsEnabled
            state.notificationStates[portfolio.id.uuidString] = notificationSettings
            if state.selectedPortfolioID == nil { state.selectedPortfolioID = portfolio.id }
        }
        reload()
    }

    func delete(_ portfolio: Portfolio) {
        store.mutate { state in
            state.portfolios.removeAll { $0.id == portfolio.id }
            state.caches.removeValue(forKey: portfolio.id.uuidString)
            state.refreshStarted.removeValue(forKey: portfolio.id.uuidString)
            state.notificationStates.removeValue(forKey: portfolio.id.uuidString)
            if state.selectedPortfolioID == portfolio.id {
                state.selectedPortfolioID = state.portfolios.first?.id
            }
        }
        GrowthNotificationService.shared.removeNotifications(for: portfolio.id)
        reload()
    }

    func saveCredential(_ credential: String, provider: ProviderKind) throws {
        guard !credential.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
        try keychain.save(credential.trimmingCharacters(in: .whitespacesAndNewlines), account: provider.credentialAccount)
        errorMessage = nil
    }

    func deleteCredential(provider: ProviderKind) throws {
        try keychain.delete(account: provider.credentialAccount)
    }

    func hasCredential(provider: ProviderKind) -> Bool {
        keychain.hasCredential(account: provider.credentialAccount)
    }

    func notificationsEnabled(for portfolioID: UUID) -> Bool {
        state.notificationSettings(for: portfolioID).isEnabled
    }

    func setNotificationsEnabled(_ enabled: Bool, for portfolioID: UUID) {
        store.mutate { state in
            var settings = state.notificationSettings(for: portfolioID)
            settings.isEnabled = enabled
            if let percentage = state.cache(for: portfolioID)?.change24H?.percentage {
                settings.wasAboveThreshold = percentage > GrowthNotificationEvaluator.threshold
            }
            state.notificationStates[portfolioID.uuidString] = settings
        }
        reload()
    }

    func refreshNotificationPermission() async {
        let settings = await UNUserNotificationCenter.current().notificationSettings()
        notificationAuthorization = settings.authorizationStatus
    }

    func requestNotificationPermission() async {
        await refreshNotificationPermission()
        guard notificationAuthorization == .notDetermined,
              !UserDefaults.standard.bool(forKey: notificationRequestKey) else { return }
        UserDefaults.standard.set(true, forKey: notificationRequestKey)
        _ = try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])
        await refreshNotificationPermission()
    }

    func openNotificationSettings() {
        guard let url = URL(string: UIApplication.openSettingsURLString) else { return }
        UIApplication.shared.open(url)
    }

    func loadRemotePortfolios(provider: ProviderKind, credential: String?) async throws -> [RemotePortfolioDescriptor] {
        let key: String
        if let credential, !credential.isEmpty {
            key = credential
        } else {
            key = try keychain.read(account: provider.credentialAccount)
        }
        return try await ProviderFactory.make(provider).listPortfolios(apiKey: key)
    }

    func refreshSelected(manual: Bool) async {
        guard let id = state.selectedPortfolio?.id else { return }
        await refresh([id], trigger: manual ? .manual : .appOpen)
    }

    func refreshAll() async {
        await refresh(state.portfolios.map(\.id), trigger: .manual)
    }

    private func refresh(_ ids: [UUID], trigger: RefreshTrigger) async {
        guard !ids.isEmpty, !isRefreshing else { return }
        isRefreshing = true
        errorMessage = nil
        defer { isRefreshing = false }
        for id in ids {
            let outcome = await PortfolioRefreshCoordinator.shared.refresh(portfolioID: id, trigger: trigger)
            if case .failed(let message) = outcome, trigger == .manual { errorMessage = message }
        }
        reload()
    }
}
