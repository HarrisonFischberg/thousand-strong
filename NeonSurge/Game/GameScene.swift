import SpriteKit

struct RunConfig {
    let level: LevelDef
    let weapon: Weapon
    let fireRate: Double
    let damage: Double
    let startSquad: Int
    let unitHP: Double
    let coinBonus: Double
    let powerDuration: Double
    let autoplay: Bool
    let reduceMotion: Bool
}

struct HUDSnapshot: Equatable {
    var squad = 0
    var coins = 0
    var progress = 0.0
    var bossName: String?
    var bossHealth = 0.0
    var powers: [String] = []
    var weapon = ""
}

@MainActor
protocol GameSceneDelegate: AnyObject {
    func scene(_ scene: GameScene, updated hud: HUDSnapshot)
    func scene(_ scene: GameScene, finished result: RunResult)
}

final class GameScene: SKScene {
    static let renderCap = 40
    static let squadCap = 999

    let config: RunConfig
    weak var gameDelegate: GameSceneDelegate?

    var p = Perspective()
    let world = SKNode()
    let road = RoadNode()
    let banner = SKNode()
    let flash = SKSpriteNode(color: Palette.red, size: .zero)

    let enemies: Pool<Enemy>
    let bullets: Pool<Bullet>
    let particles: Pool<Particle>
    let texts: Pool<FloatText>
    let shots: Pool<BossShot>
    let sideItems: Pool<SideEntity>

    // Squad
    var squadCount: Int
    var peakSquad: Int
    var squadX: CGFloat = 0
    var squadY: CGFloat = 130
    var squadDamage = 0.0
    var unitNodes: [SKSpriteNode] = []
    var unitSlots: [CGPoint] = []
    let squadLabel = SKLabelNode(fontNamed: "AvenirNext-Heavy")
    let shieldNode = SKSpriteNode()
    var shownSquadCount = -1

    // Run state
    var elapsed = 0.0
    var lastTime: TimeInterval = 0
    var isGamePaused = false
    var autoplay: Bool
    var spawnedEnemies = 0
    var kills = 0
    var coinsRaw = 0.0
    var spawnAccumulator = 0.0
    var rng: SeededRNG
    var unitItemIndex = 0
    var powerItemIndex = 0
    var unitSide: CGFloat = -1
    var nextSwapIndex = 0
    var swapWarningUntil: Double?
    var fireAccumulator = 0.0
    var fireIndex = 0
    var powerTimers: [PowerUp: Double] = [:]
    var tempWeapon: Weapon?
    var tempWeaponTimer = 0.0
    var boss: BossState?
    var bossSpawned = false
    var finishAt: Double?
    var won = false
    var shake: CGFloat = 0
    var hudTimer = 0.0
    var lastBossHitFX = 0.0
    var bins: [[Int]] = []
    let binHeight: CGFloat = 28
    var lastTouchX: CGFloat?
    var autoTarget: CGFloat = 0
    private var didSetup = false

    init(config: RunConfig) {
        self.config = config
        squadCount = config.startSquad
        peakSquad = config.startSquad
        autoplay = config.autoplay
        rng = SeededRNG(seed: UInt64(config.level.number * 7919))
        let tex = Textures.shared
        enemies = Pool(capacity: 320) { Enemy() }
        bullets = Pool(capacity: 360) { Bullet() }
        particles = Pool(capacity: 700) { Particle() }
        texts = Pool(capacity: 32) { FloatText() }
        shots = Pool(capacity: 140) { BossShot() }
        sideItems = Pool(capacity: 16) { SideEntity() }
        _ = tex
        super.init(size: CGSize(width: 402, height: 874))
        scaleMode = .resizeFill
        anchorPoint = .zero
        backgroundColor = Palette.night
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    override func didMove(to view: SKView) {
        guard !didSetup else { return }
        didSetup = true
        view.isMultipleTouchEnabled = false
        buildNodes()
        relayout()
    }

    override func didChangeSize(_ oldSize: CGSize) {
        super.didChangeSize(oldSize)
        if didSetup { relayout() }
    }

    // MARK: Setup

    private func buildNodes() {
        let tex = Textures.shared
        addChild(world)
        world.addChild(road)

        for e in enemies.activeAndFree { e.node.isHidden = true; world.addChild(e.node) }
        for b in bullets.activeAndFree {
            b.node.isHidden = true
            b.node.blendMode = .add
            b.node.zPosition = 20
            world.addChild(b.node)
        }
        for pt in particles.activeAndFree {
            pt.node.isHidden = true
            pt.node.zPosition = 40
            world.addChild(pt.node)
        }
        for s in shots.activeAndFree {
            s.node.texture = tex.orb
            s.node.size = CGSize(width: 22, height: 22)
            s.node.blendMode = .add
            s.node.zPosition = 45
            s.node.isHidden = true
            world.addChild(s.node)
        }
        for t in texts.activeAndFree {
            t.node.isHidden = true
            t.node.fontSize = 18
            t.node.zPosition = 60
            t.node.verticalAlignmentMode = .center
            world.addChild(t.node)
        }
        for s in sideItems.activeAndFree {
            s.node.isHidden = true
            s.node.blendMode = .add
            s.node.colorBlendFactor = 1
            s.node.zPosition = 15
            s.label.verticalAlignmentMode = .center
            s.label.zPosition = 2
            s.icon.zPosition = 1
            s.icon.blendMode = .add
            s.icon.colorBlendFactor = 1
            s.bar.texture = tex.pixel
            s.bar.anchorPoint = CGPoint(x: 0, y: 0.5)
            s.bar.zPosition = 2
            s.bar.colorBlendFactor = 1
            s.node.addChild(s.label)
            s.node.addChild(s.icon)
            s.node.addChild(s.bar)
            world.addChild(s.node)
        }

        for _ in 0..<Self.renderCap {
            let n = SKSpriteNode(texture: tex.unit, size: CGSize(width: 24, height: 24))
            n.zPosition = 30
            n.isHidden = true
            world.addChild(n)
            unitNodes.append(n)
        }
        unitSlots = Self.formationSlots(count: Self.renderCap, spacing: 15)

        shieldNode.texture = tex.glow
        shieldNode.color = Palette.cyan
        shieldNode.colorBlendFactor = 1
        shieldNode.blendMode = .add
        shieldNode.alpha = 0
        shieldNode.zPosition = 29
        world.addChild(shieldNode)

        squadLabel.fontSize = 17
        squadLabel.fontColor = .white
        squadLabel.zPosition = 50
        squadLabel.verticalAlignmentMode = .center
        world.addChild(squadLabel)

        flash.anchorPoint = .zero
        flash.alpha = 0
        flash.zPosition = 200
        flash.blendMode = .add
        addChild(flash)

        banner.zPosition = 150
        banner.isHidden = true
        addChild(banner)

        road.setLaneRoles(unitSide: unitSide, animated: false)
    }

    private func relayout() {
        p = Perspective(size: size)
        squadY = max(118, size.height * 0.15)
        road.layout(size: size, perspective: p)
        road.setLaneRoles(unitSide: unitSide, animated: false)
        flash.size = size
        bins = Array(repeating: [], count: Int(size.height / binHeight) + 3)
        for i in bins.indices { bins[i].reserveCapacity(64) }
        buildBanner()
    }

    /// Hexagonal rings around the squad center, squashed vertically for the road tilt.
    static func formationSlots(count: Int, spacing: CGFloat) -> [CGPoint] {
        var slots = [CGPoint.zero]
        var ring = 1
        while slots.count < count {
            let n = ring * 6
            for i in 0..<n where slots.count < count {
                let a = CGFloat(i) / CGFloat(n) * 2 * .pi + (ring % 2 == 0 ? 0.25 : 0)
                slots.append(CGPoint(x: cos(a) * spacing * CGFloat(ring), y: sin(a) * spacing * CGFloat(ring) * 0.55))
            }
            ring += 1
        }
        return slots
    }

    // MARK: Loop

    override func update(_ currentTime: TimeInterval) {
        defer { lastTime = currentTime }
        guard lastTime > 0, !isGamePaused else { return }
        let dt = min(currentTime - lastTime, 1.0 / 30.0)
        let fdt = CGFloat(dt)
        elapsed += dt

        road.update(dt: fdt)
        updateSpawning(dt)
        updateSwap(dt)
        if autoplay { updateAutoplay(fdt) }
        updateSquad(fdt)
        updateFiring(dt)
        rebuildBins()
        updateBullets(fdt)
        updateEnemies(fdt)
        updateSideItems(fdt)
        updateBoss(dt)
        updateBossShots(fdt)
        updateEffects(fdt)
        updateTimers(dt)
        checkEnd(dt)

        enemies.compact()
        bullets.compact()
        sideItems.compact()

        hudTimer -= dt
        if hudTimer <= 0 {
            hudTimer = 0.1
            gameDelegate?.scene(self, updated: hudSnapshot())
        }
    }

    func setPaused(_ paused: Bool) {
        isGamePaused = paused
        self.isPaused = paused
    }

    var currentWeapon: Weapon { tempWeapon ?? config.weapon }

    private func hudSnapshot() -> HUDSnapshot {
        let total = Double(config.level.enemyCount) + (config.level.isBossLevel ? Double(config.level.enemyCount) * 0.25 : 0)
        var done = Double(kills)
        if let boss { done += (1 - boss.hp / boss.maxHP) * Double(config.level.enemyCount) * 0.25 }
        var powers = PowerUp.allCases.compactMap { p -> String? in
            guard let t = powerTimers[p], t > 0 else { return nil }
            return "\(p.title) \(Int(t.rounded(.up)))s"
        }
        if let w = tempWeapon { powers.append("\(w.title) \(Int(tempWeaponTimer.rounded(.up)))s") }
        return HUDSnapshot(
            squad: max(squadCount, 0),
            coins: Int(coinsRaw * config.coinBonus),
            progress: min(1, done / max(total, 1)),
            bossName: boss.map { $0.kind.displayName },
            bossHealth: boss.map { max(0, $0.hp / $0.maxHP) } ?? 0,
            powers: powers,
            weapon: currentWeapon.title)
    }

    private func updateTimers(_ dt: Double) {
        for (k, v) in powerTimers where v > 0 { powerTimers[k] = v - dt }
        if tempWeapon != nil {
            tempWeaponTimer -= dt
            if tempWeaponTimer <= 0 { tempWeapon = nil }
        }
    }

    // MARK: End of run

    private func checkEnd(_ dt: Double) {
        if let finishAt {
            if elapsed >= finishAt {
                self.finishAt = .infinity
                deliverResult()
            }
            return
        }
        if squadCount <= 0 {
            squadCount = 0
            won = false
            finishAt = elapsed + 1.4
            AudioManager.shared.play(.lose)
            Haptics.shared.play(.lose)
            bigExplosion(at: CGPoint(x: p.x(squadX, squadY), y: squadY), color: Palette.cyan)
            return
        }
        let hordeDone = spawnedEnemies >= config.level.enemyCount && enemies.active.isEmpty
        let bossDone = !config.level.isBossLevel || (bossSpawned && boss == nil)
        if hordeDone && bossDone {
            won = true
            finishAt = elapsed + 1.2
            coinsRaw += Double(config.level.clearBonus + config.level.bossBonus)
            AudioManager.shared.play(.win)
            Haptics.shared.play(.win)
            showBanner(text: "LEVEL CLEAR", color: Palette.cyan, arrows: false, duration: 1.2)
        }
    }

    private func deliverResult() {
        let ratio = Double(squadCount) / Double(max(peakSquad, 1))
        let stars = won ? (ratio >= 0.6 ? 3 : ratio >= 0.3 ? 2 : 1) : 0
        let result = RunResult(level: config.level.number, won: won, stars: stars,
                               coins: Int(coinsRaw * config.coinBonus), squadLeft: squadCount, kills: kills)
        gameDelegate?.scene(self, finished: result)
    }

    // MARK: Touch

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        lastTouchX = touches.first?.location(in: self).x
        autoplay = false
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard let x = touches.first?.location(in: self).x, let last = lastTouchX else { return }
        lastTouchX = x
        // Drag 1:1 with the finger at the squad's depth.
        squadX = min(max(squadX + (x - last) / p.halfWidth(squadY), -0.84), 0.84)
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) { lastTouchX = nil }
    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) { lastTouchX = nil }
}

extension Pool {
    /// All entities regardless of state; only used once at setup to parent nodes.
    var activeAndFree: [T] {
        var all: [T] = []
        while let e = spawn() { all.append(e) }
        for e in all { e.isAlive = false }
        compact()
        return all
    }
}
