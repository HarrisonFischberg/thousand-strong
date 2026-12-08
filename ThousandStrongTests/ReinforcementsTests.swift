import XCTest
@testable import ThousandStrong

@MainActor
final class ReinforcementsTests: XCTestCase {
    override func setUp() { LossStreak.reset(); Experiments.setAll(false) }
    override func tearDown() { LossStreak.reset(); Experiments.setAll(false) }

    func testBonusStartsAtTheSecondLossAndGrowsOnce() {
        XCTAssertEqual(LossStreak.bonus(forLevel: 7), 0)
        LossStreak.record(level: 7, won: false)
        XCTAssertEqual(LossStreak.bonus(forLevel: 7), 0, "one loss is just a loss")
        LossStreak.record(level: 7, won: false)
        XCTAssertEqual(LossStreak.bonus(forLevel: 7), 3)
        LossStreak.record(level: 7, won: false)
        XCTAssertEqual(LossStreak.bonus(forLevel: 7), 6)
        LossStreak.record(level: 7, won: false)
        XCTAssertEqual(LossStreak.bonus(forLevel: 7), 6, "capped")
    }

    func testWinOrAnotherLevelResetsTheCount() {
        LossStreak.record(level: 7, won: false); LossStreak.record(level: 7, won: false)
        XCTAssertEqual(LossStreak.bonus(forLevel: 8), 0, "a different level gets nothing")
        LossStreak.record(level: 8, won: false)
        XCTAssertEqual(LossStreak.bonus(forLevel: 7), 0, "losing elsewhere restarts the streak")
        LossStreak.record(level: 7, won: false); LossStreak.record(level: 7, won: false)
        LossStreak.record(level: 7, won: true)
        XCTAssertEqual(LossStreak.bonus(forLevel: 7), 0)
    }

    func testConfigGetsTheBonusOnlyWithTheFlagOn() throws {
        try XCTSkipIf(ProcessInfo.processInfo.arguments.contains("-evolve_all"))
        let store = ProgressStore(defaults: UserDefaults(suiteName: "reinforce.test")!, key: "reinforce")
        let plain = GameSession.config(level: 7, store: store, autoplay: false)
        LossStreak.record(level: 7, won: false); LossStreak.record(level: 7, won: false)

        let off = GameSession.config(level: 7, store: store, autoplay: false)
        XCTAssertEqual(off.startSquad, plain.startSquad, "flag off: identical to base")
        XCTAssertEqual(off.reinforcements, 0)

        Experiments.set(.reinforcements, true)
        let on = GameSession.config(level: 7, store: store, autoplay: false)
        XCTAssertEqual(on.startSquad, plain.startSquad + 3)
        XCTAssertEqual(on.reinforcements, 3)
        XCTAssertEqual(GameSession.config(level: 8, store: store, autoplay: false).reinforcements, 0)
    }

    func testStartingAnotherLevelEndsTheStreak() throws {
        try XCTSkipIf(ProcessInfo.processInfo.arguments.contains("-evolve_all"))
        let store = ProgressStore(defaults: UserDefaults(suiteName: "reinforce.test3")!, key: "reinforce3")
        Experiments.set(.reinforcements, true)
        LossStreak.record(level: 7, won: false); LossStreak.record(level: 7, won: false)
        XCTAssertEqual(GameSession.config(level: 7, store: store, autoplay: false).reinforcements, 3)
        _ = GameSession.config(level: 6, store: store, autoplay: false)      // the player starts level 6 instead
        XCTAssertEqual(GameSession.config(level: 7, store: store, autoplay: false).reinforcements, 0)
    }
}
