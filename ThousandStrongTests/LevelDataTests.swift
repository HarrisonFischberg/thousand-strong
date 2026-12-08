import XCTest
@testable import ThousandStrong

final class LevelDataTests: XCTestCase {
    func testTwentyLevelsNumberedInOrder() {
        XCTAssertEqual(LevelData.levels.count, 20)
        XCTAssertEqual(LevelData.levels.map(\.number), Array(1...20))
    }

    func testBossesOnFiveTenFifteenTwenty() {
        let bossLevels = LevelData.levels.filter(\.isBossLevel).map(\.number)
        XCTAssertEqual(bossLevels, [5, 10, 15, 20])
        let kinds = LevelData.levels.compactMap(\.boss)
        XCTAssertEqual(Set(kinds).count, 4, "each boss level has a distinct boss")
        for level in LevelData.levels {
            XCTAssertEqual(level.bossHP > 0, level.isBossLevel, "level \(level.number) bossHP mismatch")
        }
    }

    func testDifficultyIsMonotonic() {
        for (a, b) in zip(LevelData.levels, LevelData.levels.dropFirst()) {
            XCTAssertLessThanOrEqual(a.enemyCount, b.enemyCount, "enemy count drops at level \(b.number)")
            XCTAssertLessThanOrEqual(a.enemyHP, b.enemyHP, "enemy HP drops at level \(b.number)")
            XCTAssertLessThanOrEqual(a.enemySpeed, b.enemySpeed, "speed drops at level \(b.number)")
            let threatA = Double(a.enemyCount) * a.enemyHP, threatB = Double(b.enemyCount) * b.enemyHP
            XCTAssertLessThan(threatA, threatB, "horde threat does not grow at level \(b.number)")
        }
        let bossHPs = LevelData.levels.filter(\.isBossLevel).map(\.bossHP)
        XCTAssertEqual(bossHPs, bossHPs.sorted())
    }

    func testLaneLayoutsAreSane() {
        for level in LevelData.levels {
            XCTAssertFalse(level.unitLane.isEmpty)
            XCTAssertFalse(level.powerLane.isEmpty)
            XCTAssertTrue(level.unitLane.allSatisfy(\.isUnitItem), "level \(level.number) unit lane has power items")
            XCTAssertTrue(level.powerLane.allSatisfy { !$0.isUnitItem }, "level \(level.number) power lane has unit items")
            XCTAssertFalse(level.swapTimes.isEmpty, "level \(level.number) has no lane swap")
            XCTAssertEqual(level.swapTimes, level.swapTimes.sorted())
            XCTAssertLessThan(level.swapTimes.last!, level.spawnDuration)
            // Blocks are pooled and only the stretch of road on screen holds live ones, so this only
            // keeps a level from marching on for minutes.
            XCTAssertLessThanOrEqual(level.enemyCount / HordeBlock.count, 160, "horde stays a manageable number of blocks")
        }
    }

    func testLaterLevelsVaryGateMath() {
        let late = LevelData.levels.suffix(10)
        XCTAssertTrue(late.contains { $0.unitLane.contains { if case .multiply = $0 { return true }; return false } })
        XCTAssertTrue(late.contains { $0.unitLane.contains(where: \.isHarmful) })
        XCTAssertFalse(LevelData.level(1).unitLane.contains(where: \.isHarmful), "level 1 has no traps")
    }

    func testTokenParsing() {
        XCTAssertEqual(SideItem(token: "+9"), .add(9))
        XCTAssertEqual(SideItem(token: "x2"), .multiply(2))
        XCTAssertEqual(SideItem(token: "-5"), .subtract(5))
        XCTAssertEqual(SideItem(token: "$40"), .coins(40))
        XCTAssertEqual(SideItem(token: "rocket"), .weapon(.rocket))
        XCTAssertEqual(SideItem(token: "shield"), .power(.shield))
        XCTAssertNil(SideItem(token: "bogus"))
        XCTAssertNil(SideItem(token: "#30"), "gates are not side items")
        XCTAssertGreaterThan(LevelData.level(1).gateHP, 0, "level 1 sets a gate HP")
    }

    func testTileRunsExpand() {
        XCTAssertEqual(LevelData.parse("+1*3 x2 $5"), [.add(1), .add(1), .add(1), .multiply(2), .coins(5)])
    }

    func testNeonFlagParsing() {
        XCTAssertTrue(LaunchOptions(arguments: ["app", "-neon"]).neon)
        XCTAssertFalse(LaunchOptions(arguments: ["app"]).neon)
    }

    func testLaunchOptionsParsing() {
        let o = LaunchOptions(arguments: ["app", "-autoplay", "-level", "5", "-unlockAll"])
        XCTAssertTrue(o.autoplay)
        XCTAssertTrue(o.unlockAll)
        XCTAssertEqual(o.level, 5)
        XCTAssertEqual(LaunchOptions(arguments: ["app", "-level", "99"]).level, 20)
        XCTAssertNil(LaunchOptions(arguments: ["app"]).level)
    }
}
