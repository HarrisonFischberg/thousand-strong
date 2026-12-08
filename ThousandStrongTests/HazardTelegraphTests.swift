import XCTest
@testable import ThousandStrong

final class HazardTelegraphTests: XCTestCase {
    private func t(side: CGFloat = 1, y: CGFloat = 200, squadX: CGFloat = 0.75, squadY: CGFloat = 130, look: CGFloat = 100) -> Bool {
        GameScene.isThreatened(side: side, y: y, squadX: squadX, squadY: squadY, lookAhead: look)
    }

    func testAheadInSquadLaneWithinLookAheadWarns() { XCTAssertTrue(t()) }
    func testBehindTheSquadDoesNot() { XCTAssertFalse(t(y: 120)) }
    func testTooFarAheadDoesNot() { XCTAssertFalse(t(y: 400)) }
    func testOtherLaneDoesNot() { XCTAssertFalse(t(side: -1, squadX: 0.75)) }
    func testSquadInLeftLaneWarnsLeftTile() { XCTAssertTrue(t(side: -1, squadX: -0.7)) }
    func testSquadSteeringAwayStopsTheWarning() {
        XCTAssertTrue(t(squadX: 0.7))
        XCTAssertFalse(t(squadX: 0.0))
    }
    func testFlagOffByDefault() { XCTAssertFalse(Experiments.isOn(.hazardTelegraph)) }
}
