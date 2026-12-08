import SpriteKit
import UIKit

/// `exp_air_strike`: each level's power lane carries one AIR STRIKE crate. Shooting it open (or
/// marching through it) calls in three jets that sweep up the road for `airStrikeDuration`
/// seconds while a line of blasts tears through the band of the horde nearest the squad. The
/// blasts go through `explode`, the rockets' splash path, so kills, coins and the progress bar
/// count them like any other kill. The strike aims for about `airStrikeShare` of the figures on
/// screen and never takes more than `airStrikeBossCap` of a boss's max HP.
struct AirStrikeState {
    /// The strike in flight, if any.
    var run: AirStrikeRun?
    /// Strikes called this level, figures and brutes they killed, and HP taken off the boss.
    var called = 0
    var kills = 0
    var bossDamage = 0.0
}

struct AirStrikeRun {
    let start: Double
    let quota: Int
    let blasts: Int
    /// Lane-space depth of the first blast row and how far the rows reach up the road.
    let front: CGFloat
    let depth: CGFloat
    var fired = 0
    var killed = 0
    var bossHit = false
}

extension GameScene {
    static let airStrikeDuration = 1.2
    static let airStrikeShare = 0.1
    static let airStrikeBossCap = 0.05
    static let airStrikeRadius: CGFloat = 46
    static let airStrikeAnnouncement = "Air strike"
    /// Lane x of the three jets' runs over the middle lane.
    static let airStrikeTracks: [CGFloat] = [-0.38, 0, 0.38]

    /// The level's power lane with one air strike crate right after its first power-up (or
    /// halfway down a lane without one). Unchanged when the flag is off.
    static func powerLane(for level: LevelDef, airStrike: Bool) -> [SideItem] {
        var lane = level.powerLane
        guard airStrike else { return lane }
        let firstPower = lane.firstIndex { if case .power = $0 { return true } else { return false } }
        lane.insert(.airStrike, at: firstPower.map { $0 + 1 } ?? lane.count / 2)
        return lane
    }

    /// Horde figures and brutes on the bridge up to the horizon.
    var figuresOnScreen: Int {
        let top = p.horizonY
        var n = 0
        for block in horde where block.alive > 0 && block.y <= top {
            for i in 0..<HordeBlock.count where block.living[i] && block.y + CGFloat(i / HordeBlock.cols) * HordeBlock.rowSpacing <= top {
                n += 1
            }
        }
        for e in enemies.active where e.isAlive && e.y <= top { n += 1 }
        return n
    }

    func callAirStrike() {
        guard airStrike.run == nil else { return }
        let quota = max(1, Int((Double(figuresOnScreen) * Self.airStrikeShare).rounded()))
        var nearest = hordeFrontY
        for e in enemies.active where e.isAlive && e.y > squadY { nearest = min(nearest, e.y) }
        let front = max(nearest.isFinite ? nearest : wallY, squadY + 60)
        // Each blast takes at most `maxSplashKills` from the carpet; a few spare cover thin patches.
        let blasts = min(30, quota / Self.maxSplashKills + 4)
        airStrike.run = AirStrikeRun(start: elapsed, quota: quota, blasts: blasts, front: front,
                                     depth: (p.horizonY - squadY) * 0.3)
        airStrike.called += 1
        floatText("AIR STRIKE", at: squadLabelSpot, tone: .alert, size: 20)
        addShake(6)
        UIAccessibility.post(notification: .announcement, argument: Self.airStrikeAnnouncement)
        art.playAirStrike(xs: Self.airStrikeTracks.map { p.x($0, squadY) }, fromY: squadY - 80,
                          toY: p.horizonY + 60, duration: Self.airStrikeDuration)
    }

    /// Runs after the bullets each frame, so `bins` is fresh for `explode`.
    func updateAirStrike() {
        guard var run = airStrike.run else { return }
        let t = elapsed - run.start
        while run.fired < run.blasts {
            // Blasts follow the jets up the road from 0.1 s to 1.1 s.
            let at = 0.1 + Double(run.fired) / Double(max(run.blasts - 1, 1)) * (Self.airStrikeDuration - 0.2)
            guard t >= at else { break }
            let k = CGFloat(run.fired) / CGFloat(max(run.blasts - 1, 1))
            let track = Self.airStrikeTracks[run.fired % Self.airStrikeTracks.count]
            let y = run.front + k * run.depth
            let pt = CGPoint(x: p.x(track, y), y: y)
            emitSparks(at: pt, count: 30, tone: .explosive, speed: 260)
            emitSparks(at: pt, count: 12, tone: .reward, speed: 160)
            if run.killed < run.quota {
                let before = kills
                // Lethal to a brute too; the carpet's share rule still caps each blast's take.
                explode(at: pt, radius: Self.airStrikeRadius, damage: config.level.enemyHP * 6, fromAir: true)
                run.killed += kills - before
                airStrike.kills += kills - before
            }
            run.fired += 1
            addShake(4)
        }
        if !run.bossHit, t >= Self.airStrikeDuration / 2 {
            run.bossHit = true
            if let b = boss, b.hp > 0 {
                let dmg = min(b.maxHP * Self.airStrikeBossCap, b.hp)
                airStrike.bossDamage += dmg
                damageBoss(dmg, at: CGPoint(x: b.node.position.x, y: b.y))
                emitSparks(at: CGPoint(x: b.node.position.x, y: b.y), count: 30, tone: .explosive, speed: 260)
            }
        }
        airStrike.run = t >= Self.airStrikeDuration ? nil : run
    }
}
