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

    func points(from history: [ValuationPoint], referenceDate: Date) -> [ValuationPoint] {
        let lowerBound = referenceDate.addingTimeInterval(-lookback)
        return history
            .filter { $0.date >= lowerBound && $0.date <= referenceDate }
            .sorted { $0.date < $1.date }
    }
}

struct PortfolioHistoryChart: View {
    let history: [ValuationPoint]
    let referenceDate: Date
    let period: ChartPeriod
    let color: Color
    let height: CGFloat

    init(
        history: [ValuationPoint],
        referenceDate: Date,
        period: ChartPeriod,
        color: Color,
        height: CGFloat = 220
    ) {
        self.history = history
        self.referenceDate = referenceDate
        self.period = period
        self.color = color
        self.height = height
    }

    private var points: [ValuationPoint] {
        period.points(from: history, referenceDate: referenceDate)
    }

    private var yDomain: ClosedRange<Double> {
        let values = points.map { Double($0.valueMinor) / 100 }
        let minimum = values.min() ?? 0
        let maximum = values.max() ?? 1
        let padding = max((maximum - minimum) * 0.12, max(abs(maximum) * 0.002, 0.01))
        return (minimum - padding)...(maximum + padding)
    }

    private var rubleFormat: FloatingPointFormatStyle<Double> {
        .number.precision(.fractionLength(0))
    }

    var body: some View {
        Group {
            if points.count >= 2 {
                Chart(points) { point in
                    AreaMark(
                        x: .value("Дата", point.date),
                        yStart: .value("Нижняя граница", yDomain.lowerBound),
                        yEnd: .value("Стоимость", Double(point.valueMinor) / 100)
                    )
                    .foregroundStyle(LinearGradient(
                        colors: [color.opacity(0.25), color.opacity(0.01)],
                        startPoint: .top,
                        endPoint: .bottom
                    ))
                    .interpolationMethod(.catmullRom)

                    LineMark(
                        x: .value("Дата", point.date),
                        y: .value("Стоимость", Double(point.valueMinor) / 100)
                    )
                    .foregroundStyle(color)
                    .lineStyle(StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round))
                    .interpolationMethod(.catmullRom)
                }
                .chartYScale(domain: yDomain)
                .chartXAxis {
                    AxisMarks(values: .automatic(desiredCount: period == .day ? 4 : 5)) { _ in
                        AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5, dash: [2, 4]))
                            .foregroundStyle(.white.opacity(0.08))
                        AxisValueLabel(format: period.axisFormat)
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                }
                .chartYAxis {
                    AxisMarks(position: .leading, values: .automatic(desiredCount: 3)) { value in
                        AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5, dash: [2, 4]))
                            .foregroundStyle(.white.opacity(0.08))
                        AxisValueLabel {
                            if let amount = value.as(Double.self) {
                                Text("\(amount.formatted(rubleFormat)) ₽")
                            }
                        }
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                    }
                }
                .chartPlotStyle { plot in
                    plot
                        .background(Color.white.opacity(0.015))
                        .clipShape(Rectangle())
                }
            } else {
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
        .frame(maxWidth: .infinity)
        .frame(height: height)
        .clipped()
        .animation(.easeInOut(duration: 0.25), value: period)
    }
}
