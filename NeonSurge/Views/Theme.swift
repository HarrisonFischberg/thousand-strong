import SwiftUI

extension Color {
    static let neonCyan = Color(red: 0.20, green: 0.95, blue: 1.00)
    static let neonMagenta = Color(red: 1.00, green: 0.22, blue: 0.75)
    static let neonPurple = Color(red: 0.62, green: 0.30, blue: 1.00)
    static let neonGold = Color(red: 1.00, green: 0.80, blue: 0.25)
    static let neonRed = Color(red: 1.00, green: 0.25, blue: 0.32)
    /// Screen background behind lists (shop, settings).
    static var night: Color { UITheme.neon ? Color(red: 0.012, green: 0.01, blue: 0.04) : Color(red: 0.10, green: 0.30, blue: 0.72) }
    static var panel: Color { UITheme.neon ? Color(red: 0.06, green: 0.05, blue: 0.14) : Color(red: 0.09, green: 0.17, blue: 0.42) }
    static var panelEdge: Color { UITheme.neon ? Color.neonPurple.opacity(0.4) : Color.white.opacity(0.85) }
    /// Dark navy outline used by the toy-box theme's text and buttons.
    static let ink = Color(red: 0.05, green: 0.08, blue: 0.22)
}

extension Color {
    /// Linear blend toward another color (Color.mix needs iOS 18).
    func blend(_ other: Color, _ t: Double) -> Color {
        var a = (r: CGFloat(0), g: CGFloat(0), b: CGFloat(0), o: CGFloat(0)), b = a
        UIColor(self).getRed(&a.r, green: &a.g, blue: &a.b, alpha: &a.o)
        UIColor(other).getRed(&b.r, green: &b.g, blue: &b.b, alpha: &b.o)
        let t = CGFloat(t)
        return Color(red: a.r + (b.r - a.r) * t, green: a.g + (b.g - a.g) * t, blue: a.b + (b.b - a.b) * t, opacity: a.o)
    }
}

/// The menus follow the art set: the toy-box 3D look by default, the synthwave set with `-neon`.
enum UITheme {
    static let neon = LaunchOptions.current.neon

    /// Saturated button colors standing in for the neon accents in the toy-box theme.
    static func glossy(_ c: Color) -> Color {
        switch c {
        case .neonCyan: Color(red: 0.36, green: 0.82, blue: 0.16)
        case .neonMagenta: Color(red: 0.16, green: 0.56, blue: 1.0)
        case .neonGold: Color(red: 1.0, green: 0.68, blue: 0.08)
        case .neonPurple: Color(red: 0.56, green: 0.32, blue: 0.95)
        case .neonRed: Color(red: 0.92, green: 0.20, blue: 0.20)
        default: c
        }
    }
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
            if UITheme.neon { neonBody } else { GlossyBody(configuration: configuration, color: UITheme.glossy(color), big: filled) }
        }

        private var neonBody: some View {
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

/// Toy-box button: saturated gradient slab with a darker lip underneath, a gloss highlight
/// and a navy outline. The slab sinks onto its lip when pressed.
private struct GlossyBody: View {
    let configuration: ButtonStyleConfiguration
    let color: Color
    let big: Bool
    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        let pressed = configuration.isPressed
        let lip: CGFloat = pressed ? 1 : 5
        let shape = RoundedRectangle(cornerRadius: 16, style: .continuous)
        configuration.label
            .font(.system(big ? .title3 : .headline, design: .rounded).weight(.black))
            .foregroundStyle(.white)
            .shadow(color: Color.ink.opacity(0.8), radius: 0, x: 0, y: 2)
            .padding(.horizontal, 20)
            .frame(minHeight: big ? 60 : 52)
            .frame(maxWidth: .infinity)
            .background(
                ZStack {
                    shape.fill(LinearGradient(colors: [color.blend(.white, 0.35), color], startPoint: .top, endPoint: .bottom))
                    shape.inset(by: 5).fill(.white.opacity(0.28))
                        .frame(maxHeight: .infinity, alignment: .top)
                        .mask(VStack(spacing: 0) { Rectangle(); Color.clear })
                }
            )
            .overlay(shape.stroke(Color.ink, lineWidth: 3))
            .background(shape.fill(color.blend(.black, 0.4)).overlay(shape.stroke(Color.ink, lineWidth: 3)).offset(y: lip))
            .offset(y: pressed ? 4 : 0)
            .padding(.bottom, 5)
            .opacity(isEnabled ? 1 : 0.45)
            .animation(.spring(response: 0.18, dampingFraction: 0.7), value: pressed)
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
            if UITheme.neon {
                Image(systemName: symbol)
                    .font(.system(size: 18, weight: .bold))
                    .foregroundStyle(color)
                    .frame(width: 44, height: 44)
                    .background(Circle().fill(Color.panel.opacity(0.85)))
                    .overlay(Circle().stroke(color.opacity(0.8), lineWidth: 1.5))
            } else {
                let c = UITheme.glossy(color)
                Image(systemName: symbol)
                    .font(.system(size: 19, weight: .black))
                    .foregroundStyle(.white)
                    .shadow(color: Color.ink.opacity(0.8), radius: 0, x: 0, y: 1.5)
                    .frame(width: 46, height: 46)
                    .background(Circle().fill(LinearGradient(colors: [c.blend(.white, 0.35), c], startPoint: .top, endPoint: .bottom)))
                    .overlay(Circle().stroke(Color.ink, lineWidth: 3))
                    .background(Circle().fill(Color.ink).offset(y: 3))
            }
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
        .overlay(Capsule().stroke(UITheme.neon ? Color.neonGold.opacity(0.7) : Color.ink, lineWidth: UITheme.neon ? 1.5 : 3))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(coins) coins")
    }
}

struct GlowTitle: View {
    let text: String
    var color: Color = .neonCyan
    var size: CGFloat = 34
    var style: Font.TextStyle = .largeTitle
    /// Toy-box theme: sit the title on a ribbon banner.
    var ribbon = false

    var body: some View {
        if UITheme.neon { neonBody } else if ribbon { RibbonBanner(text: text, color: UITheme.glossy(color), size: size, style: style) } else { ChunkyText(text: text, color: UITheme.glossy(color), size: size, style: style) }
    }

    private var neonBody: some View {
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

/// Chunky display lettering: white-to-tint fill, a thick navy outline and a drop shadow.
struct ChunkyText: View {
    let text: String
    var color: Color = .white
    var size: CGFloat = 34
    var style: Font.TextStyle = .largeTitle

    var body: some View {
        let font = Font.system(size: size, weight: .black, design: .rounded).italic()
        let w = max(2, size / 14)
        let glyph = Text(text).font(font)
        ZStack {
            ForEach(0..<12, id: \.self) { i in
                let a = Double(i) / 12 * 2 * .pi
                glyph.foregroundStyle(Color.ink).offset(x: cos(a) * w, y: sin(a) * w + w * 0.6)
            }
            glyph.foregroundStyle(LinearGradient(colors: [.white, .white, color.blend(.white, 0.2)],
                                                 startPoint: .top, endPoint: .bottom))
        }
        .lineLimit(1)
        .minimumScaleFactor(0.5)
        .shadow(color: .black.opacity(0.35), radius: 0, x: 0, y: w * 1.4)
        .multilineTextAlignment(.center)
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(text)
    }
}

/// A ribbon banner with folded tails, carrying a chunky title.
struct RibbonBanner: View {
    let text: String
    var color: Color = .red
    var size: CGFloat = 26
    var style: Font.TextStyle = .title2

    var body: some View {
        ChunkyText(text: text, color: color, size: size, style: style)
            .padding(.horizontal, 30)
            .padding(.vertical, 6)
            .background(
                GeometryReader { g in
                    let h = g.size.height, wd = g.size.width
                    ZStack {
                        // Tails, set lower and behind the band.
                        ForEach([-1.0, 1.0], id: \.self) { side in
                            Path { p in
                                let x0 = side < 0 ? -h * 0.55 : wd + h * 0.55
                                let x1 = side < 0 ? h * 0.35 : wd - h * 0.35
                                p.move(to: CGPoint(x: x1, y: h * 0.25))
                                p.addLine(to: CGPoint(x: x0, y: h * 0.25))
                                p.addLine(to: CGPoint(x: x0 + side * -h * 0.3, y: h * 0.75))
                                p.addLine(to: CGPoint(x: x0, y: h * 1.2))
                                p.addLine(to: CGPoint(x: x1, y: h * 1.2))
                                p.closeSubpath()
                            }
                            .fill(color.blend(.black, 0.4))
                            .overlay(Path { p in
                                let x0 = side < 0 ? -h * 0.55 : wd + h * 0.55
                                let x1 = side < 0 ? h * 0.35 : wd - h * 0.35
                                p.move(to: CGPoint(x: x1, y: h * 0.25))
                                p.addLine(to: CGPoint(x: x0, y: h * 0.25))
                                p.addLine(to: CGPoint(x: x0 + side * -h * 0.3, y: h * 0.75))
                                p.addLine(to: CGPoint(x: x0, y: h * 1.2))
                                p.addLine(to: CGPoint(x: x1, y: h * 1.2))
                                p.closeSubpath()
                            }.stroke(Color.ink, lineWidth: 3))
                        }
                        RoundedRectangle(cornerRadius: 6)
                            .fill(LinearGradient(colors: [color.blend(.white, 0.3), color], startPoint: .top, endPoint: .bottom))
                            .overlay(RoundedRectangle(cornerRadius: 6).stroke(Color.ink, lineWidth: 3))
                    }
                }
            )
            .padding(.horizontal, 20)
            .padding(.bottom, 8)
    }
}

/// Animated synthwave grid and stars, drawn with Canvas. Static under Reduce Motion.
struct NeonBackdrop: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        if UITheme.neon { neonBody } else { ToyBackdrop() }
    }

    private var neonBody: some View {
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

/// Toy-box menu backdrop: bright sky, drifting clouds and the cobbled bridge running into
/// the distance between its walls, echoing the play field. Static under Reduce Motion.
struct ToyBackdrop: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 30, paused: reduceMotion)) { context in
            Canvas { ctx, size in
                let t = reduceMotion ? 0 : context.date.timeIntervalSinceReferenceDate
                draw(ctx: ctx, size: size, time: t)
            }
        }
        .background(Color(red: 0.22, green: 0.58, blue: 1.0))
        .ignoresSafeArea()
        .accessibilityHidden(true)
    }

    private func draw(ctx: GraphicsContext, size: CGSize, time: Double) {
        let w = size.width, h = size.height
        let horizon = h * 0.42
        ctx.fill(Path(CGRect(origin: .zero, size: size)), with: .linearGradient(
            Gradient(colors: [Color(red: 0.16, green: 0.46, blue: 0.98), Color(red: 0.50, green: 0.82, blue: 1.0)]),
            startPoint: .zero, endPoint: CGPoint(x: 0, y: horizon)))
        // Clouds.
        for i in 0..<5 {
            let speed = 6 + Double(i) * 2
            let x = (Double(i) * 0.27 * w + time * speed).truncatingRemainder(dividingBy: w + 220) - 110
            let y = horizon * (0.15 + 0.15 * Double(i % 3))
            for (dx, dy, r) in [(0.0, 0.0, 30.0), (28, -12, 26), (56, 0, 30), (28, 8, 28)] {
                ctx.fill(Path(ellipseIn: CGRect(x: x + dx - r, y: y + dy - r * 0.7, width: r * 2, height: r * 1.4)),
                         with: .color(Color(red: 0.93, green: 0.97, blue: 1.0)))
            }
        }
        // Ground and void below the bridge.
        ctx.fill(Path(CGRect(x: 0, y: horizon, width: w, height: h - horizon)), with: .linearGradient(
            Gradient(colors: [Color(red: 0.10, green: 0.22, blue: 0.50), Color(red: 0.04, green: 0.08, blue: 0.22)]),
            startPoint: CGPoint(x: 0, y: horizon), endPoint: CGPoint(x: 0, y: h)))
        // Bridge deck in perspective with low side walls.
        let topHalf = w * 0.07, botHalf = w * 0.62
        func deck(_ inset: CGFloat) -> Path {
            Path { p in
                p.move(to: CGPoint(x: w / 2 - topHalf + inset * 0.1, y: horizon))
                p.addLine(to: CGPoint(x: w / 2 + topHalf - inset * 0.1, y: horizon))
                p.addLine(to: CGPoint(x: w / 2 + botHalf - inset, y: h))
                p.addLine(to: CGPoint(x: w / 2 - botHalf + inset, y: h))
                p.closeSubpath()
            }
        }
        ctx.fill(deck(-w * 0.06), with: .color(Color(red: 0.36, green: 0.40, blue: 0.50)))
        ctx.fill(deck(0), with: .linearGradient(
            Gradient(colors: [Color(red: 0.52, green: 0.58, blue: 0.68), Color(red: 0.70, green: 0.75, blue: 0.84)]),
            startPoint: CGPoint(x: 0, y: horizon), endPoint: CGPoint(x: 0, y: h)))
        // Cobble rows, closer together toward the horizon, scrolling toward the viewer.
        let scroll = time.truncatingRemainder(dividingBy: 1)
        for i in 0..<18 {
            let s = (Double(i) + scroll) / 18
            let y = horizon + CGFloat(pow(s, 2.0)) * (h - horizon)
            let half = topHalf + (botHalf - topHalf) * (y - horizon) / (h - horizon)
            var p = Path(); p.move(to: CGPoint(x: w / 2 - half, y: y)); p.addLine(to: CGPoint(x: w / 2 + half, y: y))
            ctx.stroke(p, with: .color(Color(red: 0.30, green: 0.34, blue: 0.44).opacity(0.25 + 0.5 * s)), lineWidth: 1 + 2 * s)
        }
        ctx.fill(Path(CGRect(x: 0, y: horizon - 1, width: w, height: 2)), with: .color(.white.opacity(0.5)))
    }
}

struct ToastData: Equatable {
    let id = UUID()
    let message: String
    let actionTitle: String?
    static func == (a: ToastData, b: ToastData) -> Bool { a.id == b.id }
}
