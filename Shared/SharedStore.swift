import Foundation

final class SharedStore: @unchecked Sendable {
    static let shared = SharedStore()

    private let defaults: UserDefaults
    private let lock = NSLock()
    private let stateKey = "shared-state-v1"
    private let encoder: JSONEncoder
    private let decoder: JSONDecoder

    init(suiteName: String = AppConfiguration.appGroupID) {
        defaults = UserDefaults(suiteName: suiteName) ?? .standard
        encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
    }

    var appearance: AppearanceSettings {
        AppearanceSettings(defaults: defaults)
    }

    func setLiquidGlassEnabled(_ enabled: Bool) {
        lock.lock()
        defer { lock.unlock() }
        var settings = AppearanceSettings(defaults: defaults)
        settings.liquidGlassEnabled = enabled
    }

    func load() -> SharedState {
        lock.lock()
        defer { lock.unlock() }
        return loadUnlocked()
    }

    @discardableResult
    func mutate<T>(_ body: (inout SharedState) -> T) -> T {
        lock.lock()
        defer { lock.unlock() }
        var state = loadUnlocked()
        let result = body(&state)
        if let data = try? JSONEncoder.withISODate.encode(state) {
            defaults.set(data, forKey: stateKey)
            defaults.synchronize()
        }
        return result
    }

    func replace(_ state: SharedState) {
        mutate { $0 = state }
    }

    func selectPortfolio(_ id: UUID) {
        mutate { state in
            guard state.portfolios.contains(where: { $0.id == id }) else { return }
            state.selectedPortfolioID = id
        }
    }

    func selectAdjacentPortfolio(currentID: UUID, direction: Int) -> UUID? {
        mutate { state in
            let portfolios = state.portfolios.sorted { $0.createdAt < $1.createdAt }
            guard !portfolios.isEmpty else {
                state.selectedPortfolioID = nil
                return nil
            }
            let currentIndex = portfolios.firstIndex { $0.id == currentID }
                ?? portfolios.firstIndex { $0.id == state.selectedPortfolioID }
                ?? 0
            let step = direction < 0 ? -1 : 1
            let nextIndex = (currentIndex + step + portfolios.count) % portfolios.count
            let nextID = portfolios[nextIndex].id
            state.selectedPortfolioID = nextID
            return nextID
        }
    }

    func lockFileURL() -> URL {
        if let container = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: AppConfiguration.appGroupID) {
            return container.appendingPathComponent("refresh.lock")
        }
        return FileManager.default.temporaryDirectory.appendingPathComponent("SkinPulse-refresh.lock")
    }

    private func loadUnlocked() -> SharedState {
        guard let data = defaults.data(forKey: stateKey),
              let state = try? decoder.decode(SharedState.self, from: data)
        else { return SharedState() }
        return state
    }
}

private extension JSONEncoder {
    static var withISODate: JSONEncoder {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        return encoder
    }
}
