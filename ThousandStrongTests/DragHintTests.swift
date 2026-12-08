import XCTest
@testable import ThousandStrong

@MainActor
final class DragHintTests: XCTestCase {
    func testOnlyEarlyLevelsAndNotOnAutoplay() {
        XCTAssertTrue(DragHintModel.shouldShow(level: 1, autoplay: false))
        XCTAssertTrue(DragHintModel.shouldShow(level: 2, autoplay: false))
        XCTAssertFalse(DragHintModel.shouldShow(level: 3, autoplay: false))
        XCTAssertFalse(DragHintModel.shouldShow(level: 1, autoplay: true), "autoplay steers itself")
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

    func testASessionOnLevelOneStartsWithTheHintActiveAndLaterLevelsDoNot() {
        let store = ProgressStore(defaults: UserDefaults(suiteName: "draghint.test2")!, key: "draghint2")
        let one = GameSession(config: GameSession.config(level: 1, store: store, autoplay: false))
        XCTAssertTrue(one.dragHint.active)
        XCTAssertFalse(one.dragHint.dragged)
        let five = GameSession(config: GameSession.config(level: 5, store: store, autoplay: false))
        XCTAssertFalse(five.dragHint.active)
    }
}
