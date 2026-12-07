import SpriteKit

/// Debug pilot for `-autoplay`: grabs good side items, avoids red gates and boss beams,
/// otherwise tracks the nearest part of the horde.
extension GameScene {
    func updateAutoplay(_ dt: CGFloat) {
        var target: CGFloat = 0
        var sum: CGFloat = 0, near = 0, close = 0
        for e in enemies.active where e.isAlive {
            if e.y < squadY + 260 { sum += e.wx; near += 1 }
            if e.y < squadY + 140 { close += 1 }
        }
        if near > 0 {
            target = sum / CGFloat(near)
        } else if let b = boss {
            target = b.wx
        }

        if close < 6 {
            var best: SideEntity?
            for s in sideItems.active where s.isAlive && !s.item.isHarmful {
                if s.y > squadY + 40, s.y < squadY + 420, best == nil || s.y < best!.y { best = s }
            }
            if let best { target = best.side * 0.8 }
        }

        for s in sideItems.active where s.isAlive && s.item.isHarmful && s.y < squadY + 220 {
            if abs(target - s.side * 0.8) < 0.35 { target = s.side * 0.2 }
        }

        let targetX = p.x(target, squadY)
        for x in dangerXs where abs(targetX - x) < 60 {
            target += targetX < x ? -0.5 : 0.5
        }
        for s in shots.active where s.isAlive && s.y < squadY + 160 && s.y > squadY {
            let sx = p.x(squadX, squadY)
            if abs(s.x - sx) < 40 { target = squadX + (s.x < sx ? 0.4 : -0.4) }
        }

        target = min(max(target, -0.84), 0.84)
        let step = 1.5 * dt
        squadX += min(max(target - squadX, -step), step)
    }
}
