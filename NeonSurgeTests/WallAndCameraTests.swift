import SceneKit
import XCTest
@testable import NeonSurge

/// The full-width wall (middle gate holds the horde), the HP display scale, and the 3D camera's
/// projection between lane space and the screen.
@MainActor
final class WallAndCameraTests: XCTestCase {
    private func scene(level n: Int, damage: Double = 1, reduceMotion: Bool = true) -> GameScene {
        let level = LevelData.level(n)
        let config = RunConfig(level: level, weapon: .blaster, fireRate: 1, damage: damage, startSquad: 5, unitHP: 1,
                               coinBonus: 1, powerDuration: 8, autoplay: false, reduceMotion: reduceMotion)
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
        // Squad low on the screen (no empty floor band under it), the wall a little above the
        // middle, the horizon (where tiles and the horde enter) at or just past the top edge.
        let squad = screen(0, s.squadY).y / h
        XCTAssertTrue((0.15...0.22).contains(squad), "squad sits at \(squad) of the screen height")
        XCTAssertTrue((0.5...0.62).contains(screen(0, s.wallY).y / h))
        XCTAssertTrue((0.95...1.1).contains(screen(0, s.p.horizonY + 20).y / h))
        // The deck about fills the screen at the squad, the wall sits inside the parapets, and
        // the bridge narrows strongly toward the top so the void shows either side of it.
        let near = screen(1, s.squadY).x - screen(-1, s.squadY).x
        let wall = screen(1, s.wallY).x - screen(-1, s.wallY).x
        let far = screen(1, s.p.horizonY + 20).x - screen(-1, s.p.horizonY + 20).x
        XCTAssertTrue((0.95...1.12).contains(near / w), "deck at the squad spans \(near / w) of the screen")
        XCTAssertTrue((0.72...0.88).contains(wall / w), "deck at the wall spans \(wall / w) of the screen")
        XCTAssertLessThan(far / near, 0.6)
    }

    /// Like clip3 the bridge stays centred wherever the squad goes: the camera drifts a little
    /// after it but never so far that a parapet leaves the screen at the wall line, and the
    /// whole squad stays on screen even at the bridge edge.
    func testBridgeStaysCentredAtEverySquadPosition() {
        let s = scene(level: 1)
        var t = 1.0
        s.update(t)
        guard let art = s.art as? Art3D, let world = art.world else { return XCTFail("not the 3D art") }
        let m = art.mapper, w: CGFloat = 402
        let outer = m.roadHalf + 1.4
        let wallZ = m.world(CGPoint(x: m.centerX, y: s.wallY)).z
        XCTAssertGreaterThan(world.maxCameraX, 0.2, "no room for the camera to follow at all")
        var slid: Float = 0
        for wx in stride(from: -GameScene.squadLimit, through: GameScene.squadLimit, by: 0.12) {
            s.squadX = wx
            t += 1.0 / 30
            s.update(t)
            slid = max(slid, abs(world.cameraRig.position.x))
            let left = art.projector.overlayPoint(SCNVector3(-outer, 1.5, wallZ))!.x
            let right = art.projector.overlayPoint(SCNVector3(outer, 1.5, wallZ))!.x
            XCTAssertGreaterThanOrEqual(left, 0, "left parapet off screen with the squad at \(wx)")
            XCTAssertLessThanOrEqual(right, w, "right parapet off screen with the squad at \(wx)")
            // The formation's outer soldiers (about two world units out) stay on screen.
            let sx = m.worldX(laneX: s.p.x(s.squadX, s.squadY))
            let edge = art.projector.overlayPoint(SCNVector3(sx + (sx < 0 ? -2 : 2), 1, 0))!.x
            XCTAssertTrue((0...w).contains(edge), "squad at \(wx) runs off screen (\(edge))")
        }
        XCTAssertEqual(slid, world.maxCameraX, accuracy: 0.01, "the camera never followed to its limit")
    }

    /// A simulated finger drags right, holds, drags back left and holds, a frame at a time,
    /// while the camera slides after the squad. Projected through the camera every frame, the
    /// squad stays under the finger throughout, and it stops within a few frames of the finger.
    func testDragTracksTheFingerOnScreen() {
        let s = scene(level: 1)
        var t = 1.0
        s.update(t)
        run(s, seconds: 0.5, from: &t)
        guard let art = s.art as? Art3D, let rig = art.world?.cameraRig else { return XCTFail("not the 3D art") }
        func squadOnScreen() -> CGFloat {
            art.projector.overlayPoint(art.mapper.world(CGPoint(x: s.p.x(s.squadX, s.squadY), y: s.squadY)))!.x
        }
        var finger = squadOnScreen()
        let moves = [CGFloat](repeating: 2, count: 40) + [CGFloat](repeating: 0, count: 45)
            + [CGFloat](repeating: -4, count: 30) + [CGFloat](repeating: 0, count: 45)
        var worst: CGFloat = 0
        var cameraTravel: Float = 0
        var still = 0
        var last = s.squadX
        for dx in moves {
            finger += dx
            let camBefore = rig.position.x
            if dx != 0 { s.drag(by: dx) }
            t += 1.0 / 60
            s.update(t)
            cameraTravel += abs(rig.position.x - camBefore)
            worst = max(worst, abs(squadOnScreen() - finger))
            still = dx == 0 ? still + 1 : 0
            if still > 3 { XCTAssertEqual(s.squadX, last, accuracy: 1e-4, "the squad kept sliding after the finger stopped") }
            last = s.squadX
        }
        XCTAssertLessThan(worst, 2, "the squad strayed \(worst) points from the finger")
        // The camera really was following (otherwise the check above proves less).
        XCTAssertGreaterThan(cameraTravel, 0.3)
        XCTAssertEqual(squadOnScreen(), finger, accuracy: 2)

        s.drag(by: 5000)
        XCTAssertEqual(s.squadX, GameScene.squadLimit, "the squad stays on the bridge")
        // At the edge the finger's overshoot is dropped: dragging back moves the squad at once.
        let edge = s.squadX
        s.drag(by: -10)
        XCTAssertLessThan(s.squadX, edge)
    }

    /// Screen shake must not move the squad: the drag solves against the steady camera, so the
    /// same drags with and without a shake leave the squad in the same place, frame for frame,
    /// during a drag, while the finger holds still, and after it lifts.
    func testShakeDuringDragDoesNotMoveTheSquad() {
        let calm = scene(level: 1, reduceMotion: false)
        let shaken = scene(level: 1, reduceMotion: false)
        var t = 1.0
        for s in [calm, shaken] { s.update(t) }
        let moves = [CGFloat](repeating: 3, count: 20) + [CGFloat](repeating: 0, count: 30) + [CGFloat](repeating: -5, count: 20)
            + [CGFloat](repeating: 0, count: 20)
        var shook: CGFloat = 0
        for (i, dx) in moves.enumerated() {
            t += 1.0 / 60
            for s in [calm, shaken] {
                if s === shaken, i % 5 == 0 { s.addShake(12) }
                if dx != 0 { s.drag(by: dx) }
                s.update(t)
            }
            shook = max(shook, abs(shaken.shakeOffset.x))
            XCTAssertEqual(calm.shakeOffset, .zero)
            XCTAssertEqual(shaken.squadX, calm.squadX, accuracy: 1e-3, "frame \(i): the shake moved the squad")
        }
        XCTAssertGreaterThan(shook, 2, "no shake was running")
        // Lift the finger mid-shake: the squad stays put.
        let held = shaken.squadX
        shaken.endDrag()
        XCTAssertNil(shaken.dragScreenX)
        for _ in 0..<20 { t += 1.0 / 60; shaken.addShake(12); shaken.update(t) }
        XCTAssertEqual(shaken.squadX, held, accuracy: 1e-6)
    }

    /// Rotation or Split View changes the viewport: the drag target (in old viewport points) is
    /// dropped, so the squad doesn't jump.
    func testResizeDropsTheDragTarget() {
        let s = scene(level: 1)
        var t = 1.0
        s.update(t)
        s.drag(by: 40)
        t += 1.0 / 60
        s.update(t)
        let x = s.squadX
        XCTAssertNotNil(s.dragScreenX)
        s.size = CGSize(width: 320, height: 700)
        XCTAssertNil(s.dragScreenX)
        for _ in 0..<5 { t += 1.0 / 60; s.update(t) }
        XCTAssertEqual(s.squadX, x, accuracy: 1e-6, "the squad jumped on resize")
    }

    // MARK: Gate shields what is behind it

    /// The boss waits behind the standing gate: its HP can't move until the squad has shot the
    /// gate down (bullets and volleys go to the gate), it doesn't attack over the gate either,
    /// minions spawn behind it and stay there, and once the gate is down the volleys reach the boss.
    func testBossBehindTheGateIsOutOfReachUntilItFalls() {
        for (n, damage) in [(5, 0.27), (10, 0.6)] {
            let level = LevelData.level(n)
            var config = RunConfig(level: level, weapon: .blaster, fireRate: 1, damage: damage, startSquad: 40, unitHP: 1,
                                   coinBonus: 1, powerDuration: 8, autoplay: false, reduceMotion: true)
            config.stress = true      // the squad can't die, so the fight after the gate always plays out
            let s = GameScene(config: config, art: Art3D(level: level))
            s.startHeadless(size: CGSize(width: 402, height: 874))
            var t = 1.0
            s.update(t)
            run(s, seconds: 0.5, from: &t)
            XCTAssertNotNil(s.standingWall(side: 0), "level \(n) has no middle gate")
            var bossSeenBehindGate = false
            var minionsSeen = false
            var aimedWithBossUp = false
            while t < 160, s.standingWall(side: 0) != nil {
                t += 1.0 / 30
                s.update(t)
                guard let hold = s.hordeHoldY else { continue }
                if let b = s.boss {
                    bossSeenBehindGate = bossSeenBehindGate || b.entered
                    XCTAssertEqual(b.hp, b.maxHP, "level \(n): the boss lost HP behind a standing gate")
                    XCTAssertTrue(b.beams.allSatisfy { $0.state == .off }, "level \(n): the boss attacked over the gate")
                    XCTAssertFalse(s.shots.active.contains { $0.isAlive }, "level \(n): the boss shot over the gate")
                    if b.entered, !s.aimBuffer.isEmpty {
                        aimedWithBossUp = true
                        // The boss's own spot never shows up among the volley targets.
                        XCTAssertFalse(s.aimBuffer.contains { abs($0.y - b.y) < 1 }, "level \(n): volleys aimed at the boss")
                    }
                }
                for e in s.enemies.active where e.isAlive {
                    if e.kind == .runner { minionsSeen = true }
                    XCTAssertGreaterThanOrEqual(e.y, hold - 0.5, "level \(n): a \(e.kind) got through the standing gate")
                }
                // Volleys aim at the gate (or anything in front of it), never past it.
                XCTAssertTrue(s.aimBuffer.allSatisfy { $0.y <= s.wallY + 0.5 }, "level \(n): volleys aimed past the gate")
            }
            XCTAssertTrue(bossSeenBehindGate, "level \(n): the boss never reached the gate before it fell")
            XCTAssertTrue(aimedWithBossUp, "level \(n): the squad never fired while the boss stood behind the gate")
            if n == 10 { XCTAssertTrue(minionsSeen, "level 10: the queen's minions never spawned") }
            XCTAssertNil(s.standingWall(side: 0), "level \(n): the squad never shot the gate down")
            guard let b = s.boss else {
                XCTFail("level \(n): the boss died behind the gate")
                continue
            }
            let end = t + 25
            while t < end, s.boss?.hp == b.maxHP { t += 1.0 / 30; s.update(t) }
            XCTAssertLessThan(s.boss?.hp ?? 0, b.maxHP, "level \(n): volleys never reached the boss once the gate fell")
        }
    }

    /// A runner between the wall line and the hold line, in the middle lane, is behind the gate:
    /// the volleys can't reach it, so it is held there too instead of walking through the gate.
    func testRunnerBehindTheGateIsHeldNotUntargetable() {
        let s = scene(level: 5, damage: 1e-6)
        var t = 1.0
        s.update(t)
        run(s, seconds: 0.5, from: &t)
        guard let hold = s.hordeHoldY else { return XCTFail("no middle gate") }
        XCTAssertGreaterThan(hold, s.wallY + 5)
        guard let e = s.spawnEnemy(kind: .runner, wx: 0.1, y: s.wallY + 4) else { return XCTFail("pool full") }
        XCTAssertTrue(s.isBehindGate(wx: e.wx, y: e.y))
        let squad = s.squadCount
        run(s, seconds: 3, from: &t)
        XCTAssertTrue(e.isAlive)
        XCTAssertGreaterThanOrEqual(e.y, s.wallY + 3.9, "the runner walked through the standing gate")
        XCTAssertEqual(s.squadCount, squad)
    }

    // MARK: Floating text

    /// Quick squad gains share one growing "+N" instead of stacking "+1 +1 +1" over the squad.
    func testRapidSquadGainsMergeIntoOneLabel() {
        let s = scene(level: 1)
        var t = 1.0
        s.update(t)
        run(s, seconds: 0.5, from: &t)
        s.changeSquad(by: 1, at: CGPoint(x: 200, y: s.squadY + 40))
        s.flushSquadText(force: true)
        guard let first = s.squadLabel, let visual = first.text.visual as? FloatText3D else { return XCTFail("no label") }
        for _ in 0..<3 {
            run(s, seconds: 0.2, from: &t)
            s.changeSquad(by: 1, at: CGPoint(x: 200, y: s.squadY + 40))
        }
        s.flushSquadText(force: true)
        // The very same label (not a pooled reuse) now reads the total.
        XCTAssertTrue(s.squadLabel?.text === first.text)
        XCTAssertEqual(first.text.serial, first.serial)
        XCTAssertTrue(first.text.isAlive)
        XCTAssertEqual(visual.label.attributedText?.string, "+4")
        XCTAssertEqual(s.squadLabelTotal, 4)
    }

    /// Coin tiles from different lanes never merge into one label, and the running total pops
    /// up beside the squad rather than over the tile column.
    func testCoinTextMergesOnlyWithinALane() {
        let s = scene(level: 1)
        var t = 1.0
        s.update(t)
        run(s, seconds: 0.5, from: &t)
        s.mergeCoinText(5, side: 1, at: CGPoint(x: 260, y: s.squadY + 50))
        let first = s.coinLabel?.text
        s.mergeCoinText(5, side: 1, at: CGPoint(x: 260, y: s.squadY + 50))
        XCTAssertTrue(s.coinLabel?.text === first)
        XCTAssertEqual(s.coinLabelTotal, 10)
        s.mergeCoinText(5, side: -1, at: CGPoint(x: 140, y: s.squadY + 50))
        XCTAssertFalse(s.coinLabel?.text === first, "coins from the other lane merged into this lane's label")
        XCTAssertEqual(s.coinLabelTotal, 5)
        // A shot coin tile shows its total beside the squad, not over the column.
        XCTAssertTrue(s.spawnSide(.coins(9), side: 1, y: s.wallY - 40))
        let tile = s.sideItems.active.last!
        s.collect(tile, byShooting: true)
        guard let label = s.coinLabel?.text else { return XCTFail("no coin label") }
        XCTAssertLessThan(label.node.position.y, s.squadY + 60)
    }

    /// Floating labels rise at the same on-screen speed wherever they spawned, so a nearer one
    /// can't catch up with a farther one (they rose in lane space before, which perspective
    /// turned into different screen speeds).
    func testFloatingLabelsRiseAtOneScreenSpeed() {
        let s = scene(level: 1)
        var t = 1.0
        s.update(t)
        guard let near = s.floatText("+1", at: CGPoint(x: 140, y: s.squadY + 40), tone: .squad, size: 22),
              let far = s.floatText("+2", at: CGPoint(x: 260, y: s.wallY + 120), tone: .squad, size: 22),
              let nv = near.visual as? FloatText3D, let fv = far.visual as? FloatText3D else { return XCTFail("no labels") }
        let n0 = nv.label.position.y, f0 = fv.label.position.y
        run(s, seconds: 0.5, from: &t)
        XCTAssertEqual(nv.label.position.y - n0, fv.label.position.y - f0, accuracy: 0.5)
        XCTAssertGreaterThan(nv.label.position.y - n0, 10)
    }

    /// A merged label that grows is laid out again, so it moves off a neighbour it now covers.
    func testGrowingLabelIsLaidOutAgain() {
        let s = scene(level: 1)
        s.update(1)
        guard let a = s.floatText("+1", at: CGPoint(x: 150, y: s.squadY + 200), tone: .squad, size: 22),
              let b = s.floatText("+3", at: CGPoint(x: 230, y: s.squadY + 200), tone: .reward, size: 18),
              let av = a.visual as? FloatText3D, let bv = b.visual as? FloatText3D else { return XCTFail("no labels") }
        XCTAssertFalse(av.label.frame.intersects(bv.label.frame), "labels overlapped when they popped up")
        a.visual.set(text: "+1234567", tone: .squad, size: 22)
        XCTAssertFalse(av.label.frame.intersects(bv.label.frame), "the grown label covers its neighbour")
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
