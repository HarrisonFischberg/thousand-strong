import XCTest
@testable import ThousandStrong

/// Every Evolve flag on at once: the campaign checkpoints must still be winnable and nothing may crash.
/// (The default suite runs with every flag off, which must behave exactly like the base game.)
@MainActor
final class AllExperimentsOnTests: XCTestCase, GameSceneDelegate {
    private var result: RunResult?
    func scene(_ scene: GameScene, updated hud: HUDSnapshot) {}
    func scene(_ scene: GameScene, finished result: RunResult) { self.result = result }

    override func setUp() { Experiments.setAll(true); LossStreak.reset() }
    override func tearDown() { Experiments.setAll(false); LossStreak.reset() }

    private func play(_ config: RunConfig) -> RunResult? {
        result = nil
        let scene = GameScene(config: config, art: Art3D(level: config.level))
        scene.gameDelegate = self
        scene.startHeadless(size: CGSize(width: 402, height: 874))
        var t = 1.0
        scene.update(t)
        while result == nil, t < 400 { t += 1.0 / 30; scene.update(t) }
        return result
    }

    func testCheckpointLevelsStillWinnableWithEveryFlagOn() throws {
        try XCTSkipUnless(Experiments.canOverride)
        XCTAssertTrue(Experiment.allCases.allSatisfy { Experiments.isOn($0) }, "setUp should have turned every flag on")
        for cp in CampaignProgression.checkpoints {
            var won = false
            var last = ""
            for _ in 1...3 where !won {
                let r = try XCTUnwrap(play(BalanceSimTests.config(level: cp.level, upgrades: cp.upgrades, weapon: cp.weapon)))
                won = r.won
                last = "\(r.won ? "WIN" : "LOSS") progress \(r.progress)"
                if !r.won { XCTAssertNotNil(r.nearMissLine) } else { XCTAssertNil(r.nearMissLine) }
            }
            XCTAssertTrue(won, "level \(cp.level) lost three times with every flag on (\(last))")
        }
    }

    func testReinforcedRetryStillRunsEndToEnd() throws {
        let store = ProgressStore(defaults: UserDefaults(suiteName: "allon.test")!, key: "allon")
        LossStreak.record(level: 5, won: false); LossStreak.record(level: 5, won: false)
        let cfg = GameSession.config(level: 5, store: store, autoplay: true)
        XCTAssertEqual(cfg.reinforcements, 3)
        let r = try XCTUnwrap(play(cfg))
        XCTAssertEqual(r.level, 5)
    }
}
