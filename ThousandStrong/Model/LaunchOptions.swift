import Foundation

/// Debug launch arguments:
///  -unlockAll        unlock every level and grant coins
///  -level N          jump straight into level N (with -screen map: open the map on level N)
///  -autoplay         the squad steers itself (for screenshot runs)
///  -showStats        SpriteKit FPS / node count / draw count overlay
///  -screen NAME      open on title | map | shop | results | settings
///  -resetProgress    start from a clean save
///  -maxUpgrades      max every shop upgrade and unlock all weapons
///  -progression      with -level N: the upgrades and weapon a normal campaign has by level N
///  -stress           the horde marches three times as fast and the squad can't die (perf checks)
///  -neon             use the original 2D neon art set instead of the 3D one
///  -startSquad N     start runs with N soldiers (e.g. 1 to capture a defeat for screenshots)
struct LaunchOptions {
    let unlockAll: Bool
    let level: Int?
    let autoplay: Bool
    let showStats: Bool
    let screen: String?
    let resetProgress: Bool
    let maxUpgrades: Bool
    let progression: Bool
    let stress: Bool
    let neon: Bool
    let startSquad: Int?

    static let current = LaunchOptions(arguments: ProcessInfo.processInfo.arguments)

    init(arguments: [String]) {
        func value(after flag: String) -> String? {
            guard let i = arguments.firstIndex(of: flag), i + 1 < arguments.count else { return nil }
            return arguments[i + 1]
        }
        unlockAll = arguments.contains("-unlockAll")
        autoplay = arguments.contains("-autoplay")
        showStats = arguments.contains("-showStats")
        resetProgress = arguments.contains("-resetProgress")
        maxUpgrades = arguments.contains("-maxUpgrades")
        progression = arguments.contains("-progression")
        stress = arguments.contains("-stress")
        neon = arguments.contains("-neon")
        level = value(after: "-level").flatMap { Int($0) }.map { min(max($0, 1), LevelData.count) }
        screen = value(after: "-screen")
        startSquad = value(after: "-startSquad").flatMap { Int($0) }.map { max($0, 1) }
    }
}

struct RunResult: Equatable {
    let level: Int
    let won: Bool
    let stars: Int
    let coins: Int
    let squadLeft: Int
    let kills: Int
    /// How far through the level the run got (0...1), and the boss still standing when it ended.
    /// In-memory only; never saved.
    var progress = 0.0
    var bossName: String? = nil
    var bossHealth = 0.0
    /// Last Stand: the wave the squad fell on (nil for campaign levels). Never saved.
    var wave: Int? = nil

    /// "You reached 82% of the level" for a loss; nil for a win. Never claims 100% on a loss.
    var nearMissLine: String? {
        guard !won, wave == nil else { return nil }
        let pct = min(99, max(0, Int((progress * 100).rounded())))
        return "You reached \(pct)% of the level"
    }

    /// "Ash Dragon had 14% health left" when the run ended against a boss.
    var bossLine: String? {
        guard !won, let bossName, bossHealth > 0 else { return nil }
        let pct = min(100, max(1, Int((bossHealth * 100).rounded())))
        return "\(bossName) had \(pct)% health left"
    }
}
