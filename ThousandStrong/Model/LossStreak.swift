import Foundation

/// How many times in a row the current level was lost. Lives in memory only (never saved), so it
/// resets when the app is closed. Drives the optional "reinforcements" retry bonus.
@MainActor
enum LossStreak {
    private(set) static var level = 0
    private(set) static var losses = 0

    /// Call when a run ends. A win, or a loss on a different level, restarts the count.
    static func record(level n: Int, won: Bool) {
        if won { reset(); return }
        if n == level { losses += 1 } else { level = n; losses = 1 }
    }

    /// Call when a run of `n` begins: starting any other level ends the streak.
    static func noteStart(level n: Int) {
        if n != level { reset() }
    }

    /// Extra soldiers for the next attempt at `n`: none until the level has been lost twice in a row.
    static func bonus(forLevel n: Int) -> Int {
        guard n == level else { return 0 }
        switch losses {
        case ..<2: return 0
        case 2: return 3
        default: return 6
        }
    }

    static func reset() { level = 0; losses = 0 }
}
