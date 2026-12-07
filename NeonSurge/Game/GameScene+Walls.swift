import SpriteKit

/// A wooden wall panel across one side lane, standing at a fixed depth on the bridge. While it
/// stands it holds that lane's tile column back and soaks up every shot fired up the lane; the
/// squad shoots it down to let the tiles through. A broken panel is rebuilt a while later,
/// tougher each time. The middle of the wall line stays open for the horde.
@MainActor
final class Gate {
    let visual: GateVisual
    let side: CGFloat
    var hp = 0.0
    var maxHP = 0.0
    var alive = false
    var builds = 0
    var rebuildAt: Double?

    init(visual: GateVisual, side: CGFloat) {
        self.visual = visual
        self.side = side
    }
}

extension GameScene {
    /// Where the wall line stands: a little below the middle of the screen, like the reference.
    var wallY: CGFloat { squadY + (p.horizonY - squadY) * 0.36 }
    /// Lane-space gap between a panel and the first tile queued behind it.
    static let wallGap: CGFloat = 22
    static let wallRebuildDelay = 9.0

    /// The unit lane's panel is flimsy (the reference's "1"); the power lane's holds the +99s
    /// and big pickups, so it carries the level's full gate HP.
    func wallHP(side: CGFloat, builds: Int) -> Double {
        let base = Double(config.level.gateHP) * (side == unitSide ? 0.08 : 1)
        return max(1, (base * pow(1.35, Double(builds))).rounded())
    }

    func updateWalls(_ dt: Double) {
        guard config.level.gateHP > 0 else { return }
        if gates.isEmpty {
            for side: CGFloat in [-1, 1] {
                let g = Gate(visual: art.makeGate(), side: side)
                g.visual.node.zPosition = 12
                world.addChild(g.visual.node)
                gates.append(g)
                buildWall(g)
            }
        }
        for g in gates {
            if !g.alive, let at = g.rebuildAt, elapsed >= at, !laneItemNearWall(side: g.side) {
                buildWall(g)
            }
            g.visual.update(y: wallY, side: g.side, hp: g.hp, maxHP: g.maxHP, perspective: p)
        }
    }

    private func buildWall(_ g: Gate) {
        g.maxHP = wallHP(side: g.side, builds: g.builds)
        g.hp = g.maxHP
        g.builds += 1
        g.alive = true
        g.rebuildAt = nil
        g.visual.rebuild()
    }

    /// A panel never rises through a tile that is crossing the wall line.
    private func laneItemNearWall(side: CGFloat) -> Bool {
        let y = wallY
        return sideItems.active.contains { $0.isAlive && $0.side == side && $0.y > y - 24 && $0.y < y + Self.wallGap + 24 }
    }

    func standingWall(side: CGFloat) -> Gate? {
        gates.first { $0.alive && $0.side == side }
    }

    /// Resolves a bullet fired up a side lane against that lane's panel. Swept: a bullet that
    /// crossed the wall line since the last frame (`prevY` up to `b.y`) hits it.
    func hitGate(_ b: Bullet, prevY: CGFloat) -> Bool {
        guard !gates.isEmpty else { return false }
        let y = wallY
        guard prevY <= y + 6, b.y >= y - 6 else { return false }
        let wx = p.wx(screenX: b.x, y: b.y)
        guard abs(wx) > Perspective.laneEdge - 0.02, let g = standingWall(side: wx < 0 ? -1 : 1) else { return false }
        g.hp -= b.damage * (b.splash > 0 ? 2 : 1)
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
        g.rebuildAt = elapsed + Self.wallRebuildDelay
        g.visual.shatter()
        coinsRaw += 5
        addShake(5)
        floatText("OPEN!", at: CGPoint(x: p.x(g.side * (1 + Perspective.laneEdge) / 2, wallY), y: wallY + 30), tone: .reward, size: 20)
        AudioManager.shared.play(.gateBreak)
        Haptics.shared.play(.gateBreak)
    }
}
