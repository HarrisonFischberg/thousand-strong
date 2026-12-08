import XCTest
@testable import ThousandStrong

final class LevelDataTests: XCTestCase {
    func testHundredLevelsNumberedInOrder() {
        XCTAssertEqual(LevelData.count, 100)
        XCTAssertEqual(LevelData.levels.count, 100)
        XCTAssertEqual(LevelData.levels.map(\.number), Array(1...100))
    }

    func testBossOnEveryFifthLevel() {
        let bossLevels = LevelData.levels.filter(\.isBossLevel).map(\.number)
        XCTAssertEqual(bossLevels, Array(stride(from: 5, through: 100, by: 5)))
        let kinds = LevelData.levels.compactMap(\.boss)
        XCTAssertEqual(Set(kinds.prefix(4)).count, 4, "the first four boss levels each have a distinct boss")
        XCTAssertEqual(kinds, kinds.indices.map { BossKind(rawValue: $0 % 4)! }, "bosses cycle in the hand-made order")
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
        XCTAssertEqual(LaunchOptions(arguments: ["app", "-level", "99"]).level, 99)
        XCTAssertEqual(LaunchOptions(arguments: ["app", "-level", "150"]).level, LevelData.count)
        XCTAssertNil(LaunchOptions(arguments: ["app"]).level)
    }

    // MARK: Levels 1-20 are frozen

    /// The hand-made table, copied verbatim. Any change to levels 1-20 fails here.
    private static let handmadeSnapshot: [(Int, Int, Double, Double, Double, Int, BossKind?, Double, [Double], String, String)] = [
        (1, 5040, 0.25, 52, 30, 0, nil, 0, [11], "+1*14 +3 +1*10 +5 +1*8", "#45 $9*4 rapid $9*3 $99 overcharge"),
        (2, 6000, 0.26, 54, 32, 14, nil, 0, [13], "+1*14 +5 +1*12 +3 +1*10", "#68 $9*4 spread $9*3 pulse $99"),
        (3, 6960, 0.27, 56, 34, 12, nil, 0, [10, 24], "+1*12 x2 +1*12 +5 +1*10", "#90 $9*3 rapid $9*3 shield $99 rocket"),
        (4, 7800, 0.275, 58, 36, 10, nil, 0, [12, 26], "+1*12 -5 +1*10 x2 +1*10", "#120 $9*4 overcharge arc $9*3 $99 spread"),
        (5, 7800, 0.5, 60, 32, 9, .prismWarden, 4500, [14], "+1*12 +5 x2 +1*12 +3 +1*8", "#150 $9*3 rapid rocket $9*3 shield $99 overcharge"),
        (6, 9120, 0.52, 62, 38, 9, nil, 0, [10, 22, 32], "+1*10 -8 +1*10 x2 +1*10 +5", "#195 $9*4 spread pulse $9*3 $99 overcharge"),
        (7, 10080, 0.54, 64, 40, 8, nil, 0, [12, 28], "+1*10 x2 -10 +1*12 x2 +1*8", "#240 $9*3 rapid arc $9*3 shield $99"),
        (8, 11040, 0.55, 66, 42, 8, nil, 0, [9, 20, 33], "+1*10 -12 x2 +1*10 -8 +1*10", "#285 $9*3 overcharge rocket $9*3 $99 spread"),
        (9, 12000, 0.56, 68, 44, 7, nil, 0, [11, 24, 36], "+1*10 x2 -15 +1*10 x2 +1*8", "#330 $9*3 rapid shield $9*3 pulse $99 overcharge"),
        (10, 12000, 0.57, 70, 40, 7, .hiveMother, 12000, [10, 22], "+1*10 x2 +1*8 -15 x2 +1*10", "#375 $9*3 rapid rocket $9*3 overcharge shield $99"),
        (11, 13200, 0.58, 72, 46, 7, nil, 0, [8, 18, 30, 40], "+1*10 -20 x2 +1*10 -12 x2 +1*6", "#435 $9*3 spread arc $9*3 $99 overcharge rapid"),
        (12, 14160, 0.59, 74, 48, 6, nil, 0, [10, 22, 34], "+1*10 x2 -20 +1*10 x2 -15 +1*8", "#495 $9*3 rapid rocket $9*3 shield $99 overcharge"),
        (13, 15120, 0.6, 76, 50, 6, nil, 0, [9, 19, 29, 41], "x2 +1*10 -25 x2 +1*10 -20 x2", "#555 $9*3 overcharge pulse $9*3 spread $99 rapid"),
        (14, 16080, 0.6, 78, 52, 6, nil, 0, [12, 24, 38], "+1*10 x2 -25 +5*3 -30 x2 +1*8", "#615 $9*3 rapid arc $9*3 shield $99 overcharge"),
        (15, 16080, 0.605, 80, 48, 5, .lancerArray, 15000, [10, 22, 34], "+1*10 x2 -25 x2 +1*10 -30 x2", "#675 $9*3 rapid rocket $9*3 overcharge shield $99 spread"),
        (16, 17400, 0.61, 82, 54, 5, nil, 0, [8, 18, 28, 40, 48], "x2 -30 +1*12 x2 -35 +5*3", "#750 $9*3 overcharge arc $9*3 rapid $99 shield"),
        (17, 18360, 0.612, 84, 56, 5, nil, 0, [10, 21, 33, 45], "+1*12 x2 -25 x2 +1*10 -30 x2", "#825 $9*3 rapid pulse $9*3 overcharge $99 spread"),
        (18, 19320, 0.614, 86, 58, 5, nil, 0, [9, 19, 30, 41, 51], "x2 -40 +5*3 x2 -45 +1*10 x2", "#900 $9*3 overcharge rocket $9*3 shield $99 rapid"),
        (19, 20400, 0.615, 88, 60, 4, nil, 0, [8, 17, 27, 38, 49], "x2 -45 x2 +5*3 -50 x2 +1*10", "#975 $9*3 rapid arc $9*3 overcharge $99 shield spread"),
        (20, 20400, 1.4, 90, 56, 4, .nullCore, 21000, [8, 18, 28, 38, 48], "x2 +5*3 -50 x2 -55 +5*3 x2", "#1050 $9*3 rapid rocket $9*3 overcharge shield $99 arc spread"),
    ]

    func testHandmadeLevelsAreUnchanged() {
        XCTAssertEqual(LevelData.handmadeCount, 20)
        XCTAssertEqual(Self.handmadeSnapshot.count, 20)
        for (row, def) in zip(Self.handmadeSnapshot, LevelData.levels.prefix(20)) {
            let (n, count, hp, speed, duration, tankEvery, boss, bossHP, swaps, unit, power) = row
            let tokens = power.split(separator: " ")
            let gate = Int(tokens.first { $0.hasPrefix("#") }!.dropFirst())!
            let lane = tokens.filter { !$0.hasPrefix("#") }.joined(separator: " ")
            XCTAssertEqual(def.number, n)
            XCTAssertEqual(def.enemyCount, count, "level \(n)")
            XCTAssertEqual(def.enemyHP, hp, "level \(n)")
            XCTAssertEqual(def.enemySpeed, speed, "level \(n)")
            XCTAssertEqual(def.spawnDuration, duration, "level \(n)")
            XCTAssertEqual(def.tankEvery, tankEvery, "level \(n)")
            XCTAssertEqual(def.boss, boss, "level \(n)")
            XCTAssertEqual(def.bossHP, bossHP, "level \(n)")
            XCTAssertEqual(def.swapTimes, swaps, "level \(n)")
            XCTAssertEqual(def.unitLane, LevelData.parse(unit), "level \(n)")
            XCTAssertEqual(def.powerLane, LevelData.parse(lane), "level \(n)")
            XCTAssertEqual(def.gateHP, gate, "level \(n)")
        }
    }

    // MARK: Generated levels 21-100

    func testGeneratorIsDeterministic() {
        for n in 21...100 {
            let a = LevelData.generated(n), b = LevelData.level(n)
            XCTAssertEqual(a.enemyCount, b.enemyCount)
            XCTAssertEqual(a.enemyHP, b.enemyHP)
            XCTAssertEqual(a.enemySpeed, b.enemySpeed)
            XCTAssertEqual(a.swapTimes, b.swapTimes)
            XCTAssertEqual(a.unitLane, b.unitLane, "level \(n)")
            XCTAssertEqual(a.powerLane, b.powerLane, "level \(n)")
            XCTAssertEqual(a.gateHP, b.gateHP)
        }
    }

    func testGeneratedLevelsStayInBounds() {
        for level in LevelData.levels.dropFirst(20) {
            let n = level.number
            XCTAssertLessThanOrEqual(level.spawnDuration, 70, "level \(n)")
            XCTAssertLessThanOrEqual(level.enemySpeed, LevelData.maxEnemySpeed, "level \(n)")
            XCTAssertTrue((3...6).contains(level.swapTimes.count), "level \(n) has \(level.swapTimes.count) swaps")
            XCTAssertGreaterThan(level.swapTimes.first!, 0)
            XCTAssertEqual(Set(level.swapTimes).count, level.swapTimes.count, "level \(n) swaps twice at once")
            XCTAssertGreaterThan(level.tankEvery, 0, "level \(n)")
            XCTAssertFalse(level.unitLane.first!.isHarmful, "level \(n) opens on a minus tile")
            XCTAssertTrue(level.powerLane.contains(.coins(99)), "level \(n) has no $99")
        }
        // The count caps at 160 blocks and HP carries the ramp from there.
        XCTAssertEqual(LevelData.level(100).enemyCount, LevelData.maxHordeBlocks * HordeBlock.count)
        XCTAssertGreaterThan(LevelData.level(100).enemyHP, LevelData.level(40).enemyHP)
    }

    func testGeneratedLanesVary() {
        let late = LevelData.levels.dropFirst(20)
        let unitLanes = Set(late.map { $0.unitLane.map(\.label).joined(separator: " ") })
        XCTAssertGreaterThan(unitLanes.count, 70, "unit lanes look copy-pasted")
        let powerLanes = Set(late.map { "\($0.powerLane)" })
        XCTAssertGreaterThan(powerLanes.count, 70, "power lanes look copy-pasted")
        // Every power token and every weapon barrel shows up, and minus tiles grow with the level.
        for token in ["rapid", "overcharge", "spread", "shield", "arc", "rocket", "pulse"] {
            let item = SideItem(token: token)!
            XCTAssertTrue(late.contains { $0.powerLane.contains(item) }, "\(token) never appears")
        }
        func meanMinus(_ levels: ClosedRange<Int>) -> Double {
            let all = levels.flatMap { LevelData.level($0).unitLane.compactMap { if case .subtract(let k) = $0 { return k } else { return nil } } }
            return Double(all.reduce(0, +)) / Double(max(all.count, 1))
        }
        XCTAssertGreaterThan(meanMinus(91...100), 1.5 * meanMinus(21...30), "minus tiles grow with the level")
        XCTAssertTrue(late.allSatisfy { !$0.unitLane.prefix(2).contains(where: \.isHarmful) }, "levels open on safe tiles")
        XCTAssertTrue(late.allSatisfy { l in l.unitLane.filter { $0 == .multiply(2) }.count >= 2 }, "every level has x2 tiles")
        XCTAssertTrue(late.contains { $0.unitLane.contains(.add(9)) } && late.contains { $0.unitLane.contains(.add(5)) })
    }
}
