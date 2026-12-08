import Foundation

/// Permanent upgrades bought in the shop between levels.
enum UpgradeKind: String, CaseIterable, Codable, Identifiable {
    case fireRate, damage, startSquad, unitHP, coinBonus, powerDuration

    static let maxLevel = 10

    var id: String { rawValue }

    var title: String {
        switch self {
        case .fireRate: return "Fire Rate"
        case .damage: return "Damage"
        case .startSquad: return "Starting Squad"
        case .unitHP: return "Unit Armor"
        case .coinBonus: return "Coin Bonus"
        case .powerDuration: return "Power-Up Time"
        }
    }

    var symbol: String {
        switch self {
        case .fireRate: return "bolt.fill"
        case .damage: return "flame.fill"
        case .startSquad: return "person.3.fill"
        case .unitHP: return "shield.lefthalf.filled"
        case .coinBonus: return "dollarsign.circle.fill"
        case .powerDuration: return "timer"
        }
    }

    private var baseCost: Double {
        switch self {
        case .fireRate, .damage: return 40
        case .startSquad: return 50
        case .unitHP: return 45
        case .coinBonus: return 60
        case .powerDuration: return 35
        }
    }

    /// Cost to buy the next level when currently at `level`, or nil when maxed.
    func cost(atLevel level: Int) -> Int? {
        guard level < Self.maxLevel else { return nil }
        let raw = baseCost * pow(1.45, Double(level))
        return Int((raw / 5).rounded()) * 5
    }

    func effectDescription(level: Int) -> String {
        switch self {
        case .fireRate: return "+\(Int((UpgradeEffects.fireRate(level) - 1) * 100))% fire rate"
        case .damage: return "+\(Int((UpgradeEffects.damage(level) - 1) * 100))% damage"
        case .startSquad: return "Start with \(UpgradeEffects.startSquad(level)) units"
        case .unitHP: return String(format: "%.2g hits per unit", UpgradeEffects.unitHP(level))
        case .coinBonus: return "+\(Int((UpgradeEffects.coinBonus(level) - 1) * 100))% coins"
        case .powerDuration: return "\(Int(UpgradeEffects.powerDuration(level)))s power-ups"
        }
    }
}

extension UpgradeKind {
    /// Short value at `level` and what it measures, for the shop's "now -> next" preview.
    func previewValue(level: Int) -> String {
        func pct(_ factor: Double) -> String { "+\(Int(((factor - 1) * 100).rounded()))%" }
        switch self {
        case .fireRate: return pct(UpgradeEffects.fireRate(level))
        case .damage: return pct(UpgradeEffects.damage(level))
        case .startSquad: return "\(UpgradeEffects.startSquad(level))"
        case .unitHP: return String(format: "%.3g", UpgradeEffects.unitHP(level))
        case .coinBonus: return pct(UpgradeEffects.coinBonus(level))
        case .powerDuration: return String(format: "%.3g", UpgradeEffects.powerDuration(level)) + "s"
        }
    }

    var previewNoun: String {
        switch self {
        case .fireRate: return "fire rate"
        case .damage: return "damage"
        case .startSquad: return "starting units"
        case .unitHP: return "hits per unit"
        case .coinBonus: return "coins"
        case .powerDuration: return "power-ups"
        }
    }
}

enum UpgradeEffects {
    static func fireRate(_ level: Int) -> Double { 1 + 0.12 * Double(level) }
    static func damage(_ level: Int) -> Double { 1 + 0.2 * Double(level) }
    static func startSquad(_ level: Int) -> Int { 5 + 2 * level }
    static func unitHP(_ level: Int) -> Double { 1 + 0.25 * Double(level) }
    static func coinBonus(_ level: Int) -> Double { 1 + 0.1 * Double(level) }
    static func powerDuration(_ level: Int) -> Double { 8 + 1.5 * Double(level) }
}

enum Weapon: String, CaseIterable, Codable, Identifiable {
    case blaster, pulse, rocket, arc

    var id: String { rawValue }

    var title: String {
        switch self {
        case .blaster: return "Blaster"
        case .pulse: return "Pulse Rifle"
        case .rocket: return "Rocket Launcher"
        case .arc: return "Arc Laser"
        }
    }

    var blurb: String {
        switch self {
        case .blaster: return "Steady cyan bolts."
        case .pulse: return "Rapid plasma rings."
        case .rocket: return "Slow rockets with splash damage."
        case .arc: return "Piercing beams that cut through 3 targets."
        }
    }

    var symbol: String {
        switch self {
        case .blaster: return "scope"
        case .pulse: return "dot.radiowaves.up.forward"
        case .rocket: return "paperplane.fill"
        case .arc: return "bolt.horizontal.fill"
        }
    }

    var unlockCost: Int {
        switch self {
        case .blaster: return 0
        case .pulse: return 150
        case .rocket: return 400
        case .arc: return 900
        }
    }

    var rateMultiplier: Double {
        switch self {
        case .blaster: return 1
        case .pulse: return 1.8
        case .rocket: return 0.5
        case .arc: return 1.3
        }
    }

    var damageMultiplier: Double {
        switch self {
        case .blaster: return 1
        case .pulse: return 0.75
        case .rocket: return 3.0
        case .arc: return 1.1
        }
    }

    var pierce: Int { self == .arc ? 3 : 1 }
    var splashRadius: Double { self == .rocket ? 42 : 0 }
    var bulletSpeed: Double { self == .rocket ? 620 : 900 }
}

/// Timed power-ups from crates in the power lane.
enum PowerUp: String, CaseIterable, Codable {
    case rapid, overcharge, spread, shield

    var title: String {
        switch self {
        case .rapid: return "Rapid Fire"
        case .overcharge: return "Overcharge"
        case .spread: return "Spread Shot"
        case .shield: return "Shield"
        }
    }

    var symbol: String {
        switch self {
        case .rapid: return "bolt.fill"
        case .overcharge: return "flame.fill"
        case .spread: return "sparkles"
        case .shield: return "shield.fill"
        }
    }
}

/// Upgrade levels (in `UpgradeKind` order) and weapon a normal campaign has reached at a few
/// levels, rounded down. The balance tests play the levels with these, and the `-progression`
/// launch flag loads them for screenshot runs.
enum CampaignProgression {
    static let checkpoints: [(level: Int, upgrades: [Int], weapon: Weapon)] = [
        (1, [0, 0, 0, 0, 0, 0], .blaster),
        (5, [4, 4, 3, 3, 3, 4], .pulse),
        (10, [6, 6, 5, 6, 5, 6], .rocket),
        (15, [8, 8, 7, 7, 7, 8], .rocket),
        (20, [9, 10, 9, 9, 8, 10], .arc),
        // Levels 21-100: a level-20 squad earns ~3000 coins a level, so the last upgrades land by
        // ~35 and the campaign from there on is played fully upgraded with the arc laser.
        (25, [10, 10, 9, 10, 9, 10], .arc),
        (35, [10, 10, 10, 10, 10, 10], .arc),
    ]

    /// Upgrades and weapon at any level, interpolated between the checkpoints.
    static func at(level n: Int) -> (upgrades: [Int], weapon: Weapon) {
        let lo = checkpoints.last { $0.level <= n } ?? checkpoints[0]
        guard let hi = checkpoints.first(where: { $0.level > n }) else { return (lo.upgrades, lo.weapon) }
        let f = Double(n - lo.level) / Double(hi.level - lo.level)
        return (zip(lo.upgrades, hi.upgrades).map { Int(Double($0) + Double($1 - $0) * f) }, lo.weapon)
    }
}
