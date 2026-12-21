import SwiftUI

struct HeroPortfolioCard: View {
    let portfolio: Portfolio
    let cache: CachedPortfolio?
    let isRefreshing: Bool

    var body: some View {
        let tone = PerformanceTone(cache?.change24H?.percentage)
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
            if let change = cache?.change24H {
                Text(MetricFormatter.absolute(change, currency: cache?.currency ?? portfolio.currency) + " за 24 часа")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            SparklineView(points: cache?.history.suffix(30).map { $0 } ?? [], color: tone.color)
                .frame(height: 76)
            status
        }
        .padding(22)
        .frame(maxWidth: .infinity, minHeight: 310, alignment: .leading)
        .background(PremiumBackground(tone: tone))
        .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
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
        .background(selected ? Color.white.opacity(0.075) : Color.white.opacity(0.035), in: RoundedRectangle(cornerRadius: 18))
    }
}
