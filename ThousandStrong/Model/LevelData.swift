import Foundation

enum BossKind: Int, CaseIterable, Codable {
    case prismWarden, hiveMother, lancerArray, nullCore

    var displayName: String {
        switch self {
        case .prismWarden: return "Ogre Warlord"
        case .hiveMother: return "Slime Queen"
        case .lancerArray: return "Iron Colossus"
        case .nullCore: return "Ash Dragon"
        }
    }
}

/// Something that rolls down a side lane. Unit-lane items change squad size,
/// power-lane items grant power-ups, weapons, or coins.
enum SideItem: Equatable {
    case add(Int)
    case multiply(Int)
    case subtract(Int)
    case power(PowerUp)
    case weapon(Weapon)
    case coins(Int)
    /// Calls in an air strike when shot open. Never in the level strings: the `exp_air_strike`
    /// flag inserts one into each power lane at spawn time (`GameScene.powerLane(for:airStrike:)`).
    case airStrike

    /// Tokens: "+5", "x2", "-6", "rapid", "pulse", "$40".
    init?(token: String) {
        let body = token.dropFirst()
        switch token.first {
        case "+": guard let n = Int(body) else { return nil }; self = .add(n)
        case "x": guard let n = Int(body) else { return nil }; self = .multiply(n)
        case "-": guard let n = Int(body) else { return nil }; self = .subtract(n)
        case "$": guard let n = Int(body) else { return nil }; self = .coins(n)
        default:
            if let p = PowerUp(rawValue: token) { self = .power(p) }
            else if let w = Weapon(rawValue: token) { self = .weapon(w) }
            else { return nil }
        }
    }

    var isUnitItem: Bool {
        switch self {
        case .add, .multiply, .subtract: return true
        default: return false
        }
    }

    var isHarmful: Bool { if case .subtract = self { return true } else { return false } }

    var label: String {
        switch self {
        case .add(let n): return "+\(n)"
        case .multiply(let n): return "x\(n)"
        case .subtract(let n): return "-\(n)"
        case .coins(let n): return "+\(n)"
        case .power, .weapon, .airStrike: return ""
        }
    }
}

struct LevelDef {
    let number: Int
    let enemyCount: Int
    let enemyHP: Double
    let enemySpeed: Double      // points/second at the bottom of the road
    let spawnDuration: Double   // seconds over which the horde enters
    let tankEvery: Int          // every Nth enemy is an armored tank (0 = none)
    let boss: BossKind?
    let bossHP: Double
    let swapTimes: [Double]     // seconds into the level when lanes swap
    let unitLane: [SideItem]
    let powerLane: [SideItem]
    /// HP of the wooden wall panel across the power lane (the unit lane's is a fraction of it; 0 = no walls).
    let gateHP: Int

    var isBossLevel: Bool { boss != nil }
    var title: String { boss.map { "Level \(number): \($0.displayName)" } ?? "Level \(number)" }

    /// Rough total threat, used to check that the table ramps up.
    var threat: Double { Double(enemyCount) * enemyHP * enemySpeed / 60 + bossHP }

    /// HP of the wooden gate across the middle lane that holds the horde back until the squad
    /// shoots it down (0 = the horde marches straight in). Scales with the side panels, and on
    /// boss levels is kept to at least 0.3 of the boss so both read on one display scale.
    var hordeWallHP: Double {
        guard gateHP > 0 else { return 0 }
        return max(Double(gateHP) * 8, bossHP * 0.3)
    }

    /// Display factor for every HP number and bar in the level (walls, side plates, boss bar,
    /// damage numbers): internal HP times this. The horde gate always reads 240 + 5 per level at
    /// full health, like the reference's 300-ish plates, and with `hordeWallHP` floored at 0.3 of
    /// the boss, bosses read 140-999. Display only: balance runs on the raw values.
    var displayScale: Double {
        let wall = hordeWallHP > 0 ? hordeWallHP : max(Double(gateHP) * 8, 1)
        return Double(240 + 5 * number) / wall
    }

    /// An internal HP value as shown on screen. Anything still standing shows at least 1.
    func displayHP(_ raw: Double) -> Int {
        guard raw > 0 else { return 0 }
        // The epsilon keeps a full bar from reading one over (245.0000001 -> 246).
        return max(1, Int((raw * displayScale - 1e-6).rounded(.up)))
    }

    var clearBonus: Int { 15 + number * 8 }
    var bossBonus: Int { boss.map { 60 * ($0.rawValue + 1) } ?? 0 }
}

enum LevelData {
    /// Levels 1-20 are the hand-tuned table below; 21-100 come from `generated(_:)` (LevelGenerator.swift).
    static let count = 100

    // swiftlint:disable line_length
    // n, horde figures, hp per figure, lane speed, duration, tankEvery, boss, bossHP, swaps, unit lane,
    // power lane ("#N" sets the gate HP). Lanes start packed and are topped up with +1 / $9 tiles
    // once the listed items run out, so these strings only script the interesting stretch.
    static let handmade: [LevelDef] = [
        L(1, 5040, 0.25, 52, 30, 0, nil, 0, [11], "+1*14 +3 +1*10 +5 +1*8", "#45 $9*4 rapid $9*3 $99 overcharge"),
        L(2, 6000, 0.26, 54, 32, 14, nil, 0, [13], "+1*14 +5 +1*12 +3 +1*10", "#68 $9*4 spread $9*3 pulse $99"),
        L(3, 6960, 0.27, 56, 34, 12, nil, 0, [10, 24], "+1*12 x2 +1*12 +5 +1*10", "#90 $9*3 rapid $9*3 shield $99 rocket"),
        L(4, 7800, 0.275, 58, 36, 10, nil, 0, [12, 26], "+1*12 -5 +1*10 x2 +1*10", "#120 $9*4 overcharge arc $9*3 $99 spread"),
        L(5, 7800, 0.5, 60, 32, 9, .prismWarden, 4500, [14], "+1*12 +5 x2 +1*12 +3 +1*8", "#150 $9*3 rapid rocket $9*3 shield $99 overcharge"),
        L(6, 9120, 0.52, 62, 38, 9, nil, 0, [10, 22, 32], "+1*10 -8 +1*10 x2 +1*10 +5", "#195 $9*4 spread pulse $9*3 $99 overcharge"),
        L(7, 10080, 0.54, 64, 40, 8, nil, 0, [12, 28], "+1*10 x2 -10 +1*12 x2 +1*8", "#240 $9*3 rapid arc $9*3 shield $99"),
        L(8, 11040, 0.55, 66, 42, 8, nil, 0, [9, 20, 33], "+1*10 -12 x2 +1*10 -8 +1*10", "#285 $9*3 overcharge rocket $9*3 $99 spread"),
        L(9, 12000, 0.56, 68, 44, 7, nil, 0, [11, 24, 36], "+1*10 x2 -15 +1*10 x2 +1*8", "#330 $9*3 rapid shield $9*3 pulse $99 overcharge"),
        L(10, 12000, 0.57, 70, 40, 7, .hiveMother, 12000, [10, 22], "+1*10 x2 +1*8 -15 x2 +1*10", "#375 $9*3 rapid rocket $9*3 overcharge shield $99"),
        L(11, 13200, 0.58, 72, 46, 7, nil, 0, [8, 18, 30, 40], "+1*10 -20 x2 +1*10 -12 x2 +1*6", "#435 $9*3 spread arc $9*3 $99 overcharge rapid"),
        L(12, 14160, 0.59, 74, 48, 6, nil, 0, [10, 22, 34], "+1*10 x2 -20 +1*10 x2 -15 +1*8", "#495 $9*3 rapid rocket $9*3 shield $99 overcharge"),
        L(13, 15120, 0.6, 76, 50, 6, nil, 0, [9, 19, 29, 41], "x2 +1*10 -25 x2 +1*10 -20 x2", "#555 $9*3 overcharge pulse $9*3 spread $99 rapid"),
        L(14, 16080, 0.6, 78, 52, 6, nil, 0, [12, 24, 38], "+1*10 x2 -25 +5*3 -30 x2 +1*8", "#615 $9*3 rapid arc $9*3 shield $99 overcharge"),
        L(15, 16080, 0.605, 80, 48, 5, .lancerArray, 15000, [10, 22, 34], "+1*10 x2 -25 x2 +1*10 -30 x2", "#675 $9*3 rapid rocket $9*3 overcharge shield $99 spread"),
        L(16, 17400, 0.61, 82, 54, 5, nil, 0, [8, 18, 28, 40, 48], "x2 -30 +1*12 x2 -35 +5*3", "#750 $9*3 overcharge arc $9*3 rapid $99 shield"),
        L(17, 18360, 0.612, 84, 56, 5, nil, 0, [10, 21, 33, 45], "+1*12 x2 -25 x2 +1*10 -30 x2", "#825 $9*3 rapid pulse $9*3 overcharge $99 spread"),
        L(18, 19320, 0.614, 86, 58, 5, nil, 0, [9, 19, 30, 41, 51], "x2 -40 +5*3 x2 -45 +1*10 x2", "#900 $9*3 overcharge rocket $9*3 shield $99 rapid"),
        L(19, 20400, 0.615, 88, 60, 4, nil, 0, [8, 17, 27, 38, 49], "x2 -45 x2 +5*3 -50 x2 +1*10", "#975 $9*3 rapid arc $9*3 overcharge $99 shield spread"),
        L(20, 20400, 1.4, 90, 56, 4, .nullCore, 21000, [8, 18, 28, 38, 48], "x2 +5*3 -50 x2 -55 +5*3 x2", "#1050 $9*3 rapid rocket $9*3 overcharge shield $99 arc spread"),
    ]
    // swiftlint:enable line_length

    static let levels: [LevelDef] = handmade + ((handmadeCount + 1)...count).map(generated)

    static func level(_ number: Int) -> LevelDef {
        levels[min(max(number, 1), count) - 1]
    }

    static func L(_ n: Int, _ enemies: Int, _ hp: Double, _ speed: Double, _ duration: Double,
                          _ tankEvery: Int, _ boss: BossKind?, _ bossHP: Double, _ swaps: [Double],
                          _ unit: String, _ power: String) -> LevelDef {
        let gate = power.split(separator: " ").first { $0.hasPrefix("#") }.flatMap { Int($0.dropFirst()) } ?? 0
        let lane = power.split(separator: " ").filter { !$0.hasPrefix("#") }.joined(separator: " ")
        return LevelDef(number: n, enemyCount: enemies, enemyHP: hp, enemySpeed: speed, spawnDuration: duration,
                        tankEvery: tankEvery, boss: boss, bossHP: bossHP, swapTimes: swaps,
                        unitLane: parse(unit), powerLane: parse(lane), gateHP: gate)
    }

    /// Space-separated tokens; "+1*12" repeats a tile 12 times (lanes are packed with tiles).
    static func parse(_ tokens: String) -> [SideItem] {
        tokens.split(separator: " ").flatMap { raw -> [SideItem] in
            let parts = raw.split(separator: "*")
            let repeats = parts.count > 1 ? Int(parts[1]) ?? 1 : 1
            guard let item = SideItem(token: String(parts[0])) else { fatalError("Bad level token \(raw)") }
            return Array(repeating: item, count: repeats)
        }
    }
}
