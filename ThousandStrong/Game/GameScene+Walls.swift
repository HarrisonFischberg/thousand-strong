import SpriteKit

/// One segment of the wooden wall that runs across the whole bridge at a fixed depth, like the
/// reference's gate. `side` is -1 / +1 for the panels across the side lanes and 0 for the gate
/// across the middle. While a segment stands it soaks up every shot fired through it:
///  - a side panel holds that lane's tile column back and is rebuilt a while after it breaks,
///    tougher each time;
///  - the middle gate holds the horde (and the boss) back. It carries the big number plate and
///    stays down once the squad has shot it open, so the horde then advances.
@MainActor
final class Gate {
    let visual: GateVisual
    let side: CGFloat
    var hp = 0.0
    var maxHP = 0.0
    var alive = false
    var builds = 0
    var rebuildAt: Double?
    /// Recent damage in short buckets (`GameScene.elapsed`, HP), so the boss can tell a squad
    /// really shooting the gate from a stray graze.
    private var recentHits: [(at: Double, damage: Double)] = []

    init(visual: GateVisual, side: CGFloat) {
        self.visual = visual
        self.side = side
    }

    var isMiddle: Bool { side == 0 }

    func recordHit(_ damage: Double, at now: Double) {
        if let last = recentHits.last, now - last.at < 0.25 {
            recentHits[recentHits.count - 1].damage += damage
        } else {
            recentHits.append((now, damage))
        }
        recentHits.removeAll { now - $0.at > 5 }
    }

    /// HP of damage taken in the last `window` seconds.
    func damage(inLast window: Double, now: Double) -> Double {
        recentHits.reduce(0) { now - $1.at < window ? $0 + $1.damage : $0 }
    }
}

extension GameScene {
    /// Where the wall line stands: a little below the middle of the road, like the reference.
    var wallY: CGFloat { Self.wallY(squadY: squadY, horizonY: p.horizonY) }
    static func wallY(squadY: CGFloat, horizonY: CGFloat) -> CGFloat { squadY + (horizonY - squadY) * 0.32 }
    /// Lane-space gap between a panel and the first tile (or horde rank) queued behind it.
    static let wallGap: CGFloat = 22
    static let wallRebuildDelay = 9.0
    static let maxUnitPanelHP = 84.0

    /// The unit lane's panel is flimsy (the reference's "1"); the power lane's holds the +99s
    /// and big pickups, so it carries the level's full gate HP. The middle gate has its own HP.
    func wallHP(side: CGFloat, builds: Int) -> Double {
        if side == 0 { return config.level.hordeWallHP }
        // The unit panel never gets sturdier than level 20's (84): past it the generated gates keep
        // growing for the middle gate's sake, and a thick unit panel would starve the squad of tiles.
        let base = side == unitSide ? min(Double(config.level.gateHP) * 0.08, Self.maxUnitPanelHP) : Double(config.level.gateHP)
        return max(1, (base * pow(1.35, Double(builds))).rounded())
    }

    /// Lane-space line the horde's front rank (and anything marching with it) waits at while the
    /// middle gate stands; nil once it is down or on levels without one.
    var hordeHoldY: CGFloat? {
        standingWall(side: 0) != nil ? wallY + Self.wallGap : nil
    }

    func updateWalls(_ dt: Double) {
        guard config.level.gateHP > 0 else { return }
        if gates.isEmpty { buildWallLine() }
        for g in gates {
            if !g.alive, let at = g.rebuildAt, elapsed >= at, !laneItemNearWall(side: g.side) {
                buildWall(g)
            }
            g.visual.update(y: wallY, side: g.side, hp: Double(config.level.displayHP(g.hp)),
                            maxHP: Double(config.level.displayHP(g.maxHP)), perspective: p)
        }
    }

    /// Raises the wall across the whole bridge: side panels plus the middle gate.
    func buildWallLine() {
        guard gates.isEmpty, config.level.gateHP > 0 else { return }
        var sides: [CGFloat] = [-1, 1]
        if config.level.hordeWallHP > 0 { sides.insert(0, at: 1) }
        for side in sides {
            let g = Gate(visual: art.makeGate(), side: side)
            g.visual.node.zPosition = 12
            world.addChild(g.visual.node)
            gates.append(g)
            buildWall(g)
        }
    }

    func buildWall(_ g: Gate) {
        g.maxHP = wallHP(side: g.side, builds: g.builds)
        g.hp = g.maxHP
        g.builds += 1
        g.alive = true
        g.rebuildAt = nil
        if g.isMiddle, let b = boss {
            b.heldTime = 0
            b.gateTime = 0
            b.lastFireAt = -.infinity
            b.warnedOverGate = false
            b.warnSlammed = false
        }
        g.visual.rebuild()
    }

    /// A panel never rises through a tile that is crossing the wall line. Tiles queued at the
    /// gap behind it (where they wait for a standing panel anyway) don't count.
    func laneItemNearWall(side: CGFloat) -> Bool {
        let y = wallY
        return sideItems.active.contains { $0.isAlive && $0.side == side && $0.y > y - 24 && $0.y < y + Self.wallGap - 2 }
    }

    /// A broken side panel whose rebuild is due: its lane's column queues behind the wall line
    /// while the tiles already crossing it move on, so the panel rises on schedule in the gap.
    func rebuildPending(side: CGFloat) -> Bool {
        guard side != 0, standingWall(side: side) == nil,
              let g = gates.first(where: { $0.side == side }), let at = g.rebuildAt else { return false }
        return elapsed >= at
    }

    func standingWall(side: CGFloat) -> Gate? {
        gates.first { $0.alive && $0.side == side }
    }

    /// Resolves a bullet against the wall line. Swept: a bullet that crossed the line since the
    /// last frame (`prevY` up to `b.y`) hits the segment it crossed.
    func hitGate(_ b: Bullet, prevY: CGFloat) -> Bool {
        guard !gates.isEmpty else { return false }
        let y = wallY
        guard prevY <= y + 6, b.y >= y - 6 else { return false }
        let wx = p.wx(screenX: b.x, y: b.y)
        let side: CGFloat = abs(wx) > Perspective.laneEdge - 0.02 ? (wx < 0 ? -1 : 1) : 0
        guard let g = standingWall(side: side) else { return false }
        let dealt = b.damage * (b.splash > 0 ? 2 : 1)
        g.hp -= dealt
        g.recordHit(dealt, at: elapsed)
        if Int.random(in: 0..<2) == 0 {
            emitSparks(at: CGPoint(x: b.x, y: y), count: 3, tone: .reward, speed: 130)
        }
        if g.hp <= 0 { breakWall(g) }
        return true
    }

    private func breakWall(_ g: Gate) {
        guard g.alive else { return }
        g.alive = false
        g.hp = 0
        // The middle gate stays down: the horde is through.
        g.rebuildAt = g.isMiddle ? nil : elapsed + Self.wallRebuildDelay
        g.visual.shatter()
        coinsRaw += g.isMiddle ? 15 : 5
        addShake(g.isMiddle ? 9 : 5)
        // In front of the wall, on the middle lane's floor: the column behind a side panel is
        // full of tiles about to stream through, and text there would lie over their numerals.
        let x = g.isMiddle ? 0 : g.side * (Perspective.laneEdge - 0.22)
        floatText("OPEN!", at: CGPoint(x: p.x(x, wallY), y: wallY - 30), tone: .reward, size: g.isMiddle ? 26 : 20)
        AudioManager.shared.play(.gateBreak)
        Haptics.shared.play(.gateBreak)
    }
}
