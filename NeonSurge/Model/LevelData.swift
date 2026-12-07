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
    /// A wooden barricade with an HP plate: blocks shots aimed at the tiles behind it.
    case barricade(Int)

    /// Tokens: "+5", "x2", "-6", "rapid", "pulse", "$40".
    init?(token: String) {
        let body = token.dropFirst()
        switch token.first {
        case "+": guard let n = Int(body) else { return nil }; self = .add(n)
        case "x": guard let n = Int(body) else { return nil }; self = .multiply(n)
        case "-": guard let n = Int(body) else { return nil }; self = .subtract(n)
        case "$": guard let n = Int(body) else { return nil }; self = .coins(n)
        case "#": guard let n = Int(body) else { return nil }; self = .barricade(n)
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
        case .barricade(let hp): return "\(hp)"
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
    // n, horde figures, hp per figure, lane speed, duration, tankEvery, boss, bossHP, swaps, unit lane, power lane
    static let levels: [LevelDef] = [
        L(1, 420, 1.4, 52, 30, 0, nil, 0, [11], "+1*14 +3 +1*10 +5 +1*8", "#30 $9*4 rapid $9*3 $99 overcharge"),
        L(2, 500, 2.7, 54, 32, 14, nil, 0, [13], "+1*14 +5 +1*12 +3 +1*10", "#45 $9*4 spread $9*3 pulse $99"),
        L(3, 580, 3.7, 56, 34, 12, nil, 0, [10, 24], "+1*12 x2 +1*12 +5 +1*10", "#60 $9*3 rapid $9*3 shield $99 rocket"),
        L(4, 650, 5.0, 58, 36, 10, nil, 0, [12, 26], "+1*12 -5 +1*10 x2 +1*10", "#80 $9*4 overcharge arc $9*3 $99 spread"),
        L(5, 650, 6.2, 60, 32, 9, .prismWarden, 7500, [14], "+1*12 +5 x2 +1*12 +3 +1*8", "#100 $9*3 rapid rocket $9*3 shield $99 overcharge"),
        L(6, 760, 8.6, 62, 38, 9, nil, 0, [10, 22, 32], "+1*10 -8 +1*10 x2 +1*10 +5", "#130 $9*4 spread pulse $9*3 $99 overcharge"),
        L(7, 840, 11.2, 64, 40, 8, nil, 0, [12, 28], "+1*10 x2 -10 +1*12 x2 +1*8", "#160 $9*3 rapid arc $9*3 shield $99"),
        L(8, 920, 14.2, 66, 42, 8, nil, 0, [9, 20, 33], "+1*10 -12 x2 +1*10 -8 +1*10", "#190 $9*3 overcharge rocket $9*3 $99 spread"),
        L(9, 1000, 17.5, 68, 44, 7, nil, 0, [11, 24, 36], "+1*10 x2 -15 +1*10 x2 +1*8", "#220 $9*3 rapid shield $9*3 pulse $99 overcharge"),
        L(10, 1000, 21.2, 70, 40, 7, .hiveMother, 18000, [10, 22], "+1*10 x2 +1*8 -15 x2 +1*10", "#250 $9*3 rapid rocket $9*3 overcharge shield $99"),
        L(11, 1100, 28.2, 72, 46, 7, nil, 0, [8, 18, 30, 40], "+1*10 -20 x2 +1*10 -12 x2 +1*6", "#290 $9*3 spread arc $9*3 $99 overcharge rapid"),
        L(12, 1180, 36.5, 74, 48, 6, nil, 0, [10, 22, 34], "+1*10 x2 -20 +1*10 x2 -15 +1*8", "#330 $9*3 rapid rocket $9*3 shield $99 overcharge"),
        L(13, 1260, 46.2, 76, 50, 6, nil, 0, [9, 19, 29, 41], "x2 +1*10 -25 x2 +1*10 -20 x2", "#370 $9*3 overcharge pulse $9*3 spread $99 rapid"),
        L(14, 1340, 57.4, 78, 52, 6, nil, 0, [12, 24, 38], "+1*10 x2 -25 +5*3 -30 x2 +1*8", "#410 $9*3 rapid arc $9*3 shield $99 overcharge"),
        L(15, 1340, 70.2, 80, 48, 5, .lancerArray, 52000, [10, 22, 34], "+1*10 x2 -25 x2 +1*10 -30 x2", "#450 $9*3 rapid rocket $9*3 overcharge shield $99 spread"),
        L(16, 1450, 87.0, 82, 54, 5, nil, 0, [8, 18, 28, 40, 48], "x2 -30 +1*12 x2 -35 +5*3", "#500 $9*3 overcharge arc $9*3 rapid $99 shield"),
        L(17, 1530, 106.0, 84, 56, 5, nil, 0, [10, 21, 33, 45], "+1*12 x2 -25 x2 +1*10 -30 x2", "#550 $9*3 rapid pulse $9*3 overcharge $99 spread"),
        L(18, 1610, 127.4, 86, 58, 5, nil, 0, [9, 19, 30, 41, 51], "x2 -40 +5*3 x2 -45 +1*10 x2", "#600 $9*3 overcharge rocket $9*3 shield $99 rapid"),
        L(19, 1700, 154.4, 88, 60, 4, nil, 0, [8, 17, 27, 38, 49], "x2 -45 x2 +5*3 -50 x2 +1*10", "#650 $9*3 rapid arc $9*3 overcharge $99 shield spread"),
        L(20, 1700, 181.3, 90, 56, 4, .nullCore, 54000, [8, 18, 28, 38, 48], "x2 +5*3 -50 x2 -55 +5*3 x2", "#700 $9*3 rapid rocket $9*3 overcharge shield $99 arc spread"),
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
