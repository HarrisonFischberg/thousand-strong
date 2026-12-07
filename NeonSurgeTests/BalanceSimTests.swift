import XCTest
@testable import NeonSurge

/// Plays the whole campaign headlessly with the autoplay pilot and the 3D art set, buying
/// upgrades between levels the way a sensible player would (cheapest useful upgrade first,
/// weapons when affordable), retrying a lost level up to three times.
///
/// Slow (minutes), so it only runs on request:
///   TEST_RUNNER_NEON_BALANCE=1 xcodebuild test -only-testing:NeonSurgeTests/BalanceSimTests ...
@MainActor
final class BalanceSimTests: XCTestCase, GameSceneDelegate {
    private var result: RunResult?
    private var minSquad = Int.max
    private var lastHUD = HUDSnapshot()

    func scene(_ scene: GameScene, updated hud: HUDSnapshot) { lastHUD = hud }
    func scene(_ scene: GameScene, finished result: RunResult) { self.result = result }

    private func play(level: Int, store: ProgressStore) -> (RunResult, Double) {
        result = nil
        let config = GameSession.config(level: level, store: store, autoplay: true)
        let scene = GameScene(config: config, art: Art3D(level: config.level))
        scene.gameDelegate = self
        scene.startHeadless(size: CGSize(width: 402, height: 874))
        var t = 1.0
        scene.update(t)
        while result == nil, t < 400 {
            t += 1.0 / 60
            scene.update(t)
        }
        return (result ?? RunResult(level: level, won: false, stars: 0, coins: 0, squadLeft: 0, kills: 0), scene.elapsed)
    }

    private func shop(_ store: ProgressStore) {
        // Weapons first once they are a clear upgrade, then the cheapest combat upgrade.
        for w in [Weapon.pulse, .rocket, .arc] where !store.isUnlocked(weapon: w) && store.data.coins >= w.unlockCost * 2 {
            if store.unlock(w) { store.equip(w) }
        }
        let kinds: [UpgradeKind] = [.damage, .fireRate, .startSquad, .unitHP, .powerDuration, .coinBonus]
        while let k = kinds.filter({ store.cost(of: $0) != nil }).min(by: { store.cost(of: $0)! < store.cost(of: $1)! }),
              let c = store.cost(of: k), c <= store.data.coins {
            _ = store.buy(k)
        }
    }

    func testCampaignIsWinnableWithNormalProgression() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["NEON_BALANCE"] != nil, "set NEON_BALANCE=1 to run")
        let suite = "neonsurge.balance"
        let defaults = UserDefaults(suiteName: suite)!
        defaults.removePersistentDomain(forName: suite)
        defer { defaults.removePersistentDomain(forName: suite) }
        let store = ProgressStore(defaults: defaults, key: "save")
        var report: [String] = []
        for level in 1...LevelData.count {
            var won = false
            for attempt in 1...3 where !won {
                let upgrades = UpgradeKind.allCases.map { "\(store.level(of: $0))" }.joined(separator: "/")
                let (r, time) = play(level: level, store: store)
                store.recordRun(level: level, won: r.won, stars: r.stars, coins: r.coins)
                report.append(String(format: "L%02d try %d  %@  %3d stars  squad %4d  kills %5d  coins %4d  %5.1fs  upgrades %@  weapon %@",
                                     level, attempt, r.won ? "WIN " : "LOSS", r.stars, r.squadLeft, r.kills, r.coins, time,
                                     upgrades, store.data.equippedWeapon.rawValue))
                won = r.won
                shop(store)
            }
            if [1, 5, 10, 15, 20].contains(level) {
                XCTAssertTrue(won, "level \(level) not winnable with normal progression")
            }
        }
        print("BALANCE REPORT\n" + report.joined(separator: "\n"))
    }
}
