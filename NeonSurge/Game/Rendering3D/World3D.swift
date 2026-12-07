import SceneKit
import SpriteKit
import simd

/// Maps flat lane space (points) to SceneKit world space (+Y up, the horde comes from -Z).
final class WorldMapper {
    /// World units per lane-space point across the road (set by `fit`, so the road is
    /// `roadHalfWorld` wide on every screen).
    private(set) var k: Float = 1.0 / 20.0
    /// World units per lane-space point along the road. Depth is stretched so the bridge
    /// recedes far into the distance like the reference, while lanes keep their width; with the
    /// camera this puts the lane-space horizon (where tiles and the horde enter) at the top
    /// edge of the screen, and leaves a visible gap between the packed tile slabs.
    private(set) var kz: Float = 0.11
    var centerX: CGFloat = 201
    var squadY: CGFloat = 130
    var halfWidth: CGFloat = 201

    /// The bridge is the same size in the world on every phone (its size on the 402 x 874
    /// screen the camera is framed on): half the deck's width, and the depth from the squad to
    /// the lane-space horizon. Lane space scales with the screen, so the scale factors do too.
    static let roadHalfWorld: Float = 201.0 / 20.0
    static let deckDepthWorld: Float = 603.06 * 0.11

    func fit(halfWidth: CGFloat, squadY: CGFloat, horizonY: CGFloat) {
        self.halfWidth = halfWidth
        self.squadY = squadY
        k = Self.roadHalfWorld / Float(halfWidth)
        kz = Self.deckDepthWorld / Float(horizonY - squadY)
    }

    func world(_ p: CGPoint, height: Float = 0) -> SCNVector3 {
        SCNVector3(Float(p.x - centerX) * k, height, -Float(p.y - squadY) * kz)
    }

    var roadHalf: Float { Float(halfWidth) * k }
    var laneEdge: Float { roadHalf * Float(Perspective.laneEdge) }
    func worldX(laneX: CGFloat) -> Float { Float(laneX - centerX) * k }

    /// Inverse of `world` for a point on (or projected onto) the deck.
    func lane(_ v: SCNVector3) -> CGPoint {
        CGPoint(x: CGFloat(v.x / k) + centerX, y: squadY - CGFloat(v.z / kz))
    }
}

enum WorldTheme {
    case bridge   // clip3: stone bridge over a dark void
    case desert   // clip1/2: asphalt road through orange desert

    static func forLevel(_ n: Int) -> WorldTheme { n <= 10 ? .bridge : .desert }
}

enum Mat {
    static func lit(_ color: UIColor, _ model: SCNMaterial.LightingModel = .lambert) -> SCNMaterial {
        let m = SCNMaterial()
        m.diffuse.contents = color
        m.lightingModel = model
        return m
    }

    static func textured(_ name: String, repeatU: Float, repeatV: Float) -> SCNMaterial {
        let m = SCNMaterial()
        m.diffuse.contents = UIImage(named: name)
        m.diffuse.wrapS = .repeat
        m.diffuse.wrapT = .repeat
        m.diffuse.mipFilter = .linear
        m.diffuse.contentsTransform = SCNMatrix4MakeScale(repeatU, repeatV, 1)
        m.lightingModel = .lambert
        return m
    }

    static func glow(_ color: UIColor, alpha: CGFloat = 1) -> SCNMaterial {
        let m = SCNMaterial()
        m.diffuse.contents = UIColor.black
        m.emission.contents = color
        m.lightingModel = .constant
        m.transparency = alpha
        m.blendMode = .add
        m.writesToDepthBuffer = false
        return m
    }
}

/// Road/bridge, walls, scenery, sun and camera. Scrolls textures and props to sell forward motion.
@MainActor
final class World3D: GameEnvironment {
    let scene: SCNScene
    let mapper: WorldMapper
    let theme: WorldTheme
    let cameraRig = SCNNode()
    /// Between the follow rig and the camera: carries only the screen shake, so logic can solve
    /// screen positions against the steady camera (`Projector.stable`).
    let shakeNode = SCNNode()
    let cameraNode = SCNNode()
    var node: SKNode { dummy }
    var onTick: ((CGFloat) -> Void)?

    private let dummy = SKNode()
    private let staticRoot = SCNNode()
    private var scrollMaterials: [(SCNMaterial, Float, Float, Float)] = []   // material, repeatU, repeatV, span
    private var props: [SCNNode] = []
    private var scroll: Float = 0
    private let laneSpeed: CGFloat
    private var scrollSpeed: Float = 2.6
    private var cameraX: Float = 0
    /// tan of half the camera's horizontal field of view (wider on stubby 16:9 screens).
    private var halfTan = World3D.halfTan(aspect: World3D.referenceAspect)
    /// How far the camera may slide sideways and still show both parapets at the wall line.
    private(set) var maxCameraX: Float = 0
    /// Outer edge of the bridge's side walls (world x), set by the builder.
    private var parapetOuter: Float = 0
    private var laneMarkers: [SCNNode] = []
    private let length: Float = 140

    init(scene: SCNScene, mapper: WorldMapper, theme: WorldTheme, speed: CGFloat) {
        self.scene = scene
        self.mapper = mapper
        self.theme = theme
        laneSpeed = speed
        scene.rootNode.addChildNode(staticRoot)
        setupCamera()
        setupLights()
    }

    func layout(size: CGSize, perspective: Perspective) {
        mapper.centerX = perspective.width / 2
        mapper.fit(halfWidth: perspective.halfWidth(0), squadY: max(118, size.height * 0.15), horizonY: perspective.horizonY)
        scrollSpeed = Float(laneSpeed) * 0.95 * mapper.kz
        halfTan = Self.halfTan(aspect: size.height > 0 ? Float(size.width / size.height) : Self.referenceAspect)
        cameraNode.camera?.fieldOfView = CGFloat(2 * atan(halfTan) * 180 / .pi)
        staticRoot.childNodes.forEach { $0.removeFromParentNode() }
        scrollMaterials.removeAll()
        props.removeAll()
        switch theme {
        case .bridge: buildBridge()
        case .desert: buildDesert()
        }
        let wallZ = mapper.world(CGPoint(x: mapper.centerX, y: GameScene.wallY(squadY: mapper.squadY, horizonY: perspective.horizonY))).z
        maxCameraX = Self.maxCameraX(parapetOuter: parapetOuter, wallZ: wallZ, halfTan: halfTan)
    }

    /// The screen the camera is framed on (402 x 874). Narrower screens (all the tall phones are
    /// within a hair of it) keep the horizontal angle, so the bridge's width is the same; a
    /// stubbier one (the SE's 375 x 667) keeps the vertical angle instead, so the squad, the
    /// wall and the far bridge sit at the same heights and the void shows wider either side.
    static let referenceAspect: Float = 402.0 / 874.0

    static func halfTan(aspect: Float) -> Float {
        let horizontal = tan(Float(fieldOfView) * .pi / 360)
        return max(horizontal, horizontal / referenceAspect * aspect)
    }

    /// Visible half-width (world x) of the camera at rest, at a point on the centre line.
    static func visibleHalfWidth(atZ z: Float, height: Float, halfTan: Float) -> Float {
        let cam = simd_float3(cameraPosition.x, cameraPosition.y, cameraPosition.z)
        let forward = simd_normalize(simd_float3(cameraTarget.x, cameraTarget.y, cameraTarget.z) - cam)
        let depth = simd_dot(simd_float3(0, height, z) - cam, forward)
        return depth * halfTan
    }

    /// The follow clamp: the camera slides at most until a parapet (with a small margin) would
    /// touch the screen edge at the wall line, so the bridge always reads as centred.
    static func maxCameraX(parapetOuter: Float, wallZ: Float, halfTan: Float) -> Float {
        max(0, visibleHalfWidth(atZ: wallZ, height: 1.5, halfTan: halfTan) - parapetOuter - 0.25)
    }

    // MARK: Camera and light

    /// Share of the squad's sideways move the camera follows (clamped by `maxCameraX`): a small
    /// drift that sells the move while the bridge stays centred like clip3.
    static let cameraFollow: Float = 0.2

    private func setupCamera() {
        let cam = SCNCamera()
        // Portrait screen: fix the horizontal angle so the road's width is the same on every phone
        // (`layout` widens it on stubby screens, see `halfTan`).
        cam.projectionDirection = .horizontal
        cam.fieldOfView = Self.fieldOfView
        cam.zNear = 0.5
        cam.zFar = 260
        cam.wantsHDR = true
        cam.bloomIntensity = 0.9
        cam.bloomThreshold = 0.85
        cam.bloomBlurRadius = 8
        cam.exposureOffset = 0
        cam.wantsExposureAdaptation = false
        cameraNode.camera = cam
        // Like clip3: the deck overfills the screen at the squad (lower third), the wall spans
        // it edge to edge, and the dark void shows either side of the far bridge.
        cameraNode.position = Self.cameraPosition
        cameraNode.look(at: Self.cameraTarget)
        shakeNode.addChildNode(cameraNode)
        cameraRig.addChildNode(shakeNode)
        scene.rootNode.addChildNode(cameraRig)
    }

    private func setupLights() {
        let sun = SCNLight()
        sun.type = .directional
        sun.intensity = 1150
        sun.color = UIColor(red: 1.0, green: 0.95, blue: 0.86, alpha: 1)
        sun.castsShadow = true
        sun.shadowMapSize = CGSize(width: 2048, height: 2048)
        sun.shadowColor = UIColor(white: 0, alpha: 0.45)
        sun.shadowRadius = 2.5
        sun.shadowSampleCount = 4
        sun.orthographicScale = 42
        sun.zNear = 1
        sun.zFar = 120
        sun.automaticallyAdjustsShadowProjection = false
        let sunNode = SCNNode()
        sunNode.light = sun
        sunNode.position = SCNVector3(-16, 44, -6)
        sunNode.look(at: SCNVector3(4, 0, -22))
        scene.rootNode.addChildNode(sunNode)

        let amb = SCNLight()
        amb.type = .ambient
        amb.intensity = 520
        amb.color = UIColor(red: 0.78, green: 0.82, blue: 0.95, alpha: 1)
        let ambNode = SCNNode()
        ambNode.light = amb
        scene.rootNode.addChildNode(ambNode)
    }

    /// Framed on clip3: squad low (a fifth of the way up), the wall around the middle with both
    /// parapets just inside the screen edges, the far bridge narrowing to about 60% of the near
    /// deck at the top edge with the void either side.
    static let fieldOfView: CGFloat = 24
    static let cameraPosition = SCNVector3(0, 44, 20)
    static let cameraTarget = SCNVector3(0, 0, -17)

    static let voidGradient: UIImage = UIGraphicsImageRenderer(size: CGSize(width: 4, height: 256)).image { ctx in
        // Night water far below: a faint blue haze at the horizon falling to near black.
        let colors = [UIColor(red: 0.08, green: 0.11, blue: 0.16, alpha: 1).cgColor,
                      UIColor(red: 0.035, green: 0.05, blue: 0.08, alpha: 1).cgColor,
                      UIColor(red: 0.01, green: 0.015, blue: 0.03, alpha: 1).cgColor] as CFArray
        let g = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: [0, 0.45, 1])!
        ctx.cgContext.drawLinearGradient(g, start: .zero, end: CGPoint(x: 0, y: 256), options: [])
    }

    // MARK: Builders

    @discardableResult
    private func box(_ w: Float, _ h: Float, _ l: Float, _ m: SCNMaterial, at p: SCNVector3, chamfer: CGFloat = 0) -> SCNNode {
        let g = SCNBox(width: CGFloat(w), height: CGFloat(h), length: CGFloat(l), chamferRadius: chamfer)
        g.materials = [m]
        let n = SCNNode(geometry: g)
        n.position = p
        staticRoot.addChildNode(n)
        return n
    }

    private func scrolling(_ name: String, u: Float, v: Float, span: Float? = nil) -> SCNMaterial {
        let m = Mat.textured(name, repeatU: u, repeatV: v)
        scrollMaterials.append((m, u, v, span ?? length))
        return m
    }

    private func buildBridge() {
        // Dark water-blue void: lighter toward the far end, near black under the bridge.
        scene.background.contents = Self.voidGradient
        scene.fogColor = UIColor(red: 0.06, green: 0.09, blue: 0.13, alpha: 1)
        scene.fogStartDistance = 70
        scene.fogEndDistance = 130
        let half = mapper.roadHalf
        let zMid = -length / 2 + 20
        // Deck: blue-grey cobbles, then a deep stone body that falls away into darkness.
        let deckW = half * 2
        // Pale lavender-grey flagstones with soft grout, like the reference deck.
        // Big flagstones like clip3's deck (one texture repeat per 12 world units).
        let deck = scrolling("stone", u: deckW / 12, v: length / 12)
        deck.emission.contents = UIColor(red: 0.36, green: 0.34, blue: 0.40, alpha: 1)
        box(deckW, 0.2, length, deck, at: SCNVector3(0, -0.1, zMid))
        let body = Mat.textured("stone_wall", repeatU: 2, repeatV: length / 2)
        body.multiply.contents = UIColor(white: 0.45, alpha: 1)
        box(deckW + 2.6, 2.5, length, body, at: SCNVector3(0, -1.5, zMid))
        let under = Mat.lit(UIColor(red: 0.02, green: 0.03, blue: 0.05, alpha: 1), .constant)
        box(deckW + 1.6, 14, length, under, at: SCNVector3(0, -9.7, zMid))
        // Raised side walls with a cap, as in the reference.
        parapetOuter = half + 1.4
        for side: Float in [-1, 1] {
            let x = side * (half + 0.65)
            box(1.3, 1.1, length, scrolling("stone_wall", u: 1, v: length / 2), at: SCNVector3(x, 0.45, zMid))
            box(1.5, 0.2, length, Mat.lit(UIColor(white: 0.62, alpha: 1)), at: SCNVector3(x, 1.08, zMid))
            // Chunky merlons along the parapet, like the reference bridge; they ride the scroll
            // with the deck (props wrap every 118 units, so 50 of them tile it exactly).
            let cap = Mat.textured("stone_wall", repeatU: 0.5, repeatV: 0.3)
            cap.multiply.contents = UIColor(white: 0.85, alpha: 1)
            let merlon = SCNBox(width: 1.5, height: 0.7, length: 1.3, chamferRadius: 0.08)
            merlon.materials = [cap]
            for i in 0..<50 {
                let n = SCNNode(geometry: merlon)
                n.position = SCNVector3(x, 1.5, 18 - Float(i) * 2.36)
                n.castsShadow = true
                staticRoot.addChildNode(n)
                props.append(n)
            }
        }
    }

    private func buildDesert() {
        scene.background.contents = UIColor(red: 0.93, green: 0.62, blue: 0.38, alpha: 1)
        scene.fogColor = UIColor(red: 0.95, green: 0.66, blue: 0.42, alpha: 1)
        scene.fogStartDistance = 85
        scene.fogEndDistance = 160
        let half = mapper.roadHalf
        let zMid = -length / 2 + 20
        box(240, 0.1, length, scrolling("sand", u: 24, v: length / 10), at: SCNVector3(0, -0.12, zMid))
        parapetOuter = half + 0.4
        box(half * 2 + 0.8, 0.12, length, scrolling("asphalt", u: (half * 2) / 5, v: length / 5), at: SCNVector3(0, -0.02, zMid))
        // Guardrails: outer edges full length, lane dividers only beyond the start line.
        let metal = Mat.lit(UIColor(white: 0.66, alpha: 1), .blinn)
        metal.diffuse.contents = UIImage(named: "metal")
        metal.specular.contents = UIColor(white: 0.5, alpha: 1)
        for x in [-half - 0.2, half + 0.2, -mapper.laneEdge, mapper.laneEdge] {
            let divider = abs(x) < half
            let len = divider ? length - 26 : length
            let z = divider ? zMid - 13 : zMid
            let rail = box(0.12, 0.35, len, metal, at: SCNVector3(x, 0.75, z))
            rail.castsShadow = true
            let base = box(0.4, 0.5, len, Mat.textured("stone_wall", repeatU: 0.3, repeatV: len / 2), at: SCNVector3(x, 0.25, z))
            base.castsShadow = true
        }
        // Scenery: rocks, dry bushes and dead trees scattered on both sides, recycled as they pass.
        var rng = SeededRNG(seed: 11)
        for i in 0..<46 {
            let side: Float = i % 2 == 0 ? -1 : 1
            let px = side * (half + 2 + Float.random(in: 0...14, using: &rng))
            let pz = Float.random(in: -100...16, using: &rng)
            let n: SCNNode
            switch i % 5 {
            case 0: n = Props.deadTree(&rng)
            case 1, 2: n = Props.bush(&rng)
            default: n = Props.rock(&rng)
            }
            n.position = SCNVector3(px, 0, pz)
            staticRoot.addChildNode(n)
            props.append(n)
        }
    }

    // MARK: Defeat impact

    /// Glowing lava cracks burst open under the fallen squad (the reference's defeat beat).
    func showDefeatCrack(at p: SCNVector3) {
        let plane = SCNPlane(width: 11, height: 11)
        let m = SCNMaterial()
        m.diffuse.contents = Self.crackImage
        m.lightingModel = .constant
        m.writesToDepthBuffer = false
        plane.materials = [m]
        let n = SCNNode(geometry: plane)
        n.eulerAngles.x = -.pi / 2
        // Clear of both decks (the desert asphalt's top sits at 0.04 and hid the pool).
        n.position = SCNVector3(p.x, 0.12, p.z)
        n.scale = SCNVector3(0.2, 0.2, 0.2)
        n.renderingOrder = 5
        scene.rootNode.addChildNode(n)
        n.runAction(.scale(to: 1, duration: 0.25))
        let light = SCNLight()
        light.type = .omni
        light.color = UIColor(red: 1, green: 0.45, blue: 0.1, alpha: 1)
        light.intensity = 0
        light.attenuationEndDistance = 9
        let ln = SCNNode()
        ln.light = light
        ln.position = SCNVector3(p.x, 1.5, p.z)
        scene.rootNode.addChildNode(ln)
        // Light intensity is animatable, so a transaction fades it up without a captured closure.
        SCNTransaction.begin()
        SCNTransaction.animationDuration = 0.3
        light.intensity = 2200
        SCNTransaction.commit()
    }

    /// Scorched disc with lava-filled cracks: dark rim, orange body, hot yellow core.
    private static let crackImage: UIImage = UIGraphicsImageRenderer(size: CGSize(width: 512, height: 512)).image { ctx in
        let cg = ctx.cgContext
        let c = CGPoint(x: 256, y: 256)
        let rgb = CGColorSpaceCreateDeviceRGB()
        let scorch = CGGradient(colorsSpace: rgb, colors: [UIColor(white: 0.04, alpha: 0.9).cgColor,
                                                            UIColor(white: 0.08, alpha: 0).cgColor] as CFArray, locations: [0.1, 1])!
        cg.drawRadialGradient(scorch, startCenter: c, startRadius: 0, endCenter: c, endRadius: 200, options: [])
        var rng = SeededRNG(seed: 404)
        let path = CGMutablePath()
        for arm in 0..<10 {
            var a = CGFloat(arm) / 10 * 2 * .pi + CGFloat.random(in: -0.25...0.25, using: &rng)
            var pt = c
            path.move(to: pt)
            for step in 0..<8 {
                a += CGFloat.random(in: -0.45...0.45, using: &rng)
                pt = CGPoint(x: pt.x + cos(a) * 28, y: pt.y + sin(a) * 28)
                path.addLine(to: pt)
                if step == 3, Bool.random(using: &rng) {
                    // A short fork off the main crack.
                    let fa = a + 0.8
                    path.addLine(to: CGPoint(x: pt.x + cos(fa) * 40, y: pt.y + sin(fa) * 40))
                    path.move(to: pt)
                }
            }
        }
        // A soft molten pool with glowing, blurred cracks running out of it.
        let pool = CGGradient(colorsSpace: rgb, colors: [UIColor(red: 1, green: 0.78, blue: 0.3, alpha: 0.95).cgColor,
                                                          UIColor(red: 1, green: 0.42, blue: 0.05, alpha: 0.75).cgColor,
                                                          UIColor(red: 0.8, green: 0.2, blue: 0, alpha: 0).cgColor] as CFArray,
                              locations: [0, 0.5, 1])!
        cg.drawRadialGradient(pool, startCenter: c, startRadius: 0, endCenter: c, endRadius: 190, options: [])
        cg.setLineCap(.round)
        cg.setLineJoin(.round)
        let glow = UIColor(red: 1, green: 0.45, blue: 0.05, alpha: 1)
        let strokes: [(UIColor, CGFloat, CGFloat)] = [(glow.withAlphaComponent(0.5), 12, 28),
                                                      (UIColor(red: 1, green: 0.8, blue: 0.4, alpha: 0.55), 4, 12)]
        for (color, w, blur) in strokes {
            cg.saveGState()
            cg.setShadow(offset: .zero, blur: blur, color: glow.cgColor)
            cg.addPath(path)
            cg.setStrokeColor(color.cgColor)
            cg.setLineWidth(w)
            cg.strokePath()
            cg.restoreGState()
        }
    }

    // MARK: GameEnvironment

    func setLaneRoles(unitSide: CGFloat, animated: Bool) {}

    func setSwapWarning(_ on: Bool, time: Double) {}

    func update(dt: CGFloat) {
        let d = Float(dt)
        scroll += scrollSpeed * d
        for (m, u, v, span) in scrollMaterials {
            // Texture coordinates run along the box length; shift so the surface flows toward the camera.
            // v repeats over the box length, so one repeat spans length / v world units.
            let shift = (scroll / (span / v)).truncatingRemainder(dividingBy: 1)
            m.diffuse.contentsTransform = SCNMatrix4Mult(SCNMatrix4MakeScale(u, v, 1), SCNMatrix4MakeTranslation(0, -shift, 0))
        }
        for p in props {
            p.position.z += scrollSpeed * d
            if p.position.z > 18 { p.position.z -= 118 }
        }
        onTick?(dt)
    }

    /// The camera is a direct function of the squad's position (no easing), so a squad pinned
    /// under a still finger stops at once; the shake rides on its own node.
    func setCamera(squadX: CGFloat, shake: CGPoint) {
        cameraX = min(max(mapper.worldX(laneX: squadX) * Self.cameraFollow, -maxCameraX), maxCameraX)
        let k = mapper.k
        cameraRig.position = SCNVector3(cameraX, 0, 0)
        shakeNode.position = SCNVector3(Float(shake.x) * k, Float(shake.y) * k, 0)
    }
}

/// Low-poly scenery built from primitives (no external art).
enum Props {
    static func rock(_ rng: inout SeededRNG) -> SCNNode {
        let s = CGFloat.random(in: 0.35...1.1, using: &rng)
        let g = SCNSphere(radius: s)
        g.segmentCount = 6
        g.materials = [Mat.lit(UIColor(red: 0.72, green: 0.42, blue: 0.28, alpha: 1))]
        let n = SCNNode(geometry: g)
        n.scale = SCNVector3(1.2, Float.random(in: 0.5...0.8, using: &rng), 1)
        n.eulerAngles.y = Float.random(in: 0...6, using: &rng)
        n.castsShadow = true
        return n
    }

    static func bush(_ rng: inout SeededRNG) -> SCNNode {
        let root = SCNNode()
        let m = Mat.lit(UIColor(red: 0.62, green: 0.55, blue: 0.36, alpha: 1))
        for _ in 0..<7 {
            let c = SCNCone(topRadius: 0, bottomRadius: 0.07, height: CGFloat.random(in: 0.6...1.1, using: &rng))
            c.radialSegmentCount = 4
            c.materials = [m]
            let n = SCNNode(geometry: c)
            n.eulerAngles = SCNVector3(Float.random(in: -0.7...0.7, using: &rng), 0, Float.random(in: -0.7...0.7, using: &rng))
            n.position.y = 0.3
            root.addChildNode(n)
        }
        return root.flattenedClone()
    }

    static func deadTree(_ rng: inout SeededRNG) -> SCNNode {
        let root = SCNNode()
        let m = Mat.lit(UIColor(red: 0.45, green: 0.32, blue: 0.24, alpha: 1))
        let h = CGFloat.random(in: 2.2...3.4, using: &rng)
        let trunk = SCNCylinder(radius: 0.12, height: h)
        trunk.radialSegmentCount = 5
        trunk.materials = [m]
        let t = SCNNode(geometry: trunk)
        t.position.y = Float(h / 2)
        root.addChildNode(t)
        for i in 0..<4 {
            let b = SCNCylinder(radius: 0.05, height: CGFloat.random(in: 0.8...1.4, using: &rng))
            b.radialSegmentCount = 4
            b.materials = [m]
            let n = SCNNode(geometry: b)
            let a = Float(i) * 1.6
            n.position = SCNVector3(cos(a) * 0.3, Float(h) * Float.random(in: 0.55...0.95, using: &rng), sin(a) * 0.3)
            n.eulerAngles = SCNVector3(sin(a) * 0.8, 0, cos(a) * 0.8)
            root.addChildNode(n)
        }
        let flat = root.flattenedClone()
        flat.castsShadow = true
        return flat
    }
}
