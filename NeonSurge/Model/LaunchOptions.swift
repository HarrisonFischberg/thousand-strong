import Foundation

/// Debug launch arguments:
///  -unlockAll        unlock every level and grant coins
///  -level N          jump straight into level N
///  -autoplay         the squad steers itself (for screenshot runs)
///  -showStats        SpriteKit FPS / node count / draw count overlay
///  -screen NAME      open on title | map | shop | results | settings
///  -resetProgress    start from a clean save
///  -maxUpgrades      max every shop upgrade and unlock all weapons
///  -stress           whole horde enters in ~3s and the squad can't die (perf checks)
///  -neon             use the original 2D neon art set instead of the 3D one
struct LaunchOptions {
    let unlockAll: Bool
    let level: Int?
    let autoplay: Bool
    let showStats: Bool
    let screen: String?
    let resetProgress: Bool
    let maxUpgrades: Bool
    let stress: Bool
    let neon: Bool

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
        stress = arguments.contains("-stress")
        neon = arguments.contains("-neon")
        level = value(after: "-level").flatMap { Int($0) }.map { min(max($0, 1), LevelData.count) }
        screen = value(after: "-screen")
    }
}

struct RunResult: Equatable {
    let level: Int
    let won: Bool
    let stars: Int
    let coins: Int
    let squadLeft: Int
    let kills: Int
}
