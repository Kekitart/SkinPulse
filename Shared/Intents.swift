import AppIntents
import WidgetKit
import Foundation

struct SelectPortfolioIntent: AppIntent {
    static let title: LocalizedStringResource = "Переключить портфель"
    static let description = IntentDescription("Переключает виджет на соседний портфель.")
    static let isDiscoverable = false

    @Parameter(title: "ID портфеля") var portfolioID: String
    @Parameter(title: "Направление") var direction: Int

    init() {
        portfolioID = ""
        direction = 1
    }

    init(portfolioID: String, direction: Int) {
        self.portfolioID = portfolioID
        self.direction = direction
    }

    func perform() async throws -> some IntentResult {
        let state = SharedStore.shared.load()
        let current = UUID(uuidString: portfolioID) ?? state.selectedPortfolio?.id
        if let current {
            _ = SharedStore.shared.selectAdjacentPortfolio(currentID: current, direction: direction)
        }
        WidgetCenter.shared.reloadTimelines(ofKind: AppConfiguration.widgetKind)
        return .result()
    }
}

struct RefreshPortfolioIntent: AppIntent {
    static let title: LocalizedStringResource = "Обновить портфель"
    static let description = IntentDescription("Загружает новые данные провайдера и сохраняет их в App Group.")
    static let isDiscoverable = false

    @Parameter(title: "ID портфеля") var portfolioID: String

    init() { portfolioID = "" }
    init(portfolioID: String) { self.portfolioID = portfolioID }

    func perform() async throws -> some IntentResult {
        let state = SharedStore.shared.load()
        guard let id = UUID(uuidString: portfolioID) ?? state.selectedPortfolio?.id else { return .result() }
        SharedStore.shared.mutate { $0.refreshStarted[id.uuidString] = Date() }
        WidgetCenter.shared.reloadTimelines(ofKind: AppConfiguration.widgetKind)
        _ = await PortfolioRefreshCoordinator.shared.refresh(portfolioID: id, trigger: .manual)
        // WidgetKit also reloads after an interactive intent. This explicit
        // request covers other sizes showing the same selected portfolio.
        WidgetCenter.shared.reloadTimelines(ofKind: AppConfiguration.widgetKind)
        return .result()
    }
}
