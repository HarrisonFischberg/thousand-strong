import SpriteKit

// The rendering layer. Game logic only creates nodes through `GameArt`, then moves,
// scales, shows/hides and z-sorts them. Everything about how a thing looks (textures,
// models, sizes, colors, child decorations, animations) lives behind these protocols,
// so a new art set (pre-rendered 3D sprites, SK3DNode models, a textured environment)
// is one new `GameArt` conformance passed to `GameScene(config:art:)`.
//
// Contract for nodes returned here:
//  - Logic sets `position`, `zPosition`, `isHidden`, `alpha` (particles/text only),
//    `zRotation` (bullets) and uniform scale via `setScale(depthScale)`.
//  - Art should size nodes for depth scale 1 (bottom of the road); logic applies perspective.
//  - Nodes are created once and reused by pools: `skin*` calls may happen many times per node.

/// Semantic color roles. Logic says what an effect means; the art set picks the look.
enum Tone {
    case squad, enemy, armored, reward, danger, explosive, weapon, alert
}

enum ParticleKind {
    case spark(Tone)
    case smoke
}

@MainActor
protocol GameArt: AnyObject {
    /// Lane-space projection. 2D art fakes depth here; 3D art returns `.flat` and projects itself.
    func perspective(for size: CGSize) -> Perspective
    /// True when the art draws the boss health bar in-world (the SwiftUI HUD then hides its own).
    var drawsBossHealthBar: Bool { get }
    /// Where lane-space x shows on screen at lane depth `y` through the current camera, and the
    /// inverse, so a drag can pin the squad under the finger while the camera follows.
    func screenX(laneX x: CGFloat, atLaneY y: CGFloat) -> CGFloat
    func laneX(screenX x: CGFloat, atLaneY y: CGFloat) -> CGFloat
    /// Optional fast paths: return true if the art handled the effect itself
    /// (e.g. with a GPU particle system) so logic skips its pooled particles.
    func emitBurst(at point: CGPoint, count: Int, tone: Tone, speed: CGFloat) -> Bool
    func emitSmoke(at point: CGPoint) -> Bool
    /// Called when the squad's active weapon changes (so units can hold the right gun).
    func setSquadWeapon(_ weapon: Weapon)
    func makeEnvironment() -> GameEnvironment
    func makeUnit() -> SKNode
    func makeEnemy() -> SKNode
    /// One block of the marching horde carpet (`HordeBlock.cols` x `HordeBlock.rows` figures).
    func makeHordeBlock() -> HordeVisual
    /// One segment of the wooden wall across the bridge (a side lane or the middle), with its HP on a plate.
    func makeGate() -> GateVisual
    /// Where the boss settles, as fractions of the screen height (target, closest).
    var bossDepth: (target: CGFloat, closest: CGFloat) { get }
    /// The squad was wiped out at this lane-space point.
    func playDefeat(at point: CGPoint)
    /// Air strike: jets fly up the road at lane-space screen xs `xs`, from depth `fromY` to `toY`.
    func playAirStrike(xs: [CGFloat], fromY: CGFloat, toY: CGFloat, duration: Double)
    func skinEnemy(_ node: SKNode, kind: EnemyKind)
    func makeBullet() -> SKNode
    func skinBullet(_ node: SKNode, weapon: Weapon)
    func makeBossShot() -> SKNode
    func makeParticle() -> SKNode
    func skinParticle(_ node: SKNode, kind: ParticleKind)
    func makeFloatText() -> FloatTextVisual
    func makeSideItem() -> SideItemVisual
    func makeBoss(_ kind: BossKind) -> BossVisual
    func makeBeam() -> BeamVisual
    func makeShield() -> ShieldVisual
    func makeSquadBadge() -> SquadBadgeVisual
    func makeBanner() -> BannerVisual
    func makeHitFlash() -> HitFlashVisual
}

/// Road, sky, lane markings and the lane-role indicators.
@MainActor
protocol GameEnvironment: AnyObject {
    var node: SKNode { get }
    func layout(size: CGSize, perspective: Perspective)
    /// unitSide is -1 when the unit lane is on the left, +1 when on the right.
    func setLaneRoles(unitSide: CGFloat, animated: Bool)
    func setSwapWarning(_ on: Bool, time: Double)
    func update(dt: CGFloat)
    /// squadX is the squad's lane-space screen x; shake is the current camera shake offset.
    func setCamera(squadX: CGFloat, shake: CGPoint)
}

extension GameArt {
    func perspective(for size: CGSize) -> Perspective { Perspective(size: size) }
    var drawsBossHealthBar: Bool { false }
    func screenX(laneX x: CGFloat, atLaneY y: CGFloat) -> CGFloat { x }
    func laneX(screenX x: CGFloat, atLaneY y: CGFloat) -> CGFloat { x }
    func emitBurst(at point: CGPoint, count: Int, tone: Tone, speed: CGFloat) -> Bool { false }
    func emitSmoke(at point: CGPoint) -> Bool { false }
    func setSquadWeapon(_ weapon: Weapon) {}
    var bossDepth: (target: CGFloat, closest: CGFloat) { (0.64, 0.5) }
    func playDefeat(at point: CGPoint) {}
    func playAirStrike(xs: [CGFloat], fromY: CGFloat, toY: CGFloat, duration: Double) {}
}

/// A block of horde figures. Figure i sits at column i % cols, row i / cols (row 0 in front).
@MainActor
protocol HordeVisual: AnyObject {
    var node: SKNode { get }
    /// Figures 0..<alive are alive, the rest of the block is empty.
    func configure(alive: Int)
    func kill(index: Int)
    func update(y: CGFloat, perspective: Perspective, time: Double)
    func setHidden(_ hidden: Bool)
}

@MainActor
protocol GateVisual: AnyObject {
    var node: SKNode { get }
    /// `side` is -1 / +1 for a side-lane panel, 0 for the gate across the middle lane.
    /// `hp` / `maxHP` are display HP (the number on the plate).
    func update(y: CGFloat, side: CGFloat, hp: Double, maxHP: Double, perspective: Perspective)
    /// Burst apart and hide.
    func shatter()
    /// Rise back up (also used for the first build).
    func rebuild()
    func setHidden(_ hidden: Bool)
    /// Late pass, after the camera has moved for the frame: put overlay labels on their plates.
    func placeLabels()
}

extension GateVisual {
    func placeLabels() {}
}

extension GameEnvironment {
    func setCamera(squadX: CGFloat, shake: CGPoint) {}
}

@MainActor
protocol FloatTextVisual: AnyObject {
    var node: SKNode { get }
    func set(text: String, tone: Tone, size: CGFloat)
}

/// A gate (unit lane) or crate (power lane).
@MainActor
protocol SideItemVisual: AnyObject {
    var node: SKNode { get }
    func configure(item: SideItem)
    /// Called every frame; laneWidth is the lane's screen width at the item's depth.
    func update(hp: Double, maxHP: Double, laneWidth: CGFloat, depthScale: CGFloat)
    /// A harmful tile the squad is about to run into (hazard-telegraph experiment). `time` drives the pulse.
    func setWarning(_ on: Bool, time: Double, steady: Bool)
}

extension SideItemVisual {
    func setWarning(_ on: Bool, time: Double, steady: Bool) {}
}

@MainActor
protocol BossVisual: AnyObject {
    var node: SKNode { get }
    /// Collision radius in points for a given display scale (logic uses it as an ellipse).
    func hitRadius(depthScale: CGFloat) -> CGFloat
    /// `health` / `maxHealth` are display HP (the number drawn on the bar).
    func update(dt: CGFloat, time: Double, depthScale: CGFloat, hitFlash: Bool, health: Double, maxHealth: Double)
    /// Ground slam: a shockwave ring at the boss's feet.
    func slam()
}

extension BossVisual {
    func slam() {}
}

enum BeamState { case off, warning, firing }

@MainActor
protocol BeamVisual: AnyObject {
    var node: SKNode { get }
    /// Beam runs from y = 0 up to `height` at screen x.
    func update(state: BeamState, x: CGFloat, height: CGFloat, time: Double)
}

@MainActor
protocol ShieldVisual: AnyObject {
    var node: SKNode { get }
    func update(active: Bool, center: CGPoint, spread: CGFloat, time: Double)
}

@MainActor
protocol SquadBadgeVisual: AnyObject {
    var node: SKNode { get }
    func set(count: Int)
}

@MainActor
protocol BannerVisual: AnyObject {
    var node: SKNode { get }
    func layout(size: CGSize)
    func show(text: String, subtitle: String, tone: Tone, arrows: Bool, emblem: BannerEmblem, duration: Double, reduceMotion: Bool)
}

/// Crest drawn behind an end-of-level ribbon.
enum BannerEmblem {
    case none, victory, defeat
}

@MainActor
protocol HitFlashVisual: AnyObject {
    var node: SKNode { get }
    func layout(size: CGSize)
    func flash()
}
