import SpriteKit

struct RunConfig {
    /// The level being played (in Last Stand, the current wave: the scene swaps it between waves).
    var level: LevelDef
    let weapon: Weapon
    let fireRate: Double
    let damage: Double
    let startSquad: Int
    let unitHP: Double
    let coinBonus: Double
    let powerDuration: Double
    let autoplay: Bool
    let reduceMotion: Bool
    var stress = false
    /// Bonus soldiers already included in `startSquad` (retry reinforcements); shown as a banner.
    var reinforcements = 0
    /// Last Stand (experiment): waves keep coming until the squad falls.
    var lastStand = false
    /// `exp_air_strike`: one AIR STRIKE crate in the power lane (see GameScene+AirStrike.swift).
    var airStrike = Experiments.isOn(.airStrike)
}

struct HUDSnapshot: Equatable {
    var squad = 0
    var coins = 0
    var progress = 0.0
    var bossName: String?
    var bossHealth = 0.0
    var powers: [String] = []
    var weapon = ""
    /// Enemies defeated so far; nil unless the kill-ticker experiment is on.
    var kills: Int?
    /// Last Stand wave in play (nil in the campaign).
    var wave: Int?
}

@MainActor
protocol GameSceneDelegate: AnyObject {
    func scene(_ scene: GameScene, updated hud: HUDSnapshot)
    func scene(_ scene: GameScene, finished result: RunResult)
}

final class GameScene: SKScene {
    static let renderCap = 40
    static let squadCap = 999

    var config: RunConfig
    let art: GameArt
    weak var gameDelegate: GameSceneDelegate?

    var p = Perspective()
    let world = SKNode()
    let environment: GameEnvironment
    let banner: BannerVisual
    let hitFlash: HitFlashVisual

    let enemies: Pool<Enemy>
    let bullets: Pool<Bullet>
    let particles: Pool<Particle>
    let texts: Pool<FloatText>
    let shots: Pool<BossShot>
    let sideItems: Pool<SideEntity>

    // Squad
    var squadCount: Int
    var peakSquad: Int
    private var reinforcementsShown = false
    /// Called once when the player has really dragged (a few points of travel, not a tap's jitter).
    var onFirstDrag: (() -> Void)?
    private var dragTravel: CGFloat = 0
    static let firstDragDistance: CGFloat = 10
    /// Squad changes within a short window share one floating "+N" instead of a stack of them.
    var squadTextDelta = 0
    var squadTextAt = -1.0
    var squadTextPos = CGPoint.zero
    /// The "+N" label still on screen that further gains of the same sign add into.
    var squadLabel: (text: FloatText, serial: Int, at: Double)?
    var squadLabelTotal = 0
    var coinLabel: (text: FloatText, serial: Int, at: Double)?
    var textSerial = 0
    var coinLabelTotal = 0
    var coinLabelAt = -1.0
    /// The side lane the live coin label is collecting from (labels never merge across lanes).
    var coinLabelSide: CGFloat = 0
    var squadX: CGFloat = 0
    /// `squadLimit` as the clamp uses it: it eases inward when the formation grows a ring.
    var easedSquadLimit = GameScene.maxSquadX
    var squadY: CGFloat = 130
    var squadDamage = 0.0
    var unitNodes: [SKNode] = []
    var unitSlots: [CGPoint] = []
    let squadBadge: SquadBadgeVisual
    let shield: ShieldVisual
    var shownSquadCount = -1

    // Run state
    var elapsed = 0.0
    var lastTime: TimeInterval = 0
    var isGamePaused = false
    var autoplay: Bool
    var kills = 0
    var coinsRaw = 0.0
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
    /// This frame's shake offset (screen points), applied to the camera's shake node only.
    var shakeOffset = CGPoint.zero
    var hudTimer = 0.0
    var lastBossHitFX = 0.0
    var bins: [[Int]] = []
    let binHeight: CGFloat = 28
    var lastTouchX: CGFloat?
    /// Screen x (steady camera) the squad is pinned to while a finger is down; nil otherwise.
    var dragScreenX: CGFloat?
    var autoTarget: CGFloat = 0
    var shownWeapon: Weapon?
    var horde: [HordeBlock] = []
    var hordeFree: [HordeBlock] = []
    var hordeSpawned = 0
    /// The wall panels across the two side lanes (empty on levels without walls).
    var gates: [Gate] = []
    /// Horde figures and brutes gone for any reason (shot, or spent on the squad): drives the progress bar.
    var cleared = 0
    var plannedTanks: Int
    /// Brutes actually put on the bridge with the horde this run.
    var tanksFielded = 0
    /// Columns of brutes still to field (the enemy pool was full when their block came on).
    var pendingTanks: [CGFloat] = []
    /// Side-lane bookkeeping: items placed, and items lost because the pool was full (should stay 0).
    var sideSpawned = 0
    var sideDropped = 0
    var unitLaneNextY: CGFloat?
    var powerLaneNextY: CGFloat?
    /// Reused by firing so aiming at the front ranks doesn't allocate every frame.
    var aimBuffer: [CGPoint] = []
    /// Last Stand: the wave in play, and when the breather after a cleared wave ends.
    var wave = 1
    var waveBreakUntil: Double?
    /// The power lane as this run plays it (the level's list, plus the air strike crate when on).
    lazy var powerLane: [SideItem] = Self.powerLane(for: config.level, airStrike: config.airStrike)
    var airStrike = AirStrikeState()
    private var didSetup = false

    /// Pass a different `GameArt` to reskin the game; nil uses the placeholder neon set.
    @MainActor
    init(config: RunConfig, art: GameArt? = nil) {
        let art = art ?? NeonArt()
        self.config = config
        self.art = art
        squadCount = config.startSquad
        peakSquad = config.startSquad
        autoplay = config.autoplay
        rng = SeededRNG(seed: UInt64(config.level.number * 7919))
        environment = art.makeEnvironment()
        banner = art.makeBanner()
        hitFlash = art.makeHitFlash()
        squadBadge = art.makeSquadBadge()
        shield = art.makeShield()
        enemies = Pool(capacity: 320) { Enemy(node: art.makeEnemy()) }
        bullets = Pool(capacity: 360) { Bullet(node: art.makeBullet()) }
        particles = Pool(capacity: 700) { Particle(node: art.makeParticle()) }
        texts = Pool(capacity: 32) { FloatText(visual: art.makeFloatText()) }
        shots = Pool(capacity: 140) { BossShot(node: art.makeBossShot()) }
        // Both lanes are packed bottom to horizon with tiles, so the pool has to hold two full columns.
        sideItems = Pool(capacity: 128) { SideEntity(visual: art.makeSideItem()) }
        plannedTanks = Self.plannedTanks(config.level)
        super.init(size: CGSize(width: 402, height: 874))
        scaleMode = .resizeFill
        anchorPoint = .zero
        backgroundColor = .black
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    override func didMove(to view: SKView) {
        view.isMultipleTouchEnabled = false
        startIfNeeded()
    }

    /// Sets the scene up without an SKView (3D art drives `update` from its own render loop).
    func startHeadless(size: CGSize) {
        self.size = size
        startIfNeeded()
    }

    private func startIfNeeded() {
        guard !didSetup else { return }
        didSetup = true
        buildNodes()
        relayout()
        easedSquadLimit = squadLimit      // a big starting squad is never past the edge on frame one
    }

    /// Horizontal drag in screen points (used when touches come from SwiftUI, not SpriteKit).
    /// The squad is pinned to a screen x that moves with the finger and solved through the
    /// steady camera (no shake), which follows the squad as a direct function of its position:
    /// the squad stays under the finger and stops the moment the finger does.
    func drag(by dx: CGFloat) {
        autoplay = false
        if onFirstDrag != nil {
            dragTravel += abs(dx)
            if dragTravel >= Self.firstDragDistance {
                onFirstDrag?()
                onFirstDrag = nil
            }
        }
        let start = dragScreenX ?? art.screenX(laneX: p.x(squadX, squadY), atLaneY: squadY)
        dragScreenX = start + dx
        applyDrag()
    }

    /// How far out (lane x) the centre of a small squad may go.
    static let maxSquadX: CGFloat = 0.84

    /// How far out the squad's centre may go: a bigger formation stops sooner, so its outer
    /// soldiers stay on the deck (and so on screen) instead of hanging over the parapet.
    var squadLimit: CGFloat {
        min(Self.maxSquadX, 1 - formationReach / max(p.halfWidth(squadY), 1))
    }

    /// The finger lifted: the next drag starts from wherever the squad is.
    func endDrag() {
        dragScreenX = nil
    }

    /// Puts the squad where the drag target shows through the steady camera. The camera's slide
    /// depends on the squad's x, so solve the fixed point (each pass shrinks the error by the
    /// follow factor; four passes land well under a hundredth of a point).
    func applyDrag() {
        guard let sx = dragScreenX else { return }
        var wx = squadX
        let limit = easedSquadLimit
        for _ in 0..<4 {
            wx = p.wx(screenX: art.laneX(screenX: sx, atLaneY: squadY), y: squadY)
            squadX = min(max(wx, -limit), limit)
            environment.setCamera(squadX: p.x(squadX, squadY), shake: shakeOffset)
        }
        // At the bridge edge the target stops too, so dragging back responds at once.
        if squadX != wx { dragScreenX = art.screenX(laneX: p.x(squadX, squadY), atLaneY: squadY) }
    }

    override func didChangeSize(_ oldSize: CGSize) {
        super.didChangeSize(oldSize)
        // The drag target is in the old viewport's points: drop it so the squad doesn't jump.
        dragScreenX = nil
        if didSetup { relayout() }
    }

    // MARK: Setup

    private func buildNodes() {
        addChild(world)
        world.addChild(environment.node)

        // Layer order: side items 15, bullets 20, units 30, particles 40, boss shots 45, text 60.
        func adopt(_ node: SKNode, z: CGFloat) {
            node.isHidden = true
            node.zPosition = z
            world.addChild(node)
        }
        for e in enemies.activeAndFree { adopt(e.node, z: 10) }
        for b in bullets.activeAndFree { adopt(b.node, z: 20) }
        for pt in particles.activeAndFree { adopt(pt.node, z: 40) }
        for s in shots.activeAndFree { adopt(s.node, z: 45) }
        for t in texts.activeAndFree { adopt(t.node, z: 60) }
        for s in sideItems.activeAndFree { adopt(s.node, z: 15) }
        for _ in 0..<Self.renderCap {
            let n = art.makeUnit()
            adopt(n, z: 30)
            unitNodes.append(n)
        }
        unitSlots = Self.formationSlots(count: Self.renderCap, spacing: 12)

        shield.node.zPosition = 29
        world.addChild(shield.node)
        squadBadge.node.zPosition = 50
        world.addChild(squadBadge.node)
        hitFlash.node.zPosition = 200
        addChild(hitFlash.node)
        banner.node.zPosition = 150
        addChild(banner.node)

        environment.setLaneRoles(unitSide: unitSide, animated: false)
    }

    private func relayout() {
        p = art.perspective(for: size)
        squadY = max(118, size.height * 0.15)
        environment.layout(size: size, perspective: p)
        environment.setLaneRoles(unitSide: unitSide, animated: false)
        hitFlash.layout(size: size)
        banner.layout(size: size)
        bins = Array(repeating: [], count: Int(size.height / binHeight) + 3)
        for i in bins.indices { bins[i].reserveCapacity(64) }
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
        if config.reinforcements > 0, !reinforcementsShown {
            reinforcementsShown = true
            showBanner(text: "REINFORCEMENTS", subtitle: "+\(config.reinforcements) SOLDIERS JOIN YOU", tone: .reward, arrows: false, duration: 2.0)
        }

        environment.update(dt: fdt)
        updateSpawning(dt)
        updateSwap(dt)
        if autoplay { updateAutoplay(fdt) }
        updateSquad(fdt)
        updateFiring(dt)
        rebuildBins()
        updateBullets(fdt)
        updateAirStrike()
        updateEnemies(fdt)
        updateHorde(fdt)
        updateWalls(dt)
        flushSquadText(force: false)
        updateSideItems(fdt)
        updateBoss(dt)
        updateBossShots(fdt)
        updateEffects(fdt)
        // Keep the squad pinned under a held finger.
        applyDrag()
        // The gate numerals follow the camera, so they go on once it has moved for the frame.
        for g in gates { g.visual.placeLabels() }
        updateTimers(dt)
        syncWeaponVisual()
        checkEnd(dt)

        enemies.compact()
        bullets.compact()
        sideItems.compact()

        hudTimer -= dt
        if hudTimer <= 0 {
            if config.stress, Int(elapsed * 10) % 10 == 0 {
                print(String(format: "[stress] t=%.1f enemies=%d bullets=%d particles=%d fps=%.0f",
                             elapsed, enemies.active.count + horde.reduce(0) { $0 + $1.alive }, bullets.active.count, particles.active.count, 1 / dt))
            }
            hudTimer = 0.1
            gameDelegate?.scene(self, updated: hudSnapshot())
        }
    }

    func setPaused(_ paused: Bool) {
        let resuming = isGamePaused && !paused
        isGamePaused = paused
        if resuming { reshowGateWarning() }
        self.isPaused = paused
    }

    var currentWeapon: Weapon { tempWeapon ?? config.weapon }

    func syncWeaponVisual() {
        let w = currentWeapon
        if w != shownWeapon {
            shownWeapon = w
            art.setSquadWeapon(w)
        }
    }

    private func hudSnapshot() -> HUDSnapshot {
        // Every horde figure and brute counts once, however it went; the boss is worth a quarter of the horde.
        let horde = Double(config.level.enemyCount + plannedTanks)
        let bossShare = config.level.isBossLevel ? horde * 0.25 : 0
        var done = Double(min(cleared, config.level.enemyCount + plannedTanks))
        if let boss { done += (1 - max(boss.hp, 0) / boss.maxHP) * bossShare } else if bossSpawned { done += bossShare }
        let total = horde + bossShare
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
            weapon: currentWeapon.title,
            kills: Experiments.isOn(.killTicker) ? kills : nil,
            wave: config.lastStand ? wave : nil)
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
            art.playDefeat(at: CGPoint(x: p.x(squadX, squadY), y: squadY))
            showBanner(text: "DEFEAT", tone: .squad, arrows: false, emblem: .defeat, duration: 1.4)
            bigExplosion(at: CGPoint(x: p.x(squadX, squadY), y: squadY), tone: .squad)
            return
        }
        let hordeDone = hordeSpawned >= config.level.enemyCount && pendingTanks.isEmpty && horde.isEmpty && enemies.active.isEmpty
        let bossDone = !config.level.isBossLevel || (bossSpawned && boss == nil)
        if config.lastStand, updateLastStand(hordeDone: hordeDone) { return }
        if hordeDone && bossDone {
            won = true
            finishAt = elapsed + 1.2
            coinsRaw += Double(config.level.clearBonus + config.level.bossBonus)
            AudioManager.shared.play(.win)
            Haptics.shared.play(.win)
            showBanner(text: "VICTORY", tone: .reward, arrows: false, emblem: .victory, duration: 1.2)
        }
    }

    private func deliverResult() {
        let ratio = Double(squadCount) / Double(max(peakSquad, 1))
        let stars = won ? (ratio >= 0.6 ? 3 : ratio >= 0.3 ? 2 : 1) : 0
        let snap = hudSnapshot()
        let result = RunResult(level: config.level.number, won: won, stars: stars,
                               coins: Int(coinsRaw * config.coinBonus), squadLeft: won ? squadCount : 0, kills: kills,
                               progress: snap.progress, bossName: snap.bossName, bossHealth: snap.bossHealth,
                               wave: snap.wave)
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
        drag(by: x - last)
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) { lastTouchX = nil; endDrag() }
    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) { lastTouchX = nil; endDrag() }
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
