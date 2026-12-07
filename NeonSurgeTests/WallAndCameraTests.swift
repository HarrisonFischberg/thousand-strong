import SceneKit
import XCTest
@testable import NeonSurge

/// The full-width wall (middle gate holds the horde), the HP display scale, and the 3D camera's
/// projection between lane space and the screen.
@MainActor
final class WallAndCameraTests: XCTestCase {
    private func scene(level n: Int, damage: Double = 1) -> GameScene {
        let level = LevelData.level(n)
        let config = RunConfig(level: level, weapon: .blaster, fireRate: 1, damage: damage, startSquad: 5, unitHP: 1,
                               coinBonus: 1, powerDuration: 8, autoplay: false, reduceMotion: true)
        let s = GameScene(config: config, art: Art3D(level: level))
        s.startHeadless(size: CGSize(width: 402, height: 874))
        return s
    }

    private func run(_ s: GameScene, seconds: Double, from t: inout Double) {
        let end = t + seconds
        while t < end { t += 1.0 / 30; s.update(t) }
    }

    // MARK: Wall

    func testMiddleGateHoldsTheHordeUntilShotDown() {
        // Next to no damage, so the squad's volleys can't open the gate on their own.
        let s = scene(level: 5, damage: 1e-6)
        var t = 1.0
        s.update(t)
        run(s, seconds: 12, from: &t)
        guard let gate = s.standingWall(side: 0), let hold = s.hordeHoldY else { return XCTFail("no middle gate") }
        XCTAssertEqual(gate.maxHP, s.config.level.hordeWallHP)
        XCTAssertEqual(s.squadCount, 5, "the held horde reached the squad")
        XCTAssertEqual(s.hordeFrontY, hold, accuracy: 0.5, "the horde should wait right at the gate")
        let brutes = s.enemies.active.filter { $0.isAlive && $0.kind == .tank }
        XCTAssertFalse(brutes.isEmpty, "level 5 fields brutes with its horde")
        XCTAssertTrue(s.enemies.active.filter(\.isAlive).allSatisfy { $0.y >= hold - 0.5 }, "a brute walked through the gate")

        // Shoot it open from the middle lane: the horde advances.
        while s.standingWall(side: 0) != nil, let b = s.bullets.spawn() {
            b.x = s.p.x(0, s.wallY); b.y = s.wallY + 2; b.damage = gate.maxHP / 3; b.splash = 0
            XCTAssertTrue(s.hitGate(b, prevY: s.wallY - 10))
            b.isAlive = false
            s.bullets.compact()
        }
        XCTAssertNil(s.standingWall(side: 0))
        XCTAssertNil(s.hordeHoldY)
        let front = s.hordeFrontY
        run(s, seconds: 2, from: &t)
        XCTAssertLessThan(s.hordeFrontY, front - 10, "the horde did not advance once the gate fell")
        run(s, seconds: 12, from: &t)
        XCTAssertNil(s.standingWall(side: 0), "the middle gate is never rebuilt")
    }

    func testSideBulletsHitTheirPanelNotTheGate() {
        let s = scene(level: 1, damage: 1e-6)
        var t = 1.0
        s.update(t)
        run(s, seconds: 0.5, from: &t)
        guard let gate = s.standingWall(side: 0), let panel = s.standingWall(side: 1), let b = s.bullets.spawn() else {
            return XCTFail("wall missing")
        }
        let gateHP = gate.hp, panelHP = panel.hp
        b.x = s.p.x(0.75, s.wallY); b.y = s.wallY; b.damage = 1; b.splash = 0
        XCTAssertTrue(s.hitGate(b, prevY: s.wallY - 10))
        XCTAssertEqual(gate.hp, gateHP)
        XCTAssertEqual(panel.hp, panelHP - 1)
    }

    // MARK: Display scale

    func testDisplayScaleGivesFriendlyNumbers() {
        for level in LevelData.levels {
            XCTAssertEqual(level.displayHP(level.hordeWallHP), 240 + 5 * level.number, "level \(level.number) gate plate")
            XCTAssertEqual(level.displayHP(0), 0)
            XCTAssertEqual(level.displayHP(-3), 0)
            XCTAssertEqual(level.displayHP(1e-9), 1, "anything still standing shows at least 1")
            if level.isBossLevel {
                XCTAssertTrue((140...999).contains(level.displayHP(level.bossHP)), "level \(level.number) boss reads \(level.displayHP(level.bossHP))")
            }
            // One factor per level for every HP readout, so a bar and its number always agree.
            let half = level.displayHP(level.hordeWallHP / 2), full = level.displayHP(level.hordeWallHP)
            XCTAssertEqual(Double(half) / Double(full), 0.5, accuracy: 0.01)
        }
        XCTAssertTrue((200...300).contains(LevelData.level(1).displayHP(LevelData.level(1).hordeWallHP)))
    }

    // MARK: Camera

    func testProjectionRoundTripsThroughTheDeck() {
        let s = scene(level: 1)
        s.update(1)
        guard let art = s.art as? Art3D else { return XCTFail("not the 3D art") }
        let m = art.mapper
        for y in stride(from: s.squadY - 40, through: s.p.horizonY + 20, by: 60) {
            for wx in stride(from: -0.9, through: 0.9, by: 0.3) {
                let lane = CGPoint(x: s.p.x(wx, y), y: y)
                guard let screen = art.projector.overlayPoint(m.world(lane)),
                      let back = art.projector.worldPoint(overlay: screen) else { return XCTFail("projection failed at \(lane)") }
                let r = m.lane(back)
                XCTAssertEqual(r.x, lane.x, accuracy: 0.5, "x round trip at \(lane)")
                XCTAssertEqual(r.y, lane.y, accuracy: 0.5, "y round trip at \(lane)")
            }
        }
    }

    func testCameraFramesTheBridgeLikeTheReference() {
        let s = scene(level: 1)
        s.update(1)
        guard let art = s.art as? Art3D else { return XCTFail("not the 3D art") }
        let m = art.mapper, h: CGFloat = 874, w: CGFloat = 402
        func screen(_ wx: CGFloat, _ y: CGFloat) -> CGPoint { art.projector.overlayPoint(m.world(CGPoint(x: s.p.x(wx, y), y: y)))! }
        // Like clip3: squad a little under a third of the way up, the wall a little above the
        // middle, the horizon (where tiles and the horde enter) at the top edge.
        XCTAssertTrue((0.22...0.36).contains(screen(0, s.squadY).y / h))
        XCTAssertTrue((0.52...0.66).contains(screen(0, s.wallY).y / h))
        XCTAssertTrue((0.9...1.06).contains(screen(0, s.p.horizonY + 20).y / h))
        // The deck overfills the screen at the squad, spans it at the wall, and narrows toward
        // the top so the void shows either side of the far bridge.
        let near = screen(1, s.squadY).x - screen(-1, s.squadY).x
        let wall = screen(1, s.wallY).x - screen(-1, s.wallY).x
        let far = screen(1, s.p.horizonY + 20).x - screen(-1, s.p.horizonY + 20).x
        XCTAssertTrue((1.1...1.45).contains(near / w), "deck at the squad spans \(near / w) of the screen")
        XCTAssertTrue((0.92...1.15).contains(wall / w), "deck at the wall spans \(wall / w) of the screen")
        XCTAssertLessThan(far / w, 0.8)
        XCTAssertLessThan(far / near, 0.65)
    }

    /// A simulated finger drags right, holds, drags back left and holds, a frame at a time,
    /// while the camera eases after the squad. Projected through the camera every frame, the
    /// squad stays under the finger throughout: no 2x overshoot, no slide back afterwards.
    func testDragTracksTheFingerOnScreen() {
        let s = scene(level: 1)
        var t = 1.0
        s.update(t)
        run(s, seconds: 0.5, from: &t)
        guard let art = s.art as? Art3D, let rig = art.cameraNode?.parent else { return XCTFail("not the 3D art") }
        func squadOnScreen() -> CGFloat {
            art.projector.overlayPoint(art.mapper.world(CGPoint(x: s.p.x(s.squadX, s.squadY), y: s.squadY)))!.x
        }
        var finger = squadOnScreen()
        let moves = [CGFloat](repeating: 2, count: 40) + [CGFloat](repeating: 0, count: 45)
            + [CGFloat](repeating: -4, count: 30) + [CGFloat](repeating: 0, count: 45)
        var worst: CGFloat = 0
        var cameraTravel: Float = 0
        for dx in moves {
            finger += dx
            let camBefore = rig.position.x
            s.drag(by: dx)
            t += 1.0 / 60
            s.update(t)
            cameraTravel += abs(rig.position.x - camBefore)
            worst = max(worst, abs(squadOnScreen() - finger))
        }
        XCTAssertLessThan(worst, 2, "the squad strayed \(worst) points from the finger")
        // The camera really was following (otherwise the check above proves nothing).
        XCTAssertGreaterThan(cameraTravel, 3)
        XCTAssertEqual(squadOnScreen(), finger, accuracy: 2)

        s.drag(by: 5000)
        XCTAssertEqual(s.squadX, GameScene.squadLimit, "the squad stays on the bridge")
        // At the edge the finger's overshoot is dropped: dragging back moves the squad at once.
        let edge = s.squadX
        s.drag(by: -10)
        XCTAssertLessThan(s.squadX, edge)
    }

    // MARK: Gate shields what is behind it

    /// The boss waits behind the standing gate: its HP can't move until the squad has shot the
    /// gate down (bullets and volleys go to the gate), minions spawn behind it and stay there,
    /// and once the gate is down the volleys reach the boss.
    func testBossBehindTheGateIsOutOfReachUntilItFalls() {
        for (n, damage) in [(5, 0.27), (10, 0.6)] {
            let level = LevelData.level(n)
            var config = RunConfig(level: level, weapon: .blaster, fireRate: 1, damage: damage, startSquad: 40, unitHP: 1,
                                   coinBonus: 1, powerDuration: 8, autoplay: false, reduceMotion: true)
            config.stress = true      // the boss attacks over the gate; the squad must outlast it
            let s = GameScene(config: config, art: Art3D(level: level))
            s.startHeadless(size: CGSize(width: 402, height: 874))
            var t = 1.0
            s.update(t)
            run(s, seconds: 0.5, from: &t)
            XCTAssertNotNil(s.standingWall(side: 0), "level \(n) has no middle gate")
            var bossSeenBehindGate = false
            var minionsSeen = false
            while t < 160, s.standingWall(side: 0) != nil {
                t += 1.0 / 30
                s.update(t)
                guard let hold = s.hordeHoldY else { continue }
                if let b = s.boss {
                    bossSeenBehindGate = bossSeenBehindGate || b.entered
                    XCTAssertEqual(b.hp, b.maxHP, "level \(n): the boss lost HP behind a standing gate")
                }
                for e in s.enemies.active where e.isAlive {
                    if e.kind == .runner { minionsSeen = true }
                    XCTAssertGreaterThanOrEqual(e.y, hold - 0.5, "level \(n): a \(e.kind) got through the standing gate")
                }
                // Volleys aim at the gate (or anything in front of it), never past it.
                XCTAssertTrue(s.aimBuffer.allSatisfy { $0.y <= s.wallY + 0.5 }, "level \(n): volleys aimed past the gate")
            }
            XCTAssertTrue(bossSeenBehindGate, "level \(n): the boss never reached the gate before it fell")
            if n == 10 { XCTAssertTrue(minionsSeen, "level 10: the queen's minions never spawned") }
            XCTAssertNil(s.standingWall(side: 0), "level \(n): the squad never shot the gate down")
            guard let b = s.boss else { return XCTFail("level \(n): the boss died behind the gate") }
            let end = t + 25
            while t < end, s.boss?.hp == b.maxHP { t += 1.0 / 30; s.update(t) }
            XCTAssertLessThan(s.boss?.hp ?? 0, b.maxHP, "level \(n): volleys never reached the boss once the gate fell")
        }
    }

    // MARK: Floating text

    /// Quick squad gains share one growing "+N" instead of stacking "+1 +1 +1" over the squad.
    func testRapidSquadGainsMergeIntoOneLabel() {
        let s = scene(level: 1)
        var t = 1.0
        s.update(t)
        run(s, seconds: 0.5, from: &t)
        let before = s.texts.active.filter(\.isAlive).count
        for _ in 0..<4 {
            s.changeSquad(by: 1, at: CGPoint(x: 200, y: s.squadY + 40))
            run(s, seconds: 0.2, from: &t)
        }
        s.flushSquadText(force: true)
        XCTAssertEqual(s.texts.active.filter(\.isAlive).count - before, 1, "squad gains stacked separate labels")
        XCTAssertEqual(s.squadLabelTotal, 4)
    }

    // MARK: End of run

    /// Once the run is decided nothing changes the squad: no "-N" tile walked into and no boss
    /// shot still in flight during the victory delay can drop it (to 0, reporting a hollow win).
    func testSquadIsFrozenOnceVictoryIsDecided() {
        let s = scene(level: 5)
        var t = 1.0
        s.update(t)
        run(s, seconds: 0.5, from: &t)
        s.won = true
        s.finishAt = s.elapsed + 1.2
        let squad = s.squadCount
        XCTAssertTrue(s.spawnSide(.subtract(50), side: 1, y: s.squadY + 40))
        s.collect(s.sideItems.active.last!, byShooting: false)
        s.damageSquad(500, fromBoss: true)
        XCTAssertEqual(s.squadCount, squad)
    }
}
