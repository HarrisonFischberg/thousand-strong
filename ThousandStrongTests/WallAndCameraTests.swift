import SceneKit
import SpriteKit
import XCTest
@testable import ThousandStrong

/// The full-width wall (middle gate holds the horde), the HP display scale, and the 3D camera's
/// projection between lane space and the screen.
@MainActor
final class WallAndCameraTests: XCTestCase {
    private func scene(level n: Int, damage: Double = 1, reduceMotion: Bool = true, squad: Int = 5,
                       size: CGSize = CGSize(width: 402, height: 874)) -> GameScene {
        let level = LevelData.level(n)
        let config = RunConfig(level: level, weapon: .blaster, fireRate: 1, damage: damage, startSquad: squad, unitHP: 1,
                               coinBonus: 1, powerDuration: 8, autoplay: false, reduceMotion: reduceMotion)
        let s = GameScene(config: config, art: Art3D(level: level))
        s.startHeadless(size: size)
        return s
    }

    /// Every supported iPhone screen (points): SE, 16/17, 16/17 Pro, Plus, Pro Max.
    static let screens = [CGSize(width: 375, height: 667), CGSize(width: 393, height: 852), CGSize(width: 402, height: 874),
                          CGSize(width: 428, height: 926), CGSize(width: 430, height: 932), CGSize(width: 440, height: 956)]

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
        for size in Self.screens {
            let s = scene(level: 1, size: size)
            s.update(1)
            guard let art = s.art as? Art3D else { return XCTFail("not the 3D art") }
            let m = art.mapper, h = size.height, w = size.width
            let tag = "\(Int(w))x\(Int(h))"
            func screen(_ wx: CGFloat, _ y: CGFloat) -> CGPoint { art.projector.overlayPoint(m.world(CGPoint(x: s.p.x(wx, y), y: y)))! }
            // Squad low on the screen (no empty floor band under it), the wall a little above the
            // middle, the horizon (where tiles and the horde enter) at or just past the top edge.
            let squad = screen(0, s.squadY).y / h
            XCTAssertTrue((0.15...0.20).contains(squad), "\(tag): squad sits at \(squad) of the screen height")
            XCTAssertTrue((0.5...0.62).contains(screen(0, s.wallY).y / h), "\(tag): wall at \(screen(0, s.wallY).y / h)")
            XCTAssertTrue((0.95...1.1).contains(screen(0, s.p.horizonY + 20).y / h), "\(tag): horizon at \(screen(0, s.p.horizonY + 20).y / h)")
            // The deck about fills the screen at the squad, the wall sits inside the parapets, and
            // the bridge narrows strongly toward the top so the void shows either side of it. The
            // stubby SE screen keeps the heights above, so it shows more void at the sides.
            let stubby = w / h > 0.47
            let near = screen(1, s.squadY).x - screen(-1, s.squadY).x
            let wall = screen(1, s.wallY).x - screen(-1, s.wallY).x
            let far = screen(1, s.p.horizonY + 20).x - screen(-1, s.p.horizonY + 20).x
            XCTAssertTrue(((stubby ? 0.8 : 0.95)...1.12).contains(near / w), "\(tag): deck at the squad spans \(near / w) of the screen")
            XCTAssertTrue(((stubby ? 0.6 : 0.72)...0.88).contains(wall / w), "\(tag): deck at the wall spans \(wall / w) of the screen")
            XCTAssertLessThan(far / near, 0.6, tag)
        }
    }

    /// Like clip3 the bridge stays centred wherever the squad goes: on every phone, with a
    /// full-size squad dragged to either edge, the camera drifts a little after it but never so
    /// far that a parapet leaves the screen at the wall line, and every rendered soldier stays
    /// on screen (head and feet).
    func testBridgeStaysCentredAtEverySquadPosition() {
        for size in Self.screens {
            let s = scene(level: 1, squad: 150, size: size)
            let tag = "\(Int(size.width))x\(Int(size.height))"
            var t = 1.0
            s.update(t)
            guard let art = s.art as? Art3D, let world = art.world else { return XCTFail("not the 3D art") }
            let m = art.mapper, w = size.width
            let outer = m.roadHalf + 1.4
            let wallZ = m.world(CGPoint(x: m.centerX, y: s.wallY)).z
            XCTAssertGreaterThan(world.maxCameraX, 0.2, "\(tag): no room for the camera to follow at all")
            for dir: CGFloat in [1, -1] {
                s.drag(by: dir * 5000)
                // Let the soldiers run out to their slots.
                for _ in 0..<45 { t += 1.0 / 30; s.update(t) }
                XCTAssertEqual(s.renderedUnits, GameScene.renderCap, "\(tag): the squad shrank")
                XCTAssertEqual(abs(s.squadX), s.squadLimit, accuracy: 1e-3, "\(tag): the drag did not reach the edge")
                let follow = min(abs(m.worldX(laneX: s.p.x(s.squadX, s.squadY))) * World3D.cameraFollow, world.maxCameraX)
                XCTAssertEqual(abs(world.cameraRig.position.x), follow, accuracy: 0.01, "\(tag): the camera did not follow the squad")
                let left = art.projector.overlayPoint(SCNVector3(-outer, 1.5, wallZ))!.x
                let right = art.projector.overlayPoint(SCNVector3(outer, 1.5, wallZ))!.x
                XCTAssertGreaterThanOrEqual(left, 0, "\(tag): left parapet off screen with the squad at \(s.squadX)")
                XCTAssertLessThanOrEqual(right, w, "\(tag): right parapet off screen with the squad at \(s.squadX)")
                var outermost: CGFloat = dir > 0 ? 0 : w
                for n in s.unitNodes where !n.isHidden {
                    for height: Float in [0, 1.6] {
                        let x = art.projector.overlayPoint(m.world(n.position, height: height))!.x
                        XCTAssertTrue((0...w).contains(x), "\(tag): a soldier at \(n.position) is off screen (\(x))")
                        outermost = dir > 0 ? max(outermost, x) : min(outermost, x)
                    }
                }
                // The check above saw the formation's real edge, out toward the parapet.
                XCTAssertGreaterThan(dir > 0 ? outermost : w - outermost, w * 0.8, "\(tag): the formation never reached the edge")
                s.endDrag()
            }
        }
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
        XCTAssertEqual(s.squadX, s.squadLimit, "the squad stays on the bridge")
        // At the edge the finger's overshoot is dropped: dragging back moves the squad at once.
        let edge = s.squadX
        s.drag(by: -10)
        XCTAssertLessThan(s.squadX, edge)
    }

    /// A squad that grows a new ring at the bridge edge slides inward over a fraction of a
    /// second instead of snapping in one frame.
    func testSquadEasesInwardWhenItGrowsAtTheEdge() {
        let s = scene(level: 1, squad: 6)
        var t = 1.0
        s.update(t)
        run(s, seconds: 0.5, from: &t)
        s.drag(by: 5000)
        run(s, seconds: 0.2, from: &t)
        s.dragScreenX = nil
        let edge = s.squadX
        XCTAssertEqual(edge, s.squadLimit, accuracy: 1e-6)
        s.squadCount = 61
        let target = s.squadLimit
        XCTAssertLessThan(target, edge - 0.05, "growing a ring didn't pull the limit in")
        var biggestStep = 0.0 as CGFloat
        var last = s.squadX
        for _ in 0..<Int((edge - target) / GameScene.squadLimitEase * 60) + 3 {
            t += 1.0 / 60
            s.update(t)
            biggestStep = max(biggestStep, abs(s.squadX - last))
            last = s.squadX
        }
        XCTAssertLessThan(biggestStep, (edge - target) / 3, "the squad snapped in")
        XCTAssertEqual(s.squadX, target, accuracy: 1e-6)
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
    /// gate down (bullets and volleys go to the gate), minions spawn behind it and stay there,
    /// and once the gate is down the volleys reach the boss. (That a stalling squad is attacked
    /// after the grace is `testSquadParkedInASideLaneTakesBossDamageAfterTheGrace`.)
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
                    aimedWithBossUp = aimedWithBossUp || (b.entered && !s.aimBuffer.isEmpty)
                }
                for e in s.enemies.active where e.isAlive {
                    if e.kind == .runner { minionsSeen = true }
                    XCTAssertGreaterThanOrEqual(e.y, hold - 0.5, "level \(n): a \(e.kind) got through the standing gate")
                }
                // Volleys aim at the gate (or anything in front of it), never past it (the boss
                // stands behind the hold line, so this also keeps them off the boss).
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

    /// A squad that keeps shooting the middle gate is not stalling: until the hard cap
    /// (`bossGateHardCap` s behind the gate) the boss never attacks over it, however long the gate
    /// takes to fall. The squad is mortal (no stress), so a boss that did attack would show up as
    /// shots, beams or lost soldiers.
    func testSquadShootingTheGateIsNeverAttackedOverIt() {
        for n in [5, 10] {
            let level = LevelData.level(n)
            // Strong enough to keep at least three times the fire threshold on it every window
            // (the gate is topped up so it outlasts the cap).
            let config = RunConfig(level: level, weapon: .blaster, fireRate: 1, damage: Self.slowGateDamage[n] ?? 1, startSquad: 40, unitHP: 1,
                                   coinBonus: 1, powerDuration: 8, autoplay: false, reduceMotion: true)
            let s = GameScene(config: config, art: Art3D(level: level))
            s.startHeadless(size: CGSize(width: 402, height: 874))
            var t = 1.0
            s.update(t)
            run(s, seconds: 0.5, from: &t)
            var minShare = Double.infinity
            var checked = 0.0
            while t < 120, let gate = s.standingWall(side: 0) {
                gate.hp = gate.maxHP    // topped up so the gate outlasts the cap, however hard it is shot
                t += 1.0 / 30
                s.update(t)
                guard let b = s.boss, b.entered, b.gateTime < GameScene.bossGateHardCap - 0.2 else { continue }
                let attacking = b.beams.contains { $0.state != .off } || s.shots.active.contains { $0.isAlive }
                XCTAssertFalse(attacking, "level \(n): the boss attacked over the gate while the squad shot it")
                XCTAssertEqual(s.lastBossHitFX, 0, "level \(n): the boss hurt a squad that was shooting the gate")
                XCTAssertEqual(s.squadCount, 40, "level \(n): the squad lost soldiers while it shot the gate")
                if b.gateTime > 3 {
                    minShare = min(minShare, gate.damage(inLast: GameScene.bossGateFireWindow, now: s.elapsed) / gate.maxHP)
                    checked = b.gateTime
                }
            }
            XCTAssertGreaterThan(checked, GameScene.bossGateHardCap - 2, "level \(n): never saw the boss stand behind the gate up to the cap")
            XCTAssertGreaterThanOrEqual(minShare, 3 * GameScene.bossGateFireShare, "level \(n): the squad wasn't well above the fire threshold")
        }
    }

    /// Damage that keeps a 40-soldier squad on the gate for a good while while putting at least
    /// 3% of it under fire each window.
    private static let slowGateDamage: [Int: Double] = [5: 0.4, 10: 1.0]

    /// A big squad parked in a side lane only grazes the middle gate. Within a bounded time that
    /// either counts as really attacking it (the gate falls) or as stalling (the boss attacks
    /// over it); it can't keep the boss passive past the hard cap (plus a little slack). (At full damage a 300-soldier squad
    /// breaks the gate in about 6 s on every build, so this runs at a fiftieth of that: weak
    /// enough to be a graze, strong enough to land a hit every window, which is what held the
    /// boss on 408d795.)
    func testBigSideLaneSquadEitherBreaksTheGateOrGetsAttacked() {
        let level = LevelData.level(10)
        let config = RunConfig(level: level, weapon: .blaster, fireRate: 1, damage: 0.02, startSquad: 300, unitHP: 1,
                               coinBonus: 1, powerDuration: 8, autoplay: false, reduceMotion: true)
        let s = GameScene(config: config, art: Art3D(level: level))
        s.startHeadless(size: CGSize(width: 402, height: 874))
        var t = 1.0
        s.update(t)
        var resolved = false
        while t < 150, (s.boss?.gateTime ?? 0) < GameScene.bossGateHardCap + 5, !resolved {
            s.squadX = s.unitSide * 0.75
            t += 1.0 / 30
            s.update(t)
            let attacked = s.lastBossHitFX > 0 || s.shots.active.contains { $0.isAlive }
                || (s.boss?.beams.contains { $0.state != .off } ?? false)
            resolved = attacked || s.standingWall(side: 0) == nil
        }
        XCTAssertTrue(resolved, "a 300-strong squad in a side lane kept the boss passive for \(GameScene.bossGateHardCap + 5) s behind the gate without breaking it")
    }

    /// The gate numerals sit in the overlay under every banner, floating text and the boss bar.
    func testGateNumeralsDrawUnderBannersAndText() {
        XCTAssertLessThan(Gate3D.numeralZ, Banner3D.overlayZ)
        XCTAssertGreaterThan(Gate3D.numeralZ, 0)
        let s = scene(level: 5)
        var t = 1.0
        s.update(t)
        run(s, seconds: 1, from: &t)
        let overlay = (s.art as! Art3D).overlay
        let numerals = overlay.children.filter { $0 is SKLabelNode && $0.zPosition == Gate3D.numeralZ }
        XCTAssertFalse(numerals.isEmpty, "no gate numerals in the overlay")
        XCTAssertTrue(overlay.children.filter { !($0 is SKLabelNode) }.allSatisfy { $0.zPosition > Gate3D.numeralZ })
    }

    /// A run that starts with a big squad is never past the bridge edge, even on the first frame.
    func testBigStartingSquadStartsInsideTheEdgeLimit() {
        let s = scene(level: 10, squad: 300)
        XCTAssertEqual(s.easedSquadLimit, s.squadLimit, accuracy: 1e-6)
        XCTAssertLessThan(s.easedSquadLimit, GameScene.maxSquadX)
    }

    /// Fire only pauses the grace clock; dipping into the middle never rewinds it, and the warning
    /// goes up again (and stays up at least `bossGateWarnLead`) before attacks start or resume.
    func testBossGateWarnsBeforeEveryStretchOfAttacks() {
        let level = LevelData.level(10)
        var config = RunConfig(level: level, weapon: .blaster, fireRate: 1, damage: 1e-6, startSquad: 6, unitHP: 1,
                               coinBonus: 1, powerDuration: 8, autoplay: false, reduceMotion: true)
        config.stress = true      // soldiers can't die, so only the boss's behaviour is measured
        let s = GameScene(config: config, art: Art3D(level: level))
        s.startHeadless(size: CGSize(width: 402, height: 874))
        var t = 1.0
        s.update(t)
        s.squadX = s.unitSide * 0.75
        while t < 60, !(s.boss?.entered ?? false) { t += 1.0 / 30; s.update(t) }
        guard let b = s.boss, let gate = s.standingWall(side: 0) else { return XCTFail("no boss behind a gate") }
        // Pretend the squad hit the gate with a real volley each time it dips into the middle.
        var lastClock = 0.0
        for cycle in 0..<2 {
            let stop = t + 30
            // Run until the boss has made a few attacks over the gate (each must follow a warning).
            let attacksBefore = b.attacks
            while t < stop, b.attacks < attacksBefore + 2 {
                s.squadX = s.unitSide * 0.75
                let before = b.attacks
                t += 1.0 / 30
                s.update(t)
                XCTAssertGreaterThanOrEqual(b.heldTime, lastClock, "cycle \(cycle): the grace clock went backwards")
                lastClock = b.heldTime
                if b.attacks > before {
                    XCTAssertTrue(b.warnedOverGate, "cycle \(cycle): it attacked with no warning up")
                    XCTAssertGreaterThanOrEqual(s.elapsed - b.warnedAt, GameScene.bossGateWarnLead - 0.05,
                                                "cycle \(cycle): it attacked before the warning had shown long enough")
                }
            }
            XCTAssertGreaterThan(b.attacks, attacksBefore, "cycle \(cycle): it never attacked over the gate")
            // A volley that is a real share of the gate's HP, from the middle lane.
            gate.recordHit(gate.maxHP * GameScene.bossGateFireShare * 2, at: s.elapsed)
            let clock = b.heldTime
            t += 1.0 / 30
            s.update(t)
            XCTAssertEqual(b.heldTime, clock, accuracy: 1e-9, "cycle \(cycle): fire should pause the clock, not move it")
            XCTAssertFalse(b.warnedOverGate, "cycle \(cycle): the warning has to come back after fire")
            lastClock = b.heldTime
            run(s, seconds: GameScene.bossGateFireWindow + 0.1, from: &t)
        }
    }

    /// Walks a weak squad in a side lane to a boss standing behind the gate (it never really
    /// damages the gate; tests feed fire in by hand).
    private func bossBehindGate(level n: Int = 10) -> (s: GameScene, b: BossState, gate: Gate, t: Double)? {
        let level = LevelData.level(n)
        var config = RunConfig(level: level, weapon: .blaster, fireRate: 1, damage: 1e-6, startSquad: 6, unitHP: 1,
                               coinBonus: 1, powerDuration: 8, autoplay: false, reduceMotion: true)
        config.stress = true
        let s = GameScene(config: config, art: Art3D(level: level))
        s.startHeadless(size: CGSize(width: 402, height: 874))
        var t = 1.0
        s.update(t)
        s.squadX = s.unitSide * 0.75
        while t < 60, !(s.boss?.entered ?? false) { t += 1.0 / 30; s.update(t) }
        guard let b = s.boss, b.entered, let gate = s.standingWall(side: 0) else { return nil }
        return (s, b, gate, t)
    }

    /// Fire that stays above the threshold (but never breaks the gate) can't stall the boss past
    /// `bossGateHardCap` seconds behind the gate; it attacks then, after a warning that has been
    /// up at least `bossGateWarnLead`.
    func testHardCapMakesTheBossAttackThroughSteadyFire() {
        guard let (s, b, gate, t0) = bossBehindGate(level: 5) else { return XCTFail("no boss behind a gate") }
        var t = t0
        var frame = 0
        var attackedAt: Double?
        while t < 120, attackedAt == nil {
            frame += 1
            // Half the threshold every ~0.27 s: 2.5-3x the threshold in each window.
            if frame % 8 == 0 { gate.recordHit(gate.maxHP * GameScene.bossGateFireShare * 0.5, at: s.elapsed) }
            t += 1.0 / 30
            s.update(t)
            if b.attacks > 0 || b.beams.contains(where: { $0.state != .off }) || s.shots.active.contains(where: { $0.isAlive }) {
                attackedAt = b.gateTime
            }
        }
        guard let at = attackedAt else { return XCTFail("the boss never attacked through steady fire") }
        XCTAssertGreaterThanOrEqual(at, GameScene.bossGateHardCap - 0.05)
        XCTAssertLessThan(at, GameScene.bossGateHardCap + 1)
        XCTAssertTrue(b.warnedOverGate, "it attacked with no warning up")
        XCTAssertGreaterThanOrEqual(s.elapsed - b.warnedAt, GameScene.bossGateWarnLead - 0.05, "the warning hadn't been up long enough")
        XCTAssertNotNil(s.standingWall(side: 0), "the gate fell, so this proved nothing")
    }

    /// Fire that hovers around the threshold (a burst, a short lull, another burst) doesn't
    /// replay the telegraph: one slam and one banner for the stretch. When the fire really stops,
    /// the warning goes up again as banner and sound only, with no second slam.
    func testHoveringFireDoesNotReplayTheWarning() {
        guard let (s, b, gate, t0) = bossBehindGate() else { return XCTFail("no boss behind a gate") }
        var t = t0
        b.heldTime = GameScene.bossGateGrace - GameScene.bossGateWarning   // the warning is due at once
        let start = b.gateTime
        var nextBurst = s.elapsed + 1.0
        while b.gateTime - start < 12, t < t0 + 60 {
            if s.elapsed >= nextBurst {
                // Lulls shorter than the fire window plus the release, so it never goes quiet.
                gate.recordHit(gate.maxHP * GameScene.bossGateFireShare * 2, at: s.elapsed)
                nextBurst = s.elapsed + 2.3
            }
            t += 1.0 / 30
            s.update(t)
        }
        XCTAssertGreaterThanOrEqual(b.gateTime - start, 12, "the gate fell or time stalled, so this proved nothing")
        XCTAssertEqual(b.gateSlams, 1, "the slam replayed")
        XCTAssertEqual(b.gateBanners, 1, "the banner replayed")
        XCTAssertFalse(b.warnedOverGate, "fire during the warning should have taken it down")
        // The fire really stops: the warning comes back, banner only.
        run(s, seconds: 4, from: &t)
        XCTAssertLessThan(b.gateTime, GameScene.bossGateHardCap - GameScene.bossGateWarning, "ran into the hard cap's warning")
        XCTAssertTrue(b.warnedOverGate, "the warning didn't come back once the fire stopped")
        XCTAssertEqual(b.gateBanners, 2, "the banner didn't go up again after a real clear")
        XCTAssertEqual(b.gateSlams, 1, "a re-warning slammed again")
    }

    /// A menu pause freezes game time but not the banner's fade, so resuming during the warning
    /// puts the banner back, and the attacks wait a full lead of game time after the resume.
    func testResumingDuringTheWarningReshowsItAndDelaysAttacks() {
        guard let (s, b, _, t0) = bossBehindGate() else { return XCTFail("no boss behind a gate") }
        var t = t0
        // Just short of the grace: the warning goes up at once and the grace is over a few frames
        // later, so only the warning's lead still holds the attacks back when the player pauses.
        b.heldTime = GameScene.bossGateGrace - 0.1
        while !b.warnedOverGate, t < t0 + 60 { t += 1.0 / 30; s.update(t) }
        run(s, seconds: 1.3, from: &t)
        XCTAssertGreaterThanOrEqual(b.heldTime, GameScene.bossGateGrace, "the grace still holds the attacks, so this proves nothing")
        XCTAssertEqual(b.attacks, 0)
        let banners = b.gateBanners
        s.setPaused(true)
        for _ in 0..<60 { t += 1.0 / 30; s.update(t) }   // time doesn't move while paused
        s.setPaused(false)
        XCTAssertEqual(b.gateBanners, banners + 1, "the banner didn't come back on resume")
        let resumedAt = s.elapsed
        while b.attacks == 0, t < t0 + 60 { t += 1.0 / 30; s.update(t) }
        XCTAssertGreaterThan(b.attacks, 0, "the boss never attacked")
        XCTAssertGreaterThanOrEqual(s.elapsed - resumedAt, GameScene.bossGateWarnLead - 0.05, "it attacked before the banner had shown again")
    }

    /// Pausing and resuming over and over during the warning restarts its lead only once, so it
    /// can't hold the boss off.
    func testRepeatedPausesDoNotHoldTheBossOff() {
        guard let (s, b, _, t0) = bossBehindGate() else { return XCTFail("no boss behind a gate") }
        var t = t0
        b.heldTime = GameScene.bossGateGrace - 0.1
        while !b.warnedOverGate, t < t0 + 60 { t += 1.0 / 30; s.update(t) }
        let firstResume = s.elapsed
        // Pause and resume every ~1 s of game time, each time before the lead runs out.
        while b.attacks == 0, s.elapsed - firstResume < 6, t < t0 + 120 {
            s.setPaused(true)
            for _ in 0..<10 { t += 1.0 / 30; s.update(t) }
            s.setPaused(false)
            run(s, seconds: 1.0, from: &t)
        }
        XCTAssertGreaterThan(b.attacks, 0, "pausing over and over held the boss off")
        XCTAssertLessThan(s.elapsed - firstResume, GameScene.bossGateWarnLead + 2.5, "the attacks came far too late")
    }

    /// No "break the gate" banner comes back over a finished run.
    func testResumeAfterTheRunEndsDoesNotReshowTheWarning() {
        guard let (s, b, _, t0) = bossBehindGate() else { return XCTFail("no boss behind a gate") }
        var t = t0
        b.heldTime = GameScene.bossGateGrace - GameScene.bossGateWarning
        while !b.warnedOverGate, t < t0 + 60 { t += 1.0 / 30; s.update(t) }
        s.finishAt = s.elapsed + 1.2   // the run has just ended
        let banners = b.gateBanners
        s.setPaused(true)
        s.setPaused(false)
        XCTAssertEqual(b.gateBanners, banners, "the warning came back over a finished run")
    }

    /// A boss level can't be stalled: a squad parked in a side lane (farming tiles, never
    /// touching the middle gate) is safe from the boss only for the grace period; after it the
    /// boss attacks over the gate and hurts the squad, while still out of reach itself.
    func testSquadParkedInASideLaneTakesBossDamageAfterTheGrace() {
        for n in [5, 10] {
            let level = LevelData.level(n)
            // Next to no damage: no wall segment ever falls, so the stall lasts.
            let config = RunConfig(level: level, weapon: .blaster, fireRate: 1, damage: 1e-6, startSquad: 6, unitHP: 1,
                                   coinBonus: 1, powerDuration: 8, autoplay: false, reduceMotion: true)
            let s = GameScene(config: config, art: Art3D(level: level))
            s.startHeadless(size: CGSize(width: 402, height: 874))
            var t = 1.0
            s.update(t)
            var graceEndedAt: Double?
            while t < 200, s.squadCount > 0 {
                s.squadX = s.unitSide * 0.75
                t += 1.0 / 30
                s.update(t)
                XCTAssertNotNil(s.standingWall(side: 0), "level \(n): the middle gate fell")
                guard let b = s.boss, b.entered else { continue }
                XCTAssertEqual(b.hp, b.maxHP, "level \(n): the boss lost HP behind a standing gate")
                if b.heldTime < GameScene.bossGateGrace {
                    XCTAssertEqual(s.lastBossHitFX, 0, "level \(n): the boss hurt the squad \(b.heldTime) s in, before the grace ran out")
                } else if graceEndedAt == nil {
                    graceEndedAt = s.elapsed
                } else if let at = graceEndedAt, s.elapsed > at + 15 {
                    break
                }
            }
            guard let at = graceEndedAt else {
                XCTFail("level \(n): the boss never waited out the grace behind the gate")
                continue
            }
            XCTAssertGreaterThan(s.lastBossHitFX, at, "level \(n): a squad parked in a side lane never took boss damage")
        }
    }

    /// Summoners rally minions behind the standing gate, but only up to the cap: they can't
    /// fill the enemy pool while a squad stalls in a side lane.
    func testHeldMinionsNeverExceedTheCap() {
        for n in [10, 20] {
            let level = LevelData.level(n)
            var config = RunConfig(level: level, weapon: .blaster, fireRate: 1, damage: 1e-6, startSquad: 40, unitHP: 1,
                                   coinBonus: 1, powerDuration: 8, autoplay: false, reduceMotion: true)
            config.stress = true      // the squad can't die, so the stall runs its full course
            let s = GameScene(config: config, art: Art3D(level: level))
            s.startHeadless(size: CGSize(width: 402, height: 874))
            var t = 1.0
            s.update(t)
            var most = 0
            var summoning = 0.0
            while t < 240, summoning < 60 {
                s.squadX = s.unitSide * 0.75
                t += 1.0 / 30
                s.update(t)
                if s.boss?.entered == true { summoning += 1.0 / 30 }
                let held = s.enemies.active.filter { $0.isAlive && $0.kind != .tank && s.isBehindGate(wx: $0.wx, y: $0.y) }.count
                most = max(most, held)
                XCTAssertLessThanOrEqual(held, GameScene.maxHeldMinions, "level \(n): \(held) minions held behind the gate")
            }
            XCTAssertNotNil(s.standingWall(side: 0), "level \(n): the middle gate fell")
            XCTAssertGreaterThanOrEqual(summoning, 60, "level \(n): the boss never came up to the gate")
            XCTAssertGreaterThanOrEqual(most, GameScene.maxHeldMinions - 7, "level \(n): the boss never summoned up to the cap")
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
        guard let label = s.coinLabel?.text, let visual = label.visual as? FloatText3D,
              let art = s.art as? Art3D else { return XCTFail("no coin label") }
        XCTAssertLessThan(label.node.position.y, s.squadY + 60)
        // On screen it sits between the two tile columns at its own row.
        let frame = TextLayout.frame(of: visual.label)
        let m = art.mapper
        guard let deck = art.projector.worldPoint(overlay: CGPoint(x: frame.midX, y: frame.midY), height: 1.6),
              let left = art.projector.overlayPoint(m.world(CGPoint(x: s.p.x(-Perspective.laneEdge, m.lane(deck).y), y: m.lane(deck).y), height: 1.6)),
              let right = art.projector.overlayPoint(m.world(CGPoint(x: s.p.x(Perspective.laneEdge, m.lane(deck).y), y: m.lane(deck).y), height: 1.6))
        else { return XCTFail("projection failed") }
        XCTAssertGreaterThan(frame.minX, left.x, "the coin label lies over the left tile column")
        XCTAssertLessThan(frame.maxX, right.x, "the coin label lies over the right tile column")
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
        XCTAssertFalse(TextLayout.frame(of: av.label).intersects(TextLayout.frame(of: bv.label)), "labels overlapped when they popped up")
        let spot = av.label.position
        a.visual.set(text: "+1234567", tone: .squad, size: 22)
        // Grown where it stood, it would cover its neighbour; laid out again, it doesn't.
        let grown = TextLayout.frame(of: av.label).offsetBy(dx: spot.x - av.label.position.x, dy: spot.y - av.label.position.y)
        XCTAssertTrue(grown.intersects(TextLayout.frame(of: bv.label)), "the test labels don't collide when one grows")
        XCTAssertNotEqual(av.label.position, spot, "the grown label was not moved")
        XCTAssertFalse(TextLayout.frame(of: av.label).intersects(TextLayout.frame(of: bv.label)), "the grown label covers its neighbour")
    }

    /// The boss HP bar's plate keeps floating text off the bar while the boss lives, and leaves
    /// the layout's obstacles with it.
    func testBossBarLeavesTheTextLayoutWithTheBoss() {
        let s = scene(level: 5)
        var t = 1.0
        s.update(t)
        run(s, seconds: 0.2, from: &t)
        guard let art = s.art as? Art3D else { return XCTFail("not the 3D art") }
        let before = art.textLayout.obstacles.count
        s.spawnBoss(.prismWarden)
        XCTAssertEqual(art.textLayout.obstacles.count, before + 1)
        s.damageBoss(.infinity, at: .zero)
        XCTAssertNil(s.boss)
        XCTAssertEqual(art.textLayout.obstacles.count, before, "the dead boss's plate stayed in the layout")
        // Later obstacles (a second boss here) don't keep the dead one's plate around either.
        s.spawnBoss(.prismWarden)
        XCTAssertEqual(art.textLayout.obstacles.count, before + 1)
        XCTAssertTrue(art.textLayout.obstacles.allSatisfy { $0.scene != nil }, "a detached obstacle stayed in the layout")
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
