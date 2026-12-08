import SceneKit
import SpriteKit

/// An SKNode the logic moves around in lane space; every change is forwarded to the
/// real visual (a SceneKit node or an overlay sprite) through the callbacks.
final class MirrorNode: SKNode {
    var onPosition: ((CGPoint) -> Void)?
    var onHidden: ((Bool) -> Void)?
    var onScale: ((CGFloat) -> Void)?
    var onAlpha: ((CGFloat) -> Void)?
    var onRotation: ((CGFloat) -> Void)?
    var onRemove: (() -> Void)?
    /// The 3D object this mirror stands for.
    weak var owner: AnyObject?

    override var position: CGPoint { didSet { onPosition?(position) } }
    override var isHidden: Bool { didSet { if isHidden != oldValue { onHidden?(isHidden) } } }
    override var alpha: CGFloat { didSet { onAlpha?(alpha) } }
    override var zRotation: CGFloat { didSet { onRotation?(zRotation) } }
    override func removeFromParent() {
        super.removeFromParent()
        onRemove?()
    }
    override func setScale(_ scale: CGFloat) {
        super.setScale(scale)
        onScale?(scale)
    }
}

/// Chunky rounded numerals with a dark outline, the reference games' signature type.
enum OutlinedText {
    static func font(_ size: CGFloat) -> UIFont {
        let base = UIFont.systemFont(ofSize: size, weight: .black)
        if let d = base.fontDescriptor.withDesign(.rounded) { return UIFont(descriptor: d, size: size) }
        return base
    }

    static func attributed(_ text: String, size: CGFloat, fill: UIColor, stroke: UIColor = UIColor(white: 0.08, alpha: 1),
                           strokeWidth: CGFloat = -7) -> NSAttributedString {
        NSAttributedString(string: text, attributes: [
            .font: font(size), .foregroundColor: fill, .strokeColor: stroke, .strokeWidth: strokeWidth,
        ])
    }

    private static var cache: [String: UIImage] = [:]

    /// Text rendered into an image (stroke pass, then fill pass) for 3D label planes.
    static func image(_ text: String, size: CGFloat, fill: UIColor, stroke: UIColor = UIColor(white: 0.1, alpha: 1)) -> UIImage {
        let key = "\(text)|\(size)|\(fill.description)|\(stroke.description)"
        if let hit = cache[key] { return hit }
        let f = font(size)
        let strokeAttrs: [NSAttributedString.Key: Any] = [.font: f, .strokeColor: stroke, .strokeWidth: 16]
        let fillAttrs: [NSAttributedString.Key: Any] = [.font: f, .foregroundColor: fill]
        let s = (text as NSString).size(withAttributes: fillAttrs)
        let pad = size * 0.2
        let canvas = CGSize(width: ceil(s.width + pad * 2), height: ceil(s.height + pad * 2))
        let format = UIGraphicsImageRendererFormat()
        format.scale = 2
        let img = UIGraphicsImageRenderer(size: canvas, format: format).image { _ in
            (text as NSString).draw(at: CGPoint(x: pad, y: pad), withAttributes: strokeAttrs)
            (text as NSString).draw(at: CGPoint(x: pad, y: pad), withAttributes: fillAttrs)
        }
        if cache.count > 400 { cache.removeAll() }
        cache[key] = img
        return img
    }
}

/// 2D layer drawn over the SceneKit view: floating numbers, banners, boss HP, flash.
final class OverlayScene: SKScene {
    override init(size: CGSize) {
        super.init(size: size)
        scaleMode = .resizeFill
        backgroundColor = .clear
        anchorPoint = .zero
    }
    required init?(coder: NSCoder) { fatalError() }
}

/// Projects world points into overlay coordinates (bottom-left origin) through the game camera,
/// and back onto the deck. Pure matrix math, so it works headless (tests, logic) with the same
/// result as `SCNView.projectPoint` once the view is up.
@MainActor
final class Projector {
    weak var view: SCNView?
    weak var camera: SCNNode?
    /// Used when there is no view yet (headless runs); the view's bounds win once it exists.
    var fallbackViewport = CGSize(width: 402, height: 874)

    var viewport: CGSize {
        if let v = view, v.bounds.width > 0 { return v.bounds.size }
        return fallbackViewport
    }

    /// `stable` drops the screen shake (the camera's parent node's offset): logic that maps the
    /// finger to the squad solves against the steady camera, so a shake can't move the squad.
    private func viewProjection(stable: Bool) -> simd_float4x4? {
        guard let node = camera, let cam = node.camera else { return nil }
        let proj = simd_float4x4(cam.projectionTransform(withViewportSize: viewport))
        var world = node.simdWorldTransform
        if stable, let shake = node.parent {
            world = (shake.parent?.simdWorldTransform ?? matrix_identity_float4x4) * node.simdTransform
        }
        return proj * world.inverse
    }

    func overlayPoint(_ v: SCNVector3, stable: Bool = false) -> CGPoint? {
        guard let vp = viewProjection(stable: stable) else { return nil }
        let c = vp * SIMD4<Float>(v.x, v.y, v.z, 1)
        guard c.w > 0.001 else { return nil }
        let size = viewport
        return CGPoint(x: CGFloat((c.x / c.w + 1) / 2) * size.width, y: CGFloat((c.y / c.w + 1) / 2) * size.height)
    }

    /// The world point at `height` above the deck that shows at this overlay point.
    func worldPoint(overlay p: CGPoint, height: Float = 0, stable: Bool = false) -> SCNVector3? {
        guard let vp = viewProjection(stable: stable) else { return nil }
        let size = viewport
        let inv = vp.inverse
        let nx = Float(p.x / size.width) * 2 - 1, ny = Float(p.y / size.height) * 2 - 1
        func at(_ z: Float) -> SIMD3<Float> {
            let w = inv * SIMD4<Float>(nx, ny, z, 1)
            return SIMD3(w.x, w.y, w.z) / w.w
        }
        let a = at(0.2), b = at(0.8)
        let dy = b.y - a.y
        guard abs(dy) > 1e-6 else { return nil }
        let t = (height - a.y) / dy
        let hit = a + (b - a) * t
        return SCNVector3(hit.x, hit.y, hit.z)
    }
}

/// Keeps floating labels from piling on each other: a new label takes the nearest free slot
/// (straight up or down by whole label heights from where it spawned), clear of the labels
/// already up, the squad count, the boss HP bar and the banner, and below the HUD row.
@MainActor
final class TextLayout {
    private(set) var labels: [FloatText3D] = []
    /// Other overlay nodes floating text must not cover (skipped while hidden or detached).
    var obstacles: [SKNode] = []
    /// Overlay points kept clear at the top for the SwiftUI HUD row.
    static let topReserve: CGFloat = 150

    func register(_ t: FloatText3D) { labels.append(t) }

    func addObstacle(_ n: SKNode) {
        // Gone from the overlay, directly or with its container (the boss bar's plate).
        obstacles.removeAll { $0.scene == nil }
        obstacles.append(n)
    }

    func removeObstacle(_ n: SKNode) {
        obstacles.removeAll { $0 === n }
    }

    private static func visible(_ n: SKNode) -> Bool {
        var node: SKNode? = n
        while let c = node {
            if c.isHidden { return false }
            node = c.parent
        }
        return n.scene != nil
    }

    /// A node's overlay frame. Labels are measured from their text instead of asking SpriteKit:
    /// `calculateAccumulatedFrame` on a label whose text just changed rebuilds it on the main
    /// thread while the SCNView may be drawing it on its render thread (a crash).
    static func frame(of n: SKNode) -> CGRect {
        if let l = n as? SKLabelNode, let text = l.attributedText {
            let s = text.size()
            let y = l.verticalAlignmentMode == .center ? l.position.y - s.height / 2 : l.position.y
            return CGRect(x: l.position.x - s.width / 2, y: y, width: s.width, height: s.height)
        }
        // Text-free nodes only (`Banner3D.zone`, the boss bar's plate): a container with a
        // label in it would rebuild that label here. The frame comes back in the parent's space.
        let f = n.calculateAccumulatedFrame()
        guard let parent = n.parent, let scene = n.scene, parent !== scene else { return f }
        let a = parent.convert(CGPoint(x: f.minX, y: f.minY), to: scene)
        let b = parent.convert(CGPoint(x: f.maxX, y: f.maxY), to: scene)
        return CGRect(x: min(a.x, b.x), y: min(a.y, b.y), width: abs(b.x - a.x), height: abs(b.y - a.y))
    }

    /// Offset that moves `frame` into the first free slot (zero if it is already clear).
    func freeOffset(for frame: CGRect, ignoring me: FloatText3D?, in size: CGSize) -> CGPoint {
        var taken = labels.filter { $0 !== me && Self.visible($0.label) }.map { Self.frame(of: $0.label) }
        taken += obstacles.filter(Self.visible).map { Self.frame(of: $0) }
        taken = taken.map { $0.insetBy(dx: -3, dy: -2) }
        var dx: CGFloat = 0
        if frame.minX < 6 { dx = 6 - frame.minX } else if frame.maxX > size.width - 6 { dx = size.width - 6 - frame.maxX }
        let step = frame.height * 0.9
        let top = size.height - Self.topReserve
        var firstInBounds: CGPoint?
        for k: CGFloat in [0, 1, -1, 2, -2, 3, 4, -3, 5, 6] {
            let r = frame.offsetBy(dx: dx, dy: k * step)
            guard r.maxY <= top, r.minY >= 4 else { continue }
            if firstInBounds == nil { firstInBounds = CGPoint(x: dx, y: k * step) }
            if !taken.contains(where: { $0.intersects(r) }) { return CGPoint(x: dx, y: k * step) }
        }
        // Spawned under the HUD: drop it just below the reserve.
        return firstInBounds ?? CGPoint(x: dx, y: min(0, top - frame.maxY))
    }
}

@MainActor
final class FloatText3D: FloatTextVisual {
    let mirror = MirrorNode()
    let label = SKLabelNode()
    var node: SKNode { mirror }
    /// Lane point the label popped up at: projected each frame so it stays on its spot in the
    /// world (camera slide, shake), while the rise is added in screen points, so every label
    /// rises at the same on-screen speed (nearer ones can't catch up with farther ones).
    private var start = CGPoint.zero
    private var lane = CGPoint.zero
    private var offset = CGPoint.zero
    private weak var layout: TextLayout?
    private let mapper: WorldMapper
    private let projector: Projector

    init(overlay: SKScene, mapper: WorldMapper, projector: Projector, layout: TextLayout) {
        self.mapper = mapper
        self.projector = projector
        self.layout = layout
        label.isHidden = true
        label.verticalAlignmentMode = .center
        label.zPosition = 50
        overlay.addChild(label)
        layout.register(self)
        mirror.onHidden = { [weak self] h in
            guard let self else { return }
            if h {
                self.offset = .zero
            } else {
                // Placed when it pops up (and again if its text grows); afterwards it rises.
                self.start = self.lane
                self.offset = .zero
                self.place()
                self.label.isHidden = false
                self.settle()
            }
            self.label.isHidden = h
        }
        mirror.onAlpha = { [label] a in label.alpha = a }
        mirror.onPosition = { [weak self] p in
            guard let self else { return }
            self.lane = p
            self.place()
        }
    }

    /// Screen points the label has risen (logic moves it up in lane points; one for one).
    var rise: CGFloat { lane.y - start.y }

    private func place() {
        guard let s = projector.overlayPoint(mapper.world(start, height: 1.6)) else { return }
        label.position = CGPoint(x: s.x + offset.x, y: s.y + offset.y + rise)
    }

    /// Moves the label into the nearest free slot (no move if it is already clear).
    private func settle() {
        guard let layout, let scene = label.scene, !label.isHidden else { return }
        let d = layout.freeOffset(for: TextLayout.frame(of: label), ignoring: self, in: scene.size)
        offset.x += d.x
        offset.y += d.y
        place()
    }

    func set(text: String, tone: Tone, size: CGFloat) {
        label.attributedText = OutlinedText.attributed(text, size: size * 1.15, fill: Art3D.color(tone, forText: true))
        // A merged label that grew ("+1" to "+12") is laid out again so it can't grow into a neighbour.
        settle()
    }
}

@MainActor
final class SquadBadge3D: SquadBadgeVisual {
    let mirror = MirrorNode()
    let label = SKLabelNode()
    var node: SKNode { mirror }

    init(overlay: SKScene, mapper: WorldMapper, projector: Projector) {
        label.verticalAlignmentMode = .center
        label.zPosition = 40
        overlay.addChild(label)
        mirror.onHidden = { [label] h in label.isHidden = h }
        mirror.onPosition = { [label, mapper, projector] p in
            // Logic places the badge above the formation; pin it just above the squad's heads.
            if let s = projector.overlayPoint(mapper.world(CGPoint(x: p.x, y: mapper.squadY), height: 2.6)) {
                label.position = CGPoint(x: s.x, y: s.y + 6)
            }
        }
    }

    func set(count: Int) {
        label.attributedText = OutlinedText.attributed("\(count)", size: 22, fill: UIColor(red: 0.55, green: 0.85, blue: 1, alpha: 1))
    }
}

@MainActor
final class HitFlash3D: HitFlashVisual {
    let dummy = SKNode()
    let sprite = SKSpriteNode()
    var node: SKNode { dummy }

    init(overlay: SKScene) {
        sprite.anchorPoint = .zero
        sprite.alpha = 0
        sprite.zPosition = 100
        overlay.addChild(sprite)
    }

    func layout(size: CGSize) {
        sprite.size = size
        // Red vignette: clear centre, strong edges.
        let img = UIGraphicsImageRenderer(size: CGSize(width: 64, height: 128)).image { ctx in
            let colors = [UIColor(red: 1, green: 0.1, blue: 0.1, alpha: 0).cgColor, UIColor(red: 1, green: 0.08, blue: 0.05, alpha: 0.85).cgColor] as CFArray
            let g = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: [0.35, 1])!
            ctx.cgContext.scaleBy(x: 1, y: 2)
            ctx.cgContext.drawRadialGradient(g, startCenter: CGPoint(x: 32, y: 32), startRadius: 0,
                                             endCenter: CGPoint(x: 32, y: 32), endRadius: 46, options: [.drawsAfterEndLocation])
        }
        sprite.texture = SKTexture(image: img)
    }

    func flash() {
        sprite.removeAllActions()
        sprite.alpha = 0.9
        sprite.run(.fadeOut(withDuration: 0.35))
    }
}

/// Ribbon banner (lane swap, boss intro, victory/defeat), styled after the reference's blue ribbon.
@MainActor
final class Banner3D: BannerVisual {
    let dummy = SKNode()
    let root = SKNode()
    /// Invisible box over the ribbon and its crest: what floating text keeps clear of (a
    /// text-free stand-in, so measuring it never rebuilds the banner's labels).
    let zone = SKSpriteNode(color: .clear, size: .zero)
    static let overlayZ: CGFloat = 90
    private let ribbon = SKShapeNode()
    private let tails = [SKShapeNode(), SKShapeNode()]
    private let title = SKLabelNode()
    private let sub = SKLabelNode()
    private let arrows = [SKLabelNode(), SKLabelNode()]
    private var width: CGFloat = 400
    var node: SKNode { dummy }

    private let defeatCrest = Banner3D.makeDefeatCrest()
    private let victoryCrown = Banner3D.makeVictoryCrown()

    init(overlay: SKScene) {
        root.isHidden = true
        root.zPosition = Self.overlayZ
        overlay.addChild(root)
        for crest in [defeatCrest, victoryCrown] {
            crest.isHidden = true
            root.addChild(crest)
        }
        root.addChild(zone)
        for t in tails { root.addChild(t) }
        root.addChild(ribbon)
        title.verticalAlignmentMode = .center
        sub.verticalAlignmentMode = .center
        root.addChild(title)
        root.addChild(sub)
        for a in arrows { a.verticalAlignmentMode = .center; root.addChild(a) }
    }

    func layout(size: CGSize) {
        width = min(size.width * 0.86, 380)
        let h: CGFloat = 64
        let w = width
        zone.size = CGSize(width: w + 70, height: h + 120)
        zone.position = CGPoint(x: 0, y: 44)
        let path = CGMutablePath()
        // Slightly arched ribbon body.
        // The bottom hangs 8 pt lower than the top so the subtitle sits inside the ribbon.
        path.move(to: CGPoint(x: -w / 2, y: -h / 2 - 2))
        path.addQuadCurve(to: CGPoint(x: w / 2, y: -h / 2 - 2), control: CGPoint(x: 0, y: -h / 2 + 12))
        path.addLine(to: CGPoint(x: w / 2, y: h / 2 + 6))
        path.addQuadCurve(to: CGPoint(x: -w / 2, y: h / 2 + 6), control: CGPoint(x: 0, y: h / 2 + 20))
        path.closeSubpath()
        ribbon.path = path
        ribbon.lineWidth = 3
        for (i, t) in tails.enumerated() {
            let s: CGFloat = i == 0 ? -1 : 1
            let p = CGMutablePath()
            p.move(to: CGPoint(x: s * (w / 2 - 14), y: h / 2 - 4))
            p.addLine(to: CGPoint(x: s * (w / 2 + 34), y: h / 2 - 10))
            p.addLine(to: CGPoint(x: s * (w / 2 + 18), y: 0))
            p.addLine(to: CGPoint(x: s * (w / 2 + 34), y: -h / 2 - 6))
            p.addLine(to: CGPoint(x: s * (w / 2 - 14), y: -h / 2))
            p.closeSubpath()
            t.path = p
            t.lineWidth = 3
        }
        title.position = CGPoint(x: 0, y: 10)
        sub.position = CGPoint(x: 0, y: -18)
        for (i, a) in arrows.enumerated() { a.position = CGPoint(x: (i == 0 ? -1 : 1) * (w / 2 + 2), y: 10) }
        root.position = CGPoint(x: size.width / 2, y: size.height * 0.56)
    }

    func show(text: String, subtitle: String, tone: Tone, arrows showArrows: Bool, emblem: BannerEmblem, duration: Double, reduceMotion: Bool) {
        defeatCrest.isHidden = emblem != .defeat
        victoryCrown.isHidden = emblem != .victory
        let base: UIColor
        switch tone {
        case .danger: base = UIColor(red: 0.78, green: 0.12, blue: 0.14, alpha: 1)
        case .reward: base = UIColor(red: 0.93, green: 0.62, blue: 0.08, alpha: 1)
        case .alert: base = UIColor(red: 0.9, green: 0.45, blue: 0.08, alpha: 1)
        default: base = UIColor(red: 0.16, green: 0.36, blue: 0.86, alpha: 1)
        }
        ribbon.fillColor = base
        ribbon.strokeColor = UIColor(white: 1, alpha: 0.9)
        for t in tails {
            t.fillColor = base.blended(with: .black, amount: 0.35)
            t.strokeColor = UIColor(white: 1, alpha: 0.7)
        }
        title.attributedText = OutlinedText.attributed(text, size: 34, fill: .white)
        sub.attributedText = subtitle.isEmpty ? nil : OutlinedText.attributed(subtitle, size: 13, fill: UIColor(red: 1, green: 0.9, blue: 0.4, alpha: 1), strokeWidth: -5)
        for (i, a) in arrows.enumerated() {
            a.attributedText = OutlinedText.attributed(i == 0 ? "<" : ">", size: 30, fill: UIColor(red: 1, green: 0.85, blue: 0.2, alpha: 1))
            a.isHidden = !showArrows
            a.removeAllActions()
            let x = (i == 0 ? -1 : 1) * (width / 2 + 2)
            a.position.x = x
            if showArrows && !reduceMotion {
                let d: CGFloat = i == 0 ? -10 : 10
                a.run(.repeatForever(.sequence([.moveTo(x: x + d, duration: 0.22), .moveTo(x: x, duration: 0.22)])))
            }
        }
        for crest in [defeatCrest, victoryCrown] where !crest.isHidden {
            crest.removeAllActions()
            crest.setScale(1)
            if !reduceMotion {
                crest.setScale(0.2)
                let pop = SKAction.sequence([.wait(forDuration: 0.12), .scale(to: 1.12, duration: 0.18), .scale(to: 1, duration: 0.1)])
                crest.run(pop)
            }
        }
        root.removeAllActions()
        root.isHidden = false
        root.alpha = 0
        root.setScale(reduceMotion ? 1 : 0.4)
        let pop = SKAction.group([.fadeIn(withDuration: 0.15), .scale(to: 1, duration: 0.22)])
        pop.timingMode = .easeOut
        root.run(.sequence([pop, .wait(forDuration: max(0.2, duration - 0.5)), .fadeOut(withDuration: 0.3), .hide()]))
    }
}

// MARK: - End-of-level crests

extension Banner3D {
    private static func shape(_ path: CGPath, fill: UIColor, stroke: UIColor, width: CGFloat = 3) -> SKShapeNode {
        let n = SKShapeNode(path: path)
        n.fillColor = fill
        n.strokeColor = stroke
        n.lineWidth = width
        n.lineJoin = .round
        return n
    }

    /// Crossed battle axes behind a dark red shield with ogre horns, rising above the ribbon:
    /// the reference's defeat crest in flat shapes.
    static func makeDefeatCrest() -> SKNode {
        let root = SKNode()
        root.position = CGPoint(x: 0, y: 58)
        let outline = UIColor(white: 0.08, alpha: 1)
        let steel = UIColor(red: 0.72, green: 0.76, blue: 0.82, alpha: 1)
        let wood = UIColor(red: 0.45, green: 0.27, blue: 0.13, alpha: 1)
        for side: CGFloat in [-1, 1] {
            let axe = SKNode()
            axe.zRotation = side * 0.62
            axe.addChild(shape(CGPath(roundedRect: CGRect(x: -6, y: -88, width: 12, height: 168), cornerWidth: 5, cornerHeight: 5, transform: nil),
                               fill: wood, stroke: outline))
            // Crescent axe head at the top of the handle, blade facing outward.
            let head = CGMutablePath()
            head.move(to: CGPoint(x: 4, y: 76))
            head.addQuadCurve(to: CGPoint(x: 46 * side, y: 92), control: CGPoint(x: 26 * side, y: 70))
            head.addQuadCurve(to: CGPoint(x: 46 * side, y: 34), control: CGPoint(x: 64 * side, y: 63))
            head.addQuadCurve(to: CGPoint(x: 4, y: 48), control: CGPoint(x: 26 * side, y: 52))
            head.closeSubpath()
            axe.addChild(shape(head, fill: steel, stroke: outline))
            root.addChild(axe)
        }
        // Horns curling up from behind the shield.
        for side: CGFloat in [-1, 1] {
            let horn = CGMutablePath()
            horn.move(to: CGPoint(x: 30 * side, y: 22))
            horn.addQuadCurve(to: CGPoint(x: 70 * side, y: 66), control: CGPoint(x: 72 * side, y: 22))
            horn.addQuadCurve(to: CGPoint(x: 26 * side, y: 40), control: CGPoint(x: 52 * side, y: 36))
            horn.closeSubpath()
            root.addChild(shape(horn, fill: UIColor(red: 0.96, green: 0.9, blue: 0.76, alpha: 1), stroke: outline))
        }
        let shield = CGMutablePath()
        shield.move(to: CGPoint(x: -44, y: 40))
        shield.addLine(to: CGPoint(x: 44, y: 40))
        shield.addLine(to: CGPoint(x: 44, y: -4))
        shield.addQuadCurve(to: CGPoint(x: 0, y: -50), control: CGPoint(x: 40, y: -36))
        shield.addQuadCurve(to: CGPoint(x: -44, y: -4), control: CGPoint(x: -40, y: -36))
        shield.closeSubpath()
        root.addChild(shape(shield, fill: UIColor(red: 0.72, green: 0.1, blue: 0.1, alpha: 1), stroke: UIColor(red: 1, green: 0.8, blue: 0.3, alpha: 1), width: 4))
        // A cracked skull mark on the shield.
        let skull = SKShapeNode(circleOfRadius: 15)
        skull.fillColor = UIColor(white: 0.95, alpha: 1)
        skull.strokeColor = outline
        skull.lineWidth = 2
        skull.position = CGPoint(x: 0, y: 8)
        root.addChild(skull)
        for side: CGFloat in [-1, 1] {
            let eye = SKShapeNode(circleOfRadius: 4)
            eye.fillColor = outline
            eye.strokeColor = .clear
            eye.position = CGPoint(x: 6 * side, y: 9)
            root.addChild(eye)
        }
        return root
    }

    /// Gold crown with jewels over the victory ribbon.
    static func makeVictoryCrown() -> SKNode {
        let root = SKNode()
        root.position = CGPoint(x: 0, y: 56)
        let crown = CGMutablePath()
        crown.move(to: CGPoint(x: -52, y: -18))
        crown.addLine(to: CGPoint(x: -58, y: 30))
        crown.addLine(to: CGPoint(x: -28, y: 6))
        crown.addLine(to: CGPoint(x: 0, y: 40))
        crown.addLine(to: CGPoint(x: 28, y: 6))
        crown.addLine(to: CGPoint(x: 58, y: 30))
        crown.addLine(to: CGPoint(x: 52, y: -18))
        crown.closeSubpath()
        root.addChild(shape(crown, fill: UIColor(red: 1, green: 0.78, blue: 0.16, alpha: 1), stroke: UIColor(white: 0.08, alpha: 1)))
        for (x, y) in [(CGFloat(-58), CGFloat(30)), (0, 40), (58, 30)] {
            let orb = SKShapeNode(circleOfRadius: 6)
            orb.fillColor = UIColor(red: 1, green: 0.92, blue: 0.5, alpha: 1)
            orb.strokeColor = UIColor(white: 0.08, alpha: 1)
            orb.lineWidth = 2
            orb.position = CGPoint(x: x, y: y)
            root.addChild(orb)
        }
        for (x, c) in [(CGFloat(-26), UIColor(red: 0.2, green: 0.5, blue: 1, alpha: 1)), (0, UIColor(red: 0.9, green: 0.15, blue: 0.2, alpha: 1)),
                       (26, UIColor(red: 0.2, green: 0.5, blue: 1, alpha: 1))] {
            let gem = SKShapeNode(circleOfRadius: 6)
            gem.fillColor = c
            gem.strokeColor = UIColor(white: 0.08, alpha: 1)
            gem.lineWidth = 2
            gem.position = CGPoint(x: x, y: -4)
            root.addChild(gem)
        }
        return root
    }
}
