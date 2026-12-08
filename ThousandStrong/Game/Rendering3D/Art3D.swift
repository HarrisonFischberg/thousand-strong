import SceneKit
import SpriteKit
import simd

/// The 3D art set: SceneKit world with baked CC0 characters (Kenney, Quaternius) plus a
/// SpriteKit overlay for outlined numerals and banners. Logic still drives plain SKNodes
/// (`MirrorNode`s); each one forwards its lane-space state to a SceneKit node.
@MainActor
final class Art3D: GameArt {
    let scene = SCNScene()
    let overlay = OverlayScene(size: CGSize(width: 402, height: 874))
    let mapper = WorldMapper()
    let projector = Projector()
    let theme: WorldTheme
    private let speed: CGFloat
    private(set) var world: World3D?
    var cameraNode: SCNNode? { world?.cameraNode }

    private var time = 0.0
    private var units: [Unit3D] = []
    private var enemies: [Enemy3D] = []
    private var bullets: [Bullet3D] = []
    private var corpses: [Corpse3D] = []
    private var corpseIndex = 0
    private var bosses: [Boss3D] = []
    private var burstsThisFrame = 0
    private var corpsesThisFrame = 0
    private var weapon = Weapon.blaster

    init(level: LevelDef) {
        theme = WorldTheme.forLevel(level.number)
        speed = CGFloat(level.enemySpeed)
        scene.rootNode.castsShadow = false
        // Corpses come from one pool so the dead don't cost draw calls for long.
        for _ in 0..<48 { corpses.append(Corpse3D(art: self)) }
    }

    // MARK: Shared resources

    private static var poseCache: [String: PoseSet] = [:]

    static func poses(_ name: String, skin: String?) -> PoseSet? {
        let key = name + "|" + (skin ?? "")
        if let hit = poseCache[key] { return hit }
        guard let set = try? PoseLoader.load(name, texture: skin) else { return nil }
        poseCache[key] = set
        return set
    }

    static func color(_ tone: Tone, forText: Bool = false) -> UIColor {
        switch tone {
        case .squad: return forText ? UIColor(red: 0.55, green: 0.86, blue: 1, alpha: 1) : UIColor(red: 0.2, green: 0.55, blue: 1, alpha: 1)
        case .enemy: return UIColor(red: 1, green: 0.28, blue: 0.2, alpha: 1)
        case .armored: return UIColor(red: 1, green: 0.55, blue: 0.2, alpha: 1)
        case .reward: return forText ? .white : UIColor(red: 1, green: 0.78, blue: 0.25, alpha: 1)
        case .danger: return UIColor(red: 1, green: 0.22, blue: 0.2, alpha: 1)
        case .explosive: return UIColor(red: 1, green: 0.6, blue: 0.15, alpha: 1)
        case .weapon: return UIColor(red: 0.5, green: 1, blue: 0.45, alpha: 1)
        case .alert: return UIColor(red: 1, green: 0.85, blue: 0.2, alpha: 1)
        }
    }

    // MARK: Frame tick (driven by World3D.update)

    private func tick(_ dt: CGFloat) {
        time += Double(dt)
        burstsThisFrame = 0
        corpsesThisFrame = 0
        reapBursts()
        for u in units where !u.root.isHidden { u.animate(time) }
        for e in enemies where !e.root.isHidden { e.actor.animate(time: time) }
        for c in corpses where c.active { c.update(time) }
    }

    func spawnCorpse(at p: SCNVector3, scale: Float) {
        // A big volley can drop dozens of figures in one frame; a few falling bodies sell it.
        guard corpsesThisFrame < 6 else { return }
        corpsesThisFrame += 1
        let c = corpses[corpseIndex]
        corpseIndex = (corpseIndex + 1) % corpses.count
        c.start(at: p, scale: scale, time: time)
    }

    // MARK: GameArt

    func perspective(for size: CGSize) -> Perspective {
        projector.fallbackViewport = size
        return .flat(size: size)
    }

    var drawsBossHealthBar: Bool { true }

    /// Both solve through the steady (unshaken) camera: they map the finger to the squad.
    func screenX(laneX x: CGFloat, atLaneY y: CGFloat) -> CGFloat {
        projector.overlayPoint(mapper.world(CGPoint(x: x, y: y)), stable: true)?.x ?? x
    }

    func laneX(screenX x: CGFloat, atLaneY y: CGFloat) -> CGFloat {
        // Unproject at the screen row where depth y shows (the deck is level, so that row is the
        // same across the bridge).
        guard let row = projector.overlayPoint(mapper.world(CGPoint(x: mapper.centerX, y: y)), stable: true),
              let w = projector.worldPoint(overlay: CGPoint(x: x, y: row.y), stable: true) else { return x }
        return mapper.lane(w).x
    }

    func makeEnvironment() -> GameEnvironment {
        let w = World3D(scene: scene, mapper: mapper, theme: theme, speed: speed)
        w.onTick = { [weak self] dt in self?.tick(dt) }
        world = w
        projector.camera = w.cameraNode
        return w
    }

    func setSquadWeapon(_ weapon: Weapon) {
        self.weapon = weapon
        for u in units { u.setRocketeer(weapon == .rocket) }
    }

    func makeUnit() -> SKNode {
        let u = Unit3D(art: self)
        u.setRocketeer(weapon == .rocket)
        units.append(u)
        return u.mirror
    }

    func makeEnemy() -> SKNode {
        let e = Enemy3D(art: self)
        enemies.append(e)
        return e.mirror
    }

    func skinEnemy(_ node: SKNode, kind: EnemyKind) {
        ((node as? MirrorNode)?.owner as? Enemy3D)?.set(kind: kind)
    }

    func makeHordeBlock() -> HordeVisual { HordeBlock3D(art: self) }
    func makeGate() -> GateVisual { Gate3D(art: self) }

    var bossDepth: (target: CGFloat, closest: CGFloat) { (0.3, 0.24) }

    func playDefeat(at point: CGPoint) {
        world?.showDefeatCrack(at: mapper.world(point))
    }

    func makeBullet() -> SKNode {
        let b = Bullet3D(art: self)
        bullets.append(b)
        return b.mirror
    }

    func skinBullet(_ node: SKNode, weapon: Weapon) {
        ((node as? MirrorNode)?.owner as? Bullet3D)?.set(weapon: weapon)
    }

    func makeBossShot() -> SKNode {
        let n = SCNNode(geometry: Geo.bossShot)
        n.isHidden = true
        scene.rootNode.addChildNode(n)
        let m = MirrorNode()
        m.onPosition = { [mapper] p in n.position = mapper.world(p, height: 0.9) }
        m.onHidden = { h in n.isHidden = h }
        return m
    }

    /// Bursts go through SceneKit particle systems, so logic's pooled particles stay unused.
    func makeParticle() -> SKNode { SKNode() }
    func skinParticle(_ node: SKNode, kind: ParticleKind) {}

    func emitBurst(at point: CGPoint, count: Int, tone: Tone, speed: CGFloat) -> Bool {
        guard burstsThisFrame < 14 else { return true }
        burstsThisFrame += 1
        let pos = mapper.world(point, height: 0.7)
        addParticles(Particles.burst(tone: tone, count: count), at: pos)
        // Volleys landing on the horde flare up in big golden fireballs.
        if tone == .reward, count >= 10 { addParticles(Particles.impactFlash(), at: pos) }
        return true
    }

    /// One-shot particle bursts. SceneKit keeps a finished system attached to the scene, so each
    /// burst gets its own copy of the shared template and is removed once its particles are gone
    /// (otherwise they pile up over a level).
    private var liveBursts: [(system: SCNParticleSystem, until: Double)] = []

    func addParticles(_ template: SCNParticleSystem, at p: SCNVector3) {
        let system = template.copy() as! SCNParticleSystem
        scene.addParticleSystem(system, transform: SCNMatrix4MakeTranslation(p.x, p.y, p.z))
        liveBursts.append((system, time + Double(system.particleLifeSpan + system.particleLifeSpanVariation) + 0.2))
    }

    var liveBurstCount: Int { liveBursts.count }

    private func reapBursts() {
        var i = 0
        while i < liveBursts.count, liveBursts[i].until <= time {
            scene.removeParticleSystem(liveBursts[i].system)
            i += 1
        }
        if i > 0 { liveBursts.removeFirst(i) }
    }

    /// Rockets carry their own smoke trail emitter.
    func emitSmoke(at point: CGPoint) -> Bool { true }

    let textLayout = TextLayout()

    func makeFloatText() -> FloatTextVisual { FloatText3D(overlay: overlay, mapper: mapper, projector: projector, layout: textLayout) }
    func makeSideItem() -> SideItemVisual { SideItem3D(art: self) }

    func makeBoss(_ kind: BossKind) -> BossVisual {
        let b = Boss3D(kind: kind, art: self)
        bosses.append(b)
        return b
    }

    func makeBeam() -> BeamVisual { Beam3D(art: self) }
    func makeShield() -> ShieldVisual { Shield3D(art: self) }
    func makeSquadBadge() -> SquadBadgeVisual {
        let b = SquadBadge3D(overlay: overlay, mapper: mapper, projector: projector)
        textLayout.addObstacle(b.label)
        return b
    }

    func makeBanner() -> BannerVisual {
        let b = Banner3D(overlay: overlay)
        textLayout.addObstacle(b.zone)
        return b
    }
    func makeHitFlash() -> HitFlashVisual { HitFlash3D(overlay: overlay) }
}

// MARK: - Shared geometry

@MainActor
enum Geo {
    static let bolt: SCNGeometry = {
        let g = SCNCapsule(capRadius: 0.1, height: 1.3)
        g.radialSegmentCount = 6
        g.materials = [Mat.glow(UIColor(red: 1, green: 0.82, blue: 0.2, alpha: 1))]
        return g
    }()
    static let pulse: SCNGeometry = {
        let g = SCNSphere(radius: 0.16)
        g.segmentCount = 8
        g.materials = [Mat.glow(UIColor(red: 0.35, green: 0.9, blue: 1, alpha: 1))]
        return g
    }()
    static let arc: SCNGeometry = {
        let g = SCNCapsule(capRadius: 0.09, height: 1.4)
        g.radialSegmentCount = 6
        g.materials = [Mat.glow(UIColor(red: 0.4, green: 0.6, blue: 1, alpha: 1))]
        return g
    }()
    static let rocket: SCNNode = {
        let root = SCNNode()
        let body = SCNCylinder(radius: 0.09, height: 0.55)
        body.radialSegmentCount = 8
        body.materials = [Mat.lit(UIColor(red: 0.3, green: 0.72, blue: 0.3, alpha: 1), .blinn)]
        let b = SCNNode(geometry: body)
        root.addChildNode(b)
        let tip = SCNCone(topRadius: 0, bottomRadius: 0.09, height: 0.2)
        tip.radialSegmentCount = 8
        tip.materials = [Mat.lit(UIColor(white: 0.85, alpha: 1), .blinn)]
        let t = SCNNode(geometry: tip)
        t.position.y = 0.37
        root.addChildNode(t)
        let flame = SCNSphere(radius: 0.1)
        flame.materials = [Mat.glow(UIColor(red: 1, green: 0.6, blue: 0.2, alpha: 1))]
        let f = SCNNode(geometry: flame)
        f.position.y = -0.32
        f.scale = SCNVector3(1, 1.6, 1)
        root.addChildNode(f)
        // Lying along -Z (direction of travel).
        root.eulerAngles.x = -.pi / 2
        let holder = SCNNode()
        holder.addChildNode(root)
        return holder.flattenedClone()
    }()
    private static var streaks: [Weapon: SCNNode] = [:]

    /// A glowing arrow bolt: bright tapered head and a fading trail, built from two crossed
    /// additive quads so it reads from the steep camera and from the side.
    static func streak(_ w: Weapon) -> SCNNode {
        if let hit = streaks[w] { return hit.clone() }
        let (color, length, width): (UIColor, CGFloat, CGFloat) = {
            switch w {
            case .arc: return (UIColor(red: 0.45, green: 0.65, blue: 1, alpha: 1), 3.4, 0.7)
            case .pulse: return (UIColor(red: 0.35, green: 0.95, blue: 1, alpha: 1), 1.6, 0.55)
            default: return (UIColor(red: 1, green: 0.7, blue: 0.06, alpha: 1), 4.4, 1.15)
            }
        }()
        let img = UIGraphicsImageRenderer(size: CGSize(width: 32, height: 160)).image { ctx in
            let cg = ctx.cgContext
            // Trail: fades from the head toward the tail.
            let trail = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(),
                                   colors: [color.cgColor, color.withAlphaComponent(0).cgColor] as CFArray, locations: [0, 1])!
            cg.saveGState()
            cg.addPath(CGPath(rect: CGRect(x: 11, y: 30, width: 10, height: 130), transform: nil))
            cg.clip()
            cg.drawLinearGradient(trail, start: CGPoint(x: 16, y: 30), end: CGPoint(x: 16, y: 160), options: [])
            cg.restoreGState()
            // Head: arrowhead with a white-hot core.
            cg.setFillColor(color.cgColor)
            cg.move(to: CGPoint(x: 16, y: 0)); cg.addLine(to: CGPoint(x: 31, y: 40)); cg.addLine(to: CGPoint(x: 1, y: 40))
            cg.closePath(); cg.fillPath()
            // A pale-gold core keeps the head bright without bleaching the bolt to white.
            cg.setFillColor(color.blended(with: .white, amount: 0.55).cgColor)
            cg.move(to: CGPoint(x: 16, y: 8)); cg.addLine(to: CGPoint(x: 22, y: 32)); cg.addLine(to: CGPoint(x: 10, y: 32))
            cg.closePath(); cg.fillPath()
            cg.fill(CGRect(x: 15, y: 30, width: 2, height: 50))
        }
        let m = SCNMaterial()
        // Alpha-blended rather than additive so the gold stays saturated over the pale deck.
        m.diffuse.contents = img
        m.lightingModel = .constant
        m.blendMode = .alpha
        m.writesToDepthBuffer = false
        m.isDoubleSided = true
        let plane = SCNPlane(width: width, height: length)
        plane.materials = [m]
        let root = SCNNode()
        for roll: Float in [0, .pi / 2] {
            let holder = SCNNode()
            holder.eulerAngles.z = roll
            let q = SCNNode(geometry: plane)
            q.eulerAngles.x = -.pi / 2
            // Head at the bullet's position, trail behind it.
            q.position.z = Float(length) / 2 - 0.2
            holder.addChildNode(q)
            root.addChildNode(holder)
        }
        streaks[w] = root
        return root.clone()
    }

    static let bossShot: SCNGeometry = {
        let g = SCNSphere(radius: 0.32)
        g.segmentCount = 10
        g.materials = [Mat.glow(UIColor(red: 1, green: 0.25, blue: 0.2, alpha: 1))]
        return g
    }()
    static let gun: SCNGeometry = {
        let g = SCNBox(width: 0.07, height: 0.09, length: 0.42, chamferRadius: 0.015)
        g.materials = [Mat.lit(UIColor(white: 0.16, alpha: 1), .blinn)]
        return g
    }()
    static let tube: SCNGeometry = {
        let g = SCNCylinder(radius: 0.08, height: 0.6)
        g.radialSegmentCount = 8
        g.materials = [Mat.lit(UIColor(red: 0.3, green: 0.6, blue: 0.3, alpha: 1), .blinn)]
        return g
    }()
}

@MainActor
enum Particles {
    private static var cache: [String: SCNParticleSystem] = [:]

    static let dot: UIImage = UIGraphicsImageRenderer(size: CGSize(width: 32, height: 32)).image { ctx in
        let colors = [UIColor.white.cgColor, UIColor(white: 1, alpha: 0).cgColor] as CFArray
        let g = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: [0.2, 1])!
        ctx.cgContext.drawRadialGradient(g, startCenter: CGPoint(x: 16, y: 16), startRadius: 0,
                                         endCenter: CGPoint(x: 16, y: 16), endRadius: 16, options: [])
    }

    /// A dot already painted gold: on device the particle tint did not reach these bursts (they
    /// rendered white), so the colour lives in the image.
    static let goldDot: UIImage = UIGraphicsImageRenderer(size: CGSize(width: 32, height: 32)).image { ctx in
        let colors = [UIColor(red: 1, green: 0.85, blue: 0.35, alpha: 1).cgColor,
                      UIColor(red: 1, green: 0.5, blue: 0.05, alpha: 0.8).cgColor,
                      UIColor(red: 1, green: 0.35, blue: 0, alpha: 0).cgColor] as CFArray
        let g = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: [0, 0.45, 1])!
        ctx.cgContext.drawRadialGradient(g, startCenter: CGPoint(x: 16, y: 16), startRadius: 0,
                                         endCenter: CGPoint(x: 16, y: 16), endRadius: 16, options: [])
    }

    static let crystal: UIImage = UIGraphicsImageRenderer(size: CGSize(width: 32, height: 48)).image { ctx in
        let cg = ctx.cgContext
        cg.setFillColor(UIColor(red: 0.75, green: 0.93, blue: 1, alpha: 1).cgColor)
        cg.move(to: CGPoint(x: 16, y: 0)); cg.addLine(to: CGPoint(x: 30, y: 20)); cg.addLine(to: CGPoint(x: 16, y: 48))
        cg.addLine(to: CGPoint(x: 2, y: 20)); cg.closePath(); cg.fillPath()
        cg.setFillColor(UIColor.white.cgColor)
        cg.move(to: CGPoint(x: 16, y: 4)); cg.addLine(to: CGPoint(x: 24, y: 19)); cg.addLine(to: CGPoint(x: 16, y: 26))
        cg.closePath(); cg.fillPath()
    }

    private static func fade() -> SCNParticlePropertyController {
        let a = CAKeyframeAnimation()
        a.values = [1.0, 1.0, 0.0]
        a.keyTimes = [0, 0.4, 1]
        return SCNParticlePropertyController(animation: a)
    }

    /// A big, short-lived golden fireball where a volley lands, like the reference's impact bursts:
    /// a few large additive glows that swell and fade in a quarter of a second.
    static func impactFlash() -> SCNParticleSystem {
        if let hit = cache["impact"] { return hit }
        let p = SCNParticleSystem()
        p.loops = false
        p.emissionDuration = 0
        p.birthRate = 5
        p.particleLifeSpan = 0.28
        p.particleLifeSpanVariation = 0.08
        p.particleVelocity = 1.6
        p.particleVelocityVariation = 1
        p.emittingDirection = SCNVector3(0, 1, 0)
        p.spreadingAngle = 80
        p.particleSize = 0.7
        p.particleSizeVariation = 0.25
        p.particleImage = goldDot
        p.particleColor = UIColor(white: 1, alpha: 0.75)
        // Alpha, not additive: dozens of overlapping flashes under bloom otherwise blow out to white.
        p.blendMode = .alpha
        p.isLightingEnabled = false
        let grow = CAKeyframeAnimation()
        grow.values = [0.5, 1.4, 1.8]
        grow.keyTimes = [0, 0.5, 1]
        p.propertyControllers = [.opacity: fade(), .size: SCNParticlePropertyController(animation: grow)]
        cache["impact"] = p
        return p
    }

    static func burst(tone: Tone, count: Int) -> SCNParticleSystem {
        let bucket = count <= 2 ? 3 : count <= 6 ? 8 : count <= 12 ? 14 : count <= 24 ? 24 : 44
        let key = "\(tone)-\(bucket)"
        if let hit = cache[key] { return hit }
        let p = SCNParticleSystem()
        p.loops = false
        p.emissionDuration = 0
        p.birthRate = CGFloat(bucket)
        if tone == .squad && bucket >= 14 {
            // Collected squad tiles shatter into icy blue crystal shards.
            p.particleLifeSpan = 0.75
            p.particleLifeSpanVariation = 0.2
            p.particleVelocity = 6
            p.particleVelocityVariation = 3
            p.emittingDirection = SCNVector3(0, 1, 0)
            p.spreadingAngle = 70
            p.acceleration = SCNVector3(0, -14, 0)
            p.particleSize = 0.32
            p.particleSizeVariation = 0.12
            p.particleAngleVariation = 180
            p.particleAngularVelocityVariation = 400
            p.particleImage = crystal
            p.particleColor = UIColor(red: 0.6, green: 0.88, blue: 1, alpha: 1)
            p.blendMode = .additive
            p.isLightingEnabled = false
            p.propertyControllers = [.opacity: fade()]
            cache[key] = p
            return p
        }
        p.particleLifeSpan = bucket > 20 ? 0.6 : 0.38
        p.particleLifeSpanVariation = 0.15
        p.particleVelocity = bucket > 20 ? 7 : 4
        p.particleVelocityVariation = 3
        p.emittingDirection = SCNVector3(0, 1, 0)
        p.spreadingAngle = 180
        p.acceleration = SCNVector3(0, -12, 0)
        // Golden hit flashes on the horde read big, like the reference's impact bursts.
        p.particleSize = bucket > 20 || tone == .reward ? 0.24 : 0.13
        p.particleSizeVariation = 0.06
        // Additive gold piles up to white under bloom where kills overlap, so hits on the horde
        // blend normally (with the gold painted into the image) and stay gold however many land.
        p.particleImage = tone == .reward ? goldDot : dot
        p.particleColor = tone == .reward ? .white : Art3D.color(tone)
        p.blendMode = tone == .reward ? .alpha : .additive
        p.isLightingEnabled = false
        p.sortingMode = .none
        p.propertyControllers = [.opacity: fade()]
        cache[key] = p
        return p
    }

    /// Wood splinters for a broken gate.
    static func splinters() -> SCNParticleSystem {
        if let hit = cache["splinters"] { return hit }
        let p = SCNParticleSystem()
        p.loops = false
        p.emissionDuration = 0
        p.birthRate = 26
        p.particleLifeSpan = 0.9
        p.particleLifeSpanVariation = 0.2
        p.particleVelocity = 7
        p.particleVelocityVariation = 3
        p.emittingDirection = SCNVector3(0, 1, 0.4)
        p.spreadingAngle = 70
        p.acceleration = SCNVector3(0, -16, 0)
        p.particleSize = 0.22
        p.particleSizeVariation = 0.1
        p.particleAngleVariation = 180
        p.particleAngularVelocityVariation = 500
        p.particleImage = splinter
        p.particleColor = UIColor(red: 0.62, green: 0.42, blue: 0.24, alpha: 1)
        p.isLightingEnabled = false
        p.propertyControllers = [.opacity: fade()]
        cache["splinters"] = p
        return p
    }

    static let splinter: UIImage = UIGraphicsImageRenderer(size: CGSize(width: 16, height: 48)).image { ctx in
        UIColor.white.setFill()
        ctx.cgContext.fill(CGRect(x: 4, y: 0, width: 8, height: 48))
    }

    static func smokeTrail() -> SCNParticleSystem {
        let p = SCNParticleSystem()
        p.loops = true
        p.birthRate = 0
        p.particleLifeSpan = 0.4
        p.particleVelocity = 0.4
        p.spreadingAngle = 40
        p.particleSize = 0.1
        p.particleImage = dot
        p.particleColor = UIColor(white: 0.8, alpha: 0.35)
        p.blendMode = .alpha
        p.isLightingEnabled = false
        let grow = CAKeyframeAnimation()
        grow.values = [0.6, 2.4]
        p.propertyControllers = [.opacity: fade(), .size: SCNParticlePropertyController(animation: grow)]
        return p
    }
}

// MARK: - Squad

@MainActor
final class Unit3D {
    let mirror = MirrorNode()
    let root = SCNNode()
    let actor: PoseActor
    private let gun = SCNNode(geometry: Geo.gun)
    private let tube = SCNNode(geometry: Geo.tube)
    private var rocketeer = false
    static let height: Float = 2.9
    private static var tinted = false

    /// Clip3's knights from the high camera: bright blue helmets with a glossy highlight over
    /// deep blue armour, faces showing. The skin carries the colours; the material adds the sheen
    /// and a touch of self-light so the helmets don't sink to navy in the shade.
    private static func tintBlue(_ set: PoseSet?) {
        guard !tinted, let set else { return }
        tinted = true
        for g in set.frames {
            for m in g.materials {
                m.lightingModel = .blinn
                m.multiply.contents = UIColor.white
                m.specular.contents = UIColor(white: 0.75, alpha: 1)
                m.shininess = 0.45
                m.emission.contents = UIColor(red: 0.03, green: 0.07, blue: 0.16, alpha: 1)
            }
        }
    }

    init(art: Art3D) {
        let knight = Art3D.poses("soldier_shoot", skin: "skin_knight")
        Self.tintBlue(knight)
        actor = PoseActor(poses: knight ?? PoseSet(frames: [SCNBox()], sockets: [], fps: 1, minBound: .zero, maxBound: .one),
                          height: Self.height, facing: .pi)
        actor.timeOffset = Double.random(in: 0...1)
        actor.body.castsShadow = true
        root.addChildNode(actor.root)
        root.addChildNode(gun)
        tube.eulerAngles.x = .pi / 2
        tube.isHidden = true
        root.addChildNode(tube)
        root.isHidden = true
        art.scene.rootNode.addChildNode(root)
        let mapper = art.mapper
        mirror.onPosition = { [root] p in root.position = mapper.world(p) }
        mirror.onHidden = { [root] h in root.isHidden = h }
    }

    func setRocketeer(_ on: Bool) {
        guard on != rocketeer else { return }
        rocketeer = on
        // The squad keeps its blue uniform; only the weapon changes.
        gun.isHidden = on
        tube.isHidden = !on
    }

    func animate(_ time: Double) {
        actor.animate(time: time)
        // Hold the weapon at the right hand (translation only, pointing down the bridge).
        if let m = actor.socketTransform() {
            let p = SCNVector3(m.columns.3.x, m.columns.3.y, m.columns.3.z)
            gun.position = SCNVector3(p.x, p.y, p.z - 0.12)
            tube.position = SCNVector3(p.x, p.y + 0.12, p.z - 0.05)
        } else {
            gun.position = SCNVector3(0.12, 0.55, -0.3)
        }
    }
}

// MARK: - Horde

@MainActor
final class Enemy3D {
    /// The brute's source skin is tan; tint it so tanks march as part of the red horde.
    static let redBrute: PoseSet? = {
        guard let base = Art3D.poses("brute_walk", skin: "skin_brute") else { return nil }
        // The texture's tan multiplied toward red read as brown specks in the carpet; brutes are
        // painted the horde's red, a shade deeper so the big figures still stand out.
        let mats = base.frames[0].materials.map { m -> SCNMaterial in
            let c = m.copy() as! SCNMaterial
            c.lightingModel = .blinn
            c.diffuse.contents = UIColor(red: 0.82, green: 0.07, blue: 0.07, alpha: 1)
            c.multiply.contents = UIColor.white
            c.specular.contents = UIColor(white: 0.5, alpha: 1)
            c.shininess = 0.4
            c.emission.contents = UIColor(red: 0.3, green: 0.0, blue: 0.0, alpha: 1)
            return c
        }
        return base.reskinned(mats)
    }()

    let mirror = MirrorNode()
    let root = SCNNode()
    let actor: PoseActor
    private var kind = EnemyKind.grunt
    private var everShown = false
    private let grunt = Art3D.poses("zombie_walk", skin: "skin_zombie")
    private let runner = Art3D.poses("soldier_run", skin: "skin_zombie")
    private let tank = Enemy3D.redBrute
    private var height: Float = 1.35

    init(art: Art3D) {
        actor = PoseActor(poses: grunt ?? PoseSet(frames: [SCNBox()], sockets: [], fps: 1, minBound: .zero, maxBound: .one), height: height)
        actor.timeOffset = Double.random(in: 0...2)
        actor.body.castsShadow = true
        root.addChildNode(actor.root)
        root.isHidden = true
        art.scene.rootNode.addChildNode(root)
        let mapper = art.mapper
        mirror.owner = self
        mirror.onPosition = { [root] p in root.position = mapper.world(p) }
        mirror.onHidden = { [weak self, weak art] h in
            guard let self else { return }
            self.root.isHidden = h
            if h, self.everShown { art?.spawnCorpse(at: self.root.position, scale: self.height / 1.35) }
            if !h { self.everShown = true }
        }
    }

    func set(kind: EnemyKind) {
        guard kind != self.kind else { return }
        self.kind = kind
        let pair: (PoseSet?, Float) = {
            switch kind {
            case .grunt: return (grunt, 1.35)
            case .runner: return (runner, 1.25)
            case .tank: return (tank, 2.1)
            }
        }()
        height = pair.1
        if let set = pair.0 { actor.setPoses(set, height: height) }
        actor.speed = kind == .runner ? 1.4 : 1
    }
}

@MainActor
final class Corpse3D {
    let root = SCNNode()
    private let body = SCNNode()
    private let poses: PoseSet?
    private var start = 0.0
    private(set) var active = false

    init(art: Art3D) {
        poses = Art3D.poses("zombie_death", skin: "skin_zombie")
        Self.paintRed(poses)
        if let p = poses {
            let s = 1.35 / max(p.height, 0.0001)
            body.scale = SCNVector3(s, s, s)
            let c = (p.minBound + p.maxBound) * 0.5
            body.pivot = SCNMatrix4MakeTranslation(c.x, p.minBound.y, c.z)
        }
        root.addChildNode(body)
        root.isHidden = true
        art.scene.rootNode.addChildNode(root)
    }

    private static var painted = false

    /// Fallen figures keep the horde's red; the pale zombie skin read as white flecks under bloom.
    private static func paintRed(_ set: PoseSet?) {
        guard !painted, let set else { return }
        painted = true
        let m = SCNMaterial()
        m.lightingModel = .blinn
        m.diffuse.contents = UIColor(red: 0.8, green: 0.06, blue: 0.06, alpha: 1)
        m.emission.contents = UIColor(red: 0.25, green: 0, blue: 0, alpha: 1)
        for g in set.frames { g.materials = [m] }
    }

    func start(at p: SCNVector3, scale: Float, time: Double) {
        guard let poses else { return }
        root.position = p
        root.scale = SCNVector3(scale, scale, scale)
        root.isHidden = false
        start = time
        active = true
        body.geometry = poses.frames[0]
    }

    func update(_ time: Double) {
        guard let poses else { return }
        let t = time - start
        let f = min(Int(t * poses.fps), poses.frames.count - 1)
        body.geometry = poses.frames[f]
        // Lie there briefly, then sink away (the bridge keeps scrolling under them).
        if t > 0.75 { root.position.y = -Float(t - 0.75) * 2.2 }
        if t > 1.15 {
            active = false
            root.isHidden = true
            root.position.y = 0
        }
    }
}

// MARK: - Shots

@MainActor
final class Bullet3D {
    let mirror = MirrorNode()
    let root = SCNNode()
    private let shape = SCNNode()
    private let trail = Particles.smokeTrail()
    private var weapon: Weapon?

    init(art: Art3D) {
        root.addChildNode(shape)
        root.isHidden = true
        root.addParticleSystem(trail)
        art.scene.rootNode.addChildNode(root)
        let mapper = art.mapper
        mirror.owner = self
        mirror.onPosition = { [root] p in root.position = mapper.world(p, height: 0.65) }
        mirror.onHidden = { [root, trail] h in
            root.isHidden = h
            if h { trail.birthRate = 0 }
        }
        mirror.onRotation = { [root] r in root.eulerAngles.y = Float(r) }
    }

    func set(weapon: Weapon) {
        trail.birthRate = weapon == .rocket ? 22 : 0
        guard weapon != self.weapon else { return }
        self.weapon = weapon
        shape.childNodes.forEach { $0.removeFromParentNode() }
        shape.geometry = nil
        shape.eulerAngles = SCNVector3Zero
        switch weapon {
        case .blaster:
            shape.addChildNode(Geo.streak(.blaster))
        case .pulse:
            shape.geometry = Geo.pulse
            shape.addChildNode(Geo.streak(.pulse))
        case .arc:
            shape.addChildNode(Geo.streak(.arc))
        case .rocket:
            shape.addChildNode(Geo.rocket.clone())
        }
    }
}

// MARK: - Side lanes

@MainActor
final class SideItem3D: SideItemVisual {
    let mirror = MirrorNode()
    var node: SKNode { mirror }
    let root = SCNNode()
    private let content = SCNNode()
    private let label = SCNNode()
    private let labelMat = SCNMaterial()
    /// Number tiles lean back like signs so every face in a packed column shows its numeral.
    private let lean = SCNNode()
    private let hpPlate = SCNNode()
    private let hpMat = SCNMaterial()
    private var item = SideItem.add(1)
    private var shownHP = -1
    private var laneWidth: CGFloat = 0
    private var depth: Float = 1.3
    private var hpHeight: Float = 1.0
    private let mapper: WorldMapper
    /// Additive red glow over a minus tile's face; only built for minus tiles, shown by `setWarning`.
    private var warnNode: SCNNode?
    private var warning = false

    init(art: Art3D) {
        mapper = art.mapper
        root.addChildNode(lean)
        lean.addChildNode(content)
        for (n, m) in [(label, labelMat), (hpPlate, hpMat)] {
            m.lightingModel = .constant
            m.writesToDepthBuffer = false
            m.isDoubleSided = true
            let g = SCNPlane(width: 1, height: 1)
            g.materials = [m]
            n.geometry = g
            // Depth-tested like the slabs: a slab in front hides the numeral behind it instead
            // of the numeral painting over it.
            (n === label ? lean : root).addChildNode(n)
        }
        root.isHidden = true
        art.scene.rootNode.addChildNode(root)
        mirror.onPosition = { [root, mapper] p in root.position = mapper.world(p) }
        mirror.onHidden = { [root] h in root.isHidden = h }
    }

    func configure(item: SideItem) {
        self.item = item
        shownHP = -1
        laneWidth = 0          // rebuild at the next update, when the lane width is known
    }

    func update(hp: Double, maxHP: Double, laneWidth: CGFloat, depthScale: CGFloat) {
        if laneWidth != self.laneWidth {
            self.laneWidth = laneWidth
            build(width: Float(laneWidth) * mapper.k * 0.9)
        }
        let v = Int(max(hp, 0).rounded(.up))
        if v != shownHP, hasPlate {
            shownHP = v
            setText(hpPlate, hpMat, "\(v)", height: hpHeight, fill: .white)
        }
        // Struck tiles bob a little so hits read even without numbers.
        let hurt = Float(1 - max(hp, 0) / max(maxHP, 1))
        content.position.y = -hurt * 0.08
        if isNumberTile {
            // Each slab tips back a little toward the camera, so in a packed column the numeral
            // on its upper face still clears the slab in front, near and far (the camera looks
            // along the far bridge at a shallow angle and down on the near one), while the
            // column still reads as upright slabs like clip3.
            let cam = World3D.cameraPosition
            let elevation = atan2(cam.y - 1.2, cam.z - root.position.z)
            lean.eulerAngles.x = -min(elevation * 0.6, 0.75)
        }
    }

    func setWarning(_ on: Bool, time: Double, steady: Bool) {
        guard let warnNode else { return }
        if on != warning {
            warning = on
            warnNode.isHidden = !on
            // Size change as well as colour, so the warning does not depend on seeing red.
            label.scale = on ? SCNVector3(1.2, 1.2, 1.2) : SCNVector3(1, 1, 1)
        }
        if on { warnNode.opacity = steady ? 0.6 : 0.2 + 0.5 * (0.5 + 0.5 * CGFloat(sin(time * 4 * .pi))) }
    }

    private var isNumberTile: Bool {
        switch item {
        case .add, .multiply, .subtract, .coins: return true
        default: return false
        }
    }

    private var isBigReward: Bool {
        switch item {
        case .coins(let c): return c >= 50
        case .add(let n): return n >= 20
        default: return false
        }
    }

    private var hasPlate: Bool {
        switch item {
        case .power, .weapon, .airStrike: return true
        default: return false
        }
    }

    private func setText(_ n: SCNNode, _ m: SCNMaterial, _ text: String, height: Float, fill: UIColor) {
        let img = OutlinedText.image(text, size: 64, fill: fill)
        m.diffuse.contents = img
        let plane = n.geometry as! SCNPlane
        plane.height = CGFloat(height)
        plane.width = CGFloat(height) * img.size.width / img.size.height
    }

    private func build(width w: Float) {
        content.childNodes.forEach { $0.removeFromParentNode() }
        content.scale = SCNVector3(1, 1, 1)
        hpPlate.isHidden = !hasPlate
        label.isHidden = false
        label.scale = SCNVector3(1, 1, 1)
        warnNode = nil
        warning = false
        lean.eulerAngles.x = 0
        lean.position.z = 0
        // Labels lean back toward the high camera so numerals read like the reference tiles.
        label.eulerAngles.x = -1.05
        hpPlate.eulerAngles.x = -0.75
        hpHeight = 1.0
        switch item {
        case .add, .multiply, .subtract, .coins:
            let color: UIColor
            switch item {
            case .add: color = UIColor(red: 0.2, green: 0.5, blue: 0.98, alpha: 1)
            case .multiply: color = UIColor(red: 0.25, green: 0.78, blue: 0.35, alpha: 1)
            case .subtract: color = UIColor(red: 0.9, green: 0.22, blue: 0.2, alpha: 1)
            default: color = UIColor(red: 1, green: 0.76, blue: 0.12, alpha: 1)
            }
            // Tall glossy number slabs standing in a tight column, big numerals on the face.
            // Big rewards (the reference's +99s) stand taller than the +1 / +5 filler.
            depth = 0.75
            let tw = w * 1.02
            let h = Tiles.tileHeight(width: tw) * (isBigReward ? 1.3 : 1)
            content.addChildNode(Tiles.tile(width: tw, height: h, depth: depth, color: color))
            lean.position.z = 0.6
            label.eulerAngles.x = 0
            // The numeral sits high on the face: that part shows over the slab in front.
            label.position = SCNVector3(0, h * 0.66, depth / 2 + 0.05)
            setText(label, labelMat, item.label, height: min(h * 0.5, tw * 0.42), fill: .white)
            if case .subtract = item, Experiments.isOn(.hazardTelegraph) {
                let plane = SCNPlane(width: CGFloat(tw) * 1.08, height: CGFloat(h) * 1.08)
                let m = SCNMaterial()
                m.lightingModel = .constant
                m.diffuse.contents = UIColor(red: 1, green: 0.5, blue: 0.35, alpha: 1)
                m.blendMode = .add
                m.writesToDepthBuffer = false
                plane.materials = [m]
                let n = SCNNode(geometry: plane)
                n.position = SCNVector3(0, h / 2, depth / 2 + 0.03)
                n.isHidden = true
                content.addChildNode(n)
                warnNode = n
            }
        case .power(let power):
            // Pickups are scaled up to read at the same size as the number tiles around them.
            content.scale = SCNVector3(2, 2, 2)
            content.addChildNode(Tiles.powerCrate(power))
            // The pickup's name pops up when it is taken; on the bridge it shows only its HP, low
            // on its front so it can't lie over the tile behind it in the column.
            label.isHidden = true
            hpHeight = 1.2
            hpPlate.position = SCNVector3(0, 0.6, 1.6)
        case .weapon(let wpn):
            content.scale = SCNVector3(2, 2, 2)
            content.addChildNode(Tiles.barrel(icon: wpn))
            label.isHidden = true
            hpHeight = 1.2
            hpPlate.position = SCNVector3(0, 0.6, 1.8)
        case .airStrike:
            content.scale = SCNVector3(2, 2, 2)
            content.addChildNode(AirStrikeProps.crate())
            label.isHidden = true
            hpHeight = 1.2
            hpPlate.position = SCNVector3(0, 0.6, 1.6)
        }
    }
}

/// Prop builders for the side lanes, cached and cloned so spawning never rebuilds geometry.
@MainActor
enum Tiles {
    private static var cache: [String: SCNNode] = [:]

    private static func cached(_ key: String, _ make: () -> SCNNode) -> SCNNode {
        if let hit = cache[key] { return hit.clone() }
        let n = make()
        cache[key] = n
        return n.clone()
    }

    static func tileHeight(width: Float) -> Float { width * 0.8 }

    static func tile(width: Float, height h: Float, depth: Float, color: UIColor) -> SCNNode {
        cached("tile-\(width)-\(h)-\(depth)-\(color.description)") {
            let root = SCNNode()
            let g = SCNBox(width: CGFloat(width), height: CGFloat(h), length: CGFloat(depth) - 0.1, chamferRadius: min(0.22, CGFloat(depth) * 0.3))
            g.chamferSegmentCount = 3
            let m = Mat.lit(color, .blinn)
            m.specular.contents = UIColor(white: 0.85, alpha: 1)
            m.shininess = 0.6
            m.emission.contents = color.blended(with: .black, amount: 0.7)
            g.materials = [m]
            let body = SCNNode(geometry: g)
            body.position.y = h / 2
            root.addChildNode(body)
            // Lighter rim on the front face, like a framed sign.
            let rim = SCNBox(width: CGFloat(width) - 0.18, height: CGFloat(h) - 0.18, length: 0.06, chamferRadius: 0.08)
            let rm = Mat.lit(color.blended(with: .white, amount: 0.35), .blinn)
            rm.emission.contents = color.blended(with: .black, amount: 0.55)
            rim.materials = [rm]
            let r = SCNNode(geometry: rim)
            r.position = SCNVector3(0, h / 2, depth / 2 - 0.04)
            root.addChildNode(r)
            let inner = SCNBox(width: CGFloat(width) - 0.42, height: CGFloat(h) - 0.42, length: 0.06, chamferRadius: 0.06)
            inner.materials = [m]
            let i = SCNNode(geometry: inner)
            i.position = SCNVector3(0, h / 2, depth / 2 - 0.01)
            root.addChildNode(i)
            let flat = root.flattenedClone()
            flat.castsShadow = true
            return flat
        }
    }

    static let wallHeight: Float = 2.3

    /// A wall segment like clip3's: a row of iron-framed wooden crates between stone posts with
    /// spiked iron caps.
    static func barricade(width: Float) -> SCNNode {
        cached("barricade-\(width)") {
            let root = SCNNode()
            let h = wallHeight
            let crates = max(1, Int((width / 2.3).rounded()))
            let cw = width / Float(crates)
            let wood = Mat.textured("crate_wood", repeatU: 1, repeatV: 1)
            // The sun comes from behind the wall, so its face is in shade: a little self-light
            // keeps the planks and iron frames reading like clip3's crates.
            wood.emission.contents = UIColor(red: 0.3, green: 0.2, blue: 0.11, alpha: 1)
            let crate = SCNBox(width: CGFloat(cw) - 0.06, height: CGFloat(h), length: 0.9, chamferRadius: 0.05)
            crate.materials = [wood]
            for i in 0..<crates {
                let n = SCNNode(geometry: crate)
                n.position = SCNVector3(-width / 2 + cw * (Float(i) + 0.5), h / 2, 0)
                root.addChildNode(n)
            }
            // Dark iron rail along the top.
            let iron = Mat.lit(UIColor(white: 0.3, alpha: 1), .blinn)
            iron.specular.contents = UIColor(white: 0.7, alpha: 1)
            let rail = SCNBox(width: CGFloat(width), height: 0.16, length: 1.0, chamferRadius: 0.04)
            rail.materials = [iron]
            let r = SCNNode(geometry: rail)
            r.position = SCNVector3(0, h + 0.04, 0)
            root.addChildNode(r)
            // Stone posts at both ends and between every few crates.
            let stone = Mat.textured("stone_wall", repeatU: 0.5, repeatV: 1)
            stone.multiply.contents = UIColor(white: 0.85, alpha: 1)
            let steel = Mat.lit(UIColor(white: 0.62, alpha: 1), .blinn)
            steel.specular.contents = UIColor.white
            var posts: [Float] = [-width / 2, width / 2]
            if crates >= 4 { for i in stride(from: 2, to: crates - 1, by: 2) { posts.append(-width / 2 + cw * Float(i)) } }
            for x in posts {
                let post = SCNBox(width: 0.62, height: CGFloat(h) + 0.5, length: 1.15, chamferRadius: 0.06)
                post.materials = [stone]
                let p = SCNNode(geometry: post)
                p.position = SCNVector3(x, (h + 0.5) / 2, 0)
                root.addChildNode(p)
                let cap = SCNPyramid(width: 0.78, height: 0.3, length: 1.3)
                cap.materials = [iron]
                let c = SCNNode(geometry: cap)
                c.position = SCNVector3(x, h + 0.5, 0)
                root.addChildNode(c)
                let spike = SCNCone(topRadius: 0, bottomRadius: 0.17, height: 0.75)
                spike.radialSegmentCount = 8
                spike.materials = [steel]
                let sp = SCNNode(geometry: spike)
                sp.position = SCNVector3(x, h + 1.05, 0)
                root.addChildNode(sp)
            }
            let flat = root.flattenedClone()
            flat.castsShadow = true
            return flat
        }
    }

    /// Grey steel number plate with a darker bevelled rim, like clip3's "300" wall plate.
    static func board(width: Float, height: Float) -> SCNNode {
        cached("board-\(width)-\(height)") {
            let root = SCNNode()
            let rimMat = Mat.lit(UIColor(white: 0.3, alpha: 1), .blinn)
            rimMat.specular.contents = UIColor(white: 0.6, alpha: 1)
            let rim = SCNBox(width: CGFloat(width), height: CGFloat(height), length: 0.16, chamferRadius: 0.12)
            rim.materials = [rimMat]
            root.addChildNode(SCNNode(geometry: rim))
            let faceMat = Mat.lit(UIColor(red: 0.5, green: 0.52, blue: 0.56, alpha: 1), .blinn)
            faceMat.specular.contents = UIColor(white: 0.45, alpha: 1)
            faceMat.emission.contents = UIColor(white: 0.12, alpha: 1)
            let face = SCNBox(width: CGFloat(width) - 0.22, height: CGFloat(height) - 0.22, length: 0.18, chamferRadius: 0.08)
            face.materials = [faceMat]
            let f = SCNNode(geometry: face)
            f.position.z = 0.02
            root.addChildNode(f)
            // Rivets in the corners.
            let bolt = SCNSphere(radius: 0.07)
            bolt.segmentCount = 6
            bolt.materials = [rimMat]
            for sx: Float in [-1, 1] {
                for sy: Float in [-1, 1] {
                    let n = SCNNode(geometry: bolt)
                    n.position = SCNVector3(sx * (width / 2 - 0.22), sy * (height / 2 - 0.2), 0.12)
                    root.addChildNode(n)
                }
            }
            return root.flattenedClone()
        }
    }

    /// Each power-up's own colour, so the crates read apart at a glance (and from the number
    /// tiles: blue +N, green xN, red -N, gold coins).
    nonisolated static func powerColor(_ power: PowerUp) -> UIColor {
        switch power {
        case .rapid: return UIColor(red: 1, green: 0.5, blue: 0.08, alpha: 1)
        case .overcharge: return UIColor(red: 0.92, green: 0.16, blue: 0.62, alpha: 1)
        case .spread: return UIColor(red: 0.56, green: 0.32, blue: 1, alpha: 1)
        case .shield: return UIColor(red: 0.1, green: 0.85, blue: 0.85, alpha: 1)
        }
    }

    /// A glossy power-up crate in the power's colour with its icon on a badge that leans back
    /// toward the camera, standing proud of the crate's top so it shows over the tile in front.
    static func powerCrate(_ power: PowerUp) -> SCNNode {
        cached("power-\(power.rawValue)") {
            let root = SCNNode()
            let color = powerColor(power)
            let body = SCNBox(width: 1.15, height: 1.05, length: 0.9, chamferRadius: 0.12)
            body.chamferSegmentCount = 3
            let m = Mat.lit(color, .blinn)
            m.specular.contents = UIColor(white: 0.85, alpha: 1)
            m.shininess = 0.6
            m.emission.contents = color.blended(with: .black, amount: 0.6)
            body.materials = [m]
            let b = SCNNode(geometry: body)
            b.position.y = 0.525
            root.addChildNode(b)
            // Dark bands round the crate, like the reference's supply crates.
            let band = Mat.lit(UIColor(white: 0.18, alpha: 1), .blinn)
            for y: Float in [0.18, 0.87] {
                let g = SCNBox(width: 1.19, height: 0.08, length: 0.94, chamferRadius: 0.03)
                g.materials = [band]
                let n = SCNNode(geometry: g)
                n.position.y = y
                root.addChildNode(n)
            }
            let iconMat = SCNMaterial()
            iconMat.diffuse.contents = PowerIcon.image(power)
            iconMat.lightingModel = .constant
            iconMat.isDoubleSided = true
            let icon = SCNNode(geometry: SCNPlane(width: 0.86, height: 0.86))
            icon.geometry?.materials = [iconMat]
            icon.position = SCNVector3(0, 1.12, 0.3)
            icon.eulerAngles.x = -0.75
            root.addChildNode(icon)
            let flat = root.flattenedClone()
            flat.castsShadow = true
            return flat
        }
    }

    static func barrel(icon: Weapon) -> SCNNode {
        cached("barrel-\(icon.rawValue)") {
            let root = SCNNode()
            let red = Mat.lit(UIColor(red: 0.82, green: 0.15, blue: 0.12, alpha: 1), .blinn)
            red.specular.contents = UIColor(white: 0.5, alpha: 1)
            let band = Mat.lit(UIColor(white: 0.25, alpha: 1), .blinn)
            let body = SCNCylinder(radius: 0.62, height: 1.45)
            body.radialSegmentCount = 16
            body.materials = [red]
            let b = SCNNode(geometry: body)
            b.position.y = 0.73
            root.addChildNode(b)
            for y: Float in [0.25, 1.2] {
                let ring = SCNTube(innerRadius: 0.6, outerRadius: 0.66, height: 0.1)
                ring.radialSegmentCount = 16
                ring.materials = [band]
                let r = SCNNode(geometry: ring)
                r.position.y = y
                root.addChildNode(r)
            }
            // Weapon icon disc on the front.
            let disc = SCNCylinder(radius: 0.38, height: 0.04)
            disc.radialSegmentCount = 16
            let iconMat = SCNMaterial()
            iconMat.diffuse.contents = WeaponIcon.image(icon)
            iconMat.lightingModel = .constant
            disc.materials = [Mat.lit(.white), iconMat, Mat.lit(.white)]
            let d = SCNNode(geometry: disc)
            d.eulerAngles.x = .pi / 2
            d.position = SCNVector3(0, 0.78, 0.62)
            root.addChildNode(d)
            let flat = root.flattenedClone()
            flat.castsShadow = true
            return flat
        }
    }
}

/// White badge with the power-up's symbol in its colour, ringed in that colour.
enum PowerIcon {
    static func image(_ p: PowerUp) -> UIImage {
        let color = Tiles.powerColor(p)
        return UIGraphicsImageRenderer(size: CGSize(width: 128, height: 128)).image { ctx in
            color.setFill()
            ctx.cgContext.fillEllipse(in: CGRect(x: 0, y: 0, width: 128, height: 128))
            UIColor(white: 0.97, alpha: 1).setFill()
            ctx.cgContext.fillEllipse(in: CGRect(x: 9, y: 9, width: 110, height: 110))
            let cfg = UIImage.SymbolConfiguration(pointSize: 62, weight: .black)
            if let s = UIImage(systemName: p.symbol, withConfiguration: cfg)?.withTintColor(color.blended(with: .black, amount: 0.15),
                                                                                             renderingMode: .alwaysOriginal) {
                s.draw(in: CGRect(x: 64 - s.size.width / 2, y: 64 - s.size.height / 2, width: s.size.width, height: s.size.height))
            }
        }
    }
}

enum WeaponIcon {
    static func image(_ w: Weapon) -> UIImage {
        let symbol: String
        switch w {
        case .blaster: symbol = "scope"
        case .pulse: symbol = "dot.radiowaves.right"
        case .rocket: symbol = "flame.fill"
        case .arc: symbol = "bolt.fill"
        }
        return UIGraphicsImageRenderer(size: CGSize(width: 128, height: 128)).image { ctx in
            UIColor(white: 0.97, alpha: 1).setFill()
            ctx.cgContext.fillEllipse(in: CGRect(x: 0, y: 0, width: 128, height: 128))
            let cfg = UIImage.SymbolConfiguration(pointSize: 70, weight: .black)
            if let s = UIImage(systemName: symbol, withConfiguration: cfg)?.withTintColor(UIColor(red: 0.75, green: 0.1, blue: 0.1, alpha: 1), renderingMode: .alwaysOriginal) {
                s.draw(in: CGRect(x: 64 - s.size.width / 2, y: 64 - s.size.height / 2, width: s.size.width, height: s.size.height))
            }
        }
    }
}

// MARK: - Gates

/// One segment of the wooden wall across the bridge (a side lane, or the middle gate that holds
/// the horde) with a dark plate carrying its HP in big numerals, like the reference's "300" wall.
@MainActor
final class Gate3D: GateVisual {
    private let dummy = SKNode()
    var node: SKNode { dummy }
    let root = SCNNode()
    private let content = SCNNode()
    /// Where the numerals stand on the plate. They are drawn in the overlay, fitted to this
    /// spot's projection each frame, so hit sparks flying up in front of the wall can't cover them.
    private let number = SCNNode()
    private let numberLabel = SKLabelNode()
    /// Overlay depth of the numerals: over the 3D scene (and its hit particles), under floating
    /// text, the boss bar, banners and the hit flash.
    static let numeralZ: CGFloat = 20
    private var numberSize = CGSize(width: 1, height: 1)
    private var textSize = CGSize(width: 1, height: 1)
    private weak var art: Art3D?
    private var builtWidth: Float = 0
    private var plateWidth: Float = 1
    private var plateHeight: Float = 1
    private var shownHP = -1
    private var lastText = 0.0

    init(art: Art3D) {
        self.art = art
        root.addChildNode(content)
        content.addChildNode(number)
        root.isHidden = true
        art.scene.rootNode.addChildNode(root)
        numberLabel.isHidden = true
        numberLabel.verticalAlignmentMode = .center
        numberLabel.zPosition = Self.numeralZ
        art.overlay.addChild(numberLabel)
    }

    func update(y: CGFloat, side: CGFloat, hp: Double, maxHP: Double, perspective: Perspective) {
        guard let art else { return }
        let m = art.mapper
        let middle = side == 0
        // The segments meet at shared posts, so the wall reads as one across the whole bridge,
        // parapet to parapet.
        let span = middle ? m.laneEdge * 2 : m.roadHalf - m.laneEdge
        let width = middle ? span : span + 0.3
        // The middle gate carries the big plate; the side panels a smaller one.
        plateWidth = middle ? min(5.6, span * 0.45) : span * 0.82
        plateHeight = middle ? 2.3 : 1.45
        if width != builtWidth {
            builtWidth = width
            content.childNodes.filter { $0 !== number }.forEach { $0.removeFromParentNode() }
            let wall = Tiles.barricade(width: width)
            content.addChildNode(wall)
            // Plate fixed to the front of the wall, standing proud of its top and tipped toward
            // the camera so the numerals read big, like "300".
            let top = Tiles.wallHeight
            let plateY = middle ? top + 0.35 : top - 0.15
            let plate = Tiles.board(width: plateWidth, height: plateHeight)
            plate.position = SCNVector3(0, plateY, 0.62)
            plate.eulerAngles.x = -0.62
            content.addChildNode(plate)
            number.position = SCNVector3(0, plateY + 0.07, 0.76)
            number.eulerAngles.x = -0.62
            shownHP = -1
        }
        var pos = m.world(CGPoint(x: m.centerX, y: y))
        pos.x = middle ? 0 : Float(side) * (m.roadHalf + m.laneEdge + 0.3) / 2
        root.position = pos
        let v = Int(max(hp, 0).rounded(.up))
        // Re-render the numerals at most ten times a second while a volley chews through the HP.
        let now = CACurrentMediaTime()
        if v != shownHP, now - lastText > 0.1 || shownHP < 0 || v == 0 {
            shownHP = v
            lastText = now
            // A label, not a sprite with a fresh texture: swapping textures under the SCNView's
            // render thread crashed it.
            let text = OutlinedText.attributed("\(v)", size: 48, fill: .white)
            numberLabel.attributedText = text
            textSize = text.size()
            let w = min(CGFloat(plateHeight) * 1.05 * textSize.width / textSize.height, CGFloat(plateWidth) * 0.88)
            numberSize = CGSize(width: w, height: w * textSize.height / textSize.width)
        }
    }

    /// Fits the overlay numerals over the plate's projection (it follows the camera, the shake
    /// and the plate's rise when the wall is rebuilt).
    func placeLabels() {
        guard let art, !root.isHidden else { numberLabel.isHidden = true; return }
        let t = number.simdWorldTransform
        func screen(_ x: CGFloat, _ y: CGFloat) -> CGPoint? {
            let p = t * SIMD4<Float>(Float(x), Float(y), 0, 1)
            return art.projector.overlayPoint(SCNVector3(p.x, p.y, p.z))
        }
        let hw = numberSize.width / 2, hh = numberSize.height / 2
        guard let l = screen(-hw, 0), let r = screen(hw, 0), let b = screen(0, -hh), let top = screen(0, hh) else {
            numberLabel.isHidden = true
            return
        }
        numberLabel.isHidden = false
        numberLabel.position = CGPoint(x: (l.x + r.x) / 2, y: (b.y + top.y) / 2)
        numberLabel.xScale = abs(r.x - l.x) / max(textSize.width, 1)
        numberLabel.yScale = abs(top.y - b.y) / max(textSize.height, 1)
    }

    func shatter() {
        guard let art else { return }
        let p = root.position
        for dx: Float in [-0.3, 0, 0.3] {
            art.addParticles(Particles.splinters(), at: SCNVector3(p.x + dx * builtWidth, 0.9, p.z))
        }
        root.isHidden = true
        numberLabel.isHidden = true
    }

    func rebuild() {
        root.isHidden = false
        shownHP = -1
        content.removeAllActions()
        content.scale = SCNVector3(1, 0.05, 1)
        content.runAction(.scale(to: 1, duration: 0.3))
    }

    func setHidden(_ hidden: Bool) {
        root.isHidden = hidden
        if hidden { numberLabel.isHidden = true }
    }
}

// MARK: - Boss

@MainActor
final class Boss3D: BossVisual {
    let mirror = MirrorNode()
    var node: SKNode { mirror }
    let root = SCNNode()
    private let actor: PoseActor?
    private let kind: BossKind
    private var materials: [SCNMaterial] = []
    private let bar = SKNode()
    private let barFill = SKSpriteNode(color: UIColor(red: 0.92, green: 0.12, blue: 0.12, alpha: 1), size: CGSize(width: 1, height: 14))
    private let barLabel = SKLabelNode()
    private let barWidth: CGFloat = 150
    private var shownHP = -1
    private weak var art: Art3D?
    private let size: Float
    private let hitSize: Float
    private static let modelScale: Float = 0.74

    init(kind: BossKind, art: Art3D) {
        self.kind = kind
        self.art = art
        let spec: (String, String?, Float) = {
            switch kind {
            // About three soldiers tall and a third of the bridge wide, like the reference ogre.
            case .prismWarden: return ("brute_walk", "skin_ogre", 11.5)
            case .hiveMother: return ("slime", nil, 7.5)
            case .lancerArray: return ("colossus_punch", "skin_colossus", 12.0)
            case .nullCore: return ("dragon_fly", nil, 9.0)
            }
        }()
        // Models are drawn at `modelScale` of the size the hit area was tuned for: the lower camera
        // makes them loom larger, and the reference boss stands mid-screen, not under the HUD.
        hitSize = spec.2
        size = spec.2 * Self.modelScale
        if let base = Art3D.poses(spec.0, skin: spec.1) {
            // Own copy of the materials so hit flashes don't tint other bosses.
            let mats = base.frames[0].materials.map { $0.copy() as! SCNMaterial }
            if kind == .hiveMother {
                for m in mats {
                    m.diffuse.contents = UIColor(red: 0.85, green: 0.2, blue: 0.22, alpha: 1)
                    m.lightingModel = .blinn
                    m.specular.contents = UIColor(white: 0.8, alpha: 1)
                }
            }
            // Bosses read as the horde's red champions, whatever their source palette.
            if kind == .lancerArray {
                for m in mats { m.multiply.contents = UIColor(red: 1, green: 0.42, blue: 0.38, alpha: 1) }
            }
            if kind == .nullCore {
                for m in mats {
                    let c = (m.diffuse.contents as? UIColor) ?? .gray
                    m.diffuse.contents = c.blended(with: UIColor(red: 0.85, green: 0.12, blue: 0.1, alpha: 1), amount: 0.6)
                }
            }
            materials = mats
            let set = base.reskinned(mats)
            let a = PoseActor(poses: set, height: size)
            a.body.castsShadow = true
            // Bulk the humanoid bosses up so they read as giants, not tall soldiers.
            if kind == .prismWarden {
                a.root.scale = SCNVector3(1.6, 1, 1.5)
            } else if kind == .lancerArray {
                a.root.scale = SCNVector3(1.35, 1, 1.35)
            }
            root.addChildNode(a.root)
            actor = a
        } else {
            actor = nil
        }
        if kind == .prismWarden { addHorns() }
        root.isHidden = false
        art.scene.rootNode.addChildNode(root)

        // Red HP bar with the number on it, floating over the boss like the reference, on a
        // solid dark backing plate so it reads over the tiles and the horde behind it.
        let plate = SKShapeNode(rectOf: CGSize(width: barWidth + 18, height: 32), cornerRadius: 9)
        plate.fillColor = UIColor(red: 0.07, green: 0.05, blue: 0.06, alpha: 0.96)
        plate.strokeColor = UIColor(red: 0.45, green: 0.08, blue: 0.08, alpha: 1)
        plate.lineWidth = 2
        bar.addChild(plate)
        let back = SKShapeNode(rectOf: CGSize(width: barWidth + 6, height: 20), cornerRadius: 5)
        back.fillColor = UIColor(white: 0.16, alpha: 1)
        back.strokeColor = .white
        back.lineWidth = 2
        bar.addChild(back)
        barFill.anchorPoint = CGPoint(x: 0, y: 0.5)
        barFill.position = CGPoint(x: -barWidth / 2, y: 0)
        bar.addChild(barFill)
        barLabel.verticalAlignmentMode = .center
        barLabel.position = CGPoint(x: 0, y: 0)
        bar.addChild(barLabel)
        bar.zPosition = 55      // over floating text, which may drift under it as the boss moves
        art.overlay.addChild(bar)
        // The text-free plate stands in for the bar (measuring the bar would rebuild its label).
        art.textLayout.addObstacle(plate)

        let mapper = art.mapper
        mirror.onPosition = { [root] p in root.position = mapper.world(p) }
        mirror.onHidden = { [root, bar] h in root.isHidden = h; bar.isHidden = h }
        mirror.onRemove = { [root, bar, plate, weak art] in
            root.removeFromParentNode()
            bar.removeFromParent()
            art?.textLayout.removeObstacle(plate)
        }
    }

    /// Viking-warlord kit from primitives: horned helmet, shoulder pauldrons, belt with a buckle.
    private func addHorns() {
        let bone = Mat.lit(UIColor(red: 0.95, green: 0.9, blue: 0.78, alpha: 1), .blinn)
        let steel = Mat.lit(UIColor(white: 0.55, alpha: 1), .blinn)
        steel.specular.contents = UIColor(white: 0.9, alpha: 1)
        steel.shininess = 0.5
        let leather = Mat.lit(UIColor(red: 0.3, green: 0.18, blue: 0.1, alpha: 1), .blinn)
        let gold = Mat.lit(UIColor(red: 0.95, green: 0.72, blue: 0.2, alpha: 1), .blinn)
        gold.specular.contents = UIColor.white
        func add(_ g: SCNGeometry, _ m: SCNMaterial, _ p: SCNVector3, scale: SCNVector3 = SCNVector3(1, 1, 1),
                 euler: SCNVector3 = SCNVector3Zero) {
            g.materials = [m]
            let n = SCNNode(geometry: g)
            n.position = p
            n.scale = scale
            n.eulerAngles = euler
            n.castsShadow = true
            root.addChildNode(n)
        }
        let z: Float = 0
        add(SCNSphere(radius: CGFloat(size) * 0.16), steel, SCNVector3(0, size * 0.87, z), scale: SCNVector3(1.05, 0.62, 1.05))
        add(SCNTorus(ringRadius: CGFloat(size) * 0.15, pipeRadius: CGFloat(size) * 0.018), gold, SCNVector3(0, size * 0.84, z))
        for side: Float in [-1, 1] {
            // Curved horns: two cone segments sweeping up and out.
            add(SCNCone(topRadius: CGFloat(size) * 0.035, bottomRadius: CGFloat(size) * 0.06, height: CGFloat(size) * 0.16), bone,
                SCNVector3(side * size * 0.2, size * 0.92, z), euler: SCNVector3(0, 0, -side * 1.2))
            add(SCNCone(topRadius: 0, bottomRadius: CGFloat(size) * 0.035, height: CGFloat(size) * 0.16), bone,
                SCNVector3(side * size * 0.3, size * 1.0, z), euler: SCNVector3(0, 0, -side * 0.35))
            // Pauldrons.
            add(SCNSphere(radius: CGFloat(size) * 0.1), steel, SCNVector3(side * size * 0.2, size * 0.72, z),
                scale: SCNVector3(1.2, 0.7, 1.1))
            add(SCNCone(topRadius: 0, bottomRadius: CGFloat(size) * 0.03, height: CGFloat(size) * 0.08), bone,
                SCNVector3(side * size * 0.24, size * 0.79, z), euler: SCNVector3(0, 0, -side * 0.6))
        }
        add(SCNCylinder(radius: CGFloat(size) * 0.15, height: CGFloat(size) * 0.06), leather, SCNVector3(0, size * 0.47, z),
            scale: SCNVector3(1.15, 1, 0.8))
        add(SCNBox(width: CGFloat(size) * 0.09, height: CGFloat(size) * 0.07, length: CGFloat(size) * 0.03, chamferRadius: 0.05), gold,
            SCNVector3(0, size * 0.47, z + size * 0.125))
    }

    func hitRadius(depthScale: CGFloat) -> CGFloat { CGFloat(hitSize) * 9 * depthScale }

    /// Shockwave from a ground slam: a hot ring that bursts out across the deck and fades, plus
    /// a puff of dust and sparks at the feet.
    func slam() {
        guard let art else { return }
        let plane = SCNPlane(width: 2, height: 2)
        let m = SCNMaterial()
        m.diffuse.contents = Self.ringImage
        m.lightingModel = .constant
        m.blendMode = .add
        m.writesToDepthBuffer = false
        m.isDoubleSided = true
        plane.materials = [m]
        let ring = SCNNode(geometry: plane)
        ring.eulerAngles.x = -.pi / 2
        ring.position = SCNVector3(root.position.x, 0.15, root.position.z + 0.5)
        ring.renderingOrder = 6
        ring.scale = SCNVector3(0.6, 0.6, 0.6)
        art.scene.rootNode.addChildNode(ring)
        let reach = size * 0.8
        let grow = SCNAction.scale(to: CGFloat(reach), duration: 0.5)
        grow.timingMode = .easeOut
        ring.runAction(.sequence([.group([grow, .sequence([.wait(duration: 0.18), .fadeOut(duration: 0.32)])]), .removeFromParentNode()]))
        art.addParticles(Particles.burst(tone: .explosive, count: 24), at: SCNVector3(root.position.x, 0.4, root.position.z + 1))
    }

    /// Orange-gold shockwave ring with a bright leading edge.
    private static let ringImage: UIImage = UIGraphicsImageRenderer(size: CGSize(width: 256, height: 256)).image { ctx in
        let c = CGPoint(x: 128, y: 128)
        let colors = [UIColor(red: 1, green: 0.5, blue: 0.1, alpha: 0).cgColor,
                      UIColor(red: 1, green: 0.45, blue: 0.08, alpha: 0.35).cgColor,
                      UIColor(red: 1, green: 0.9, blue: 0.55, alpha: 1).cgColor,
                      UIColor(red: 1, green: 0.6, blue: 0.15, alpha: 0).cgColor] as CFArray
        let g = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: [0.55, 0.8, 0.9, 1])!
        ctx.cgContext.drawRadialGradient(g, startCenter: c, startRadius: 0, endCenter: c, endRadius: 128, options: [])
    }

    func update(dt: CGFloat, time: Double, depthScale: CGFloat, hitFlash: Bool, health: Double, maxHealth: Double) {
        guard let art else { return }
        actor?.animate(time: time)
        switch kind {
        case .hiveMother:
            let s = Float(sin(time * 3))
            actor?.body.parent?.scale = SCNVector3(1 + s * 0.06, 1 - s * 0.08, 1 + s * 0.06)
        case .nullCore:
            actor?.root.position.y = 1.6 + Float(sin(time * 2)) * 0.25
        default: break
        }
        let flash = hitFlash ? UIColor(red: 0.32, green: 0.1, blue: 0.06, alpha: 1) : UIColor.black
        for m in materials { m.emission.contents = flash }

        let v = Int(health.rounded(.up))
        if v != shownHP {
            shownHP = v
            barLabel.attributedText = OutlinedText.attributed("\(v)", size: 17, fill: .white, strokeWidth: -6)
            barFill.size.width = barWidth * CGFloat(max(0, min(1, health / max(maxHealth, 1))))
        }
        let top = SCNVector3(root.position.x, root.position.y + size * (kind == .nullCore ? 1.5 : 1.12), root.position.z)
        // Keep the bar below the HUD row (pause, progress, coins, power pills), on screen, and
        // over the middle lane (clear of the tile columns either side at that screen row).
        if let p = art.projector.overlayPoint(top) {
            let w = art.overlay.size.width, half = (barWidth + 18) / 2 + 4
            let y = min(p.y, art.overlay.size.height - TextLayout.topReserve - 18)
            var lo = half, hi = w - half
            let m = art.mapper
            if let deck = art.projector.worldPoint(overlay: CGPoint(x: p.x, y: y), height: 1.5) {
                let laneY = m.lane(deck).y
                let edge = CGFloat(Perspective.laneEdge) * m.halfWidth
                if let l = art.projector.overlayPoint(m.world(CGPoint(x: m.centerX - edge, y: laneY), height: 1.5)),
                   let r = art.projector.overlayPoint(m.world(CGPoint(x: m.centerX + edge, y: laneY), height: 1.5)) {
                    lo = max(lo, l.x + half)
                    hi = min(hi, r.x - half)
                }
            }
            bar.position = CGPoint(x: lo <= hi ? min(max(p.x, lo), hi) : (lo + hi) / 2, y: y)
        }
    }
}

@MainActor
final class Beam3D: BeamVisual {
    let dummy = MirrorNode()
    var node: SKNode { dummy }
    private let warn = SCNNode()
    private let ray = SCNNode()
    private let core = SCNNode()
    private let warnMat = Mat.glow(UIColor(red: 1, green: 0.15, blue: 0.1, alpha: 1), alpha: 0.4)
    private let mapper: WorldMapper

    init(art: Art3D) {
        mapper = art.mapper
        let w = SCNBox(width: 1.7, height: 0.02, length: 1, chamferRadius: 0)
        w.materials = [warnMat]
        warn.geometry = w
        let r = SCNCylinder(radius: 0.55, height: 1)
        r.radialSegmentCount = 12
        r.materials = [Mat.glow(UIColor(red: 0.2, green: 0.5, blue: 1, alpha: 1), alpha: 0.75)]
        ray.geometry = r
        let c = SCNCylinder(radius: 0.22, height: 1)
        c.radialSegmentCount = 10
        c.materials = [Mat.glow(UIColor(red: 0.8, green: 0.95, blue: 1, alpha: 1))]
        core.geometry = c
        for n in [warn, ray, core] {
            n.isHidden = true
            art.scene.rootNode.addChildNode(n)
        }
        ray.eulerAngles.x = .pi / 2
        core.eulerAngles.x = .pi / 2
        dummy.onRemove = { [warn, ray, core] in [warn, ray, core].forEach { $0.removeFromParentNode() } }
    }

    func update(state: BeamState, x: CGFloat, height: CGFloat, time: Double) {
        warn.isHidden = state != .warning
        ray.isHidden = state != .firing
        core.isHidden = state != .firing
        guard state != .off else { return }
        let a = mapper.world(CGPoint(x: x, y: 0)), b = mapper.world(CGPoint(x: x, y: height))
        let len = a.z - b.z
        let mid = SCNVector3(a.x, 0.03, (a.z + b.z) / 2)
        if state == .warning {
            warn.position = mid
            warn.scale = SCNVector3(1, 1, len)
            warnMat.transparency = 0.25 + 0.35 * CGFloat(abs(sin(time * 14)))
        } else {
            for n in [ray, core] {
                n.position = SCNVector3(a.x, 0.9, mid.z)
                n.scale = SCNVector3(1 + Float(sin(time * 40)) * 0.08, len, 1)
            }
        }
    }
}

@MainActor
final class Shield3D: ShieldVisual {
    let dummy = SKNode()
    var node: SKNode { dummy }
    private let dome = SCNNode()
    private let mapper: WorldMapper

    init(art: Art3D) {
        mapper = art.mapper
        let g = SCNSphere(radius: 1)
        g.segmentCount = 24
        let m = SCNMaterial()
        m.diffuse.contents = UIColor.black
        m.emission.contents = UIColor(red: 0.3, green: 0.7, blue: 1, alpha: 1)
        m.transparent.contents = UIColor(white: 1, alpha: 0.28)
        m.fresnelExponent = 1.6
        m.lightingModel = .constant
        m.blendMode = .add
        m.writesToDepthBuffer = false
        m.isDoubleSided = false
        g.materials = [m]
        dome.geometry = g
        dome.isHidden = true
        art.scene.rootNode.addChildNode(dome)
    }

    func update(active: Bool, center: CGPoint, spread: CGFloat, time: Double) {
        dome.isHidden = !active
        guard active else { return }
        dome.position = mapper.world(center, height: 0.2)
        let r = Float(1.9 * spread) + Float(sin(time * 6)) * 0.05
        dome.scale = SCNVector3(r * 1.25, r * 0.8, r)
    }
}
