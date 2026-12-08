import XCTest
@testable import ThousandStrong

@MainActor
final class DragHintTests: XCTestCase {
    func testOnlyEarlyLevelsAndOnlyWhenEnabledAndNotAutoplay() {
        XCTAssertTrue(DragHintModel.shouldShow(level: 1, autoplay: false, enabled: true))
        XCTAssertTrue(DragHintModel.shouldShow(level: 2, autoplay: false, enabled: true))
        XCTAssertFalse(DragHintModel.shouldShow(level: 3, autoplay: false, enabled: true))
        XCTAssertFalse(DragHintModel.shouldShow(level: 1, autoplay: false, enabled: false), "flag off: never")
        XCTAssertFalse(DragHintModel.shouldShow(level: 1, autoplay: true, enabled: true), "autoplay steers itself")
    }

    func testTheHintGoesAwayOnlyAfterARealDragAndOnlyOnce() {
        let store = ProgressStore(defaults: UserDefaults(suiteName: "draghint.test")!, key: "draghint")
        let cfg = GameSession.config(level: 1, store: store, autoplay: false)
        let scene = GameScene(config: cfg, art: Art3D(level: cfg.level))
        scene.startHeadless(size: CGSize(width: 402, height: 874))
        var fired = 0
        scene.onFirstDrag = { fired += 1 }
        scene.drag(by: 3)
        scene.drag(by: -4)
        XCTAssertEqual(fired, 0, "a tap's jitter (7 points) is not a drag")
        scene.drag(by: 5)
        XCTAssertEqual(fired, 1, "12 points of travel is a drag")
        scene.drag(by: 40)
        XCTAssertEqual(fired, 1, "fires once")
    }

    func testFlagOffLeavesTheHintInactive() throws {
        try XCTSkipIf(ProcessInfo.processInfo.arguments.contains("-evolve_all"))
        Experiments.setAll(false)
        let store = ProgressStore(defaults: UserDefaults(suiteName: "draghint.test2")!, key: "draghint2")
        let session = GameSession(config: GameSession.config(level: 1, store: store, autoplay: false))
        XCTAssertFalse(session.dragHint.active)
        Experiments.set(.dragHint, true)
        defer { Experiments.setAll(false) }
        let on = GameSession(config: GameSession.config(level: 1, store: store, autoplay: false))
        XCTAssertTrue(on.dragHint.active)
        XCTAssertFalse(on.dragHint.dragged)
    }
}
