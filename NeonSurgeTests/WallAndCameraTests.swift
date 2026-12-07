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
        // Squad in the lower third, wall a little above the middle, the horizon (where tiles and
        // the horde enter) at the top edge.
        XCTAssertTrue((0.2...0.34).contains(screen(0, s.squadY).y / h))
        XCTAssertTrue((0.5...0.7).contains(screen(0, s.wallY).y / h))
        XCTAssertTrue((0.9...1.06).contains(screen(0, s.p.horizonY + 20).y / h))
        // Strong convergence: the deck at the far end is under half its width at the squad.
        let near = screen(1, s.squadY).x - screen(-1, s.squadY).x
        let far = screen(1, s.p.horizonY + 20).x - screen(-1, s.p.horizonY + 20).x
        XCTAssertTrue((0.95...1.2).contains(near / w), "deck at the squad spans \(near / w) of the screen")
        XCTAssertLessThan(far / near, 0.5)
    }

    func testDragTracksTheFingerOnScreen() {
        let s = scene(level: 1)
        s.update(1)
        let scale = s.art.dragScale(atLaneY: s.squadY)
        XCTAssertTrue((0.3...1.2).contains(scale), "drag scale \(scale)")
        let before = s.squadX
        s.drag(by: 40)
        // 40 points of finger travel moves the squad 40 points on screen once the camera settles.
        XCTAssertEqual((s.squadX - before) * s.p.halfWidth(s.squadY) * scale, 40, accuracy: 0.01)
        s.drag(by: 5000)
        XCTAssertEqual(s.squadX, 0.84, "the squad stays on the bridge")
    }
}
