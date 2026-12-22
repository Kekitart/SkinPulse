import SwiftUI
import WidgetKit

struct PortfolioWidgetEntryView: View {
    @Environment(\.widgetFamily) private var family
    let entry: PortfolioWidgetEntry

    var body: some View {
        if let portfolio = entry.portfolio {
            Group {
                switch family {
                case .systemSmall: SmallWidget(portfolio: portfolio, cache: entry.cache, refreshing: entry.isRefreshing)
                case .systemLarge: LargeWidget(portfolio: portfolio, cache: entry.cache, refreshing: entry.isRefreshing)
                default: MediumWidget(portfolio: portfolio, cache: entry.cache, refreshing: entry.isRefreshing)
                }
            }
            .foregroundStyle(.white)
        } else {
            ContentUnavailableView {
                Label("Нет портфелей", systemImage: "tray")
            } description: {
                Text("Откройте SkinPulse и подключите Pricempire или CSFolder.")
            }
        }
    }
}

private struct SmallWidget: View {
    let portfolio: Portfolio
    let cache: CachedPortfolio?
    let refreshing: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            WidgetHeader(portfolio: portfolio, refreshing: refreshing, compact: true)
            Spacer(minLength: 0)
            Text(MoneyFormatter.compact(minor: cache?.valueMinor, currency: cache?.currency ?? portfolio.currency))
                .font(.system(size: 26, weight: .bold, design: .rounded))
                .lineLimit(1)
                .minimumScaleFactor(0.55)
            MetricBadge(title: "24H", change: cache?.change24H, compact: true)
            UpdateFooter(cache: cache, compact: true)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }
}

private struct MediumWidget: View {
    let portfolio: Portfolio
    let cache: CachedPortfolio?
    let refreshing: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            WidgetHeader(portfolio: portfolio, refreshing: refreshing, compact: false)
            Text(MoneyFormatter.compact(minor: cache?.valueMinor, currency: cache?.currency ?? portfolio.currency))
                .font(.system(size: 33, weight: .bold, design: .rounded))
                .lineLimit(1)
                .minimumScaleFactor(0.55)
            HStack(spacing: 24) {
                MetricBadge(title: "24H", change: cache?.change24H, compact: true)
                MetricBadge(title: "7D", change: cache?.change7D, compact: true)
                Spacer()
            }
            HStack {
                UpdateFooter(cache: cache, compact: true)
                Spacer()
                PortfolioNavigation(portfolio: portfolio)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }
}

private struct LargeWidget: View {
    @AppStorage(AppearanceSettings.chartPeriodKey, store: AppearanceSettings.shared.defaults) private var chartPeriod: ChartPeriod = .day
    let portfolio: Portfolio
    let cache: CachedPortfolio?
    let refreshing: Bool

    private var history: [ValuationPoint] { cache?.history ?? [] }
    private var referenceDate: Date {
        cache?.priceObservedAt
            ?? cache?.lastSuccessfulUpdate
            ?? history.map(\.date).max()
            ?? Date()
    }
    private var chartChange: ChangeValue? {
        chartPeriod == .day ? cache?.change24H : cache?.change7D
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            WidgetHeader(portfolio: portfolio, refreshing: refreshing, compact: false)
            Text(MoneyFormatter.compact(minor: cache?.valueMinor, currency: cache?.currency ?? portfolio.currency))
                .font(.system(size: 36, weight: .bold, design: .rounded))
                .lineLimit(1)
                .minimumScaleFactor(0.5)
            HStack(spacing: 28) {
                MetricBadge(title: "24 ЧАСА", change: cache?.change24H)
                MetricBadge(title: "7 ДНЕЙ", change: cache?.change7D)
                Spacer()
            }
            if let holdings = cache?.holdings, !holdings.isEmpty {
                VStack(spacing: 3) {
                    ForEach(Array(holdings.prefix(3))) { holding in
                        HStack(spacing: 8) {
                            Text(holding.marketHashName)
                                .font(.caption2)
                                .lineLimit(1)
                            Spacer(minLength: 4)
                            Text("×\(holding.quantity)")
                                .font(.caption2.bold())
                                .foregroundStyle(.secondary)
                        }
                    }
                }
            }
            PortfolioHistoryChart(
                history: history,
                referenceDate: referenceDate,
                period: chartPeriod,
                color: PerformanceTone(chartChange?.percentage).color,
                height: 112
            )
            .id(portfolio.id)
            .padding(.top, 4)
            .accessibilityLabel("График стоимости за \(chartPeriod.shortTitle)")
            Spacer(minLength: 0)
            HStack {
                UpdateFooter(cache: cache, compact: false)
                Spacer()
                PortfolioNavigation(portfolio: portfolio)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }
}

private struct WidgetHeader: View {
    @Environment(\.skinPulseLiquidGlass) private var liquidGlassEnabled
    let portfolio: Portfolio
    let refreshing: Bool
    let compact: Bool

    var body: some View {
        HStack(spacing: 6) {
            VStack(alignment: .leading, spacing: 1) {
                Text(portfolio.name.uppercased())
                    .font(compact ? .caption2.bold() : .caption.bold())
                    .tracking(0.6)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                if !compact {
                    Text(portfolio.provider.displayName)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }
            Spacer(minLength: 2)
            Button(intent: RefreshPortfolioIntent(portfolioID: portfolio.id.uuidString)) {
                ZStack {
                    if refreshing {
                        ProgressView().controlSize(.mini)
                    } else {
                        Image(systemName: "arrow.clockwise")
                            .font(.caption.bold())
                            .foregroundStyle(.white)
                    }
                }
                .frame(width: 30, height: 30)
                .background(.white.opacity(liquidGlassEnabled ? 0.16 : 0.08), in: Circle())
                .overlay(Circle().stroke(.white.opacity(liquidGlassEnabled ? 0.32 : 0.12), lineWidth: 0.7))
            }
            .buttonStyle(.plain)
            .disabled(refreshing)
            .accessibilityLabel("Обновить \(portfolio.name)")
        }
    }
}

private struct PortfolioNavigation: View {
    let portfolio: Portfolio

    var body: some View {
        HStack(spacing: 6) {
            NavigationButton(systemImage: "chevron.left", direction: -1, portfolio: portfolio)
            NavigationButton(systemImage: "chevron.right", direction: 1, portfolio: portfolio)
        }
    }
}

private struct NavigationButton: View {
    @Environment(\.skinPulseLiquidGlass) private var liquidGlassEnabled
    let systemImage: String
    let direction: Int
    let portfolio: Portfolio

    var body: some View {
        Button(intent: SelectPortfolioIntent(portfolioID: portfolio.id.uuidString, direction: direction)) {
            Image(systemName: systemImage)
                .font(.caption.bold())
                .foregroundStyle(.white)
                .frame(width: 29, height: 27)
                .background(.white.opacity(liquidGlassEnabled ? 0.15 : 0.07), in: RoundedRectangle(cornerRadius: 9))
                .overlay(RoundedRectangle(cornerRadius: 9).stroke(.white.opacity(liquidGlassEnabled ? 0.28 : 0.10), lineWidth: 0.6))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(direction < 0 ? "Предыдущий портфель" : "Следующий портфель")
    }
}

private struct UpdateFooter: View {
    let cache: CachedPortfolio?
    let compact: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 4) {
                if cache?.lastError != nil {
                    Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.orange)
                } else if cache?.isStale() == true {
                    Image(systemName: "clock.badge.exclamationmark.fill").foregroundStyle(.orange)
                }
                Text(title)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
            }
            if !compact, let error = cache?.lastError {
                Text(error).font(.caption2).foregroundStyle(.orange).lineLimit(2)
            }
        }
        .font(compact ? .caption2 : .caption)
        .foregroundStyle(.secondary)
        .accessibilityElement(children: .combine)
    }

    private var title: String {
        if cache?.valueMinor == nil, cache?.lastError != nil { return "Ошибка загрузки" }
        guard let updated = cache?.lastSuccessfulUpdate else { return "Нет данных" }
        let prefix = cache?.isStale() == true ? "Устарело · " : ""
        return prefix + "Обновлено " + updated.formatted(date: .omitted, time: .shortened)
    }
}
