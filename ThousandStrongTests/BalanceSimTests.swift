import XCTest
@testable import ThousandStrong

/// Headless balance checks with the autoplay pilot and the 3D art set.
///
/// - `testCheckpointLevelsWinnable` (default run, ~1 min): the `CampaignProgression` checkpoint
///   levels (1-35) and levels 50/75/100 with the upgrades a normal campaign reaches by then; each
///   gets three tries, so one unlucky run isn't a failure.
/// - `testCampaignIsWinnableWithNormalProgression` (slow, on request): plays the whole campaign,
///   buying upgrades between levels the way a sensible player would, and prints a report:
///   TEST_RUNNER_THOUSAND_BALANCE=1 xcodebuild test -only-testing:ThousandStrongTests/BalanceSimTests ...
@MainActor
final class BalanceSimTests: XCTestCase, GameSceneDelegate {
    private var result: RunResult?

    func scene(_ scene: GameScene, updated hud: HUDSnapshot) {}
    func scene(_ scene: GameScene, finished result: RunResult) { self.result = result }

    private func play(_ config: RunConfig, step: Double) -> (RunResult, Double) {
        result = nil
        let scene = GameScene(config: config, art: Art3D(level: config.level))
        scene.gameDelegate = self
        scene.startHeadless(size: CGSize(width: 402, height: 874))
        var t = 1.0
        scene.update(t)
        while result == nil, t < 400 {
            t += step
            scene.update(t)
        }
        return (result ?? RunResult(level: config.level.number, won: false, stars: 0, coins: 0, squadLeft: 0, kills: 0), scene.elapsed)
    }

    // MARK: Fast checkpoint run (default)

    static let checkpoints = CampaignProgression.checkpoints
    /// Late generated levels played by the default run too, with the (maxed) progression by then.
    static let lateLevels = [50, 75, 100]

    static func config(level: Int, upgrades u: [Int], weapon: Weapon) -> RunConfig {
        RunConfig(level: LevelData.level(level), weapon: weapon,
                  fireRate: UpgradeEffects.fireRate(u[0]), damage: UpgradeEffects.damage(u[1]),
                  startSquad: UpgradeEffects.startSquad(u[2]), unitHP: UpgradeEffects.unitHP(u[3]),
                  coinBonus: UpgradeEffects.coinBonus(u[4]), powerDuration: UpgradeEffects.powerDuration(u[5]),
                  autoplay: true, reduceMotion: true)
    }

    func testCheckpointLevelsWinnable() {
        let late = Self.lateLevels.map { n -> (level: Int, upgrades: [Int], weapon: Weapon) in
            let p = CampaignProgression.at(level: n)
            return (n, p.upgrades, p.weapon)
        }
        for cp in Self.checkpoints + late {
            var outcomes: [String] = []
            var won = false
            for _ in 1...3 where !won {
                let (r, time) = play(Self.config(level: cp.level, upgrades: cp.upgrades, weapon: cp.weapon), step: 1.0 / 30)
                won = r.won
                outcomes.append(String(format: "%@ squad %d %.0fs", r.won ? "WIN" : "LOSS", r.squadLeft, time))
            }
            print("CHECKPOINT L\(cp.level): " + outcomes.joined(separator: ", "))
            XCTAssertTrue(won, "level \(cp.level) lost three times with checkpoint upgrades: \(outcomes)")
        }
    }

    // MARK: Level table (on request)

    /// Plays each level once with the expected progression and once with a squad `behind` upgrade
    /// levels behind it (same weapon), and prints a table. Levels: THOUSAND_TABLE=21-100 or a comma
    /// list (default: every 10th level and every boss level from 20 on).
    func testLevelTable() throws {
        let env = ProcessInfo.processInfo.environment["THOUSAND_TABLE"]
        try XCTSkipUnless(env != nil, "set THOUSAND_TABLE=1 (or a range / comma list of levels) to run")
        let levels = Self.levelList(env ?? "")
        let behind = Int(ProcessInfo.processInfo.environment["THOUSAND_BEHIND"] ?? "") ?? 3
        let tries = Int(ProcessInfo.processInfo.environment["THOUSAND_TRIES"] ?? "") ?? 1
        var lines = ["level  boss           count     hp  speed |  expected: wins squad  time |  behind \(behind): wins squad  time  (median of \(tries))"]
        func runs(_ u: [Int], _ w: Weapon, _ n: Int) -> String {
            var results: [(RunResult, Double)] = []
            for _ in 0..<tries { results.append(play(Self.config(level: n, upgrades: u, weapon: w), step: 1.0 / 30)) }
            let squads = results.map(\.0.squadLeft).sorted(), times = results.map(\.1).sorted()
            return String(format: "%d/%d %4d %5.1fs", results.filter(\.0.won).count, tries, squads[tries / 2], times[tries / 2])
        }
        for n in levels {
            let p = CampaignProgression.at(level: n)
            let a = runs(p.upgrades, p.weapon, n)
            let b = runs(p.upgrades.map { max($0 - behind, 0) }, p.weapon, n)
            let l = LevelData.level(n)
            let line = String(format: "L%03d  %-14@ %6d  %5.3f  %5.1f |  %@ |  %@",
                              n, (l.boss?.displayName ?? "-") as NSString, l.enemyCount, l.enemyHP, l.enemySpeed, a, b)
            print("TABLE " + line)
            lines.append(line)
        }
        print("LEVEL TABLE\n" + lines.joined(separator: "\n"))
    }

    static func levelList(_ spec: String) -> [Int] {
        if let dash = spec.firstIndex(of: "-"), let a = Int(spec[..<dash]), let b = Int(spec[spec.index(after: dash)...]) {
            return Array(a...b)
        }
        let listed = spec.split(separator: ",").compactMap { Int($0) }.filter { $0 > 1 || spec.contains(",") }
        if !listed.isEmpty { return listed }
        return (20...LevelData.count).filter { $0 % 10 == 0 || $0 % 5 == 0 || $0 == 21 }
    }

    // MARK: Full campaign (on request)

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
        try XCTSkipUnless(ProcessInfo.processInfo.environment["THOUSAND_BALANCE"] != nil, "set THOUSAND_BALANCE=1 to run")
        campaign(title: "BALANCE REPORT")
    }

    /// `exp_air_strike` on: the campaign must still be winnable at the checkpoints (the report
    /// sits next to the flag-off one for the win-rate comparison).
    func testCampaignIsWinnableWithAirStrike() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["THOUSAND_BALANCE"] != nil, "set THOUSAND_BALANCE=1 to run")
        Experiments.set(.airStrike, true)
        defer { Experiments.set(.airStrike, false) }
        campaign(title: "BALANCE REPORT (air strike on)")
    }

    private func campaign(title: String) {
        let suite = "thousandstrong.balance"
        let defaults = UserDefaults(suiteName: suite)!
        defaults.removePersistentDomain(forName: suite)
        defer { defaults.removePersistentDomain(forName: suite) }
        let store = ProgressStore(defaults: defaults, key: "save")
        var report: [String] = []
        for level in 1...LevelData.count {
            var won = false
            for attempt in 1...3 where !won {
                let upgrades = UpgradeKind.allCases.map { "\(store.level(of: $0))" }.joined(separator: "/")
                let (r, time) = play(GameSession.config(level: level, store: store, autoplay: true), step: 1.0 / 60)
                store.recordRun(level: level, won: r.won, stars: r.stars, coins: r.coins)
                report.append(String(format: "L%02d try %d  %@  %3d stars  squad %4d  kills %5d  coins %4d  bank %6d  %5.1fs  upgrades %@  weapon %@",
                                     level, attempt, r.won ? "WIN " : "LOSS", r.stars, r.squadLeft, r.kills, r.coins,
                                     store.data.coins, time, upgrades, store.data.equippedWeapon.rawValue))
                won = r.won
                shop(store)
            }
            if Self.checkpoints.map(\.level).contains(level) || Self.lateLevels.contains(level) {
                XCTAssertTrue(won, "level \(level) not winnable with normal progression")
            }
        }
        print(title + "\n" + report.joined(separator: "\n"))
    }
}
