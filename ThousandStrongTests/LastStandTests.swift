import XCTest
@testable import ThousandStrong

/// Last Stand (experiment `exp_last_stand`): the pure wave generator, the map entry gate and
/// headless endless runs.
@MainActor
final class LastStandTests: XCTestCase, GameSceneDelegate {
    private var result: RunResult?
    private var lastHUD = HUDSnapshot()

    func scene(_ scene: GameScene, updated hud: HUDSnapshot) { lastHUD = hud }
    func scene(_ scene: GameScene, finished result: RunResult) { self.result = result }

    // MARK: Wave generator

    func testThreatRisesEveryWave() {
        for w in 1..<30 {
            let a = LastStandWave.level(w), b = LastStandWave.level(w + 1)
            XCTAssertGreaterThan(b.threat, a.threat, "wave \(w + 1) must be tougher than wave \(w)")
            XCTAssertGreaterThan(b.enemyCount, a.enemyCount)
            XCTAssertGreaterThanOrEqual(b.enemyHP, a.enemyHP)
        }
    }

    func testWaveOneIsLighterThanLevelTwenty() {
        let wave1 = LastStandWave.level(1), l20 = LevelData.level(20)
        XCTAssertLessThan(wave1.threat, l20.threat)
        XCTAssertLessThan(Double(wave1.enemyCount) * wave1.enemyHP, Double(l20.enemyCount) * l20.enemyHP,
                          "wave 1's horde alone must be lighter than level 20's")
    }

    func testWavesHaveNoBossAndCycleLevels16To19Lanes() {
        for w in 1...8 {
            let def = LastStandWave.level(w)
            XCTAssertFalse(def.isBossLevel)
            let src = LevelData.level(16 + (w - 1) % 4)
            XCTAssertEqual(def.unitLane, src.unitLane)
            XCTAssertEqual(def.powerLane, src.powerLane)
            XCTAssertEqual(def.enemySpeed, LevelData.level(20).enemySpeed)
        }
        XCTAssertEqual(LastStandWave.level(2, startingAt: 100).swapTimes, LevelData.level(17).swapTimes.map { $0 + 100 })
    }

    func testClearBonusFollowsTheCampaign() {
        XCTAssertEqual(LastStandWave.clearBonus(1), LevelData.level(11).clearBonus)
        XCTAssertEqual(LastStandWave.clearBonus(10), LevelData.level(20).clearBonus)
        XCTAssertEqual(LastStandWave.clearBonus(40), LevelData.level(20).clearBonus)
    }

    // MARK: Map entry

    func testEntryHiddenWithFlagOff() {
        XCTAssertFalse(LastStandWave.isAvailable(flagOn: false, levelTwentyStars: 3, unlockAll: true))
        XCTAssertFalse(LastStandWave.isAvailable(flagOn: false, levelTwentyStars: 0, unlockAll: false))
        XCTAssertFalse(LastStandWave.isAvailable(flagOn: true, levelTwentyStars: 0, unlockAll: false))
        XCTAssertTrue(LastStandWave.isAvailable(flagOn: true, levelTwentyStars: 1, unlockAll: false))
        XCTAssertTrue(LastStandWave.isAvailable(flagOn: true, levelTwentyStars: 0, unlockAll: true))
    }

    func testCampaignConfigIsNeverLastStand() {
        let store = ProgressStore(defaults: UserDefaults(suiteName: "laststand.test")!, key: "laststand")
        for level in 1...LevelData.count {
            XCTAssertFalse(GameSession.config(level: level, store: store, autoplay: false).lastStand)
        }
        XCTAssertTrue(GameSession.lastStandConfig(store: store, autoplay: false).lastStand)
    }

    // MARK: Headless runs

    static func config(upgrades u: [Int], weapon: Weapon, squad: Int? = nil, autoplay: Bool = true) -> RunConfig {
        RunConfig(level: LastStandWave.level(1), weapon: weapon,
                  fireRate: UpgradeEffects.fireRate(u[0]), damage: UpgradeEffects.damage(u[1]),
                  startSquad: squad ?? UpgradeEffects.startSquad(u[2]), unitHP: UpgradeEffects.unitHP(u[3]),
                  coinBonus: UpgradeEffects.coinBonus(u[4]), powerDuration: UpgradeEffects.powerDuration(u[5]),
                  autoplay: autoplay, reduceMotion: true, lastStand: true)
    }

    /// Plays until the squad falls (or `cap` scene seconds). Returns the result and the wave reached.
    private func play(_ config: RunConfig, cap: Double = 1500) -> (RunResult?, wave: Int, time: Double) {
        result = nil
        let scene = GameScene(config: config, art: Art3D(level: config.level))
        scene.gameDelegate = self
        scene.startHeadless(size: CGSize(width: 402, height: 874))
        var t = 1.0
        scene.update(t)
        while result == nil, scene.elapsed < cap {
            t += 1.0 / 30
            scene.update(t)
        }
        return (result, scene.wave, scene.elapsed)
    }

    /// A squad strong enough to clear wave 1: waits for the breather, then for wave 2 to start.
    func testWaveCounterAndPowerLaneFollowTheWave() throws {
        let cfg = Self.config(upgrades: Array(repeating: UpgradeKind.maxLevel, count: 6), weapon: .arc)
        let scene = GameScene(config: cfg, art: Art3D(level: cfg.level))
        scene.gameDelegate = self
        scene.startHeadless(size: CGSize(width: 402, height: 874))
        var t = 1.0
        scene.update(t)
        while scene.waveBreakUntil == nil, result == nil, scene.elapsed < 900 { t += 1.0 / 30; scene.update(t) }
        XCTAssertNotNil(scene.waveBreakUntil, "a maxed squad should clear wave 1")
        XCTAssertEqual(scene.wave, 1, "the counter must not credit wave 2 during the breather")
        while scene.waveBreakUntil != nil, result == nil, scene.elapsed < 900 { t += 1.0 / 30; scene.update(t) }
        XCTAssertEqual(scene.wave, 2)
        XCTAssertEqual(scene.powerLane, GameScene.powerLane(for: scene.config.level, airStrike: scene.config.airStrike),
                       "the power lane must follow the new wave's level script")
        XCTAssertFalse(scene.config.airStrike, "flag off in tests")
        XCTAssertEqual(scene.powerLane, LastStandWave.level(2).powerLane, "wave 2 plays level 17's power lane")
    }

    func testTinySquadFallsWithAWaveReached() throws {
        // One soldier that stands still but hits hard: it shoots the gate down, then the horde overruns it.
        let (r, _, _) = play(Self.config(upgrades: [10, 10, 0, 0, 0, 0], weapon: .arc, squad: 1, autoplay: false), cap: 600)
        let res = try XCTUnwrap(r, "a one-soldier squad must fall")
        XCTAssertFalse(res.won)
        XCTAssertGreaterThanOrEqual(res.wave ?? 0, 1)
        XCTAssertNil(res.nearMissLine, "Last Stand shows the wave, not a level percentage")
        XCTAssertEqual(lastHUD.wave, res.wave)
    }

    /// Unupgraded, level-20 campaign and fully maxed squads (autoplay pilot), ~3 min, on request:
    ///   TEST_RUNNER_THOUSAND_BALANCE=1 xcodebuild test -only-testing:ThousandStrongTests/LastStandTests ...
    /// Every run must end in a loss within the cap, and the maxed squad must get at least as far
    /// as the bare one.
    func testDifficultyRamp() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["THOUSAND_BALANCE"] != nil, "set THOUSAND_BALANCE=1 to run")
        let profiles: [(String, [Int], Weapon)] = [
            ("unupgraded", [0, 0, 0, 0, 0, 0], .blaster),
            ("campaign L20", CampaignProgression.checkpoints.last!.upgrades, CampaignProgression.checkpoints.last!.weapon),
            ("maxed", Array(repeating: UpgradeKind.maxLevel, count: 6), .arc),
        ]
        var waves: [Int] = []
        for (name, u, w) in profiles {
            let (r, wave, time) = play(Self.config(upgrades: u, weapon: w))
            print(String(format: "LASTSTAND %@: wave %d, %@, coins %d, %.0fs", name, wave,
                         r == nil ? "still standing" : "fell", r?.coins ?? 0, time))
            let fell = try XCTUnwrap(r, "\(name) squad still standing at wave \(wave): the ramp must end every run")
            XCTAssertEqual(fell.wave, wave)
            XCTAssertFalse(fell.won)
            waves.append(wave)
        }
        XCTAssertGreaterThanOrEqual(waves[2], waves[0], "a maxed squad should get at least as far as an unupgraded one")
    }
}
