import SpriteKit

/// Debug pilot for `-autoplay`: grabs good side items, shoots open walls, avoids red gates and boss beams,
/// otherwise tracks the nearest part of the horde.
extension GameScene {
    func updateAutoplay(_ dt: CGFloat) {
        var target: CGFloat = 0
        var sum: CGFloat = 0, near = 0, close = 0
        for e in enemies.active where e.isAlive {
            if e.y < squadY + 260 { sum += e.wx; near += 1 }
            if e.y < squadY + 140 { close += 1 }
        }
        // The carpet fills the middle lane: stand in front of it once it gets close.
        let hordeY = hordeFrontY
        if hordeY < squadY + 260 { sum += 0; near += 3 }
        if hordeY < squadY + 140 { close += 6 }
        if near > 0 {
            target = sum / CGFloat(near)
        } else if let b = boss {
            target = b.wx
        }

        // Against an entered boss the pilot stays on it rather than wandering off for tiles.
        let bossFight = boss.map { $0.entered && near == 0 } ?? false
        // The last stragglers of a fully fielded horde: finish them instead of farming tiles.
        let mopUp = hordeSpawned >= config.level.enemyCount && hordeY < .infinity
            && horde.reduce(0) { $0 + $1.alive } < 60
        if close < 6, !bossFight, !mopUp {
            // Squad tiles first (they grow the army), then power-ups.
            var best: SideEntity?
            func better(_ s: SideEntity, than b: SideEntity?) -> Bool {
                guard let b else { return true }
                if s.item.isUnitItem != b.item.isUnitItem { return s.item.isUnitItem }
                return s.y < b.y
            }
            for s in sideItems.active where s.isAlive && !s.item.isHarmful {
                if s.y > squadY + 20, s.y < squadY + 300, better(s, than: best) { best = s }
            }
            if let best {
                target = best.side * 0.75
            } else if near == 0, let wall = gates.filter({ $0.alive }).min(by: { $0.hp < $1.hp }) {
                // Nothing to grab and the horde is far off: shoot open a wall to free its column.
                target = wall.side * 0.75
            }
        }

        // Under pressure, still dart out for a multiplier or a big tile that is about to pass.
        if close >= 6, hordeY - squadY > 40 {
            for s in sideItems.active where s.isAlive && !s.contactOnly && s.y > squadY + 20 && s.y < squadY + 180 {
                switch s.item {
                case .multiply, .add(3...): target = s.side * 0.75
                default: break
                }
            }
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

        target = min(max(target, -squadLimit), squadLimit)
        let step = 1.5 * dt
        squadX += min(max(target - squadX, -step), step)
    }
}
