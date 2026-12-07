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

/// Projects world points into overlay coordinates through the SCNView's camera.
@MainActor
final class Projector {
    weak var view: SCNView?

    func overlayPoint(_ v: SCNVector3) -> CGPoint? {
        guard let view else { return nil }
        let p = view.projectPoint(v)
        guard p.z > 0, p.z < 1 else { return nil }
        // projectPoint returns view coordinates with a top-left origin; the overlay is bottom-left.
        return CGPoint(x: CGFloat(p.x), y: view.bounds.height - CGFloat(p.y))
    }
}

@MainActor
final class FloatText3D: FloatTextVisual {
    let mirror = MirrorNode()
    let label = SKLabelNode()
    var node: SKNode { mirror }

    init(overlay: SKScene, mapper: WorldMapper, projector: Projector) {
        label.isHidden = true
        label.verticalAlignmentMode = .center
        label.zPosition = 50
        overlay.addChild(label)
        mirror.onHidden = { [label] h in label.isHidden = h }
        mirror.onAlpha = { [label] a in label.alpha = a }
        mirror.onPosition = { [label, mapper, projector] p in
            if let s = projector.overlayPoint(mapper.world(p, height: 1.6)) { label.position = s }
        }
    }

    func set(text: String, tone: Tone, size: CGFloat) {
        label.attributedText = OutlinedText.attributed(text, size: size * 1.45, fill: Art3D.color(tone, forText: true))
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
    private let ribbon = SKShapeNode()
    private let tails = [SKShapeNode(), SKShapeNode()]
    private let title = SKLabelNode()
    private let sub = SKLabelNode()
    private let arrows = [SKLabelNode(), SKLabelNode()]
    private var width: CGFloat = 400
    var node: SKNode { dummy }

    init(overlay: SKScene) {
        root.isHidden = true
        root.zPosition = 90
        overlay.addChild(root)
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
        let path = CGMutablePath()
        // Slightly arched ribbon body.
        path.move(to: CGPoint(x: -w / 2, y: -h / 2 + 6))
        path.addQuadCurve(to: CGPoint(x: w / 2, y: -h / 2 + 6), control: CGPoint(x: 0, y: -h / 2 + 20))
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
            p.addLine(to: CGPoint(x: s * (w / 2 + 34), y: -h / 2 + 2))
            p.addLine(to: CGPoint(x: s * (w / 2 - 14), y: -h / 2 + 8))
            p.closeSubpath()
            t.path = p
            t.lineWidth = 3
        }
        title.position = CGPoint(x: 0, y: 10)
        sub.position = CGPoint(x: 0, y: -22)
        for (i, a) in arrows.enumerated() { a.position = CGPoint(x: (i == 0 ? -1 : 1) * (w / 2 + 2), y: 10) }
        root.position = CGPoint(x: size.width / 2, y: size.height * 0.56)
    }

    func show(text: String, subtitle: String, tone: Tone, arrows showArrows: Bool, duration: Double, reduceMotion: Bool) {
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
        root.removeAllActions()
        root.isHidden = false
        root.alpha = 0
        root.setScale(reduceMotion ? 1 : 0.4)
        let pop = SKAction.group([.fadeIn(withDuration: 0.15), .scale(to: 1, duration: 0.22)])
        pop.timingMode = .easeOut
        root.run(.sequence([pop, .wait(forDuration: max(0.2, duration - 0.5)), .fadeOut(withDuration: 0.3), .hide()]))
    }
}
