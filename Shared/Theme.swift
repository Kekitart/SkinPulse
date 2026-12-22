import SwiftUI

private struct SkinPulseLiquidGlassKey: EnvironmentKey {
    static let defaultValue = false
}

extension EnvironmentValues {
    var skinPulseLiquidGlass: Bool {
        get { self[SkinPulseLiquidGlassKey.self] }
        set { self[SkinPulseLiquidGlassKey.self] = newValue }
    }
}

struct SkinPulseSceneBackground: View {
    @Environment(\.skinPulseLiquidGlass) private var liquidGlassEnabled

    var body: some View {
        ZStack {
            Color(hex: 0x080D16)
            if liquidGlassEnabled {
                Circle()
                    .fill(Color(hex: 0x285D75).opacity(0.24))
                    .frame(width: 320, height: 320)
                    .blur(radius: 80)
                    .offset(x: 130, y: -260)
                Circle()
                    .fill(Color(hex: 0x5DE4A8).opacity(0.08))
                    .frame(width: 260, height: 260)
                    .blur(radius: 75)
                    .offset(x: -150, y: 280)
            }
        }
        .ignoresSafeArea()
    }
}

struct SkinPulseGlassCard: ViewModifier {
    @Environment(\.skinPulseLiquidGlass) private var liquidGlassEnabled
    let cornerRadius: CGFloat
    let baseOpacity: Double

    @ViewBuilder
    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        if liquidGlassEnabled {
            if #available(iOS 26.0, *) {
                content
                    .glassEffect(
                        .regular.tint(Color(hex: 0x101C2C).opacity(0.42)),
                        in: shape
                    )
                    .overlay(shape.stroke(.white.opacity(0.20), lineWidth: 0.7))
            } else {
                content
                    .background(.ultraThinMaterial, in: shape)
                    .overlay(shape.stroke(.white.opacity(0.16), lineWidth: 0.7))
            }
        } else {
            content.background(Color.white.opacity(baseOpacity), in: shape)
        }
    }
}

struct SkinPulseNativeGlass: ViewModifier {
    let enabled: Bool
    let cornerRadius: CGFloat

    @ViewBuilder
    func body(content: Content) -> some View {
        if #available(iOS 26.0, *), enabled {
            content.glassEffect(
                .regular,
                in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
            )
        } else {
            content
        }
    }
}

struct SkinPulseFormRowBackground: View {
    @Environment(\.skinPulseLiquidGlass) private var liquidGlassEnabled

    var body: some View {
        if liquidGlassEnabled {
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(.ultraThinMaterial)
                .padding(2)
        } else {
            Color.white.opacity(0.025)
        }
    }
}

extension View {
    func skinPulseGlassCard(cornerRadius: CGFloat = 18, baseOpacity: Double = 0.035) -> some View {
        modifier(SkinPulseGlassCard(cornerRadius: cornerRadius, baseOpacity: baseOpacity))
    }

    func skinPulseNativeGlass(enabled: Bool, cornerRadius: CGFloat = 28) -> some View {
        modifier(SkinPulseNativeGlass(enabled: enabled, cornerRadius: cornerRadius))
    }
}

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
    let liquidGlassEnabled: Bool

    init(change: Double?, liquidGlassEnabled: Bool = false) {
        tone = PerformanceTone(change)
        self.liquidGlassEnabled = liquidGlassEnabled
    }
    init(tone: PerformanceTone, liquidGlassEnabled: Bool = false) {
        self.tone = tone
        self.liquidGlassEnabled = liquidGlassEnabled
    }

    var body: some View {
        ZStack {
            LinearGradient(
                colors: liquidGlassEnabled
                    ? [tone.deepColor.opacity(0.78), Color(hex: 0x080D16).opacity(0.76)]
                    : [tone.deepColor, Color(hex: 0x080D16)],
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
            if liquidGlassEnabled {
                RoundedRectangle(cornerRadius: 28, style: .continuous)
                    .fill(.ultraThinMaterial)
                    .opacity(0.28)
            }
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
