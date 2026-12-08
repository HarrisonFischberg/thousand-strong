import SceneKit
import UIKit

// `exp_air_strike` art: the AIR STRIKE crate and the jets that fly the strike. Everything is
// built from SceneKit primitives and drawn-in-code images; the blasts reuse the shared bursts.

extension Art3D {
    func playAirStrike(xs: [CGFloat], fromY: CGFloat, toY: CGFloat, duration: Double) {
        let altitude: Float = 7
        for (i, x) in xs.enumerated() {
            // The outer jets trail the lead a little, like a loose formation.
            let lag = i == xs.count / 2 ? 0 : 0.12
            let from = CGPoint(x: x, y: fromY), to = CGPoint(x: x, y: toY)
            for (node, height) in [(AirStrikeProps.jet(), altitude), (AirStrikeProps.shadow(), Float(0.06))] {
                node.position = mapper.world(from, height: height)
                node.isHidden = true
                scene.rootNode.addChildNode(node)
                node.runAction(.sequence([.wait(duration: lag), .unhide(),
                                          .move(to: mapper.world(to, height: height), duration: duration - lag),
                                          .removeFromParentNode()]))
            }
        }
    }
}

@MainActor
enum AirStrikeProps {
    private static var cache: [String: SCNNode] = [:]

    private static func cached(_ key: String, _ make: () -> SCNNode) -> SCNNode {
        if let hit = cache[key] { return hit.clone() }
        let n = make()
        cache[key] = n
        return n.clone()
    }

    static let olive = UIColor(red: 0.34, green: 0.42, blue: 0.2, alpha: 1)
    static let signal = UIColor(red: 0.78, green: 0.12, blue: 0.14, alpha: 1)

    /// An olive supply crate with yellow-and-black hazard bands and a red AIR STRIKE badge that
    /// leans back toward the camera, sized like the power-up crates.
    static func crate() -> SCNNode {
        cached("crate") {
            let root = SCNNode()
            let body = SCNBox(width: 1.15, height: 1.05, length: 0.9, chamferRadius: 0.1)
            body.chamferSegmentCount = 3
            let m = Mat.lit(olive, .blinn)
            m.specular.contents = UIColor(white: 0.6, alpha: 1)
            m.emission.contents = olive.blended(with: .black, amount: 0.65)
            body.materials = [m]
            let b = SCNNode(geometry: body)
            b.position.y = 0.525
            root.addChildNode(b)
            let hazard = Mat.lit(.white, .blinn)
            hazard.diffuse.contents = hazardStripes
            hazard.emission.contents = UIColor(white: 0.25, alpha: 1)
            for y: Float in [0.16, 0.89] {
                let g = SCNBox(width: 1.2, height: 0.14, length: 0.95, chamferRadius: 0.03)
                g.materials = [hazard]
                let n = SCNNode(geometry: g)
                n.position.y = y
                root.addChildNode(n)
            }
            let badgeMat = SCNMaterial()
            badgeMat.diffuse.contents = badge
            badgeMat.lightingModel = .constant
            badgeMat.isDoubleSided = true
            let icon = SCNNode(geometry: SCNPlane(width: 1.3, height: 0.91))
            icon.geometry?.materials = [badgeMat]
            icon.position = SCNVector3(0, 1.2, 0.3)
            icon.eulerAngles.x = -0.75
            root.addChildNode(icon)
            let flat = root.flattenedClone()
            flat.castsShadow = true
            return flat
        }
    }

    static let hazardStripes: UIImage = UIGraphicsImageRenderer(size: CGSize(width: 128, height: 16)).image { ctx in
        UIColor(red: 1, green: 0.8, blue: 0.1, alpha: 1).setFill()
        ctx.fill(CGRect(x: 0, y: 0, width: 128, height: 16))
        UIColor(white: 0.1, alpha: 1).setFill()
        for k in stride(from: -16, to: 128, by: 16) {
            let path = UIBezierPath()
            path.move(to: CGPoint(x: k, y: 16)); path.addLine(to: CGPoint(x: k + 8, y: 16))
            path.addLine(to: CGPoint(x: k + 16, y: 0)); path.addLine(to: CGPoint(x: k + 8, y: 0))
            path.close(); path.fill()
        }
    }

    /// Red signal plate with a white jet and "AIR STRIKE" in chunky italic capitals.
    static let badge: UIImage = UIGraphicsImageRenderer(size: CGSize(width: 260, height: 182)).image { ctx in
        let rect = CGRect(x: 6, y: 6, width: 248, height: 170)
        let plate = UIBezierPath(roundedRect: rect, cornerRadius: 28)
        signal.setFill(); plate.fill()
        UIColor.white.setStroke(); plate.lineWidth = 10; plate.stroke()
        let cfg = UIImage.SymbolConfiguration(pointSize: 64, weight: .black)
        if let s = UIImage(systemName: "airplane", withConfiguration: cfg)?.withTintColor(.white, renderingMode: .alwaysOriginal) {
            // Nose up the road.
            let cg = ctx.cgContext
            cg.saveGState()
            cg.translateBy(x: 130, y: 66)
            cg.rotate(by: -.pi / 2)
            s.draw(in: CGRect(x: -s.size.width / 2, y: -s.size.height / 2, width: s.size.width, height: s.size.height))
            cg.restoreGState()
        }
        var font = UIFont.systemFont(ofSize: 40, weight: .black)
        if let d = font.fontDescriptor.withDesign(.rounded)?.withSymbolicTraits(.traitItalic) { font = UIFont(descriptor: d, size: 40) }
        let text = NSAttributedString(string: "AIR STRIKE", attributes: [
            .font: font, .foregroundColor: UIColor.white,
            .strokeColor: UIColor(red: 0.05, green: 0.08, blue: 0.22, alpha: 1), .strokeWidth: -5])
        let size = text.size()
        text.draw(at: CGPoint(x: 130 - size.width / 2, y: 122 - size.height / 2))
    }

    /// A stubby toy jet, nose along -Z: grey fuselage, swept wings, tail fin, glowing canopy and exhaust.
    static func jet() -> SCNNode {
        cached("jet") {
            let root = SCNNode()
            let hull = Mat.lit(UIColor(red: 0.58, green: 0.63, blue: 0.7, alpha: 1), .blinn)
            hull.specular.contents = UIColor(white: 0.9, alpha: 1)
            hull.emission.contents = UIColor(white: 0.12, alpha: 1)
            let trim = Mat.lit(signal, .blinn)
            func add(_ g: SCNGeometry, _ m: SCNMaterial, _ p: SCNVector3, rx: Float = 0, ry: Float = 0) {
                g.materials = [m]
                let n = SCNNode(geometry: g)
                n.position = p
                n.eulerAngles = SCNVector3(rx, ry, 0)
                root.addChildNode(n)
            }
            let body = SCNCapsule(capRadius: 0.36, height: 3.4)
            body.radialSegmentCount = 12
            add(body, hull, SCNVector3(0, 0, 0), rx: -.pi / 2)
            let nose = SCNCone(topRadius: 0, bottomRadius: 0.3, height: 0.7)
            nose.radialSegmentCount = 12
            add(nose, trim, SCNVector3(0, 0, -1.85), rx: -.pi / 2)
            // Swept wings: two slabs angled back from the root.
            for side: Float in [-1, 1] {
                add(SCNBox(width: 1.9, height: 0.1, length: 0.9, chamferRadius: 0.04), hull,
                    SCNVector3(side * 1.0, -0.05, 0.25), ry: -side * 0.35)
                add(SCNBox(width: 0.8, height: 0.08, length: 0.45, chamferRadius: 0.03), hull,
                    SCNVector3(side * 0.5, 0.05, 1.45), ry: -side * 0.3)
                add(SCNBox(width: 0.3, height: 0.11, length: 0.6, chamferRadius: 0.03), trim,
                    SCNVector3(side * 1.75, -0.04, 0.55), ry: -side * 0.35)
            }
            add(SCNBox(width: 0.1, height: 0.8, length: 0.7, chamferRadius: 0.03), trim, SCNVector3(0, 0.45, 1.4))
            let canopy = SCNSphere(radius: 0.3)
            canopy.segmentCount = 12
            let glass = Mat.lit(UIColor(red: 0.45, green: 0.85, blue: 1, alpha: 1), .blinn)
            glass.emission.contents = UIColor(red: 0.15, green: 0.4, blue: 0.6, alpha: 1)
            canopy.materials = [glass]
            let c = SCNNode(geometry: canopy)
            c.position = SCNVector3(0, 0.25, -0.75)
            c.scale = SCNVector3(0.8, 0.7, 1.6)
            root.addChildNode(c)
            let flame = SCNSphere(radius: 0.26)
            flame.segmentCount = 10
            flame.materials = [Mat.glow(UIColor(red: 1, green: 0.6, blue: 0.2, alpha: 1))]
            let f = SCNNode(geometry: flame)
            f.position = SCNVector3(0, 0, 1.95)
            f.scale = SCNVector3(1, 1, 2.2)
            root.addChildNode(f)
            let flat = root.flattenedClone()
            flat.scale = SCNVector3(1.4, 1.4, 1.4)
            let holder = SCNNode()
            holder.addChildNode(flat)
            return holder
        }
    }

    /// The jet's dark silhouette, flat on the deck under it.
    static func shadow() -> SCNNode {
        cached("shadow") {
            let img = UIGraphicsImageRenderer(size: CGSize(width: 128, height: 128)).image { ctx in
                UIColor(white: 0, alpha: 1).setFill()
                let cg = ctx.cgContext
                cg.fillEllipse(in: CGRect(x: 54, y: 4, width: 20, height: 120))
                cg.move(to: CGPoint(x: 64, y: 40)); cg.addLine(to: CGPoint(x: 124, y: 74)); cg.addLine(to: CGPoint(x: 120, y: 84))
                cg.addLine(to: CGPoint(x: 8, y: 84)); cg.addLine(to: CGPoint(x: 4, y: 74)); cg.closePath(); cg.fillPath()
                cg.move(to: CGPoint(x: 64, y: 100)); cg.addLine(to: CGPoint(x: 92, y: 116)); cg.addLine(to: CGPoint(x: 36, y: 116))
                cg.closePath(); cg.fillPath()
            }
            let m = SCNMaterial()
            m.diffuse.contents = img
            m.lightingModel = .constant
            m.transparency = 0.32
            m.writesToDepthBuffer = false
            m.isDoubleSided = true
            let plane = SCNPlane(width: 5.2, height: 5.2)
            plane.materials = [m]
            let n = SCNNode(geometry: plane)
            n.eulerAngles.x = -.pi / 2
            let holder = SCNNode()
            holder.addChildNode(n)
            return holder
        }
    }
}
