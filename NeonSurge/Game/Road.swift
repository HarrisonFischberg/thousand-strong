import SpriteKit

/// Perspective mapping shared by the road and every entity. Entities live in lane space
/// (wx in -1...1 across the road, y in screen points) and are projected each frame.
struct Perspective {
    var width: CGFloat = 400
    var horizonY: CGFloat = 700
    var bottomHalf: CGFloat = 200
    var topHalf: CGFloat = 80

    init() {}

    init(size: CGSize) {
        width = size.width
        horizonY = size.height * 0.84
        bottomHalf = size.width * 0.5
        topHalf = size.width * 0.19
    }

    func t(_ y: CGFloat) -> CGFloat { min(max(y / horizonY, 0), 1) }
    func halfWidth(_ y: CGFloat) -> CGFloat { bottomHalf + (topHalf - bottomHalf) * t(y) }
    func x(_ wx: CGFloat, _ y: CGFloat) -> CGFloat { width / 2 + wx * halfWidth(y) }
    func scale(_ y: CGFloat) -> CGFloat { 1 - 0.48 * t(y) }
    func wx(screenX: CGFloat, y: CGFloat) -> CGFloat { (screenX - width / 2) / halfWidth(y) }
}

/// Dark road, glowing edges, moving lane dashes and grid, drifting stars, tinted side lanes.
@MainActor
final class RoadNode: SKNode {
    static let laneEdge: CGFloat = 0.6      // side lanes are |wx| > laneEdge

    private var p = Perspective()
    private var size = CGSize.zero
    private var dashes: [(sprite: SKSpriteNode, wx: CGFloat, s: CGFloat)] = []
    private var gridLines: [(sprite: SKSpriteNode, s: CGFloat)] = []
    private var stars: [(sprite: SKSpriteNode, speed: CGFloat)] = []
    private(set) var leftFill = SKShapeNode()
    private(set) var rightFill = SKShapeNode()
    let leftTag = SKLabelNode(fontNamed: "AvenirNext-Heavy")
    let rightTag = SKLabelNode(fontNamed: "AvenirNext-Heavy")
    var scroll: CGFloat = 0.28

    func layout(size: CGSize, perspective: Perspective) {
        removeAllChildren()
        dashes.removeAll(); gridLines.removeAll(); stars.removeAll()
        self.size = size
        p = perspective
        let tex = Textures.shared

        let sky = SKSpriteNode(color: Palette.night, size: size)
        sky.anchorPoint = .zero
        sky.zPosition = -100
        addChild(sky)

        for i in 0..<70 {
            let s = SKSpriteNode(texture: tex.spark)
            let big = i % 7 == 0
            s.size = CGSize(width: big ? 5 : 3, height: big ? 5 : 3)
            s.position = CGPoint(x: .random(in: 0...size.width), y: .random(in: 0...size.height))
            s.alpha = .random(in: 0.3...0.9)
            s.color = i % 3 == 0 ? Palette.magenta : (i % 3 == 1 ? Palette.cyan : .white)
            s.colorBlendFactor = 0.6
            s.blendMode = .add
            s.zPosition = -95
            addChild(s)
            stars.append((s, big ? 26 : .random(in: 6...16)))
        }

        let horizonGlow = SKSpriteNode(texture: tex.glow)
        horizonGlow.size = CGSize(width: size.width * 1.4, height: 160)
        horizonGlow.position = CGPoint(x: size.width / 2, y: p.horizonY)
        horizonGlow.color = Palette.magenta
        horizonGlow.colorBlendFactor = 1
        horizonGlow.alpha = 0.55
        horizonGlow.blendMode = .add
        horizonGlow.zPosition = -92
        addChild(horizonGlow)

        let road = SKShapeNode(path: trapezoid(from: -1, to: 1))
        road.fillColor = Palette.road
        road.strokeColor = .clear
        road.zPosition = -90
        addChild(road)

        leftFill = SKShapeNode(path: trapezoid(from: -1, to: -Self.laneEdge))
        rightFill = SKShapeNode(path: trapezoid(from: Self.laneEdge, to: 1))
        for f in [leftFill, rightFill] {
            f.strokeColor = .clear
            f.alpha = 0.16
            f.zPosition = -89
            addChild(f)
        }

        for i in 0..<14 {
            let line = SKSpriteNode(texture: tex.line)
            line.blendMode = .add
            line.color = Palette.purple
            line.colorBlendFactor = 1
            line.zPosition = -88
            addChild(line)
            gridLines.append((line, CGFloat(i) / 14))
        }

        for edge: CGFloat in [-1, 1] {
            for (width, alpha) in [(CGFloat(7), CGFloat(0.25)), (2, 1)] {
                let path = CGMutablePath()
                path.move(to: CGPoint(x: p.x(edge, 0), y: 0))
                path.addLine(to: CGPoint(x: p.x(edge, p.horizonY), y: p.horizonY))
                let n = SKShapeNode(path: path)
                n.strokeColor = Palette.cyan.withAlphaComponent(alpha)
                n.lineWidth = width
                n.blendMode = .add
                n.zPosition = -86
                addChild(n)
            }
        }

        for wx in [-Self.laneEdge, Self.laneEdge] {
            for i in 0..<16 {
                let d = SKSpriteNode(texture: tex.dash)
                d.color = Palette.cyan
                d.colorBlendFactor = 1
                d.blendMode = .add
                d.zPosition = -87
                addChild(d)
                dashes.append((d, wx, CGFloat(i) / 16))
            }
        }

        for tag in [leftTag, rightTag] {
            tag.fontSize = 11
            tag.verticalAlignmentMode = .center
            tag.zPosition = -80
            tag.alpha = 0.9
            addChild(tag)
        }
        leftTag.position = CGPoint(x: p.x(-0.8, p.horizonY - 16), y: p.horizonY - 16)
        rightTag.position = CGPoint(x: p.x(0.8, p.horizonY - 16), y: p.horizonY - 16)
        update(dt: 0)
    }

    /// Unit lane is cyan, power lane is gold.
    func setLaneRoles(unitSide: CGFloat, animated: Bool) {
        let unitColor = Palette.cyan, powerColor = Palette.gold
        let (lc, rc) = unitSide < 0 ? (unitColor, powerColor) : (powerColor, unitColor)
        leftFill.fillColor = lc
        rightFill.fillColor = rc
        leftTag.text = unitSide < 0 ? "UNITS" : "POWER"
        rightTag.text = unitSide < 0 ? "POWER" : "UNITS"
        leftTag.fontColor = lc
        rightTag.fontColor = rc
        if animated {
            for f in [leftFill, rightFill] {
                f.removeAllActions()
                f.alpha = 0.6
                f.run(.fadeAlpha(to: 0.16, duration: 0.6))
            }
        }
    }

    /// Pulses the side lanes while a swap is pending.
    func setWarning(_ on: Bool, phase: CGFloat) {
        let a: CGFloat = on ? 0.16 + 0.3 * abs(sin(phase * 9)) : 0.16
        leftFill.alpha = a
        rightFill.alpha = a
    }

    func update(dt: CGFloat) {
        for i in gridLines.indices {
            var s = gridLines[i].s - scroll * dt * 0.5
            if s < 0 { s += 1 }
            gridLines[i].s = s
            let y = p.horizonY * pow(s, 1.6)
            let sprite = gridLines[i].sprite
            sprite.position = CGPoint(x: size.width / 2, y: y)
            sprite.size = CGSize(width: p.halfWidth(y) * 2, height: 1.5)
            sprite.alpha = 0.10 + 0.25 * (1 - s)
        }
        for i in dashes.indices {
            var s = dashes[i].s - scroll * dt
            if s < 0 { s += 1 }
            dashes[i].s = s
            let y = p.horizonY * pow(s, 1.35)
            let sc = p.scale(y)
            let d = dashes[i].sprite
            d.position = CGPoint(x: p.x(dashes[i].wx, y), y: y)
            d.size = CGSize(width: 3 * sc, height: 18 * sc)
            d.alpha = 0.35 + 0.5 * (1 - s)
        }
        for (s, speed) in stars {
            var y = s.position.y - speed * dt
            if y < 0 { y += size.height }
            s.position.y = y
        }
    }

    private func trapezoid(from a: CGFloat, to b: CGFloat) -> CGPath {
        let path = CGMutablePath()
        path.move(to: CGPoint(x: p.x(a, 0), y: -20))
        path.addLine(to: CGPoint(x: p.x(b, 0), y: -20))
        path.addLine(to: CGPoint(x: p.x(b, p.horizonY), y: p.horizonY))
        path.addLine(to: CGPoint(x: p.x(a, p.horizonY), y: p.horizonY))
        path.closeSubpath()
        return path
    }
}
