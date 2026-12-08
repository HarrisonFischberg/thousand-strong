import XCTest
@testable import ThousandStrong

final class UpgradeGoalTests: XCTestCase {
    func testPicksCheapestNextLevel() throws {
        // At level 0 everywhere, Power-Up Time (35) is the cheapest.
        let g = try XCTUnwrap(UpgradeGoal.next(coins: 10, level: { _ in 0 }))
        XCTAssertEqual(g.kind, .powerDuration)
        XCTAssertEqual(g.cost, 35)
        XCTAssertEqual(g.toLevel, 1)
        XCTAssertEqual(g.remaining, 25)
        XCTAssertFalse(g.affordable)
        XCTAssertEqual(g.line, "Power-Up Time 1: 25 coins to go")
    }

    func testAffordable() throws {
        let g = try XCTUnwrap(UpgradeGoal.next(coins: 500, level: { _ in 0 }))
        XCTAssertTrue(g.affordable)
        XCTAssertEqual(g.remaining, 0)
        XCTAssertEqual(g.fraction, 1)
        XCTAssertTrue(g.line.hasPrefix("Ready: Power-Up Time 1"))
    }

    func testTieBreaksByEnumOrder() throws {
        // fireRate and damage both cost 40 at level 0; fireRate is first in enum order.
        let g = try XCTUnwrap(UpgradeGoal.next(coins: 0, level: { $0 == .powerDuration || $0 == .startSquad || $0 == .unitHP || $0 == .coinBonus ? UpgradeKind.maxLevel : 0 }))
        XCTAssertEqual(g.kind, .fireRate)
    }

    func testAllMaxedIsNil() {
        XCTAssertNil(UpgradeGoal.next(coins: 9999, level: { _ in UpgradeKind.maxLevel }))
    }

    func testFlagOffByDefault() {
        XCTAssertFalse(Experiments.isOn(.nextGoal))
    }
}
