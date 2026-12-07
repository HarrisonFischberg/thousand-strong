import SwiftUI

extension Color {
    static let neonCyan = Color(red: 0.20, green: 0.95, blue: 1.00)
    static let neonMagenta = Color(red: 1.00, green: 0.22, blue: 0.75)
    static let neonPurple = Color(red: 0.62, green: 0.30, blue: 1.00)
    static let neonGold = Color(red: 1.00, green: 0.80, blue: 0.25)
    static let neonRed = Color(red: 1.00, green: 0.25, blue: 0.32)
    static let night = Color(red: 0.012, green: 0.01, blue: 0.04)
    static let panel = Color(red: 0.06, green: 0.05, blue: 0.14)
}

extension Font {
    static func neon(_ style: Font.TextStyle, weight: Font.Weight = .heavy) -> Font {
        .system(style, design: .rounded).weight(weight)
    }
}

struct NeonButtonStyle: ButtonStyle {
    var color: Color = .neonCyan
    var filled = false

    func makeBody(configuration: Configuration) -> some View {
        NeonButtonBody(configuration: configuration, color: color, filled: filled)
    }

    private struct NeonButtonBody: View {
        let configuration: Configuration
        let color: Color
        let filled: Bool
        @Environment(\.isEnabled) private var isEnabled

        var body: some View {
            configuration.label
                .font(.neon(.headline))
                .foregroundStyle(filled ? Color.night : color)
                .padding(.horizontal, 20)
                .frame(minHeight: 52)
                .frame(maxWidth: .infinity)
                .background(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(filled ? color : color.opacity(configuration.isPressed ? 0.25 : 0.10))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .stroke(color, lineWidth: 2)
                )
                .shadow(color: color.opacity(0.55), radius: configuration.isPressed ? 4 : 10)
                .scaleEffect(configuration.isPressed ? 0.97 : 1)
                .opacity(isEnabled ? 1 : 0.4)
                .animation(.spring(response: 0.2, dampingFraction: 0.7), value: configuration.isPressed)
        }
    }
}

/// Small round icon button (pause, close, back) with a 44pt hit target.
struct IconButton: View {
    let symbol: String
    let label: String
    var color: Color = .neonCyan
    let action: () -> Void

    var body: some View {
        Button {
            AudioManager.shared.play(.uiTap)
            action()
        } label: {
            Image(systemName: symbol)
                .font(.system(size: 18, weight: .bold))
                .foregroundStyle(color)
                .frame(width: 44, height: 44)
                .background(Circle().fill(Color.panel.opacity(0.85)))
                .overlay(Circle().stroke(color.opacity(0.8), lineWidth: 1.5))
        }
        .accessibilityLabel(label)
    }
}

struct CoinBadge: View {
    let coins: Int
    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: "dollarsign.circle.fill").foregroundStyle(Color.neonGold)
            Text("\(coins)").font(.neon(.headline)).monospacedDigit().foregroundStyle(.white)
        }
        .padding(.horizontal, 12)
        .frame(minHeight: 36)
        .background(Capsule().fill(Color.panel.opacity(0.9)))
        .overlay(Capsule().stroke(Color.neonGold.opacity(0.7), lineWidth: 1.5))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(coins) coins")
    }
}

struct GlowTitle: View {
    let text: String
    var color: Color = .neonCyan
    var size: CGFloat = 34
    var style: Font.TextStyle = .largeTitle

    var body: some View {
        Text(text)
            .font(.custom("AvenirNext-HeavyItalic", size: size, relativeTo: style))
            .lineLimit(1)
            .foregroundStyle(.white)
            .shadow(color: color, radius: 2)
            .shadow(color: color, radius: 10)
            .shadow(color: color.opacity(0.6), radius: 24)
            .multilineTextAlignment(.center)
            .minimumScaleFactor(0.5)
    }
}

/// Animated synthwave grid and stars, drawn with Canvas. Static under Reduce Motion.
struct NeonBackdrop: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        TimelineView(.animation(paused: reduceMotion)) { context in
            Canvas { ctx, size in
                let t = reduceMotion ? 0 : context.date.timeIntervalSinceReferenceDate
                draw(ctx: ctx, size: size, time: t)
            }
        }
        .background(Color.night)
        .ignoresSafeArea()
        .accessibilityHidden(true)
    }

    private func draw(ctx: GraphicsContext, size: CGSize, time: Double) {
        let horizon = size.height * 0.52
        for i in 0..<60 {
            let x = CGFloat((i * 73) % 997) / 997 * size.width
            let baseY = CGFloat((i * 151) % 991) / 991 * horizon
            let twinkle = 0.4 + 0.6 * abs(sin(time * 1.5 + Double(i)))
            let r: CGFloat = i % 9 == 0 ? 2 : 1.2
            ctx.fill(Path(ellipseIn: CGRect(x: x, y: baseY, width: r, height: r)),
                     with: .color(.white.opacity(twinkle * 0.8)))
        }
        let sun = CGRect(x: size.width / 2 - 90, y: horizon - 120, width: 180, height: 180)
        ctx.fill(Path(ellipseIn: sun), with: .linearGradient(
            Gradient(colors: [.neonGold, .neonMagenta]), startPoint: CGPoint(x: 0, y: sun.minY), endPoint: CGPoint(x: 0, y: horizon)))
        ctx.fill(Path(CGRect(x: 0, y: horizon, width: size.width, height: size.height - horizon)), with: .color(.night))
        ctx.fill(Path(CGRect(x: 0, y: horizon - 2, width: size.width, height: 3)), with: .color(.neonMagenta))

        let scroll = time.truncatingRemainder(dividingBy: 1.0)
        for i in 0..<14 {
            let s = (Double(i) + scroll) / 14
            let y = horizon + CGFloat(pow(s, 2.2)) * (size.height - horizon)
            var p = Path(); p.move(to: CGPoint(x: 0, y: y)); p.addLine(to: CGPoint(x: size.width, y: y))
            ctx.stroke(p, with: .color(.neonPurple.opacity(0.25 + 0.5 * s)), lineWidth: 1.2)
        }
        for i in -8...8 {
            var p = Path()
            p.move(to: CGPoint(x: size.width / 2 + CGFloat(i) * 14, y: horizon))
            p.addLine(to: CGPoint(x: size.width / 2 + CGFloat(i) * 120, y: size.height))
            ctx.stroke(p, with: .color(.neonCyan.opacity(0.35)), lineWidth: 1.2)
        }
    }
}

struct ToastData: Equatable {
    let id = UUID()
    let message: String
    let actionTitle: String?
    static func == (a: ToastData, b: ToastData) -> Bool { a.id == b.id }
}
