import Foundation

/// The cheapest next upgrade level, for the results screen's "coins to go" line. Pure; writes nothing.
struct UpgradeGoal: Equatable {
    let kind: UpgradeKind
    let toLevel: Int
    let cost: Int
    let coins: Int

    var affordable: Bool { coins >= cost }
    var remaining: Int { max(0, cost - coins) }
    /// 0...1 progress toward `cost`.
    var fraction: Double { cost > 0 ? min(1, Double(coins) / Double(cost)) : 1 }

    var line: String {
        affordable ? "Ready: \(kind.title) \(toLevel) (\(cost) coins)"
                   : "\(kind.title) \(toLevel): \(remaining) coins to go"
    }

    /// Cheapest next level across all upgrades (ties go to enum order); nil when everything is maxed.
    static func next(coins: Int, level: (UpgradeKind) -> Int) -> UpgradeGoal? {
        var best: UpgradeGoal?
        for kind in UpgradeKind.allCases {
            let lv = level(kind)
            guard let cost = kind.cost(atLevel: lv) else { continue }
            if best == nil || cost < best!.cost {
                best = UpgradeGoal(kind: kind, toLevel: lv + 1, cost: cost, coins: coins)
            }
        }
        return best
    }
}
