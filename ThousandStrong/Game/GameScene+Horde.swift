import SpriteKit

/// One rectangular block of the horde: `cols` x `rows` foot soldiers marching in lockstep.
/// The horde is a contiguous carpet of these blocks filling the middle lane, so hundreds of
/// figures cost a few objects instead of hundreds of nodes. Row 0 is the front rank.
@MainActor
final class HordeBlock {
    nonisolated static let cols = 28
    nonisolated static let rows = 6
    nonisolated static let count = cols * rows
    nonisolated static let rowSpacing: CGFloat = 5

    let visual: HordeVisual
    var y: CGFloat = 0
    var hp = [Double](repeating: 0, count: count)
    var living = [Bool](repeating: false, count: count)
    /// First living row in each column (`rows` when the column is empty).
    var front = [Int](repeating: 0, count: cols)
    var alive = 0

    init(visual: HordeVisual) { self.visual = visual }

    var backY: CGFloat { y + CGFloat(Self.rows) * Self.rowSpacing }

    func reset(figures n: Int, hp h: Double) {
        alive = min(n, Self.count)
        for i in 0..<Self.count {
            living[i] = i < alive
            hp[i] = living[i] ? h : 0
        }
        for c in 0..<Self.cols { recomputeFront(c) }
        visual.configure(alive: alive)
    }

    func recomputeFront(_ c: Int) {
        var r = 0
        while r < Self.rows, !living[r * Self.cols + c] { r += 1 }
        front[c] = r
    }

    /// Lane-space y of the nearest living figure (infinity when empty).
    var frontY: CGFloat {
        guard let r = front.min(), r < Self.rows else { return .infinity }
        return y + CGFloat(r) * Self.rowSpacing
    }
}

extension GameScene {
    /// The carpet advances slower than the side lanes so the squad has time to grow.
    /// `-stress` marches it three times as fast so the whole horde is on screen at once.
    var hordeSpeed: CGFloat { CGFloat(config.level.enemySpeed) * 0.42 * (config.stress ? 3 : 1) }
    /// The carpet fills the middle lane right up to the tile columns, like the reference.
    nonisolated static var hordeSpan: CGFloat { Perspective.laneEdge - 0.04 }
    /// The carpet is dense: each figure is a small share of the threat and of the loot.
    static let figureContactDamage = 1.0 / 6
    static let figureCoins = 0.25 / 12

    func hordeWX(_ c: Int) -> CGFloat {
        -Self.hordeSpan + CGFloat(c) * 2 * Self.hordeSpan / CGFloat(HordeBlock.cols - 1)
    }

    func hordeColumn(wx: CGFloat) -> Int? {
        let step = 2 * Self.hordeSpan / CGFloat(HordeBlock.cols - 1)
        let c = Int(((wx + Self.hordeSpan) / step).rounded())
        return (0..<HordeBlock.cols).contains(c) ? c : nil
    }

    func hordePoint(_ block: HordeBlock, index i: Int) -> CGPoint {
        let c = i % HordeBlock.cols, r = i / HordeBlock.cols
        let y = block.y + CGFloat(r) * HordeBlock.rowSpacing
        return CGPoint(x: p.x(hordeWX(c), y), y: y)
    }

    var hordeFrontY: CGFloat { horde.map(\.frontY).min() ?? .infinity }

    /// Horde figures per brute: brutes march with the horde at one per `tankEvery * 30` figures,
    /// counted across the whole horde (not per block, so a block smaller than that still gets
    /// its share and every level with `tankEvery > 0` fields them).
    static func figuresPerTank(_ level: LevelDef) -> Int { level.tankEvery * 30 }

    /// Brutes leading the block of `n` figures that follows `spawned` figures already fielded.
    static func tanks(inBlockOf n: Int, after spawned: Int, level: LevelDef) -> Int {
        guard level.tankEvery > 0 else { return 0 }
        let per = figuresPerTank(level)
        return (spawned + n) / per - spawned / per
    }

    static func plannedTanks(_ level: LevelDef) -> Int {
        level.tankEvery > 0 ? level.enemyCount / figuresPerTank(level) : 0
    }

    // MARK: Spawning

    func updateHordeSpawning() {
        fieldPendingTanks()
        let total = config.level.enemyCount
        guard hordeSpawned < total else { return }
        if hordeSpawned == 0 {
            // The carpet is already on the bridge when the level opens, its front well up the road
            // (packed up against the gate when the level has one).
            buildWallLine()
            var y = max(squadY + (p.horizonY - squadY) * 0.4, hordeHoldY ?? 0)
            while y < p.horizonY, hordeSpawned < total {
                y = spawnHordeBlock(at: y)
            }
            return
        }
        // Keep the carpet contiguous: the next block enters as soon as the last one's back clears the horizon.
        let back = horde.last?.backY ?? -.infinity
        if back <= p.horizonY + 4 {
            spawnHordeBlock(at: max(back, p.horizonY - 20))
        }
    }

    /// Returns the new block's back edge (where the next block goes).
    @discardableResult
    private func spawnHordeBlock(at start: CGFloat) -> CGFloat {
        let y = start
        let block: HordeBlock
        if let b = hordeFree.popLast() {
            block = b
        } else {
            block = HordeBlock(visual: art.makeHordeBlock())
            block.visual.node.zPosition = 10
            world.addChild(block.visual.node)
        }
        let n = min(HordeBlock.count, config.level.enemyCount - hordeSpawned)
        let tanks = Self.tanks(inBlockOf: n, after: hordeSpawned, level: config.level)
        hordeSpawned += n
        block.y = y
        block.reset(figures: n, hp: config.level.enemyHP)
        block.visual.setHidden(false)
        horde.append(block)
        // Armored brutes lead some blocks.
        for k in 0..<tanks {
            let c = (k * 7 + hordeSpawned / HordeBlock.count * 5) % HordeBlock.cols
            if let e = spawnEnemy(kind: .tank, wx: hordeWX(c), y: y - 4) {
                e.speed = hordeSpeed
                tanksFielded += 1
            } else {
                pendingTanks.append(hordeWX(c))      // the enemy pool is full: it marches in later
            }
        }
        return block.backY
    }

    /// Brutes that found the enemy pool full enter at the far end as soon as it has room.
    private func fieldPendingTanks() {
        while let wx = pendingTanks.first, let e = spawnEnemy(kind: .tank, wx: wx, y: p.horizonY) {
            e.speed = hordeSpeed
            tanksFielded += 1
            pendingTanks.removeFirst()
        }
    }

    // MARK: Update

    func updateHorde(_ dt: CGFloat) {
        // When the squad has cut the carpet back to the far end of the bridge, the ranks behind
        // hurry forward so the road never sits empty (and the boss isn't kept waiting).
        let far = hordeFrontY - squadY > (p.horizonY - squadY) * 0.4
        var step = hordeSpeed * dt * (far ? 3 : 1)
        // A standing gate holds the whole carpet: it stops with its front rank at the gate
        // and nothing advances until the squad shoots the gate down.
        if let hold = hordeHoldY { step = max(0, min(step, hordeFrontY - hold)) }
        let contact = squadY + 8
        for block in horde {
            block.y -= step
            if block.y <= contact {
                for c in 0..<HordeBlock.cols {
                    while block.front[c] < HordeBlock.rows,
                          block.y + CGFloat(block.front[c]) * HordeBlock.rowSpacing <= contact {
                        let i = block.front[c] * HordeBlock.cols + c
                        damageSquad(Self.figureContactDamage, fromBoss: false)
                        if Int.random(in: 0..<3) == 0 {
                            emitSparks(at: hordePoint(block, index: i), count: 3, tone: .danger, speed: 120)
                        }
                        killFigure(block, index: i, reward: false)
                    }
                }
            }
            block.visual.update(y: block.y, perspective: p, time: elapsed)
        }
        var i = 0
        while i < horde.count {
            if horde[i].alive <= 0 {
                let b = horde.remove(at: i)
                b.visual.setHidden(true)
                hordeFree.append(b)
            } else {
                i += 1
            }
        }
    }

    func killFigure(_ block: HordeBlock, index i: Int, reward: Bool) {
        guard block.living[i] else { return }
        block.living[i] = false
        block.hp[i] = 0
        block.alive -= 1
        cleared += 1
        block.visual.kill(index: i)
        block.recomputeFront(i % HordeBlock.cols)
        guard reward else { return }
        kills += 1
        coinsRaw += Self.figureCoins
        if kills % 3 == 0 {
            emitSparks(at: hordePoint(block, index: i), count: 10, tone: .reward, speed: 160)
        }
    }

    // MARK: Collisions

    /// Resolves a bullet against the carpet. Damage that overkills a figure carries on to the
    /// figures behind it in the same column, so a big squad's volleys mow down several ranks.
    /// Swept: a fast bullet that crossed a whole block this frame still hits it.
    func hitHorde(_ b: Bullet, prevY: CGFloat) -> Bool {
        // The carpet waits behind the standing gate, out of reach.
        guard standingWall(side: 0) == nil else { return false }
        for block in horde where block.alive > 0 {
            guard b.y >= block.y - 10, prevY <= block.backY else { continue }
            guard let c = hordeColumn(wx: p.wx(screenX: b.x, y: b.y)) else { return false }
            var r = block.front[c]
            guard r < HordeBlock.rows, b.y >= block.y + CGFloat(r) * HordeBlock.rowSpacing - 10 else { continue }
            if b.splash > 0 {
                explode(at: hordePoint(block, index: r * HordeBlock.cols + c), radius: b.splash, damage: b.damage)
                return true
            }
            var dmg = b.damage
            var hits = 0
            while dmg > 0, r < HordeBlock.rows, hits < 6 {
                let i = r * HordeBlock.cols + c
                let before = block.hp[i]
                block.hp[i] -= dmg
                dmg -= before
                hits += 1
                if block.hp[i] <= 0 {
                    killFigure(block, index: i, reward: true)
                    r = block.front[c]
                } else {
                    break
                }
            }
            if hits > 0 { AudioManager.shared.play(.hit) }
            b.pierce -= 1
            return b.pierce <= 0
        }
        return false
    }

    /// Splash against the carpet. The ranks are packed so tightly that a full-radius blast at full
    /// damage would clear a hundred figures, so a blast here shares `splashBudget` times the
    /// rocket's damage among the figures it catches and stops after `maxSplashKills`.
    static let maxSplashKills = 12
    static let splashBudget = 1.2

    func explodeHorde(at pt: CGPoint, radius full: CGFloat, damage: Double, fromAir: Bool = false) {
        guard fromAir || standingWall(side: 0) == nil else { return }
        let radius = full * 0.7
        let r2 = radius * radius
        var caught = 0
        for block in horde where block.alive > 0 {
            guard pt.y + radius >= block.y, pt.y - radius <= block.backY else { continue }
            for i in 0..<HordeBlock.count where block.living[i] {
                let q = hordePoint(block, index: i)
                let dx = q.x - pt.x, dy = q.y - pt.y
                if dx * dx + dy * dy < r2 { caught += 1 }
            }
        }
        guard caught > 0 else { return }
        let share = max(damage * Self.splashBudget / Double(caught), damage * 0.25)
        var kills = 0
        for block in horde where block.alive > 0 {
            guard pt.y + radius >= block.y, pt.y - radius <= block.backY else { continue }
            for i in 0..<HordeBlock.count where block.living[i] {
                let q = hordePoint(block, index: i)
                let dx = q.x - pt.x, dy = q.y - pt.y
                if dx * dx + dy * dy < r2 {
                    block.hp[i] -= share
                    if block.hp[i] <= 0 {
                        killFigure(block, index: i, reward: true)
                        kills += 1
                        if kills >= Self.maxSplashKills { return }
                    }
                }
            }
        }
    }

    /// Screen positions of the closest living figure in each column (for aimed volleys).
    /// Fills `out` in place so firing doesn't allocate every frame.
    func hordeFront(into out: inout [CGPoint]) {
        for c in 0..<HordeBlock.cols {
            for block in horde where block.front[c] < HordeBlock.rows {
                let y = block.y + CGFloat(block.front[c]) * HordeBlock.rowSpacing
                if y > squadY + 20 { out.append(CGPoint(x: p.x(hordeWX(c), y), y: y)) }
                break
            }
        }
    }
}
