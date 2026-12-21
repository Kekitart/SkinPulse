import Foundation

struct AppearanceSettings {
    static let liquidGlassKey = "SkinPulse.liquidGlassEnabled"
    static let chartPeriodKey = "SkinPulse.selectedChartPeriod"
    static let shared = AppearanceSettings()

    let defaults: UserDefaults

    init(suiteName: String = AppConfiguration.appGroupID) {
        self.defaults = UserDefaults(suiteName: suiteName) ?? .standard
    }

    init(defaults: UserDefaults) {
        self.defaults = defaults
    }

    var liquidGlassEnabled: Bool {
        get { defaults.bool(forKey: Self.liquidGlassKey) }
        set {
            defaults.set(newValue, forKey: Self.liquidGlassKey)
            defaults.synchronize()
        }
    }

    var chartPeriod: ChartPeriod {
        get {
            guard let rawValue = defaults.string(forKey: Self.chartPeriodKey) else { return .day }
            return ChartPeriod(rawValue: rawValue) ?? .day
        }
        set {
            defaults.set(newValue.rawValue, forKey: Self.chartPeriodKey)
            defaults.synchronize()
        }
    }
}
