import Foundation

enum BossKind: Int, CaseIterable, Codable {
    case prismWarden, hiveMother, lancerArray, nullCore

    var displayName: String {
        switch self {
        case .prismWarden: return "Prism Warden"
        case .hiveMother: return "Hive Mother"
        case .lancerArray: return "Lancer Array"
        case .nullCore: return "Null Core"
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
        case .power, .weapon: return ""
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

    var isBossLevel: Bool { boss != nil }
    var title: String { boss.map { "Level \(number): \($0.displayName)" } ?? "Level \(number)" }

    /// Rough total threat, used to check that the table ramps up.
    var threat: Double { Double(enemyCount) * enemyHP * enemySpeed / 60 + bossHP }

    var clearBonus: Int { 15 + number * 8 }
    var bossBonus: Int { boss.map { 60 * ($0.rawValue + 1) } ?? 0 }
}

enum LevelData {
    static let count = 20

    // swiftlint:disable line_length
    // n, enemies, hp, speed, duration, tankEvery, boss, bossHP, swaps, unit lane, power lane
    static let levels: [LevelDef] = [
        L(1, 60, 1.5, 52, 30, 0, nil, 0, [11], "+3 +5 +3 +9", "rapid $20 overcharge"),
        L(2, 70, 2.5, 54, 32, 14, nil, 0, [13], "+5 +3 +9 +5", "spread $25 pulse"),
        L(3, 85, 3.0, 56, 34, 12, nil, 0, [10, 24], "+5 x2 +9 +3 +5", "rapid shield $30 rocket"),
        L(4, 95, 3.6, 58, 36, 10, nil, 0, [12, 26], "+9 -5 +5 x2 +9", "overcharge arc $30 spread"),
        L(5, 100, 4.0, 60, 32, 9, .prismWarden, 2500, [14], "+9 +5 x2 +9 +3", "rapid rocket shield $40 overcharge"),
        L(6, 115, 5.0, 62, 38, 9, nil, 0, [10, 22, 32], "+9 -8 x2 +9 +5 +9", "spread pulse $40 overcharge"),
        L(7, 125, 6.0, 64, 40, 8, nil, 0, [12, 28], "+9 x2 -10 +9 x2 +5", "rapid arc shield $45"),
        L(8, 140, 7.0, 66, 42, 8, nil, 0, [9, 20, 33], "+9 -12 x2 +9 -8 +9", "overcharge rocket $50 spread"),
        L(9, 155, 8.0, 68, 44, 7, nil, 0, [11, 24, 36], "+9 x2 -15 +9 x2 +9", "rapid shield pulse $55 overcharge"),
        L(10, 160, 9.0, 70, 40, 7, .hiveMother, 8000, [10, 22], "+9 x2 +9 -15 x2 +9", "rapid rocket overcharge shield $60"),
        L(11, 180, 10.5, 72, 46, 7, nil, 0, [8, 18, 30, 40], "+9 -20 x2 +9 -12 x2", "spread arc $60 overcharge rapid"),
        L(12, 195, 12.0, 74, 48, 6, nil, 0, [10, 22, 34], "+9 x2 -20 +9 x2 -15 +9", "rapid rocket shield $65 overcharge"),
        L(13, 210, 13.5, 76, 50, 6, nil, 0, [9, 19, 29, 41], "x2 +9 -25 x2 +9 -20 x2", "overcharge pulse spread $70 rapid"),
        L(14, 225, 15.0, 78, 52, 6, nil, 0, [12, 24, 38], "+9 x2 -25 +99 -30 x2", "rapid arc shield $75 overcharge"),
        L(15, 230, 16.5, 80, 48, 5, .lancerArray, 18000, [10, 22, 34], "+9 x2 -25 x2 +9 -30 x2", "rapid rocket overcharge shield $80 spread"),
        L(16, 250, 18.5, 82, 54, 5, nil, 0, [8, 18, 28, 40, 48], "x2 -30 +9 x2 -35 +99", "overcharge arc rapid $85 shield"),
        L(17, 265, 20.5, 84, 56, 5, nil, 0, [10, 21, 33, 45], "+9 x2 -35 x2 +9 -40 x2", "rapid pulse overcharge $90 spread"),
        L(18, 280, 22.5, 86, 58, 5, nil, 0, [9, 19, 30, 41, 51], "x2 -40 +99 x2 -45 +9 x2", "overcharge rocket shield $95 rapid"),
        L(19, 295, 25.0, 88, 60, 4, nil, 0, [8, 17, 27, 38, 49], "x2 -45 x2 +99 -50 x2 +9", "rapid arc overcharge $100 shield spread"),
        L(20, 300, 27.0, 90, 56, 4, .nullCore, 36000, [8, 18, 28, 38, 48], "x2 +99 -50 x2 -55 +99 x2", "rapid rocket overcharge shield $120 arc spread"),
    ]
    // swiftlint:enable line_length

    static func level(_ number: Int) -> LevelDef {
        levels[min(max(number, 1), count) - 1]
    }

    private static func L(_ n: Int, _ enemies: Int, _ hp: Double, _ speed: Double, _ duration: Double,
                          _ tankEvery: Int, _ boss: BossKind?, _ bossHP: Double, _ swaps: [Double],
                          _ unit: String, _ power: String) -> LevelDef {
        LevelDef(number: n, enemyCount: enemies, enemyHP: hp, enemySpeed: speed, spawnDuration: duration,
                 tankEvery: tankEvery, boss: boss, bossHP: bossHP, swapTimes: swaps,
                 unitLane: parse(unit), powerLane: parse(power))
    }

    static func parse(_ tokens: String) -> [SideItem] {
        tokens.split(separator: " ").map { token in
            guard let item = SideItem(token: String(token)) else { fatalError("Bad level token \(token)") }
            return item
        }
    }
}
