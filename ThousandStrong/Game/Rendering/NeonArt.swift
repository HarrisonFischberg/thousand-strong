import SpriteKit

/// Placeholder art set: procedural neon sprites from `Textures`. Replace by writing
/// another `GameArt` conformance; nothing in game logic references this type
/// except the default argument in `GameScene.init`.
@MainActor
final class NeonArt: GameArt {
    private let tex = Textures.shared

    func makeEnvironment() -> GameEnvironment { NeonEnvironment() }

    func makeUnit() -> SKNode {
        SKSpriteNode(texture: tex.unit, size: CGSize(width: 24, height: 24))
    }

    func makeEnemy() -> SKNode { SKSpriteNode() }

    func skinEnemy(_ node: SKNode, kind: EnemyKind) {
        guard let s = node as? SKSpriteNode else { return }
        switch kind {
        case .grunt: s.texture = tex.grunt; s.size = CGSize(width: 26, height: 26)
        case .tank: s.texture = tex.tank; s.size = CGSize(width: 38, height: 38)
        case .runner: s.texture = tex.runner; s.size = CGSize(width: 20, height: 20)
        }
    }

    func makeBullet() -> SKNode {
        let s = SKSpriteNode()
        s.blendMode = .add
        return s
    }

    func skinBullet(_ node: SKNode, weapon: Weapon) {
        guard let s = node as? SKSpriteNode, let t = tex.bullets[weapon] else { return }
        s.texture = t
        s.size = t.size()
    }

    func makeBossShot() -> SKNode {
        let s = SKSpriteNode(texture: tex.orb, size: CGSize(width: 22, height: 22))
        s.blendMode = .add
        return s
    }

    func makeParticle() -> SKNode { SKSpriteNode() }

    func skinParticle(_ node: SKNode, kind: ParticleKind) {
        guard let s = node as? SKSpriteNode else { return }
        switch kind {
        case .spark(let tone):
            s.texture = tex.spark
            s.size = CGSize(width: 9, height: 9)
            s.color = Self.color(tone)
            s.colorBlendFactor = 1
            s.blendMode = .add
        case .smoke:
            s.texture = tex.smoke
            s.size = CGSize(width: 16, height: 16)
            s.colorBlendFactor = 0
            s.blendMode = .alpha
        }
    }

    static func color(_ tone: Tone) -> UIColor {
        switch tone {
        case .squad: return Palette.cyan
        case .enemy: return Palette.magenta
        case .armored: return Palette.purple
        case .reward: return Palette.gold
        case .danger: return Palette.red
        case .explosive, .weapon: return Palette.orange
        case .alert: return Palette.magenta
        }
    }

    func makeFloatText() -> FloatTextVisual { NeonFloatText() }
    func makeSideItem() -> SideItemVisual { NeonSideItem(tex: tex) }
    func makeBoss(_ kind: BossKind) -> BossVisual { NeonBoss(kind: kind, tex: tex) }
    func makeBeam() -> BeamVisual { NeonBeam(tex: tex) }
    func makeShield() -> ShieldVisual { NeonShield(tex: tex) }
    func makeSquadBadge() -> SquadBadgeVisual { NeonBadge() }
    func makeBanner() -> BannerVisual { NeonBanner(tex: tex) }
    func makeHitFlash() -> HitFlashVisual { NeonFlash() }
}

private final class NeonFloatText: FloatTextVisual {
    let label = SKLabelNode(fontNamed: "AvenirNext-Heavy")
    var node: SKNode { label }
    init() { label.verticalAlignmentMode = .center }
    func set(text: String, tone: Tone, size: CGFloat) {
        label.text = text
        label.fontColor = NeonArt.color(tone)
        label.fontSize = size
    }
}

private final class NeonSideItem: SideItemVisual {
    let frame = SKSpriteNode()
    let label = SKLabelNode(fontNamed: "AvenirNext-Heavy")
    let icon = SKSpriteNode()
    let bar = SKSpriteNode()
    private let tex: Textures
    private var item = SideItem.add(1)
    private var shownHP = -1
    private var accent = UIColor.white
    var node: SKNode { frame }

    init(tex: Textures) {
        self.tex = tex
        frame.blendMode = .add
        frame.colorBlendFactor = 1
        label.verticalAlignmentMode = .center
        label.zPosition = 2
        icon.zPosition = 1
        icon.blendMode = .add
        icon.colorBlendFactor = 1
        bar.texture = tex.pixel
        bar.anchorPoint = CGPoint(x: 0, y: 0.5)
        bar.zPosition = 2
        bar.colorBlendFactor = 1
        frame.addChild(label)
        frame.addChild(icon)
        frame.addChild(bar)
    }

    func configure(item: SideItem) {
        self.item = item
        shownHP = -1
        switch item {
        case .add: accent = Palette.cyan
        case .multiply: accent = Palette.green
        case .subtract: accent = Palette.red
        case .power, .coins: accent = Palette.gold
        case .weapon: accent = Palette.orange
        case .airStrike: accent = Palette.magenta
        }
        frame.color = accent
        bar.color = accent
        label.fontColor = .white
        if item.isUnitItem {
            frame.texture = tex.gate
            label.text = item.label
            icon.isHidden = true
            bar.isHidden = false
        } else {
            frame.texture = tex.crate
            icon.isHidden = false
            icon.color = accent
            bar.isHidden = true
            switch item {
            case .power(let p): icon.texture = tex.symbol(p.symbol)
            case .weapon(let w): icon.texture = tex.symbol(w.symbol)
            case .airStrike: icon.texture = tex.symbol("airplane")
            default: icon.texture = tex.symbol("dollarsign.circle.fill")
            }
        }
    }

    func update(hp: Double, maxHP: Double, laneWidth: CGFloat, depthScale sc: CGFloat) {
        if item.isUnitItem {
            frame.size = CGSize(width: laneWidth * 0.95, height: laneWidth * 0.56)
            label.fontSize = 22 * sc
            label.position = CGPoint(x: 0, y: 2 * sc)
            let w = laneWidth * 0.7
            bar.position = CGPoint(x: -w / 2, y: -frame.size.height * 0.32)
            bar.size = CGSize(width: w * CGFloat(max(hp, 0) / maxHP), height: 3 * sc)
        } else {
            frame.size = CGSize(width: laneWidth * 0.85, height: laneWidth * 0.88)
            icon.size = CGSize(width: 26 * sc, height: 26 * sc)
            icon.position = CGPoint(x: 0, y: 8 * sc)
            label.fontSize = 16 * sc
            label.position = CGPoint(x: 0, y: -14 * sc)
            let shown = Int(max(hp, 0).rounded(.up))
            if shown != shownHP {
                shownHP = shown
                if case .coins(let c) = item { label.text = "+\(c)" } else { label.text = "\(shown)" }
            }
        }
    }
}

private final class NeonBoss: BossVisual {
    let sprite: SKSpriteNode
    let ring: SKSpriteNode
    let kind: BossKind
    var node: SKNode { sprite }
    private let baseSize: CGFloat = 300

    init(kind: BossKind, tex: Textures) {
        self.kind = kind
        sprite = SKSpriteNode(texture: tex.bosses[kind])
        sprite.color = .white
        let halo = SKSpriteNode(texture: tex.glow)
        halo.size = CGSize(width: 300, height: 300)
        halo.color = kind == .hiveMother ? Palette.green : (kind == .lancerArray ? Palette.orange : Palette.magenta)
        halo.colorBlendFactor = 1
        halo.alpha = 0.45
        halo.blendMode = .add
        halo.zPosition = -1
        sprite.addChild(halo)
        ring = SKSpriteNode(texture: tex.bossRing)
        ring.blendMode = .add
        ring.isHidden = !(kind == .nullCore || kind == .prismWarden)
        sprite.addChild(ring)
        sprite.size = CGSize(width: baseSize, height: baseSize)
        ring.size = CGSize(width: baseSize, height: baseSize)
    }

    func hitRadius(depthScale: CGFloat) -> CGFloat { baseSize * depthScale * 0.4 }

    func update(dt: CGFloat, time: Double, depthScale: CGFloat, hitFlash: Bool, health: Double, maxHealth: Double) {
        ring.zRotation += dt * (kind == .nullCore ? 1.2 : -0.6)
        if kind == .prismWarden { sprite.zRotation = sin(CGFloat(time) * 0.8) * 0.15 }
        sprite.colorBlendFactor = hitFlash ? 0.5 : 0
    }
}

private final class NeonBeam: BeamVisual {
    let root = SKNode()
    let warn = SKSpriteNode()
    let ray = SKSpriteNode()
    var node: SKNode { root }

    init(tex: Textures) {
        for n in [warn, ray] {
            n.texture = tex.beam
            n.blendMode = .add
            n.anchorPoint = CGPoint(x: 0.5, y: 0)
            n.isHidden = true
            root.addChild(n)
        }
        warn.color = Palette.red
        warn.colorBlendFactor = 1
        ray.color = Palette.orange
        ray.colorBlendFactor = 0.5
    }

    func update(state: BeamState, x: CGFloat, height: CGFloat, time: Double) {
        warn.isHidden = state != .warning
        ray.isHidden = state != .firing
        warn.position = CGPoint(x: x, y: 0)
        warn.size = CGSize(width: 34, height: height)
        warn.alpha = 0.2 + 0.25 * CGFloat(abs(sin(time * 14)))
        ray.position = CGPoint(x: x, y: 0)
        ray.size = CGSize(width: 40 + 8 * CGFloat(sin(time * 40)), height: height)
    }
}

private final class NeonShield: ShieldVisual {
    let sprite: SKSpriteNode
    var node: SKNode { sprite }

    init(tex: Textures) {
        sprite = SKSpriteNode(texture: tex.glow)
        sprite.color = Palette.cyan
        sprite.colorBlendFactor = 1
        sprite.blendMode = .add
        sprite.alpha = 0
    }

    func update(active: Bool, center: CGPoint, spread: CGFloat, time: Double) {
        sprite.position = center
        sprite.size = CGSize(width: 120 * spread, height: 70 * spread)
        sprite.alpha = active ? 0.35 + 0.1 * CGFloat(sin(time * 6)) : 0
    }
}

private final class NeonBadge: SquadBadgeVisual {
    let label = SKLabelNode(fontNamed: "AvenirNext-Heavy")
    var node: SKNode { label }
    init() {
        label.fontSize = 17
        label.fontColor = .white
        label.verticalAlignmentMode = .center
    }
    func set(count: Int) { label.text = "x\(count)" }
}

private final class NeonFlash: HitFlashVisual {
    let sprite = SKSpriteNode(color: Palette.red, size: .zero)
    var node: SKNode { sprite }
    init() {
        sprite.anchorPoint = .zero
        sprite.alpha = 0
        sprite.blendMode = .add
    }
    func layout(size: CGSize) { sprite.size = size }
    func flash() {
        sprite.removeAllActions()
        sprite.alpha = 0.35
        sprite.run(.fadeOut(withDuration: 0.3))
    }
}

private final class NeonBanner: BannerVisual {
    let root = SKNode()
    private let bar: SKSpriteNode
    private let edges: [SKSpriteNode]
    private let title = SKLabelNode(fontNamed: "AvenirNext-HeavyItalic")
    private let sub = SKLabelNode(fontNamed: "AvenirNext-DemiBold")
    private let arrows = [SKLabelNode(fontNamed: "AvenirNext-Heavy"), SKLabelNode(fontNamed: "AvenirNext-Heavy")]
    private var width: CGFloat = 400
    var node: SKNode { root }

    init(tex: Textures) {
        bar = SKSpriteNode(texture: tex.pixel)
        bar.colorBlendFactor = 1
        bar.alpha = 0.55
        edges = [SKSpriteNode(texture: tex.pixel), SKSpriteNode(texture: tex.pixel)]
        root.isHidden = true
        root.addChild(bar)
        for e in edges { e.colorBlendFactor = 1; root.addChild(e) }
        title.fontSize = 30
        title.verticalAlignmentMode = .center
        title.position.y = 8
        sub.fontSize = 13
        sub.verticalAlignmentMode = .center
        sub.position.y = -20
        root.addChild(title)
        root.addChild(sub)
        for (i, a) in arrows.enumerated() {
            a.fontSize = 26
            a.verticalAlignmentMode = .center
            a.text = i == 0 ? "<<" : ">>"
            root.addChild(a)
        }
    }

    func layout(size: CGSize) {
        width = size.width
        bar.size = CGSize(width: size.width, height: 76)
        edges[0].size = CGSize(width: size.width, height: 2); edges[0].position.y = 38
        edges[1].size = CGSize(width: size.width, height: 2); edges[1].position.y = -38
        for (i, a) in arrows.enumerated() { a.position = CGPoint(x: (i == 0 ? -1 : 1) * size.width * 0.38, y: 8) }
        root.position = CGPoint(x: size.width / 2, y: size.height * 0.55)
    }

    func show(text: String, subtitle: String, tone: Tone, arrows showArrows: Bool, emblem: BannerEmblem, duration: Double, reduceMotion: Bool) {
        let color = NeonArt.color(tone)
        root.removeAllActions()
        bar.color = color.blended(with: .black, amount: 0.55)
        for e in edges { e.color = color }
        title.text = text
        title.fontColor = .white
        sub.text = subtitle
        sub.fontColor = color
        for (i, a) in arrows.enumerated() {
            let dir: CGFloat = i == 0 ? -1 : 1
            let base = dir * width * 0.38
            a.isHidden = !showArrows
            a.fontColor = color
            a.removeAllActions()
            a.position.x = base
            if showArrows && !reduceMotion {
                a.run(.repeatForever(.sequence([.moveTo(x: base + dir * 10, duration: 0.25), .moveTo(x: base, duration: 0.25)])))
            }
        }
        root.isHidden = false
        root.alpha = 0
        root.setScale(reduceMotion ? 1 : 1.3)
        var steps: [SKAction] = [.group([.fadeIn(withDuration: 0.2), .scale(to: 1, duration: 0.2)])]
        if showArrows && !reduceMotion {
            steps.append(.repeat(.sequence([.fadeAlpha(to: 0.55, duration: 0.2), .fadeAlpha(to: 1, duration: 0.2)]),
                                 count: max(1, Int((duration - 0.5) / 0.4))))
        } else {
            steps.append(.wait(forDuration: max(0.1, duration - 0.5)))
        }
        steps.append(.fadeOut(withDuration: 0.3))
        steps.append(.hide())
        root.run(.sequence(steps))
    }
}

extension UIColor {
    func blended(with other: UIColor, amount: CGFloat) -> UIColor {
        var r1: CGFloat = 0, g1: CGFloat = 0, b1: CGFloat = 0, a1: CGFloat = 0
        var r2: CGFloat = 0, g2: CGFloat = 0, b2: CGFloat = 0, a2: CGFloat = 0
        getRed(&r1, green: &g1, blue: &b1, alpha: &a1)
        other.getRed(&r2, green: &g2, blue: &b2, alpha: &a2)
        return UIColor(red: r1 + (r2 - r1) * amount, green: g1 + (g2 - g1) * amount,
                       blue: b1 + (b2 - b1) * amount, alpha: a1 + (a2 - a1) * amount)
    }
}

extension NeonArt {
    func makeHordeBlock() -> HordeVisual { NeonHordeBlock(texture: Textures.shared.grunt) }
    func makeGate() -> GateVisual { NeonGate() }
}

/// 2D wall segment: a glowing bar across a side lane (or the middle) with its HP above it.
@MainActor
private final class NeonGate: GateVisual {
    let root = SKNode()
    private let bar = SKSpriteNode(color: Palette.gold, size: CGSize(width: 1, height: 10))
    private let label = SKLabelNode(fontNamed: "AvenirNext-Heavy")
    var node: SKNode { root }

    init() {
        root.addChild(bar)
        label.fontSize = 18
        label.fontColor = .white
        label.verticalAlignmentMode = .bottom
        label.position.y = 8
        root.addChild(label)
    }

    func update(y: CGFloat, side: CGFloat, hp: Double, maxHP: Double, perspective p: Perspective) {
        root.position = CGPoint(x: p.x(side * (1 + Perspective.laneEdge) / 2, y), y: y)
        root.setScale(p.scale(y))
        let width = side == 0 ? p.halfWidth(y) * 2 * Perspective.laneEdge : p.laneWidth(y)
        bar.size.width = width / max(p.scale(y), 0.01)
        label.text = "\(Int(max(hp, 0).rounded(.up)))"
    }

    func shatter() { root.isHidden = true }
    func rebuild() { root.isHidden = false }
    func setHidden(_ hidden: Bool) { root.isHidden = hidden }
}

/// 2D horde block: one sprite per figure, laid out through the fake perspective.
@MainActor
private final class NeonHordeBlock: HordeVisual {
    let root = SKNode()
    private var sprites: [SKSpriteNode] = []
    var node: SKNode { root }

    init(texture: SKTexture) {
        for _ in 0..<HordeBlock.count {
            let s = SKSpriteNode(texture: texture, size: CGSize(width: 16, height: 16))
            root.addChild(s)
            sprites.append(s)
        }
    }

    func configure(alive: Int) {
        for (i, s) in sprites.enumerated() { s.isHidden = i >= alive }
    }

    func kill(index: Int) { sprites[index].isHidden = true }

    func update(y: CGFloat, perspective p: Perspective, time: Double) {
        let span = GameScene.hordeSpan
        for (i, s) in sprites.enumerated() where !s.isHidden {
            let c = i % HordeBlock.cols, r = i / HordeBlock.cols
            let wx = -span + CGFloat(c) * 2 * span / CGFloat(HordeBlock.cols - 1)
            let fy = y + CGFloat(r) * HordeBlock.rowSpacing
            s.position = CGPoint(x: p.x(wx, fy), y: fy)
            s.setScale(p.scale(fy))
            s.zPosition = -fy * 0.001
        }
    }

    func setHidden(_ hidden: Bool) { root.isHidden = hidden }
}
