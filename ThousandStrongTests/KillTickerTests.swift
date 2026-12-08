import XCTest
@testable import ThousandStrong

final class KillTickerTests: XCTestCase {
    func testFormatting() {
        XCTAssertEqual(KillTicker.text(0), "0 DOWN")
        XCTAssertEqual(KillTicker.text(999), "999 DOWN")
        XCTAssertTrue(KillTicker.text(1000).hasSuffix(" DOWN"))
        XCTAssertTrue(KillTicker.text(1000).contains(where: { !$0.isNumber && $0 != " " && !"DOWN".contains($0) }), "1000 is grouped")
        XCTAssertTrue(KillTicker.text(99_999).hasPrefix("99"))
    }

    func testSnapshotKillsHiddenWhenFlagOff() {
        XCTAssertNil(HUDSnapshot().kills)
        XCTAssertFalse(Experiments.isOn(.killTicker))
    }

    private final class Catcher: GameSceneDelegate {
        var hud: HUDSnapshot?
        func scene(_ scene: GameScene, updated hud: HUDSnapshot) { self.hud = hud }
        func scene(_ scene: GameScene, finished result: RunResult) {}
    }

    @MainActor private func lastHUD() -> HUDSnapshot? {
        let store = ProgressStore(defaults: UserDefaults(suiteName: "killticker.test")!, key: "killticker")
        let cfg = GameSession.config(level: 1, store: store, autoplay: true)
        let scene = GameScene(config: cfg, art: Art3D(level: cfg.level))
        let c = Catcher(); scene.gameDelegate = c
        scene.startHeadless(size: CGSize(width: 402, height: 874))
        var t = 1.0
        scene.update(t)
        for _ in 0..<600 { t += 1.0 / 30; scene.update(t) }
        return c.hud
    }

    @MainActor func testSceneExposesKillsOnlyWithFlag() throws {
        XCTAssertNil(try XCTUnwrap(lastHUD()).kills, "flag off")
        Experiments.set(.killTicker, true)
        defer { Experiments.set(.killTicker, false) }
        let kills = try XCTUnwrap(try XCTUnwrap(lastHUD()).kills, "flag on")
        XCTAssertGreaterThan(kills, 0, "an autoplayed 20 s of level 1 defeats some of the horde")
    }
}
