import SwiftUI
import WidgetKit

struct HeroPortfolioCard: View {
    @Environment(\.skinPulseLiquidGlass) private var liquidGlassEnabled
    let portfolio: Portfolio
    let cache: CachedPortfolio?
    let isRefreshing: Bool
    @AppStorage(AppearanceSettings.chartPeriodKey, store: AppearanceSettings.shared.defaults) private var chartPeriod: ChartPeriod = .day

    var body: some View {
        let tone = PerformanceTone(cache?.change24H?.percentage)
        let chartChange = chartPeriod == .day ? cache?.change24H : cache?.change7D
        let history = cache?.history ?? []
        let referenceDate = cache?.priceObservedAt
            ?? cache?.lastSuccessfulUpdate
            ?? history.map(\.date).max()
            ?? Date()
        VStack(alignment: .leading, spacing: 18) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(portfolio.name.uppercased())
                        .font(.caption.bold())
                        .tracking(1.1)
                        .foregroundStyle(.secondary)
                    Text(portfolio.provider.displayName)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                if isRefreshing {
                    ProgressView().controlSize(.small)
                    Text("Обновление…").font(.caption).foregroundStyle(.secondary)
                } else if cache?.isStale() == true {
                    Label("Устарело", systemImage: "exclamationmark.triangle.fill")
                        .font(.caption)
                        .foregroundStyle(.orange)
                }
            }
            Text(MoneyFormatter.string(minor: cache?.valueMinor, currency: cache?.currency ?? portfolio.currency))
                .font(.system(size: 42, weight: .bold, design: .rounded))
                .minimumScaleFactor(0.55)
                .lineLimit(1)
            HStack(spacing: 26) {
                MetricBadge(title: "24 ЧАСА", change: cache?.change24H)
                MetricBadge(title: "7 ДНЕЙ", change: cache?.change7D)
                Spacer()
            }
            if let change = chartChange {
                Text(MetricFormatter.absolute(change, currency: cache?.currency ?? portfolio.currency) + (chartPeriod == .day ? " за 24 часа" : " за 7 дней"))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Picker("Период графика", selection: $chartPeriod) {
                ForEach(ChartPeriod.allCases) { period in
                    Text(period.shortTitle).tag(period)
                }
            }
            .pickerStyle(.segmented)
            .accessibilityLabel("Период графика стоимости")
            PortfolioHistoryChart(
                history: history,
                referenceDate: referenceDate,
                period: chartPeriod,
                color: PerformanceTone(chartChange?.percentage).color,
                interactive: true
            )
            .id(portfolio.id)
            status
        }
        .padding(22)
        .frame(maxWidth: .infinity, minHeight: 390, alignment: .leading)
        .background(PremiumBackground(tone: tone, liquidGlassEnabled: liquidGlassEnabled))
        .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
        .onChange(of: chartPeriod) { _, _ in
            WidgetCenter.shared.reloadTimelines(ofKind: AppConfiguration.widgetKind)
        }
    }

    @ViewBuilder
    private var status: some View {
        if let error = cache?.lastError {
            Label(error, systemImage: "exclamationmark.circle.fill")
                .font(.caption)
                .foregroundStyle(.orange)
                .lineLimit(3)
        } else if let updated = cache?.lastSuccessfulUpdate {
            Label("Обновлено \(updated.formatted(date: .omitted, time: .shortened))", systemImage: "checkmark.circle")
                .font(.caption)
                .foregroundStyle(.secondary)
        } else {
            Label("Данные ещё не загружены", systemImage: "icloud.and.arrow.down")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }
}

struct PortfolioRow: View {
    let portfolio: Portfolio
    let cache: CachedPortfolio?
    let selected: Bool

    var body: some View {
        HStack(spacing: 12) {
            Circle()
                .fill(PerformanceTone(cache?.change24H?.percentage).color)
                .frame(width: 8, height: 8)
                .shadow(color: PerformanceTone(cache?.change24H?.percentage).color, radius: 5)
            VStack(alignment: .leading, spacing: 3) {
                Text(portfolio.name).font(.headline)
                Text(portfolio.provider.displayName).font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 3) {
                Text(MoneyFormatter.string(minor: cache?.valueMinor, currency: cache?.currency ?? portfolio.currency))
                    .font(.subheadline.bold())
                if let error = cache?.lastError, cache?.valueMinor != nil {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .font(.caption2)
                        .foregroundStyle(.orange)
                        .accessibilityLabel(error)
                }
            }
            if selected { Image(systemName: "checkmark.circle.fill").foregroundStyle(.green) }
        }
        .padding()
        .skinPulseGlassCard(cornerRadius: 18, baseOpacity: selected ? 0.075 : 0.035)
    }
}
