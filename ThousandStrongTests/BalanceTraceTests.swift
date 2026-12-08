import XCTest
@testable import ThousandStrong

/// Balance tuning aid: plays the checkpoint levels and prints a timeline (squad, horde left,
/// how close the horde front is, boss HP) every two seconds. Only runs on request:
///   TEST_RUNNER_THOUSAND_TRACE=1 xcodebuild test -only-testing:ThousandStrongTests/BalanceTraceTests ...
@MainActor
final class BalanceTraceTests: XCTestCase, GameSceneDelegate {
    private var result: RunResult?
    func scene(_ scene: GameScene, updated hud: HUDSnapshot) {}
    func scene(_ scene: GameScene, finished result: RunResult) { self.result = result }

    func testTraceCheckpoints() throws {
        let env = ProcessInfo.processInfo.environment["THOUSAND_TRACE"]
        try XCTSkipUnless(env != nil, "set THOUSAND_TRACE=1 (or a comma list of levels) to run")
        let wanted = Set((env ?? "").split(separator: ",").compactMap { Int($0) })
        let levels = wanted.isEmpty ? BalanceSimTests.checkpoints.map(\.level) : wanted.sorted()
        let hpScale = Double(ProcessInfo.processInfo.environment["THOUSAND_TRACE_HP"] ?? "") ?? 1
        for n in levels {
            result = nil
            let (u, w) = BalanceCalibrationTests.progression(n)
            let base = BalanceSimTests.config(level: n, upgrades: u, weapon: w)
            let l = base.level
            let config = RunConfig(level: BalanceCalibrationTests.with(l, hp: l.enemyHP * hpScale), weapon: w, fireRate: base.fireRate,
                                   damage: base.damage, startSquad: base.startSquad, unitHP: base.unitHP, coinBonus: base.coinBonus,
                                   powerDuration: base.powerDuration, autoplay: true, reduceMotion: true)
            let scene = GameScene(config: config, art: Art3D(level: config.level))
            scene.gameDelegate = self
            scene.startHeadless(size: CGSize(width: 402, height: 874))
            var t = 1.0, next = 0.0
            var lines: [String] = []
            scene.update(t)
            while result == nil, t < 400 {
                t += 1.0 / 30
                scene.update(t)
                if scene.elapsed >= next {
                    next += 2
                    let left = scene.horde.reduce(0) { $0 + $1.alive } + scene.config.level.enemyCount - scene.hordeSpawned
                    let gap = scene.hordeFrontY == .infinity ? -1 : Int(scene.hordeFrontY - scene.squadY)
                    let walls = scene.gates.map { $0.alive ? "\(Int($0.hp))" : "-" }.joined(separator: "/")
                    lines.append(String(format: "  t=%5.1f squad %4d horde %5d gap %4d walls %@ boss %@", scene.elapsed,
                                        scene.squadCount, left, gap, walls, scene.boss.map { "\(Int($0.hp))" } ?? "-"))
                }
            }
            print("TRACE L\(n) \(result.map { $0.won ? "WIN" : "LOSS" } ?? "TIMEOUT") squad \(result?.squadLeft ?? 0)"
                  + "  unit [\(l.unitLane.map(\.label).joined(separator: " "))] swaps \(l.swapTimes)\n"
                  + lines.joined(separator: "\n"))
        }
    }
}

/// Balance tuning aid: for every level, finds the largest horde HP (and boss HP) multiplier the
/// autoplay pilot still beats with the upgrades a normal campaign has by then, and prints the
/// HP values that leave the requested margin. Slow; only runs on request:
///   TEST_RUNNER_THOUSAND_CALIBRATE=1 xcodebuild test -only-testing:ThousandStrongTests/BalanceCalibrationTests ...
@MainActor
final class BalanceCalibrationTests: XCTestCase, GameSceneDelegate {
    private var result: RunResult?
    func scene(_ scene: GameScene, updated hud: HUDSnapshot) {}
    func scene(_ scene: GameScene, finished result: RunResult) { self.result = result }

    static func progression(_ n: Int) -> ([Int], Weapon) {
        let p = CampaignProgression.at(level: n)
        return (p.upgrades, p.weapon)
    }

    static func with(_ l: LevelDef, hp: Double? = nil, bossHP: Double? = nil, noBoss: Bool = false) -> LevelDef {
        LevelDef(number: l.number, enemyCount: l.enemyCount, enemyHP: hp ?? l.enemyHP, enemySpeed: l.enemySpeed,
                 spawnDuration: l.spawnDuration, tankEvery: l.tankEvery, boss: noBoss ? nil : l.boss,
                 bossHP: bossHP ?? l.bossHP, swapTimes: l.swapTimes, unitLane: l.unitLane, powerLane: l.powerLane,
                 gateHP: l.gateHP)
    }

    private func wins(_ level: LevelDef) -> (Bool, Int) {
        result = nil
        let (u, w) = Self.progression(level.number)
        let base = BalanceSimTests.config(level: level.number, upgrades: u, weapon: w)
        let config = RunConfig(level: level, weapon: w, fireRate: base.fireRate, damage: base.damage, startSquad: base.startSquad,
                               unitHP: base.unitHP, coinBonus: base.coinBonus, powerDuration: base.powerDuration,
                               autoplay: true, reduceMotion: true)
        let scene = GameScene(config: config, art: Art3D(level: level))
        scene.gameDelegate = self
        scene.startHeadless(size: CGSize(width: 402, height: 874))
        var t = 1.0
        scene.update(t)
        while result == nil, t < 240 {
            t += 1.0 / 30
            scene.update(t)
        }
        return (result?.won ?? false, result?.squadLeft ?? 0)
    }

    /// Largest multiplier in [lo, hi] (log bisection) for which `make(m)` is still won.
    private func maxWinning(lo: Double = 0.05, hi: Double = 8, _ make: (Double) -> LevelDef) -> Double {
        var a = log(lo), b = log(hi)
        guard wins(make(lo)).0 else { return lo }
        for _ in 0..<8 {
            let m = (a + b) / 2
            if wins(make(exp(m))).0 { a = m } else { b = m }
        }
        return exp(a)
    }

    func testCalibrate() throws {
        let env = ProcessInfo.processInfo.environment["THOUSAND_CALIBRATE"]
        try XCTSkipUnless(env != nil, "set THOUSAND_CALIBRATE=1 (or a comma list of levels) to run")
        let wanted = Set((env ?? "").split(separator: ",").compactMap { Int($0) })
        var lines: [String] = []
        for n in 1...LevelData.count where wanted.isEmpty || wanted.contains(n) {
            let l = LevelData.level(n)
            let mh = maxWinning { Self.with(l, hp: l.enemyHP * $0, noBoss: true) }
            var line = String(format: "L%02d hp %.3f limit x%.3f -> %.3f", n, l.enemyHP, mh, l.enemyHP * mh)
            if l.isBossLevel {
                // Boss HP is calibrated against the level's own horde.
                let mb = maxWinning(lo: 0.05, hi: 8) { Self.with(l, bossHP: l.bossHP * $0) }
                line += String(format: "  boss %.0f limit x%.3f -> %.0f", l.bossHP, mb, l.bossHP * mb)
            }
            lines.append(line)
            print("CALIBRATE " + line)
        }
        print("CALIBRATION\n" + lines.joined(separator: "\n"))
    }
}
