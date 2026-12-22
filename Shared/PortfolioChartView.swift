import SwiftUI
import Charts

enum ChartPeriod: String, CaseIterable, Identifiable, Sendable {
    case day
    case week

    var id: String { rawValue }
    var shortTitle: String { self == .day ? "24H" : "7D" }
    var lookback: TimeInterval { self == .day ? 24 * 60 * 60 : 7 * 24 * 60 * 60 }
    var axisFormat: Date.FormatStyle {
        self == .day ? .dateTime.hour().minute() : .dateTime.day().month()
    }
    var selectionDateFormat: Date.FormatStyle {
        self == .day ? .dateTime.hour().minute() : .dateTime.day().month().hour().minute()
    }

    func points(from history: [ValuationPoint], referenceDate: Date) -> [ValuationPoint] {
        let lowerBound = referenceDate.addingTimeInterval(-lookback)
        return history
            .filter { $0.date >= lowerBound && $0.date <= referenceDate }
            .sorted { $0.date < $1.date }
    }
}

enum ChartSelection {
    static func nearestPoint(to date: Date, in points: [ValuationPoint]) -> ValuationPoint? {
        points.min { first, second in
            abs(first.date.timeIntervalSince(date)) < abs(second.date.timeIntervalSince(date))
        }
    }
}

private struct PortfolioChartPoint: Identifiable, Hashable {
    let id: String
    let date: Date
    let amount: Double

    init(_ point: ValuationPoint) {
        id = point.id
        date = point.date
        amount = Double(point.valueMinor) / 100
    }
}

struct PortfolioHistoryChart: View {
    let history: [ValuationPoint]
    let referenceDate: Date
    let period: ChartPeriod
    let color: Color
    let height: CGFloat
    let interactive: Bool

    @State private var selectedPoint: PortfolioChartPoint?

    init(
        history: [ValuationPoint],
        referenceDate: Date,
        period: ChartPeriod,
        color: Color,
        height: CGFloat = 220,
        interactive: Bool = false
    ) {
        self.history = history
        self.referenceDate = referenceDate
        self.period = period
        self.color = color
        self.height = height
        self.interactive = interactive
    }

    private var points: [ValuationPoint] {
        period.points(from: history, referenceDate: referenceDate)
    }

    private var chartPoints: [PortfolioChartPoint] {
        points.map(PortfolioChartPoint.init)
    }

    private var selection: PortfolioChartPoint? {
        guard interactive, let selectedPoint,
              chartPoints.contains(where: { $0.id == selectedPoint.id }) else { return nil }
        return selectedPoint
    }

    private var yDomain: ClosedRange<Double> {
        let values = chartPoints.map(\.amount)
        let minimum = values.min() ?? 0
        let maximum = values.max() ?? 1
        let padding = max((maximum - minimum) * 0.12, max(abs(maximum) * 0.002, 0.01))
        return (minimum - padding)...(maximum + padding)
    }

    private var rubleFormat: FloatingPointFormatStyle<Double> {
        .number.precision(.fractionLength(0))
    }

    private var selectedRubleFormat: FloatingPointFormatStyle<Double> {
        .number.precision(.fractionLength(2))
    }

    private func selectedRubleValue(for point: PortfolioChartPoint) -> String {
        point.amount.formatted(selectedRubleFormat) + " ₽"
    }

    var body: some View {
        Group {
            if chartPoints.count >= 2 {
                populatedChart
            } else {
                emptyState
            }
        }
        .frame(maxWidth: .infinity)
        .frame(height: height)
        .clipped()
        .animation(.easeInOut(duration: 0.25), value: period)
        .onChange(of: period) { _, _ in selectedPoint = nil }
    }

    private var populatedChart: some View {
        Chart {
            ForEach(chartPoints) { point in
                baseMarks(for: point)
            }
            if let selection {
                selectionMarks(for: selection)
            }
        }
        .chartYScale(domain: yDomain)
        .chartXAxis {
            xAxisContent(selection: selection)
        }
        .chartYAxis {
            yAxisContent(selection: selection)
        }
        .chartPlotStyle { plot in
            plot
                .background(Color.white.opacity(0.015))
                .clipShape(Rectangle())
        }
        .chartOverlay { proxy in
            interactionOverlay(proxy: proxy)
        }
        .accessibilityLabel(interactive ? "Интерактивный график. Коснитесь или проведите пальцем для выбора точки." : "График стоимости")
    }

    @ChartContentBuilder
    private func baseMarks(for point: PortfolioChartPoint) -> some ChartContent {
        AreaMark(
            x: .value("Дата", point.date),
            yStart: .value("Нижняя граница", yDomain.lowerBound),
            yEnd: .value("Стоимость", point.amount)
        )
        .foregroundStyle(LinearGradient(
            colors: [color.opacity(0.25), color.opacity(0.01)],
            startPoint: .top,
            endPoint: .bottom
        ))
        .interpolationMethod(.catmullRom)

        LineMark(
            x: .value("Дата", point.date),
            y: .value("Стоимость", point.amount)
        )
        .foregroundStyle(color)
        .lineStyle(StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round))
        .interpolationMethod(.catmullRom)
    }

    @ChartContentBuilder
    private func selectionMarks(for point: PortfolioChartPoint) -> some ChartContent {
        RuleMark(x: .value("Выбранное время", point.date))
            .foregroundStyle(.blue.opacity(0.85))
            .lineStyle(StrokeStyle(lineWidth: 1.2, dash: [4, 3]))
        PointMark(
            x: .value("Выбранное время", point.date),
            y: .value("Выбранная стоимость", point.amount)
        )
        .symbolSize(130)
        .foregroundStyle(.white)
    }

    @AxisContentBuilder
    private func xAxisContent(selection: PortfolioChartPoint?) -> some AxisContent {
        AxisMarks(values: .automatic(desiredCount: period == .day ? 4 : 5)) { _ in
            AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5, dash: [2, 4]))
                .foregroundStyle(.white.opacity(0.08))
            AxisValueLabel(format: period.axisFormat)
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
        if let selection {
            AxisMarks(values: [selection.date]) { _ in
                AxisValueLabel {
                    Text(selection.date, format: period.selectionDateFormat)
                        .font(.caption2.bold())
                        .padding(.horizontal, 6)
                        .padding(.vertical, 3)
                        .background(.blue.opacity(0.82), in: Capsule())
                }
            }
        }
    }

    @AxisContentBuilder
    private func yAxisContent(selection: PortfolioChartPoint?) -> some AxisContent {
        AxisMarks(position: .leading, values: .automatic(desiredCount: 3)) { value in
            AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5, dash: [2, 4]))
                .foregroundStyle(.white.opacity(0.08))
            AxisValueLabel {
                if let amount = value.as(Double.self) {
                    Text(amount.formatted(rubleFormat) + " ₽")
                }
            }
            .font(.caption2)
            .foregroundStyle(.secondary)
        }
        if let selection {
            AxisMarks(position: .leading, values: [selection.amount]) { _ in
                AxisValueLabel {
                    Text(selectedRubleValue(for: selection))
                        .font(.caption2.bold())
                        .padding(.horizontal, 6)
                        .padding(.vertical, 3)
                        .background(.blue.opacity(0.82), in: Capsule())
                }
            }
        }
    }

    @ViewBuilder
    private func interactionOverlay(proxy: ChartProxy) -> some View {
        if interactive {
            GeometryReader { geometry in
                Rectangle()
                    .fill(.clear)
                    .contentShape(Rectangle())
                    .gesture(
                        DragGesture(minimumDistance: 0)
                            .onChanged { gesture in
                                updateSelection(at: gesture.location, geometry: geometry, proxy: proxy)
                            }
                    )
            }
        }
    }

    private func updateSelection(at location: CGPoint, geometry: GeometryProxy, proxy: ChartProxy) {
        guard let plotAnchor = proxy.plotFrame else { return }
        let plotFrame = geometry[plotAnchor]
        let x = location.x - plotFrame.origin.x
        guard x >= 0, x <= plotFrame.width,
              let date: Date = proxy.value(atX: x),
              let nearest = ChartSelection.nearestPoint(to: date, in: points) else { return }
        selectedPoint = PortfolioChartPoint(nearest)
    }

    private var emptyState: some View {
        VStack(spacing: 7) {
            Image(systemName: "chart.xyaxis.line")
                .font(.title3)
                .foregroundStyle(.secondary)
            Text("Для графика \(period.shortTitle) нужно минимум два реальных наблюдения")
                .font(.caption)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .lineLimit(2)
                .minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
