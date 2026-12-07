import SceneKit
import SpriteKit
import simd

/// Maps flat lane space (points) to SceneKit world space (+Y up, the horde comes from -Z).
final class WorldMapper {
    /// World units per lane-space point.
    let k: Float = 1.0 / 20.0
    var centerX: CGFloat = 201
    var squadY: CGFloat = 130
    var halfWidth: CGFloat = 201

    func world(_ p: CGPoint, height: Float = 0) -> SCNVector3 {
        SCNVector3(Float(p.x - centerX) * k, height, -Float(p.y - squadY) * k)
    }

    var roadHalf: Float { Float(halfWidth) * k }
    var laneEdge: Float { roadHalf * Float(Perspective.laneEdge) }
    func worldX(laneX: CGFloat) -> Float { Float(laneX - centerX) * k }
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
    let cameraNode = SCNNode()
    var node: SKNode { dummy }
    var onTick: ((CGFloat) -> Void)?

    private let dummy = SKNode()
    private let staticRoot = SCNNode()
    private var scrollMaterials: [(SCNMaterial, Float, Float, Float)] = []   // material, repeatU, repeatV, span
    private var props: [SCNNode] = []
    private var scroll: Float = 0
    private var scrollSpeed: Float = 2.6
    private var cameraX: Float = 0
    private var laneMarkers: [SCNNode] = []
    private let length: Float = 140

    init(scene: SCNScene, mapper: WorldMapper, theme: WorldTheme, speed: CGFloat) {
        self.scene = scene
        self.mapper = mapper
        self.theme = theme
        scrollSpeed = Float(speed) * 0.95 * mapper.k
        scene.rootNode.addChildNode(staticRoot)
        setupCamera()
        setupLights()
    }

    func layout(size: CGSize, perspective: Perspective) {
        mapper.centerX = perspective.width / 2
        mapper.halfWidth = perspective.halfWidth(0)
        mapper.squadY = max(118, size.height * 0.15)
        staticRoot.childNodes.forEach { $0.removeFromParentNode() }
        scrollMaterials.removeAll()
        props.removeAll()
        switch theme {
        case .bridge: buildBridge()
        case .desert: buildDesert()
        }
    }

    // MARK: Camera and light

    private func setupCamera() {
        let cam = SCNCamera()
        // Portrait screen: fix the horizontal angle so both side lanes always fit.
        cam.projectionDirection = .horizontal
        cam.fieldOfView = 31
        cam.zNear = 0.5
        cam.zFar = 220
        cam.wantsHDR = true
        cam.bloomIntensity = 0.9
        cam.bloomThreshold = 0.85
        cam.bloomBlurRadius = 8
        cam.exposureOffset = 0
        cam.wantsExposureAdaptation = false
        cameraNode.camera = cam
        // High and steep behind the squad, like the reference clips.
        cameraNode.position = SCNVector3(0, 20, 12.5)
        cameraNode.look(at: SCNVector3(0, 0, -14))
        cameraRig.addChildNode(cameraNode)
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
        sun.orthographicScale = 26
        sun.zNear = 1
        sun.zFar = 120
        sun.automaticallyAdjustsShadowProjection = false
        let sunNode = SCNNode()
        sunNode.light = sun
        sunNode.position = SCNVector3(-14, 40, -2)
        sunNode.look(at: SCNVector3(4, 0, -14))
        scene.rootNode.addChildNode(sunNode)

        let amb = SCNLight()
        amb.type = .ambient
        amb.intensity = 520
        amb.color = UIColor(red: 0.78, green: 0.82, blue: 0.95, alpha: 1)
        let ambNode = SCNNode()
        ambNode.light = amb
        scene.rootNode.addChildNode(ambNode)
    }

    // MARK: Builders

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
        scene.background.contents = UIColor(red: 0.075, green: 0.085, blue: 0.11, alpha: 1)
        scene.fogColor = UIColor(red: 0.075, green: 0.085, blue: 0.11, alpha: 1)
        scene.fogStartDistance = 55
        scene.fogEndDistance = 95
        let half = mapper.roadHalf
        let zMid = -length / 2 + 20
        // Deck: stone slabs, then a thick stone body so the bridge edge reads against the void.
        let deckW = half * 2
        box(deckW, 0.2, length, scrolling("stone", u: deckW / 4, v: length / 4), at: SCNVector3(0, -0.1, zMid))
        box(deckW + 2.6, 3, length, Mat.textured("stone_wall", repeatU: 2, repeatV: length / 2), at: SCNVector3(0, -1.75, zMid))
        // Raised side walls with a cap, as in the reference.
        for side: Float in [-1, 1] {
            let x = side * (half + 0.65)
            box(1.3, 1.1, length, scrolling("stone_wall", u: 1, v: length / 2), at: SCNVector3(x, 0.45, zMid))
            box(1.5, 0.2, length, Mat.lit(UIColor(white: 0.62, alpha: 1)), at: SCNVector3(x, 1.08, zMid))
        }
        // Short stone curbs mark where the side lanes begin.
        for side: Float in [-1, 1] {
            let x = side * mapper.laneEdge
            let curb = box(0.35, 0.35, length - 26, scrolling("stone_wall", u: 0.3, v: (length - 26) / 2, span: length - 26),
                           at: SCNVector3(x, 0.17, zMid - 13))
            curb.castsShadow = true
        }
    }

    private func buildDesert() {
        scene.background.contents = UIColor(red: 0.93, green: 0.62, blue: 0.38, alpha: 1)
        scene.fogColor = UIColor(red: 0.95, green: 0.66, blue: 0.42, alpha: 1)
        scene.fogStartDistance = 50
        scene.fogEndDistance = 110
        let half = mapper.roadHalf
        let zMid = -length / 2 + 20
        box(240, 0.1, length, scrolling("sand", u: 24, v: length / 10), at: SCNVector3(0, -0.12, zMid))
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

    func setCamera(squadX: CGFloat, shake: CGPoint) {
        // Follow the squad partway so both side lanes stay readable.
        let target = mapper.worldX(laneX: squadX) * 0.2
        cameraX += (target - cameraX) * 0.08
        let k = mapper.k
        cameraRig.position = SCNVector3(cameraX + Float(shake.x) * k, Float(shake.y) * k, 0)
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
