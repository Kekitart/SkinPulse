import SwiftUI

enum PerformanceTone: Equatable {
    case positive
    case negative
    case neutral

    init(_ value: Double?) {
        guard let value, value != 0 else { self = .neutral; return }
        self = value > 0 ? .positive : .negative
    }

    var color: Color {
        switch self {
        case .positive: Color(hex: 0x5DE4A8)
        case .negative: Color(hex: 0xFF7185)
        case .neutral: Color(hex: 0x91A0BC)
        }
    }

    var deepColor: Color {
        switch self {
        case .positive: Color(hex: 0x06271F)
        case .negative: Color(hex: 0x2B0B16)
        case .neutral: Color(hex: 0x101827)
        }
    }
}

struct PremiumBackground: View {
    let tone: PerformanceTone

    init(change: Double?) { tone = PerformanceTone(change) }
    init(tone: PerformanceTone) { self.tone = tone }

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [tone.deepColor, Color(hex: 0x080D16)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            Circle()
                .fill(tone.color.opacity(0.17))
                .frame(width: 230, height: 230)
                .blur(radius: 65)
                .offset(x: 100, y: -100)
            Circle()
                .fill(tone.color.opacity(0.08))
                .frame(width: 170, height: 170)
                .blur(radius: 55)
                .offset(x: -120, y: 120)
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .stroke(
                    LinearGradient(
                        colors: [tone.color.opacity(0.35), .white.opacity(0.03)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 0.8
                )
                .padding(0.5)
        }
    }
}

struct MetricBadge: View {
    let title: String
    let change: ChangeValue?
    let compact: Bool

    init(title: String, change: ChangeValue?, compact: Bool = false) {
        self.title = title
        self.change = change
        self.compact = compact
    }

    var body: some View {
        let tone = PerformanceTone(change?.percentage)
        VStack(alignment: .leading, spacing: compact ? 1 : 3) {
            Text(title)
                .font(compact ? .caption2 : .caption)
                .foregroundStyle(.secondary)
            Text(MetricFormatter.percent(change?.percentage))
                .font(compact ? .caption.bold() : .subheadline.bold())
                .foregroundStyle(tone.color)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .accessibilityElement(children: .combine)
    }
}

struct SparklineView: View {
    let points: [ValuationPoint]
    let color: Color

    var body: some View {
        GeometryReader { proxy in
            let sorted = points.sorted { $0.date < $1.date }
            if sorted.count >= 2 {
                let values = sorted.map { Double($0.valueMinor) }
                let minimum = values.min() ?? 0
                let maximum = values.max() ?? 0
                let range = max(maximum - minimum, 1)
                Path { path in
                    for (index, value) in values.enumerated() {
                        let x = proxy.size.width * Double(index) / Double(values.count - 1)
                        let y = proxy.size.height * (1 - (value - minimum) / range)
                        let point = CGPoint(x: x, y: y)
                        if index == 0 { path.move(to: point) } else { path.addLine(to: point) }
                    }
                }
                .stroke(color, style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
                .shadow(color: color.opacity(0.45), radius: 5)
            } else {
                Text("История появится после следующих обновлений")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
            }
        }
    }
}

extension Color {
    init(hex: UInt32) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255,
            opacity: 1
        )
    }
}
