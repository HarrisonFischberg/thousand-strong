import XCTest
@testable import ThousandStrong

/// `exp_air_strike`: one AIR STRIKE crate per level when the flag is on, none when it is off,
/// and the strike it calls kills through the splash path without taking more than 5% off a boss.
@MainActor
final class AirStrikeTests: XCTestCase {
    override func tearDown() { Experiments.setAll(false) }

    private func config(level: Int, airStrike: Bool, autoplay: Bool = false, damage: Double = 1,
                        reduceMotion: Bool = true) -> RunConfig {
        var c = RunConfig(level: LevelData.level(level), weapon: .blaster, fireRate: 1, damage: damage, startSquad: 20,
                          unitHP: 1, coinBonus: 1, powerDuration: 8, autoplay: autoplay, reduceMotion: reduceMotion)
        c.stress = true          // the squad can't die, so the strike always gets its turn
        c.airStrike = airStrike
        return c
    }

    private func start(_ config: RunConfig) -> (GameScene, Double) {
        let scene = GameScene(config: config, art: Art3D(level: config.level))
        scene.startHeadless(size: CGSize(width: 402, height: 874))
        scene.update(1)
        return (scene, 1)
    }

    private func step(_ scene: GameScene, _ t: inout Double, seconds: Double) {
        let end = t + seconds
        while t < end { t += 1.0 / 30; scene.update(t) }
    }

    private func strikes(in lane: [SideItem]) -> Int { lane.filter { $0 == .airStrike }.count }

    func testExactlyOneCratePerLevelWhenOnAndNoneWhenOff() {
        for level in LevelData.levels {
            XCTAssertEqual(strikes(in: level.powerLane), 0, "level strings never carry the crate")
            let off = GameScene.powerLane(for: level, airStrike: false)
            XCTAssertEqual(off, level.powerLane, "level \(level.number): flag off must leave the lane untouched")
            let on = GameScene.powerLane(for: level, airStrike: true)
            XCTAssertEqual(strikes(in: on), 1, "level \(level.number)")
            XCTAssertEqual(on.count, level.powerLane.count + 1)
            // Right after the lane's first power-up.
            let i = on.firstIndex(of: .airStrike)!
            guard case .power = on[i - 1] else { return XCTFail("level \(level.number): crate not after the first power-up") }
            XCTAssertFalse(on[..<(i - 1)].contains { if case .power = $0 { return true } else { return false } })
        }
    }

    func testFlagOffByDefaultAndSceneUsesTheLevelLane() throws {
        try XCTSkipIf(ProcessInfo.processInfo.arguments.contains("-evolve_all"))
        Experiments.setAll(false)
        let plain = BalanceSimTests.config(level: 3, upgrades: [0, 0, 0, 0, 0, 0], weapon: .blaster)
        XCTAssertFalse(plain.airStrike)
        let (scene, _) = start(plain)
        XCTAssertEqual(scene.powerLane, LevelData.level(3).powerLane)
        Experiments.set(.airStrike, true)
        XCTAssertTrue(BalanceSimTests.config(level: 3, upgrades: [0, 0, 0, 0, 0, 0], weapon: .blaster).airStrike)
    }

    func testCrateEntersTheLaneWhenOn() {
        let (scene, t0) = start(config(level: 3, airStrike: true))
        var t = t0
        var seen = false
        while t < 60, !seen {
            step(scene, &t, seconds: 0.5)
            seen = scene.sideItems.active.contains { $0.isAlive && $0.item == .airStrike }
        }
        XCTAssertTrue(seen, "the air strike crate never rolled into the power lane")
        let (plain, p0) = start(config(level: 3, airStrike: false))
        var u = p0
        while u < 60 {
            step(plain, &u, seconds: 0.5)
            XCTAssertFalse(plain.sideItems.active.contains { $0.isAlive && $0.item == .airStrike })
        }
    }

    func testStrikeKillsAboutATenthOfTheFiguresOnScreen() {
        let (scene, t0) = start(config(level: 3, airStrike: true))
        var t = t0
        step(scene, &t, seconds: 2)
        let onScreen = scene.figuresOnScreen
        XCTAssertGreaterThan(onScreen, 100)
        let killsBefore = scene.kills
        let coinsBefore = scene.coinsRaw
        scene.callAirStrike()
        XCTAssertEqual(scene.airStrike.called, 1)
        step(scene, &t, seconds: GameScene.airStrikeDuration + 0.1)
        XCTAssertNil(scene.airStrike.run, "the strike is over after its sweep")
        let k = scene.airStrike.kills
        XCTAssertGreaterThan(k, 0)
        XCTAssertGreaterThanOrEqual(Double(k), Double(onScreen) * 0.05, "strike killed \(k) of \(onScreen)")
        XCTAssertLessThanOrEqual(Double(k), Double(onScreen) * 0.15 + 12, "strike killed \(k) of \(onScreen)")
        // Counted like any other kill: the run's kill total and coins include them.
        XCTAssertGreaterThanOrEqual(scene.kills - killsBefore, k)
        XCTAssertGreaterThan(scene.coinsRaw, coinsBefore)
        print("AIRSTRIKE kills \(k) of \(onScreen) on screen")
    }

    func testStrikeHitsBehindTheStandingGate() {
        let (scene, t0) = start(config(level: 3, airStrike: true, damage: 0))
        var t = t0
        step(scene, &t, seconds: 1)
        XCTAssertNotNil(scene.standingWall(side: 0), "level 3 opens with the middle gate up")
        scene.callAirStrike()
        step(scene, &t, seconds: GameScene.airStrikeDuration + 0.1)
        XCTAssertGreaterThan(scene.airStrike.kills, 0)
        XCTAssertNotNil(scene.standingWall(side: 0), "the strike does not touch the gate")
    }

    func testBossDamageIsCappedAtFivePercent() throws {
        // Zero squad damage, so only the strike hurts the boss.
        let (scene, t0) = start(config(level: 5, airStrike: true, damage: 0))
        var t = t0
        while scene.boss == nil, t < 120 { step(scene, &t, seconds: 0.5) }
        let boss = try XCTUnwrap(scene.boss)
        let before = boss.hp
        scene.callAirStrike()
        step(scene, &t, seconds: GameScene.airStrikeDuration + 0.1)
        let taken = before - boss.hp
        XCTAssertGreaterThan(taken, 0, "the strike reaches the boss")
        XCTAssertLessThanOrEqual(taken, boss.maxHP * GameScene.airStrikeBossCap + 1e-9)
        XCTAssertEqual(scene.airStrike.bossDamage, taken, accuracy: 1e-9)
    }

    func testNoCameraShakeUnderReduceMotion() {
        let (scene, t0) = start(config(level: 3, airStrike: true, reduceMotion: true))
        var t = t0
        step(scene, &t, seconds: 2)
        scene.callAirStrike()
        for _ in 0..<40 { t += 1.0 / 30; scene.update(t); XCTAssertEqual(scene.shake, 0) }
        let (moving, m0) = start(config(level: 3, airStrike: true, reduceMotion: false))
        var u = m0
        step(moving, &u, seconds: 2)
        moving.callAirStrike()
        XCTAssertGreaterThan(moving.shake, 0)
    }

    func testAnnouncementText() {
        XCTAssertEqual(GameScene.airStrikeAnnouncement, "Air strike")
    }
}
