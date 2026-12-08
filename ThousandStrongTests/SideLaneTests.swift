import XCTest
@testable import ThousandStrong

/// The side lanes are packed bottom to horizon with tiles; the item pool must hold both full
/// columns so no scripted tile, barrel or +99 is ever lost.
@MainActor
final class SideLaneTests: XCTestCase {
    func testFullLevelOfSideItemsSpawnsWithoutDrops() {
        for n in [1, 10, 20] {
            // Without walls, so nothing holds the columns back (walls are covered below).
            let l = LevelData.level(n)
            let level = LevelDef(number: l.number, enemyCount: l.enemyCount, enemyHP: l.enemyHP, enemySpeed: l.enemySpeed,
                                 spawnDuration: l.spawnDuration, tankEvery: l.tankEvery, boss: l.boss, bossHP: l.bossHP,
                                 swapTimes: l.swapTimes, unitLane: l.unitLane, powerLane: l.powerLane, gateHP: 0)
            var config = RunConfig(level: level, weapon: .blaster, fireRate: 1, damage: 1, startSquad: 5, unitHP: 1,
                                   coinBonus: 1, powerDuration: 8, autoplay: false, reduceMotion: true)
            config.stress = true      // the squad can't die, so the level runs its full course
            let scene = GameScene(config: config, art: Art3D(level: level))
            scene.startHeadless(size: CGSize(width: 402, height: 874))
            var t = 1.0
            scene.update(t)
            // Long enough for every scripted item in both lanes to enter.
            while t < 90, scene.unitItemIndex < level.unitLane.count || scene.powerItemIndex < level.powerLane.count {
                t += 1.0 / 30
                scene.update(t)
            }
            XCTAssertEqual(scene.sideDropped, 0, "level \(n): side items were refused by a full pool")
            XCTAssertGreaterThanOrEqual(scene.unitItemIndex, level.unitLane.count, "level \(n): unit lane items never entered")
            XCTAssertGreaterThanOrEqual(scene.powerItemIndex, level.powerLane.count, "level \(n): power lane items never entered")
            XCTAssertGreaterThanOrEqual(scene.sideSpawned, level.unitLane.count + level.powerLane.count)
        }
    }

    /// A standing wall holds its lane's column at the wall line; once shot down the column flows
    /// past it, and the panel is rebuilt later.
    func testWallHoldsItsColumnUntilShotDown() {
        let level = LevelData.level(1)
        let config = RunConfig(level: level, weapon: .blaster, fireRate: 1, damage: 1, startSquad: 5, unitHP: 1,
                               coinBonus: 1, powerDuration: 8, autoplay: false, reduceMotion: true)
        let scene = GameScene(config: config, art: Art3D(level: level))
        scene.startHeadless(size: CGSize(width: 402, height: 874))
        var t = 1.0
        scene.update(t)
        for _ in 0..<300 { t += 1.0 / 30; scene.update(t) }
        XCTAssertEqual(scene.gates.count, 3, "side panels plus the middle gate")
        let side = -scene.unitSide
        guard let wall = scene.standingWall(side: side) else { return XCTFail("power lane wall missing") }
        let behind = scene.sideItems.active.filter { $0.isAlive && $0.side == side && $0.y >= scene.wallY }
        XCTAssertFalse(behind.isEmpty)
        XCTAssertGreaterThanOrEqual(behind.map(\.y).min()!, scene.wallY, "a tile passed a standing wall")
        // Shoot it down with bullets fired straight up the lane.
        let x = scene.p.x(side * (1 + Perspective.laneEdge) / 2, scene.wallY)
        while scene.standingWall(side: side) != nil, let b = scene.bullets.spawn() {
            b.x = x; b.y = scene.wallY + 2; b.damage = wall.maxHP / 4
            XCTAssertTrue(scene.hitGate(b, prevY: scene.wallY - 10))
            b.isAlive = false
            scene.bullets.compact()
        }
        XCTAssertNil(scene.standingWall(side: side))
        let front = behind.map(\.y).min()!
        for _ in 0..<30 { t += 1.0 / 30; scene.update(t) }
        let moved = scene.sideItems.active.filter { $0.isAlive && $0.side == side }.map(\.y).min()!
        XCTAssertLessThan(moved, front - 10, "the column did not move once its wall broke")

        // The packed column keeps flowing, yet the panel rises again on schedule: the column
        // queues behind the line while the tiles crossing it clear, then the panel goes up.
        guard let due = scene.gates.first(where: { $0.side == side })?.rebuildAt else { return XCTFail("no rebuild scheduled") }
        while scene.elapsed < due + 3, scene.standingWall(side: side) == nil { t += 1.0 / 30; scene.update(t) }
        XCTAssertNotNil(scene.standingWall(side: side), "the panel was not rebuilt within 3 s of its rebuild time")
        let wallY = scene.wallY
        let inside = scene.sideItems.active.filter { $0.isAlive && $0.side == side && $0.y > wallY - 6 && $0.y < wallY + GameScene.wallGap - 2 }
        XCTAssertTrue(inside.isEmpty, "the panel rose through a tile")
        XCTAssertEqual(wall.builds, 2, "rebuilt once")
        // And it holds the column again.
        for _ in 0..<60 { t += 1.0 / 30; scene.update(t) }
        let held = scene.sideItems.active.filter { $0.isAlive && $0.side == side && $0.y >= wallY - 6 }
        XCTAssertGreaterThanOrEqual(held.map(\.y).min() ?? .infinity, wallY, "a tile passed the rebuilt panel")
    }

    /// At a low frame rate a bullet can jump past a whole block in one step; the sweep from its
    /// previous position still hits the block's front rank.
    func testBulletThatJumpsAHordeBlockStillHitsIt() {
        let level = LevelData.level(1)
        let config = RunConfig(level: level, weapon: .blaster, fireRate: 1, damage: 1, startSquad: 5, unitHP: 1,
                               coinBonus: 1, powerDuration: 8, autoplay: false, reduceMotion: true)
        let scene = GameScene(config: config)
        scene.startHeadless(size: CGSize(width: 402, height: 874))
        scene.update(1)
        scene.update(1 + 1.0 / 60)
        // The standing gate shields the carpet; take it out of the way.
        for g in scene.gates { g.alive = false; g.hp = 0 }
        guard let block = scene.horde.first, let b = scene.bullets.spawn() else { return XCTFail("no horde") }
        let alive = block.alive
        b.x = scene.p.x(scene.hordeWX(5), block.y)
        b.y = block.backY + 30
        b.damage = 100
        b.pierce = 1
        XCTAssertTrue(scene.hitHorde(b, prevY: block.y - 20), "the bullet tunnelled through the block")
        XCTAssertLessThan(block.alive, alive)
    }

    /// Brutes march on every level from 2 on, more of them as the campaign goes, and a real run
    /// fields exactly as many as the progress bar plans for.
    func testBrutesScaleUpAcrossTheCampaign() {
        var last = 0
        for level in LevelData.levels where level.number >= 2 {
            let n = GameScene.plannedTanks(level)
            XCTAssertGreaterThan(n, 0, "level \(level.number) has no brutes")
            XCTAssertGreaterThanOrEqual(n, last, "level \(level.number) has fewer brutes than the one before")
            last = n
        }
        XCTAssertGreaterThan(GameScene.plannedTanks(LevelData.level(20)), 4 * GameScene.plannedTanks(LevelData.level(2)))
        // Play runs until the whole horde is on the bridge and count the brutes that really
        // marched with it: exactly what the progress bar plans for.
        for n in [2, 10, 20] {
            let level = LevelData.level(n)
            var config = RunConfig(level: level, weapon: .arc, fireRate: 3, damage: 40, startSquad: 200, unitHP: 5,
                                   coinBonus: 1, powerDuration: 8, autoplay: true, reduceMotion: true)
            config.stress = true      // marches fast and can't lose, so the horde is fielded quickly
            let s = GameScene(config: config, art: Art3D(level: level))
            s.startHeadless(size: CGSize(width: 402, height: 874))
            var t = 1.0
            s.update(t)
            while s.hordeSpawned < level.enemyCount || !s.pendingTanks.isEmpty, t < 400 { t += 1.0 / 30; s.update(t) }
            XCTAssertEqual(s.hordeSpawned, level.enemyCount, "level \(n): the horde was never fully fielded")
            XCTAssertEqual(s.tanksFielded, GameScene.plannedTanks(level), "level \(n): brutes fielded differ from the plan")
        }
    }

    /// A block that comes on while the enemy pool is full can't place its brutes: they wait and
    /// march in once the pool has room, instead of being quietly counted as cleared.
    func testBrutesRefusedByAFullPoolMarchInLater() {
        let level = LevelData.level(10)
        let config = RunConfig(level: level, weapon: .blaster, fireRate: 1, damage: 1, startSquad: 5, unitHP: 1,
                               coinBonus: 1, powerDuration: 8, autoplay: false, reduceMotion: true)
        let s = GameScene(config: config, art: Art3D(level: level))
        s.startHeadless(size: CGSize(width: 402, height: 874))
        var fillers: [Enemy] = []
        while let e = s.spawnEnemy(kind: .runner, wx: 0, y: s.p.horizonY + 400) { fillers.append(e) }
        s.update(1)
        s.update(1 + 1.0 / 60)      // the opening blocks come on: their brutes find no room
        XCTAssertGreaterThan(s.hordeSpawned, 0)
        let due = GameScene.tanks(inBlockOf: s.hordeSpawned, after: 0, level: level)
        XCTAssertGreaterThan(due, 0, "the opening blocks should bring brutes")
        XCTAssertEqual(s.tanksFielded, 0)
        XCTAssertEqual(s.cleared, 0, "unplaced brutes were counted as cleared")
        XCTAssertEqual(s.pendingTanks.count, due)
        // Room frees up: the waiting brutes march in.
        for e in fillers { s.killEnemy(e, reward: false) }
        s.enemies.compact()
        s.update(1 + 2.0 / 60)
        XCTAssertEqual(s.tanksFielded, due)
        XCTAssertTrue(s.pendingTanks.isEmpty)
        XCTAssertEqual(s.enemies.active.filter { $0.isAlive && $0.kind == .tank }.count, due)
        XCTAssertEqual(s.cleared, 0)
    }

    /// Power-up crates show their type before pickup: each power has its own colour (and icon).
    func testEachPowerUpCrateHasItsOwnColour() {
        func rgb(_ c: UIColor) -> [Int] {
            var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
            c.getRed(&r, green: &g, blue: &b, alpha: &a)
            return [r, g, b].map { Int(($0 * 10).rounded()) }
        }
        let colours = PowerUp.allCases.map { rgb(Tiles.powerColor($0)) }
        XCTAssertEqual(Set(colours).count, PowerUp.allCases.count, "two power-ups share a crate colour")
        XCTAssertEqual(Set(PowerUp.allCases.map(\.symbol)).count, PowerUp.allCases.count, "two power-ups share an icon")
    }

    func testWeaponBarrelNeverDowngradesTheActiveGun() {
        let level = LevelData.level(3)
        let config = RunConfig(level: level, weapon: .rocket, fireRate: 1, damage: 1, startSquad: 5, unitHP: 1,
                               coinBonus: 1, powerDuration: 8, autoplay: false, reduceMotion: true)
        let scene = GameScene(config: config)
        scene.startHeadless(size: CGSize(width: 402, height: 874))
        scene.update(1)
        // Arc outranks rocket: take it, then a pulse barrel must not replace it.
        XCTAssertTrue(scene.spawnSide(.weapon(.arc), side: 1, y: 300))
        scene.collect(scene.sideItems.active.last!, byShooting: true)
        XCTAssertEqual(scene.currentWeapon, .arc)
        XCTAssertTrue(scene.spawnSide(.weapon(.pulse), side: 1, y: 300))
        scene.collect(scene.sideItems.active.last!, byShooting: true)
        XCTAssertEqual(scene.currentWeapon, .arc, "a weaker barrel downgraded the temporary weapon")
    }

    func testProgressBarReachesExactlyFullAtVictory() {
        for n in [3, 5] {     // tanks marching with the horde; a boss level
            let level = LevelData.level(n)
            XCTAssertGreaterThan(GameScene.plannedTanks(level), 0, "level \(n) should field brutes")
            var sawBrute = false
            var config = RunConfig(level: level, weapon: .blaster, fireRate: 2, damage: 4, startSquad: 60, unitHP: 3,
                                   coinBonus: 1, powerDuration: 8, autoplay: true, reduceMotion: true)
            config.stress = true
            let probe = ProgressProbe()
            let scene = GameScene(config: config, art: Art3D(level: level))
            scene.gameDelegate = probe
            scene.startHeadless(size: CGSize(width: 402, height: 874))
            var t = 1.0
            scene.update(t)
            while probe.result == nil, t < 400 {
                t += 1.0 / 30
                scene.update(t)
                if probe.result == nil, !scene.won { XCTAssertLessThan(probe.last.progress, 1, "level \(n): bar full before the level was cleared") }
                sawBrute = sawBrute || scene.enemies.active.contains { $0.isAlive && $0.kind == .tank }
            }
            XCTAssertTrue(sawBrute, "level \(n): no brute ever marched")
            XCTAssertEqual(probe.result?.won, true, "level \(n) not cleared")
            XCTAssertEqual(probe.last.progress, 1, accuracy: 1e-9, "level \(n): bar not full at victory")
        }
    }
}

@MainActor
private final class ProgressProbe: GameSceneDelegate {
    var last = HUDSnapshot()
    var result: RunResult?
    func scene(_ scene: GameScene, updated hud: HUDSnapshot) { last = hud }
    func scene(_ scene: GameScene, finished result: RunResult) { self.result = result }
}
