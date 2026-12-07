import SpriteKit

final class BossBeam {
    let warn = SKSpriteNode()
    let ray = SKSpriteNode()
    var x: CGFloat = 0
    var timer = 0.0
    var phase = 0          // 0 idle, 1 warning, 2 firing
    var tick = 0.0
}

final class BossState {
    let kind: BossKind
    let node: SKSpriteNode
    let ring: SKSpriteNode
    var hp: Double
    let maxHP: Double
    var wx: CGFloat = 0
    var y: CGFloat
    var targetY: CGFloat
    var minY: CGFloat
    var time = 0.0
    var attackTimer = 2.5
    var secondaryTimer = 4.0
    var spiral: CGFloat = 0
    var hitRadius: CGFloat = 60
    var pendingDamage = 0.0
    var damageTextTimer = 0.0
    var flashTimer: CGFloat = 0
    var beams: [BossBeam] = []
    var entered: Bool { y <= targetY + 1 }

    init(kind: BossKind, hp: Double, node: SKSpriteNode, ring: SKSpriteNode, y: CGFloat, targetY: CGFloat, minY: CGFloat) {
        self.kind = kind
        self.hp = hp
        self.maxHP = hp
        self.node = node
        self.ring = ring
        self.y = y
        self.targetY = targetY
        self.minY = minY
    }
}

extension GameScene {
    func spawnBoss(_ kind: BossKind) {
        let tex = Textures.shared
        let node = SKSpriteNode(texture: tex.bosses[kind])
        node.zPosition = 25
        let halo = SKSpriteNode(texture: tex.glow)
        halo.size = CGSize(width: 300, height: 300)
        halo.color = kind == .hiveMother ? Palette.green : (kind == .lancerArray ? Palette.orange : Palette.magenta)
        halo.colorBlendFactor = 1
        halo.alpha = 0.45
        halo.blendMode = .add
        halo.zPosition = -1
        node.addChild(halo)
        let ring = SKSpriteNode(texture: tex.bossRing)
        ring.size = CGSize(width: 260, height: 260)
        ring.blendMode = .add
        ring.isHidden = !(kind == .nullCore || kind == .prismWarden)
        node.addChild(ring)
        world.addChild(node)

        let b = BossState(kind: kind, hp: config.level.bossHP, node: node, ring: ring,
                          y: p.horizonY + 140, targetY: size.height * 0.64, minY: size.height * 0.5)
        for _ in 0..<3 {
            let beam = BossBeam()
            for (n, color, alpha) in [(beam.warn, Palette.red, CGFloat(0.35)), (beam.ray, UIColor.white, CGFloat(1))] {
                n.texture = tex.beam
                n.color = color
                n.colorBlendFactor = color == .white ? 0 : 1
                n.blendMode = .add
                n.anchorPoint = CGPoint(x: 0.5, y: 0)
                n.alpha = alpha
                n.isHidden = true
                n.zPosition = 44
                world.addChild(n)
            }
            beam.ray.color = Palette.orange
            beam.ray.colorBlendFactor = 0.5
            b.beams.append(beam)
        }
        boss = b
        showBanner(text: kind.displayName.uppercased(), color: Palette.red, arrows: false, duration: 2.0)
        AudioManager.shared.play(.warning)
    }

    func updateBoss(_ dt: Double) {
        guard let b = boss else { return }
        b.time += dt
        let fdt = CGFloat(dt)
        if b.entered {
            b.targetY = max(b.minY, b.targetY - 2.5 * fdt)
            b.y = b.targetY
        } else {
            b.y = max(b.targetY, b.y - 70 * fdt)
        }
        b.wx = sin(CGFloat(b.time) * 0.45) * 0.38
        let sc = p.scale(b.y)
        let display = 300 * sc
        b.node.size = CGSize(width: display, height: display)
        b.hitRadius = display * 0.4
        b.node.position = CGPoint(x: p.x(b.wx, b.y), y: b.y)
        b.ring.size = CGSize(width: 260 / 220 * display / 1.0 * 0.85, height: 260 / 220 * display * 0.85)
        b.ring.zRotation += fdt * (b.kind == .nullCore ? 1.2 : -0.6)
        if b.kind == .prismWarden { b.node.zRotation = sin(CGFloat(b.time) * 0.8) * 0.15 }

        if b.flashTimer > 0 {
            b.flashTimer -= fdt
            b.node.colorBlendFactor = b.flashTimer > 0 ? 0.5 : 0
        }
        b.damageTextTimer -= dt
        if b.pendingDamage > 0, b.damageTextTimer <= 0 {
            floatText("-\(Int(b.pendingDamage.rounded()))",
                      at: CGPoint(x: b.node.position.x + .random(in: -40...40), y: b.y + b.hitRadius * 0.6),
                      color: Palette.gold, size: 17)
            b.pendingDamage = 0
            b.damageTextTimer = 0.2
        }

        updateBeams(b, dt)
        guard b.entered, finishAt == nil else { return }
        b.attackTimer -= dt
        b.secondaryTimer -= dt
        let origin = CGPoint(x: b.node.position.x, y: b.y - b.hitRadius * 0.7)
        switch b.kind {
        case .prismWarden:
            if b.attackTimer <= 0 { b.attackTimer = 2.0; fireFan(from: origin, count: 5, spread: 0.55, speed: 230) }
        case .hiveMother:
            if b.attackTimer <= 0 { b.attackTimer = 3.2; spawnMinions(around: b, count: 7, kind: .runner) }
            if b.secondaryTimer <= 0 { b.secondaryTimer = 2.2; fireFan(from: origin, count: 3, spread: 0.25, speed: 250) }
        case .lancerArray:
            if b.attackTimer <= 0 {
                b.attackTimer = 2.8
                startBeam(b, x: p.x(squadX, squadY))
                startBeam(b, x: p.x(CGFloat.random(in: -0.8...0.8), squadY))
            }
            if b.secondaryTimer <= 0 { b.secondaryTimer = 1.7; fireFan(from: origin, count: 2, spread: 0.4, speed: 260) }
        case .nullCore:
            b.spiral += fdt * 2.6
            if b.secondaryTimer <= 0 {
                b.secondaryTimer = 0.16
                for k in 0..<2 {
                    // Spiral arms only sweep the lower half so shots always head toward the squad.
                    let a = -CGFloat.pi / 2 + sin(b.spiral + CGFloat(k) * .pi) * 1.1
                    fireShot(from: origin, angle: a, speed: 200)
                }
            }
            if b.attackTimer <= 0 {
                b.attackTimer = 4.5
                startBeam(b, x: p.x(squadX, squadY))
                spawnMinions(around: b, count: 6, kind: .grunt)
            }
        }
    }

    func damageBoss(_ amount: Double, at pt: CGPoint) {
        guard let b = boss, b.hp > 0 else { return }
        b.hp -= amount
        b.pendingDamage += amount
        b.flashTimer = 0.06
        if Int.random(in: 0..<3) == 0 { emitSparks(at: pt, count: 1, color: Palette.gold, speed: 120) }
        if b.hp <= 0 { killBoss(b) }
    }

    private func killBoss(_ b: BossState) {
        bigExplosion(at: b.node.position, color: Palette.magenta)
        bigExplosion(at: b.node.position, color: Palette.gold)
        addShake(16)
        AudioManager.shared.play(.bossHit)
        Haptics.shared.play(.bossHit)
        b.node.removeFromParent()
        for beam in b.beams { beam.warn.removeFromParent(); beam.ray.removeFromParent() }
        for s in shots.active { s.isAlive = false; s.node.isHidden = true }
        shots.compact()
        kills += 1
        boss = nil
    }

    private func fireFan(from origin: CGPoint, count: Int, spread: CGFloat, speed: CGFloat) {
        let target = CGPoint(x: p.x(squadX, squadY), y: squadY)
        let base = atan2(target.y - origin.y, target.x - origin.x)
        for i in 0..<count {
            let off = count == 1 ? 0 : (CGFloat(i) / CGFloat(count - 1) - 0.5) * spread * 2
            fireShot(from: origin, angle: base + off, speed: speed)
        }
    }

    private func fireShot(from origin: CGPoint, angle: CGFloat, speed: CGFloat) {
        guard let s = shots.spawn() else { return }
        s.x = origin.x
        s.y = origin.y
        s.vx = cos(angle) * speed
        s.vy = sin(angle) * speed
        s.node.isHidden = false
        s.node.position = origin
    }

    private func spawnMinions(around b: BossState, count: Int, kind: EnemyKind) {
        for i in 0..<count {
            let wx = b.wx + (CGFloat(i) / CGFloat(max(count - 1, 1)) - 0.5) * 0.6
            spawnEnemy(kind: kind, wx: wx, y: b.y - b.hitRadius * 0.5)
        }
    }

    func updateBossShots(_ dt: CGFloat) {
        let sq = CGPoint(x: p.x(squadX, squadY), y: squadY)
        let reach = 26 + min(CGFloat(renderedUnits), 40) * 0.6
        let dmg = 1.5 + Double(config.level.number) * 0.15
        for s in shots.active where s.isAlive {
            s.x += s.vx * dt
            s.y += s.vy * dt
            s.node.position = CGPoint(x: s.x, y: s.y)
            let dx = s.x - sq.x, dy = s.y - sq.y
            if dx * dx + dy * dy < reach * reach {
                damageSquad(dmg, fromBoss: true)
                emitSparks(at: CGPoint(x: s.x, y: s.y), count: 6, color: Palette.red, speed: 150)
                s.isAlive = false
                s.node.isHidden = true
            } else if s.y < -20 || s.x < -30 || s.x > size.width + 30 {
                s.isAlive = false
                s.node.isHidden = true
            }
        }
        shots.compact()
    }

    // MARK: Beams

    private func startBeam(_ b: BossState, x: CGFloat) {
        guard let beam = b.beams.first(where: { $0.phase == 0 }) else { return }
        beam.phase = 1
        beam.timer = 1.1
        beam.x = x
        beam.warn.isHidden = false
    }

    private func updateBeams(_ b: BossState, _ dt: Double) {
        let top = b.y - b.hitRadius * 0.5
        let sqX = p.x(squadX, squadY)
        for beam in b.beams where beam.phase != 0 {
            beam.timer -= dt
            beam.warn.position = CGPoint(x: beam.x, y: 0)
            beam.warn.size = CGSize(width: 34, height: top)
            beam.warn.alpha = 0.2 + 0.25 * CGFloat(abs(sin(b.time * 14)))
            beam.ray.position = CGPoint(x: beam.x, y: 0)
            beam.ray.size = CGSize(width: 40 + 8 * CGFloat(sin(b.time * 40)), height: top)
            if beam.phase == 1, beam.timer <= 0 {
                beam.phase = 2
                beam.timer = 0.5
                beam.warn.isHidden = true
                beam.ray.isHidden = false
                addShake(4)
            } else if beam.phase == 2 {
                beam.tick -= dt
                if beam.tick <= 0, abs(sqX - beam.x) < 34 {
                    beam.tick = 0.2
                    damageSquad(2 + Double(config.level.number) * 0.2, fromBoss: true)
                }
                if beam.timer <= 0 {
                    beam.phase = 0
                    beam.ray.isHidden = true
                }
            }
        }
    }

    /// Screen x positions the autoplay pilot should avoid.
    var dangerXs: [CGFloat] {
        guard let b = boss else { return [] }
        return b.beams.filter { $0.phase != 0 }.map(\.x)
    }
}
