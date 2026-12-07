import SpriteKit

/// One rectangular block of the horde: `cols` x `rows` foot soldiers marching in lockstep.
/// The horde is a contiguous carpet of these blocks filling the middle lane, so hundreds of
/// figures cost a few objects instead of hundreds of nodes. Row 0 is the front rank.
@MainActor
final class HordeBlock {
    static let cols = 16
    static let rows = 6
    static let count = cols * rows
    static let rowSpacing: CGFloat = 12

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
    var hordeSpeed: CGFloat { CGFloat(config.level.enemySpeed) * 0.42 }
    static var hordeSpan: CGFloat { Perspective.laneEdge - 0.01 }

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

    // MARK: Spawning

    func updateHordeSpawning() {
        let total = config.level.enemyCount
        guard hordeSpawned < total else { return }
        if hordeSpawned == 0 {
            // The carpet is already on the bridge when the level opens, its front well up the road.
            var y = squadY + (p.horizonY - squadY) * 0.85
            while y < p.horizonY, hordeSpawned < total {
                spawnHordeBlock(at: y)
                y += CGFloat(HordeBlock.rows) * HordeBlock.rowSpacing
            }
            return
        }
        // Keep the carpet contiguous: the next block enters as soon as the last one's back clears the horizon.
        let back = horde.last?.backY ?? -.infinity
        if back <= p.horizonY + 4 {
            spawnHordeBlock(at: max(back, p.horizonY - 20))
        }
    }

    private func spawnHordeBlock(at y: CGFloat) {
        let block: HordeBlock
        if let b = hordeFree.popLast() {
            block = b
        } else {
            block = HordeBlock(visual: art.makeHordeBlock())
            block.visual.node.zPosition = 10
            world.addChild(block.visual.node)
        }
        let n = min(HordeBlock.count, config.level.enemyCount - hordeSpawned)
        hordeSpawned += n
        block.y = y
        block.reset(figures: n, hp: config.level.enemyHP)
        block.visual.setHidden(false)
        horde.append(block)
        // Armored brutes lead some blocks.
        if config.level.tankEvery > 0 {
            let tanks = n / (config.level.tankEvery * 4)
            for k in 0..<tanks {
                let c = (k * 7 + hordeSpawned) % HordeBlock.cols
                if let e = spawnEnemy(kind: .tank, wx: hordeWX(c), y: y - 16) { e.speed = hordeSpeed }
            }
        }
    }

    // MARK: Update

    func updateHorde(_ dt: CGFloat) {
        let step = hordeSpeed * dt
        let contact = squadY + 8
        for block in horde {
            block.y -= step
            if block.y <= contact {
                for c in 0..<HordeBlock.cols {
                    while block.front[c] < HordeBlock.rows,
                          block.y + CGFloat(block.front[c]) * HordeBlock.rowSpacing <= contact {
                        let i = block.front[c] * HordeBlock.cols + c
                        damageSquad(1, fromBoss: false)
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
        block.visual.kill(index: i)
        block.recomputeFront(i % HordeBlock.cols)
        guard reward else { return }
        kills += 1
        coinsRaw += 0.25
        if kills % 2 == 0 {
            emitSparks(at: hordePoint(block, index: i), count: 3, tone: .enemy, speed: 120)
        }
    }

    // MARK: Collisions

    /// Resolves a bullet against the carpet. Damage that overkills a figure carries on to the
    /// figures behind it in the same column, so a big squad's volleys mow down several ranks.
    func hitHorde(_ b: Bullet) -> Bool {
        for block in horde where block.alive > 0 {
            guard b.y >= block.y - 10, b.y <= block.backY else { continue }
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

    func explodeHorde(at pt: CGPoint, radius: CGFloat, damage: Double) {
        let r2 = radius * radius
        for block in horde where block.alive > 0 {
            guard pt.y + radius >= block.y, pt.y - radius <= block.backY else { continue }
            for i in 0..<HordeBlock.count where block.living[i] {
                let q = hordePoint(block, index: i)
                let dx = q.x - pt.x, dy = q.y - pt.y
                if dx * dx + dy * dy < r2 {
                    block.hp[i] -= damage
                    if block.hp[i] <= 0 { killFigure(block, index: i, reward: true) }
                }
            }
        }
    }

    /// Screen positions of the closest living figure in each column (for aimed volleys).
    func hordeFront() -> [CGPoint] {
        var out: [CGPoint] = []
        out.reserveCapacity(HordeBlock.cols)
        for c in 0..<HordeBlock.cols {
            for block in horde where block.front[c] < HordeBlock.rows {
                let y = block.y + CGFloat(block.front[c]) * HordeBlock.rowSpacing
                if y > squadY + 20 { out.append(CGPoint(x: p.x(hordeWX(c), y), y: y)) }
                break
            }
        }
        return out
    }
}
