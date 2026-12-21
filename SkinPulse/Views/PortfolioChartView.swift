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

    var body: some View {
        Group {
            if points.count >= 2 {
                Chart(points) { point in
                    AreaMark(
                        x: .value("Дата", point.date),
                        y: .value("Стоимость", Double(point.valueMinor) / 100)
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
                            .foregroundStyle(.secondary)
                    }
                }
                .chartYAxis {
                    AxisMarks(position: .leading, values: .automatic(desiredCount: 3)) { _ in
                        AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5, dash: [2, 4]))
                            .foregroundStyle(.white.opacity(0.08))
                        AxisValueLabel(format: FloatingPointFormatStyle<Double>.number.precision(.fractionLength(0)))
                            .foregroundStyle(.secondary)
                    }
                }
                .chartPlotStyle { plot in
                    plot.background(Color.white.opacity(0.015))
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
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .frame(height: 142)
        .animation(.easeInOut(duration: 0.25), value: period)
    }
}
