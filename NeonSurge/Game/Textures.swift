import SpriteKit
import UIKit

enum Palette {
    static let cyan = UIColor(red: 0.20, green: 0.95, blue: 1.00, alpha: 1)
    static let magenta = UIColor(red: 1.00, green: 0.22, blue: 0.75, alpha: 1)
    static let purple = UIColor(red: 0.62, green: 0.30, blue: 1.00, alpha: 1)
    static let gold = UIColor(red: 1.00, green: 0.80, blue: 0.25, alpha: 1)
    static let red = UIColor(red: 1.00, green: 0.25, blue: 0.32, alpha: 1)
    static let green = UIColor(red: 0.45, green: 1.00, blue: 0.55, alpha: 1)
    static let orange = UIColor(red: 1.00, green: 0.55, blue: 0.20, alpha: 1)
    static let road = UIColor(red: 0.035, green: 0.03, blue: 0.09, alpha: 1)
    static let night = UIColor(red: 0.012, green: 0.01, blue: 0.04, alpha: 1)
}

/// Every texture in the game, drawn once in code and shared by all sprites.
@MainActor
final class Textures {
    static let shared = Textures()

    let unit: SKTexture
    let grunt: SKTexture
    let tank: SKTexture
    let runner: SKTexture
    let bullets: [Weapon: SKTexture]
    let spark: SKTexture
    let smoke: SKTexture
    let glow: SKTexture
    let gate: SKTexture
    let crate: SKTexture
    let orb: SKTexture
    let beam: SKTexture
    let dash: SKTexture
    let line: SKTexture
    let pixel: SKTexture
    let bosses: [BossKind: SKTexture]
    let bossRing: SKTexture
    private var symbolCache: [String: SKTexture] = [:]

    private init() {
        unit = Self.draw(32, 32, glow: Palette.cyan) { c in
            let body = UIBezierPath(roundedRect: CGRect(x: 9, y: 11, width: 14, height: 13), cornerRadius: 4)
            UIColor(red: 0.05, green: 0.25, blue: 0.32, alpha: 1).setFill(); body.fill()
            Palette.cyan.setStroke(); body.lineWidth = 2; body.stroke()
            UIColor.white.setFill(); UIBezierPath(roundedRect: CGRect(x: 11.5, y: 14, width: 9, height: 3), cornerRadius: 1.5).fill()
            Palette.cyan.setFill()
            UIBezierPath(rect: CGRect(x: 15.25, y: 6, width: 1.5, height: 5)).fill()
            UIBezierPath(ovalIn: CGRect(x: 14, y: 4, width: 4, height: 4)).fill()
            UIBezierPath(roundedRect: CGRect(x: 10, y: 24, width: 4, height: 4), cornerRadius: 1).fill()
            UIBezierPath(roundedRect: CGRect(x: 18, y: 24, width: 4, height: 4), cornerRadius: 1).fill()
        }
        grunt = Self.draw(30, 30, glow: Palette.magenta) { c in
            Palette.magenta.setStroke()
            for i in 0..<4 {
                let x = 9.0 + Double(i) * 4
                let leg = UIBezierPath(); leg.move(to: CGPoint(x: x, y: 18)); leg.addLine(to: CGPoint(x: x + (i < 2 ? -2 : 2), y: 25))
                leg.lineWidth = 1.6; leg.stroke()
            }
            let body = UIBezierPath(ovalIn: CGRect(x: 6, y: 6, width: 18, height: 15))
            UIColor(red: 0.30, green: 0.03, blue: 0.25, alpha: 1).setFill(); body.fill()
            body.lineWidth = 2; body.stroke()
            UIColor.white.setFill()
            for (x, y) in [(10.0, 13.0), (15.0, 15.0), (20.0, 13.0)] {
                UIBezierPath(ovalIn: CGRect(x: x - 1.6, y: y - 1.6, width: 3.2, height: 3.2)).fill()
            }
        }
        tank = Self.draw(42, 42, glow: Palette.purple) { c in
            let hex = Self.polygon(center: CGPoint(x: 21, y: 21), radius: 15, sides: 6, rotation: .pi / 6)
            UIColor(red: 0.15, green: 0.05, blue: 0.32, alpha: 1).setFill(); hex.fill()
            Palette.purple.setStroke(); hex.lineWidth = 2.5; hex.stroke()
            let inner = Self.polygon(center: CGPoint(x: 21, y: 21), radius: 9, sides: 6, rotation: .pi / 6)
            Palette.magenta.setStroke(); inner.lineWidth = 1.2; inner.stroke()
            UIColor.white.setFill(); UIBezierPath(ovalIn: CGRect(x: 17, y: 20, width: 8, height: 6)).fill()
            Palette.magenta.setFill(); UIBezierPath(ovalIn: CGRect(x: 19.5, y: 21.5, width: 3, height: 3)).fill()
        }
        runner = Self.draw(24, 24, glow: Palette.magenta) { c in
            let d = UIBezierPath()
            d.move(to: CGPoint(x: 12, y: 4)); d.addLine(to: CGPoint(x: 19, y: 11))
            d.addLine(to: CGPoint(x: 12, y: 20)); d.addLine(to: CGPoint(x: 5, y: 11)); d.close()
            UIColor(red: 0.4, green: 0.05, blue: 0.3, alpha: 1).setFill(); d.fill()
            UIColor(red: 1, green: 0.5, blue: 0.85, alpha: 1).setStroke(); d.lineWidth = 1.8; d.stroke()
            UIColor.white.setFill(); UIBezierPath(ovalIn: CGRect(x: 10, y: 11, width: 4, height: 4)).fill()
        }
        bullets = [
            .blaster: Self.draw(10, 22, glow: Palette.cyan) { _ in
                Palette.cyan.setFill(); UIBezierPath(roundedRect: CGRect(x: 3, y: 2, width: 4, height: 18), cornerRadius: 2).fill()
                UIColor.white.setFill(); UIBezierPath(roundedRect: CGRect(x: 4, y: 3, width: 2, height: 10), cornerRadius: 1).fill()
            },
            .pulse: Self.draw(16, 16, glow: Palette.magenta) { _ in
                let ring = UIBezierPath(ovalIn: CGRect(x: 3, y: 3, width: 10, height: 10))
                Palette.magenta.setStroke(); ring.lineWidth = 2.5; ring.stroke()
                UIColor.white.setFill(); UIBezierPath(ovalIn: CGRect(x: 6, y: 6, width: 4, height: 4)).fill()
            },
            .rocket: Self.draw(12, 26, glow: Palette.orange) { _ in
                Palette.orange.setFill()
                UIBezierPath(rect: CGRect(x: 2, y: 18, width: 8, height: 4)).fill()
                UIColor(white: 0.9, alpha: 1).setFill()
                UIBezierPath(roundedRect: CGRect(x: 4, y: 6, width: 4, height: 15), cornerRadius: 1.5).fill()
                Palette.red.setFill()
                let tip = UIBezierPath(); tip.move(to: CGPoint(x: 4, y: 7)); tip.addLine(to: CGPoint(x: 6, y: 2)); tip.addLine(to: CGPoint(x: 8, y: 7)); tip.close(); tip.fill()
            },
            .arc: Self.draw(8, 36, glow: Palette.green) { _ in
                Palette.green.setFill(); UIBezierPath(roundedRect: CGRect(x: 2.5, y: 2, width: 3, height: 32), cornerRadius: 1.5).fill()
                UIColor.white.setFill(); UIBezierPath(rect: CGRect(x: 3.5, y: 4, width: 1, height: 28)).fill()
            },
        ]
        spark = Self.radial(16, inner: .white, outer: UIColor(white: 1, alpha: 0))
        smoke = Self.radial(28, inner: UIColor(white: 0.75, alpha: 0.55), outer: UIColor(white: 0.5, alpha: 0))
        glow = Self.radial(64, inner: UIColor(white: 1, alpha: 0.9), outer: UIColor(white: 1, alpha: 0))
        gate = Self.draw(88, 50, glow: .white) { _ in
            let r = UIBezierPath(roundedRect: CGRect(x: 6, y: 6, width: 76, height: 38), cornerRadius: 8)
            UIColor(white: 1, alpha: 0.18).setFill(); r.fill()
            UIColor.white.setStroke(); r.lineWidth = 2.5; r.stroke()
        }
        crate = Self.draw(60, 62, glow: .white) { _ in
            let body = UIBezierPath(roundedRect: CGRect(x: 8, y: 6, width: 44, height: 50), cornerRadius: 9)
            UIColor(white: 1, alpha: 0.16).setFill(); body.fill()
            UIColor.white.setStroke(); body.lineWidth = 2.5; body.stroke()
            for y in [16.0, 46.0] {
                let band = UIBezierPath(); band.move(to: CGPoint(x: 8, y: y)); band.addLine(to: CGPoint(x: 52, y: y))
                band.lineWidth = 1.5; band.stroke()
            }
        }
        orb = Self.draw(24, 24, glow: Palette.red) { _ in
            Palette.red.setFill(); UIBezierPath(ovalIn: CGRect(x: 5, y: 5, width: 14, height: 14)).fill()
            UIColor(red: 1, green: 0.85, blue: 0.7, alpha: 1).setFill(); UIBezierPath(ovalIn: CGRect(x: 9, y: 9, width: 6, height: 6)).fill()
        }
        beam = Self.drawPlain(16, 8) { c in
            let colors = [UIColor(white: 1, alpha: 0).cgColor, UIColor.white.cgColor, UIColor(white: 1, alpha: 0).cgColor] as CFArray
            let g = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: [0, 0.5, 1])!
            c.drawLinearGradient(g, start: .zero, end: CGPoint(x: 16, y: 0), options: [])
        }
        dash = Self.drawPlain(4, 20) { _ in
            UIColor.white.setFill(); UIBezierPath(roundedRect: CGRect(x: 0, y: 0, width: 4, height: 20), cornerRadius: 2).fill()
        }
        line = Self.drawPlain(64, 2) { _ in UIColor.white.setFill(); UIRectFill(CGRect(x: 0, y: 0, width: 64, height: 2)) }
        pixel = Self.drawPlain(4, 4) { _ in UIColor.white.setFill(); UIRectFill(CGRect(x: 0, y: 0, width: 4, height: 4)) }
        bosses = [
            .prismWarden: Self.drawBoss { c in
                let outer = Self.polygon(center: CGPoint(x: 110, y: 110), radius: 80, sides: 6, rotation: 0)
                UIColor(red: 0.2, green: 0.02, blue: 0.2, alpha: 0.9).setFill(); outer.fill()
                Palette.magenta.setStroke(); outer.lineWidth = 5; outer.stroke()
                let tri = Self.polygon(center: CGPoint(x: 110, y: 115), radius: 55, sides: 3, rotation: .pi / 2)
                Palette.gold.setStroke(); tri.lineWidth = 4; tri.stroke()
                let tri2 = Self.polygon(center: CGPoint(x: 110, y: 105), radius: 55, sides: 3, rotation: -.pi / 2)
                Palette.purple.setStroke(); tri2.lineWidth = 3; tri2.stroke()
                UIColor.white.setFill(); UIBezierPath(ovalIn: CGRect(x: 94, y: 96, width: 32, height: 28)).fill()
                Palette.magenta.setFill(); UIBezierPath(ovalIn: CGRect(x: 103, y: 103, width: 14, height: 14)).fill()
            },
            .hiveMother: Self.drawBoss { c in
                Palette.purple.setStroke()
                for i in 0..<7 {
                    let x = 50.0 + Double(i) * 20
                    let t = UIBezierPath(); t.move(to: CGPoint(x: x, y: 140))
                    t.addCurve(to: CGPoint(x: x + (i % 2 == 0 ? -14 : 14), y: 205),
                               controlPoint1: CGPoint(x: x + 18, y: 165), controlPoint2: CGPoint(x: x - 18, y: 185))
                    t.lineWidth = 4; t.stroke()
                }
                let body = UIBezierPath(ovalIn: CGRect(x: 30, y: 30, width: 160, height: 125))
                UIColor(red: 0.12, green: 0.04, blue: 0.24, alpha: 0.95).setFill(); body.fill()
                Palette.green.setStroke(); body.lineWidth = 5; body.stroke()
                let eyes: [(Double, Double, Double)] = [(110, 90, 26), (70, 75, 12), (150, 75, 12), (85, 115, 10), (135, 115, 10), (110, 55, 9)]
                for (x, y, r) in eyes {
                    UIColor.white.setFill(); UIBezierPath(ovalIn: CGRect(x: x - r / 2, y: y - r / 2, width: r, height: r)).fill()
                    Palette.green.setFill(); UIBezierPath(ovalIn: CGRect(x: x - r / 5, y: y - r / 5, width: r / 2.5, height: r / 2.5)).fill()
                }
            },
            .lancerArray: Self.drawBoss { c in
                let tri = UIBezierPath()
                tri.move(to: CGPoint(x: 20, y: 40)); tri.addLine(to: CGPoint(x: 200, y: 40)); tri.addLine(to: CGPoint(x: 110, y: 200)); tri.close()
                UIColor(red: 0.22, green: 0.06, blue: 0.02, alpha: 0.92).setFill(); tri.fill()
                Palette.orange.setStroke(); tri.lineWidth = 5; tri.stroke()
                let inner = UIBezierPath()
                inner.move(to: CGPoint(x: 60, y: 62)); inner.addLine(to: CGPoint(x: 160, y: 62)); inner.addLine(to: CGPoint(x: 110, y: 150)); inner.close()
                Palette.gold.setStroke(); inner.lineWidth = 2.5; inner.stroke()
                for (x, y) in [(45.0, 52.0), (175.0, 52.0), (110.0, 178.0), (110.0, 92.0)] {
                    Palette.red.setFill(); UIBezierPath(ovalIn: CGRect(x: x - 10, y: y - 10, width: 20, height: 20)).fill()
                    UIColor.white.setFill(); UIBezierPath(ovalIn: CGRect(x: x - 4, y: y - 4, width: 8, height: 8)).fill()
                }
            },
            .nullCore: Self.drawBoss { c in
                for i in 0..<12 {
                    let a = Double(i) / 12 * 2 * .pi
                    let s = UIBezierPath()
                    s.move(to: CGPoint(x: 110 + cos(a) * 60, y: 110 + sin(a) * 60))
                    s.addLine(to: CGPoint(x: 110 + cos(a) * 95, y: 110 + sin(a) * 95))
                    Palette.magenta.setStroke(); s.lineWidth = 4; s.stroke()
                }
                let ring = UIBezierPath(ovalIn: CGRect(x: 40, y: 40, width: 140, height: 140))
                UIColor(red: 0.05, green: 0.0, blue: 0.1, alpha: 0.95).setFill(); ring.fill()
                Palette.purple.setStroke(); ring.lineWidth = 6; ring.stroke()
                let core = UIBezierPath(ovalIn: CGRect(x: 75, y: 75, width: 70, height: 70))
                UIColor.black.setFill(); core.fill()
                UIColor.white.setStroke(); core.lineWidth = 4; core.stroke()
                Palette.cyan.setStroke()
                let inner = UIBezierPath(ovalIn: CGRect(x: 92, y: 92, width: 36, height: 36)); inner.lineWidth = 3; inner.stroke()
            },
        ]
        bossRing = Self.drawBoss { _ in
            for i in 0..<6 {
                let a = Double(i) / 6 * 2 * .pi
                let p = Self.polygon(center: CGPoint(x: 110 + cos(a) * 98, y: 110 + sin(a) * 98), radius: 9, sides: 3, rotation: a)
                Palette.gold.setFill(); p.fill()
            }
        }
    }

    /// An SF Symbol rendered as a glowing white texture (tint it with `color`).
    func symbol(_ name: String) -> SKTexture {
        if let t = symbolCache[name] { return t }
        let config = UIImage.SymbolConfiguration(pointSize: 22, weight: .bold)
        let image = UIImage(systemName: name, withConfiguration: config)?.withTintColor(.white, renderingMode: .alwaysOriginal)
        let tex = Self.draw(36, 36, glow: .white) { _ in
            if let image {
                let s = image.size
                image.draw(in: CGRect(x: 18 - s.width / 2, y: 18 - s.height / 2, width: s.width, height: s.height))
            } else {
                UIColor.white.setFill(); UIBezierPath(ovalIn: CGRect(x: 8, y: 8, width: 20, height: 20)).fill()
            }
        }
        symbolCache[name] = tex
        return tex
    }

    // MARK: Drawing helpers

    private static func renderer(_ w: CGFloat, _ h: CGFloat) -> UIGraphicsImageRenderer {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 2
        format.opaque = false
        return UIGraphicsImageRenderer(size: CGSize(width: w, height: h), format: format)
    }

    private static func draw(_ w: CGFloat, _ h: CGFloat, glow: UIColor, _ body: @escaping (CGContext) -> Void) -> SKTexture {
        let image = renderer(w, h).image { ctx in
            ctx.cgContext.setShadow(offset: .zero, blur: 5, color: glow.withAlphaComponent(0.9).cgColor)
            body(ctx.cgContext)
        }
        return SKTexture(image: image)
    }

    private static func drawPlain(_ w: CGFloat, _ h: CGFloat, _ body: @escaping (CGContext) -> Void) -> SKTexture {
        SKTexture(image: renderer(w, h).image { body($0.cgContext) })
    }

    private static func drawBoss(_ body: @escaping (CGContext) -> Void) -> SKTexture {
        let image = renderer(220, 220).image { ctx in
            ctx.cgContext.setShadow(offset: .zero, blur: 10, color: UIColor.white.withAlphaComponent(0.6).cgColor)
            body(ctx.cgContext)
        }
        return SKTexture(image: image)
    }

    private static func radial(_ size: CGFloat, inner: UIColor, outer: UIColor) -> SKTexture {
        drawPlain(size, size) { c in
            let g = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: [inner.cgColor, outer.cgColor] as CFArray, locations: [0, 1])!
            let center = CGPoint(x: size / 2, y: size / 2)
            c.drawRadialGradient(g, startCenter: center, startRadius: 0, endCenter: center, endRadius: size / 2, options: [])
        }
    }

    static func polygon(center: CGPoint, radius: CGFloat, sides: Int, rotation: CGFloat) -> UIBezierPath {
        let p = UIBezierPath()
        for i in 0..<sides {
            let a = rotation + CGFloat(i) / CGFloat(sides) * 2 * .pi
            let pt = CGPoint(x: center.x + cos(a) * radius, y: center.y + sin(a) * radius)
            i == 0 ? p.move(to: pt) : p.addLine(to: pt)
        }
        p.close()
        return p
    }
}
