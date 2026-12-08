import XCTest
@testable import ThousandStrong

final class NearMissTests: XCTestCase {
    private func lost(progress: Double, boss: String? = nil, bossHealth: Double = 0) -> RunResult {
        RunResult(level: 5, won: false, stars: 0, coins: 0, squadLeft: 0, kills: 3,
                  progress: progress, bossName: boss, bossHealth: bossHealth)
    }

    func testLossReportsProgressAndNeverClaimsAFullLevel() {
        XCTAssertEqual(lost(progress: 0.824).nearMissLine, "You reached 82% of the level")
        XCTAssertEqual(lost(progress: 1.0).nearMissLine, "You reached 99% of the level")
        XCTAssertEqual(lost(progress: 0).nearMissLine, "You reached 0% of the level")
    }

    func testBossLineOnlyWhenABossIsLeft() {
        XCTAssertEqual(lost(progress: 0.9, boss: "Ash Dragon", bossHealth: 0.14).bossLine, "Ash Dragon had 14% health left")
        XCTAssertEqual(lost(progress: 0.9, boss: "Ash Dragon", bossHealth: 0.001).bossLine, "Ash Dragon had 1% health left")
        XCTAssertNil(lost(progress: 0.5).bossLine)
        XCTAssertNil(lost(progress: 0.9, boss: "Ash Dragon", bossHealth: 0).bossLine)
    }

    func testWinsShowNothing() {
        let win = RunResult(level: 5, won: true, stars: 3, coins: 10, squadLeft: 20, kills: 50, progress: 1)
        XCTAssertNil(win.nearMissLine)
        XCTAssertNil(win.bossLine)
    }

    private final class Catcher: GameSceneDelegate {
        var result: RunResult?
        func scene(_ scene: GameScene, updated hud: HUDSnapshot) {}
        func scene(_ scene: GameScene, finished result: RunResult) { self.result = result }
    }

    @MainActor func testARealLossCarriesProgressFromTheScene() throws {
        // A 14-soldier squad that never steers clears part of level 5 and loses; the result must carry that progress.
        let store = ProgressStore(defaults: UserDefaults(suiteName: "nearmiss.test")!, key: "nearmiss")
        let base = GameSession.config(level: 5, store: store, autoplay: false)
        let cfg = RunConfig(level: base.level, weapon: base.weapon, fireRate: base.fireRate, damage: base.damage,
                            startSquad: 14, unitHP: base.unitHP, coinBonus: base.coinBonus,
                            powerDuration: base.powerDuration, autoplay: false, reduceMotion: false)
        let scene = GameScene(config: cfg, art: Art3D(level: cfg.level))
        let c = Catcher(); scene.gameDelegate = c
        scene.startHeadless(size: CGSize(width: 402, height: 874))
        var t = 1.0
        scene.update(t)
        while c.result == nil, t < 400 { t += 1.0 / 30; scene.update(t) }
        let r = try XCTUnwrap(c.result)
        XCTAssertFalse(r.won)
        XCTAssertGreaterThan(r.progress, 0, "progress must come from the scene, not the 0.0 default")
        XCTAssertLessThan(r.progress, 1)
        XCTAssertNotNil(r.nearMissLine)
    }
}
