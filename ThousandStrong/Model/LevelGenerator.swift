import Foundation

/// Levels 21-100, generated instead of hand-written. Pure and deterministic: level n always comes
/// out the same (the only randomness is a SplitMix64 stream seeded with n), so saves, stars and
/// balance runs line up across launches and builds. Design notes and the measured balance table:
/// evolve/levels-100/NOTES.md.
///
/// The hand-tuned table ends at level 20 with a fully upgraded squad (arc laser, upgrades 8-10).
/// From about level 35 every upgrade is maxed and the squad's ceiling (999 soldiers) is fixed, so
/// the ramp has to live inside that ceiling: the horde's total HP climbs slowly toward what a
/// maxed squad can still beat, and a squad a few upgrades behind falls off it.
extension LevelData {
    /// The hand-made opening. Last Stand is cut from its last level, and stays that way.
    static let handmadeCount = 20

    /// The horde never grows past this many blocks (`HordeBlock.count` figures each).
    static let maxHordeBlocks = 160

    /// Fastest lane speed. Side tiles scroll at the lane speed, so past ~120 a tile crosses the
    /// road in under three quarters of the time it took at level 20 and steering to the right one
    /// stops being readable on a phone; the horde carpet (0.42 of it) would also close on the squad
    /// before a x2 tile can pay off.
    static let maxEnemySpeed = 120.0

    /// Each world of ten levels has its own mix. `tankEvery`: one armored brute per `tankEvery * 30`
    /// figures (lower = more brutes; it only ever drops, so no level fields fewer brutes than the
    /// one before). `speedStep`: lane speed gained per level inside the world (speed never drops
    /// either). `multiplies` / `minuses`: x2 and minus tiles in the unit lane on top of the base two each.
    struct World {
        let tankEvery: Int
        let speedStep: Double
        let multiplies: Int
        let minuses: Int
    }

    /// Worlds 3-10 (levels 21-30 ... 91-100). Rush worlds (the lanes speed up level by level)
    /// alternate with siege worlds (speed holds, more brutes, more x2 tiles to build a bigger army).
    static let worlds: [Int: World] = [
        3: World(tankEvery: 4, speedStep: 0.5, multiplies: 0, minuses: 0),   // the march goes on
        4: World(tankEvery: 4, speedStep: 0.1, multiplies: 1, minuses: 0),   // siege
        5: World(tankEvery: 3, speedStep: 0.8, multiplies: 0, minuses: 1),   // rush
        6: World(tankEvery: 3, speedStep: 0.1, multiplies: 1, minuses: 1),   // siege
        7: World(tankEvery: 3, speedStep: 0.7, multiplies: 1, minuses: 2),   // rush
        8: World(tankEvery: 2, speedStep: 0.1, multiplies: 2, minuses: 1),   // heavy siege
        9: World(tankEvery: 2, speedStep: 0.6, multiplies: 1, minuses: 2),   // gauntlet
        10: World(tankEvery: 2, speedStep: 0.2, multiplies: 2, minuses: 2),  // the last ten
    ]

    static func world(of n: Int) -> Int { (n - 1) / 10 + 1 }

    // MARK: Numbers

    /// Figures: +480 a level from level 20's 20400 until the 160-block cap (level 34), then flat.
    static func generatedEnemyCount(_ n: Int) -> Int {
        min(20400 + 480 * (n - handmadeCount), maxHordeBlocks * HordeBlock.count)
    }

    /// HP per figure: level 20's 1.4, rising fast at first and flattening out (plus a small steady
    /// climb so every level is tougher than the last). The squad stops getting stronger around level
    /// 35, so the curve bends toward what a fully upgraded squad can still beat instead of running
    /// away from it: 1.80 at level 40, 2.07 at 60, 2.26 at 80, 2.39 at 100.
    static func generatedEnemyHP(_ n: Int) -> Double {
        let k = Double(n - handmadeCount)
        return ((1.4 + 1.0 * (1 - exp(-k / 45)) + 0.002 * k) * 1000).rounded() / 1000
    }

    /// Lane speed: level 20's 90 plus each world's per-level step, capped at `maxEnemySpeed`.
    static func generatedEnemySpeed(_ n: Int) -> Double {
        var speed = 90.0
        if n > handmadeCount {
            for m in (handmadeCount + 1)...n { speed += worlds[world(of: m)]?.speedStep ?? 0 }
        }
        return min((speed * 10).rounded() / 10, maxEnemySpeed)
    }

    /// Boss HP: level 20's 21000 plus `bossStep` per boss level after it (level 100: 37000). Kept
    /// shallow: the boss fight itself takes ~10 s; what makes boss levels hard is the boss's attacks
    /// landing on a squad still busy with the horde's tail.
    static let bossStep = 1000.0
    static func generatedBossHP(_ n: Int) -> Double {
        21000 + bossStep * Double((n - handmadeCount) / 5)
    }

    /// Bosses cycle in the hand-made order: 5n is boss (n - 1) mod 4.
    static func generatedBoss(_ n: Int) -> BossKind? {
        n % 5 == 0 ? BossKind(rawValue: (n / 5 - 1) % BossKind.allCases.count) : nil
    }

    /// Gate HP (the power lane's panel; the middle gate is 8x, the unit lane's panel 0.08x, capped
    /// at level 20's 84 by `GameScene.maxUnitPanelHP`): level 20's 1050 plus 10 a level. Much slower than the hand-made +75 because the squad stops
    /// getting stronger and every second spent chewing the middle gate is a second not growing the
    /// army. Boss levels raise it to keep the boss's on-screen HP under 950: `displayScale` reads
    /// the middle gate as 240 + 5n, so the boss reads bossHP / (8 * gate) of that.
    static func generatedGateHP(_ n: Int) -> Int {
        let base = 1050 + 10 * (n - handmadeCount)
        guard generatedBoss(n) != nil else { return base }
        let forBoss = generatedBossHP(n) * Double(240 + 5 * n) / (950 * 8)
        return max(base, Int((forBoss / 10).rounded(.up)) * 10)
    }

    // MARK: Lanes

    /// Level n's row, as the same strings the hand-made rows use.
    static func generated(_ n: Int) -> LevelDef {
        let w = world(of: n)
        let flavor = worlds[w] ?? worlds[10]!
        var rng = SplitMix64(seed: UInt64(n))
        let boss = generatedBoss(n)
        // The boss arrives at 0.8 of the duration (or once the whole horde is fielded). The generated
        // hordes are long, so boss levels get the full 70 s and the boss lands on the horde's tail
        // instead of halfway through it.
        let duration = boss == nil ? 56 + Double(w) : 70
        return L(n, generatedEnemyCount(n), generatedEnemyHP(n), generatedEnemySpeed(n), duration,
                 flavor.tankEvery, boss, boss == nil ? 0 : generatedBossHP(n),
                 swapTimes(n, duration: duration, world: w, rng: &rng),
                 unitLane(n, world: flavor, rng: &rng), powerLane(n, rng: &rng))
    }

    /// 3-6 swaps spread over the march, jittered so no two levels swap on the same beat.
    static func swapTimes(_ n: Int, duration: Double, world w: Int, rng: inout SplitMix64) -> [Double] {
        let count = min(6, 3 + rng.int(3) + (w >= 7 ? 1 : 0))
        let first = 8.0, last = duration - 8
        let gap = (last - first) / Double(count - 1)
        var times: [Double] = []
        for i in 0..<count {
            let jitter = Double(rng.int(5) - 2)
            let t = (first + gap * Double(i) + (i == 0 || i == count - 1 ? 0 : jitter)).rounded()
            times.append(max(t, (times.last ?? 0) + 3))
        }
        return times
    }

    /// Minus tiles scale with the level (-55 at 21 to -100 at 100, plus up to 25 on the last one):
    /// big enough to hurt a squad of a few hundred, not so big that one misstep wipes out a squad
    /// still at its starting 25. x2 tiles and +5 / +9 filler are shuffled between them.
    static func unitLane(_ n: Int, world: World, rng: inout SplitMix64) -> String {
        let minus = 50 + 5 * ((n - handmadeCount) / 8)
        // Boss levels get an extra x2: the squad needs its size for the boss.
        let multiplies = 2 + world.multiplies + (generatedBoss(n) != nil ? 1 : 0)
        let minuses = 2 + world.minuses
        let fillers = ["+5*3", "+9*2", "+1*8", "+5*2 +9", "+1*10", "+9 +5*2", "+1*6 +9"]
        var phrases: [String] = []
        for _ in 0..<multiplies { phrases.append("x2") }
        for i in 0..<minuses { phrases.append("-\(minus + 5 * rng.int(4) + (i == minuses - 1 ? 10 : 0))") }
        for _ in 0..<(2 + rng.int(2)) { phrases.append(fillers[rng.int(fillers.count)]) }
        rng.shuffle(&phrases)
        // Open on two safe phrases (the squad starts small and the first tiles build it), and never
        // put two minus tiles back to back.
        for slot in 0..<2 where phrases[slot].hasPrefix("-") {
            if let j = phrases.indices.first(where: { $0 > slot && !phrases[$0].hasPrefix("-") }) { phrases.swapAt(slot, j) }
        }
        var i = 1
        while i < phrases.count {
            if phrases[i].hasPrefix("-"), phrases[i - 1].hasPrefix("-"),
               let j = phrases.indices.first(where: { $0 > i && !phrases[$0].hasPrefix("-") }) {
                phrases.swapAt(i, j)
            }
            i += 1
        }
        return phrases.joined(separator: " ")
    }

    /// Gate HP, then power-ups and weapon barrels from all seven, separated by coin tiles, with one
    /// or two $99 coins. The token order rotates with the level so neighbours differ.
    static func powerLane(_ n: Int, rng: inout SplitMix64) -> String {
        var tokens = ["rapid", "overcharge", "spread", "shield", "arc", "rocket", "pulse"]
        rng.shuffle(&tokens)
        // Boss levels always offer a shield first (boss shots and slams are what kill there).
        if generatedBoss(n) != nil, let i = tokens.firstIndex(of: "shield") { tokens.swapAt(0, i) }
        let picks = Array(tokens.prefix(5 + rng.int(2)))
        var parts = ["#\(generatedGateHP(n))", "$9*3", picks[0], picks[1], "$9*3", picks[2], "$99", picks[3]]
        parts += picks.dropFirst(4)
        if world(of: n) >= 6 { parts += ["$9*2", "$99"] }
        return parts.joined(separator: " ")
    }
}

/// SplitMix64: a tiny, fast, seedable generator, so generated levels never depend on the system RNG.
struct SplitMix64 {
    private var state: UInt64
    /// The seed is scrambled first, so neighbouring seeds don't give shifted copies of one stream.
    init(seed: UInt64) { state = Self.mix(seed &* 0x9E37_79B9_7F4A_7C15 &+ 0x632B_E59B_D9B4_E019) }

    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        return Self.mix(state)
    }

    private static func mix(_ x: UInt64) -> UInt64 {
        var z = x
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }

    /// 0..<bound.
    mutating func int(_ bound: Int) -> Int { Int(next() % UInt64(bound)) }

    mutating func shuffle<T>(_ a: inout [T]) {
        guard a.count > 1 else { return }
        for i in stride(from: a.count - 1, to: 0, by: -1) { a.swapAt(i, int(i + 1)) }
    }
}
