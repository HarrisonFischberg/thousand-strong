import Foundation

struct GameSettings: Codable, Equatable {
    var sound = true
    var music = true
    var haptics = true
}

struct SaveData: Codable, Equatable {
    var coins = 0
    var highestUnlocked = 1
    var stars: [Int] = Array(repeating: 0, count: LevelData.count)
    var upgrades: [String: Int] = [:]
    var unlockedWeapons: [Weapon] = [.blaster]
    var equippedWeapon: Weapon = .blaster
    var settings = GameSettings()
    /// The level the player should land on next (restored after relaunch).
    var currentLevel = 1
}

/// Owns all persistent progress. Every mutation autosaves to UserDefaults.
@MainActor
final class ProgressStore: ObservableObject {
    @Published private(set) var data: SaveData {
        didSet { if data != oldValue { save() } }
    }

    private let defaults: UserDefaults
    private let key: String

    init(defaults: UserDefaults = .standard, key: String = "thousandstrong.save.v1") {
        self.defaults = defaults
        self.key = key
        if let raw = defaults.data(forKey: key), var loaded = try? JSONDecoder().decode(SaveData.self, from: raw) {
            if loaded.stars.count != LevelData.count {
                // A save that finished the old last level was clamped there; open the next one.
                let old = loaded.stars.count
                if old > 0, old < LevelData.count, loaded.stars[old - 1] > 0 {
                    loaded.highestUnlocked = max(loaded.highestUnlocked, old + 1)
                    if loaded.currentLevel == old { loaded.currentLevel = old + 1 }
                }
                loaded.stars = (loaded.stars + Array(repeating: 0, count: LevelData.count)).prefix(LevelData.count).map { $0 }
            }
            data = loaded
        } else {
            data = SaveData()
        }
    }

    private func save() {
        if let raw = try? JSONEncoder().encode(data) { defaults.set(raw, forKey: key) }
    }

    // MARK: Levels

    func isUnlocked(level: Int) -> Bool { level <= data.highestUnlocked }
    func stars(for level: Int) -> Int { data.stars[level - 1] }

    func setCurrentLevel(_ level: Int) {
        data.currentLevel = min(max(level, 1), LevelData.count)
    }

    func recordRun(level: Int, won: Bool, stars: Int, coins: Int) {
        var d = data
        d.coins += coins
        if won {
            d.stars[level - 1] = max(d.stars[level - 1], stars)
            d.highestUnlocked = min(LevelData.count, max(d.highestUnlocked, level + 1))
            d.currentLevel = min(LevelData.count, level + 1)
        } else {
            d.currentLevel = level
        }
        data = d
    }

    // MARK: Upgrades

    func level(of kind: UpgradeKind) -> Int { data.upgrades[kind.rawValue] ?? 0 }
    func cost(of kind: UpgradeKind) -> Int? { kind.cost(atLevel: level(of: kind)) }

    @discardableResult
    func buy(_ kind: UpgradeKind) -> Bool {
        guard let price = cost(of: kind), data.coins >= price else { return false }
        var d = data
        d.coins -= price
        d.upgrades[kind.rawValue] = level(of: kind) + 1
        data = d
        return true
    }

    func isUnlocked(weapon: Weapon) -> Bool { data.unlockedWeapons.contains(weapon) }

    @discardableResult
    func unlock(_ weapon: Weapon) -> Bool {
        guard !isUnlocked(weapon: weapon), data.coins >= weapon.unlockCost else { return false }
        var d = data
        d.coins -= weapon.unlockCost
        d.unlockedWeapons.append(weapon)
        d.equippedWeapon = weapon
        data = d
        return true
    }

    func equip(_ weapon: Weapon) {
        guard isUnlocked(weapon: weapon) else { return }
        data.equippedWeapon = weapon
    }

    // MARK: Settings and debug

    func updateSettings(_ change: (inout GameSettings) -> Void) {
        var s = data.settings
        change(&s)
        data.settings = s
    }

    /// Wipes progress but keeps settings. Returns the old data so the caller can offer Undo.
    func resetProgress() -> SaveData {
        let backup = data
        var fresh = SaveData()
        fresh.settings = data.settings
        data = fresh
        return backup
    }

    func restore(_ backup: SaveData) { data = backup }

    /// Debug: max every upgrade and unlock every weapon.
    func maxUpgrades() {
        var d = data
        for kind in UpgradeKind.allCases { d.upgrades[kind.rawValue] = UpgradeKind.maxLevel }
        d.unlockedWeapons = Weapon.allCases
        data = d
    }

    /// Debug: the upgrades and weapon a normal campaign has by `level`.
    func applyProgression(level: Int) {
        let p = CampaignProgression.at(level: level)
        var d = data
        for (kind, n) in zip(UpgradeKind.allCases, p.upgrades) { d.upgrades[kind.rawValue] = n }
        if !d.unlockedWeapons.contains(p.weapon) { d.unlockedWeapons.append(p.weapon) }
        d.equippedWeapon = p.weapon
        data = d
    }

    func unlockAll() {
        var d = data
        d.highestUnlocked = LevelData.count
        d.coins = max(d.coins, 5000)
        data = d
    }
}
