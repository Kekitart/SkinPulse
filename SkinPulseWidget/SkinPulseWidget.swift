import WidgetKit
import SwiftUI

struct PortfolioWidgetEntry: TimelineEntry {
    let date: Date
    let portfolio: Portfolio?
    let cache: CachedPortfolio?
    let isRefreshing: Bool

    static let empty = PortfolioWidgetEntry(date: Date(), portfolio: nil, cache: nil, isRefreshing: false)
}

struct PortfolioTimelineProvider: TimelineProvider {
    typealias Entry = PortfolioWidgetEntry

    func placeholder(in context: Context) -> Entry { .empty }

    func getSnapshot(in context: Context, completion: @escaping (Entry) -> Void) {
        completion(currentEntry())
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<Entry>) -> Void) {
        Task {
            let state = SharedStore.shared.load()
            if let selected = state.selectedPortfolio {
                _ = await PortfolioRefreshCoordinator.shared.refresh(portfolioID: selected.id, trigger: .automatic)
            }
            let entry = currentEntry()
            let next = Date().addingTimeInterval(AppConfiguration.automaticRefreshInterval)
            completion(Timeline(entries: [entry], policy: .after(next)))
        }
    }

    private func currentEntry() -> Entry {
        let state = SharedStore.shared.load()
        guard let portfolio = state.selectedPortfolio else { return PortfolioWidgetEntry(date: Date(), portfolio: nil, cache: nil, isRefreshing: false) }
        return PortfolioWidgetEntry(
            date: Date(),
            portfolio: portfolio,
            cache: state.cache(for: portfolio.id),
            isRefreshing: state.isRefreshing(portfolio.id)
        )
    }
}

@main
struct SkinPulseWidgetBundle: WidgetBundle {
    var body: some Widget {
        SkinPulsePortfolioWidget()
    }
}

struct SkinPulsePortfolioWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: AppConfiguration.widgetKind, provider: PortfolioTimelineProvider()) { entry in
            PortfolioWidgetEntryView(entry: entry)
                .containerBackground(for: .widget) {
                    PremiumBackground(change: entry.cache?.change24H?.percentage)
                }
                .widgetURL(entry.portfolio.map { URL(string: "skinpulse://portfolio/\($0.id.uuidString)") } ?? URL(string: "skinpulse://portfolio")!)
        }
        .configurationDisplayName("CS2 Portfolio")
        .description("Стоимость портфеля, 24H/7D, переключение и ручное обновление.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
    }
}
