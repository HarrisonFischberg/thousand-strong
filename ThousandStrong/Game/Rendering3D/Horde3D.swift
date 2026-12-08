import SceneKit
import SpriteKit
import simd

/// Pre-merged horde block meshes: every figure of a block baked into one geometry per
/// animation frame (each figure with its own phase and a little jitter), so a whole block is
/// one draw call. Dead figures are collapsed in the vertex shader through a bitmask uniform.
@MainActor
final class HordeTemplate {
    let frames: [SCNGeometry]
    let fps: Double

    /// Only the current layout's template is kept: a rotation or resize builds a new one and
    /// drops the old, so the cache can't grow.
    private static var cached: (key: String, template: HordeTemplate)?
    private static let widen: Float = 1.7

    static func shared(dx: Float, dz: Float, height: Float) -> HordeTemplate? {
        let key = String(format: "%.3f|%.3f|%.3f", dx, dz, height)
        if let cached, cached.key == key { return cached.template }
        guard let poses = Art3D.poses("zombie_walk", skin: "skin_zombie") else { return nil }
        let t = HordeTemplate(poses: poses, dx: dx, dz: dz, height: height)
        cached = (key, t)
        return t
    }

    private static func floats(_ source: SCNGeometrySource) -> [Float] {
        let n = source.vectorCount * source.componentsPerVector
        var out = [Float](repeating: 0, count: n)
        source.data.withUnsafeBytes { raw in
            for v in 0..<source.vectorCount {
                for k in 0..<source.componentsPerVector {
                    out[v * source.componentsPerVector + k] = raw.loadUnaligned(
                        fromByteOffset: source.dataOffset + v * source.dataStride + k * source.bytesPerComponent, as: Float.self)
                }
            }
        }
        return out
    }

    private init(poses: PoseSet, dx: Float, dz: Float, height: Float) {
        let cols = HordeBlock.cols, rows = HordeBlock.rows, figures = HordeBlock.count
        let src = poses.frames
        // Six key poses of the walk keep memory modest; figures cycle through them out of step.
        let keyCount = min(6, src.count)
        let keys = (0..<keyCount).map { $0 * src.count / keyCount }
        fps = poses.fps * Double(keyCount) / Double(src.count)
        let pos = keys.map { Self.floats(src[$0].sources(for: .vertex)[0]) }
        let nrm = keys.map { Self.floats(src[$0].sources(for: .normal)[0]) }
        let uv = Self.floats(src[0].sources(for: .texcoord)[0])
        let vc = uv.count / 2
        let s = height / max(poses.height, 0.0001)
        let c0 = (poses.minBound + poses.maxBound) * 0.5
        let pivot = SIMD3<Float>(c0.x, poses.minBound.y, c0.z)

        var rng = SeededRNG(seed: 77)
        struct Fig { var x: Float; var z: Float; var yaw: Float; var phase: Int; var scale: Float }
        var figs: [Fig] = []
        for i in 0..<figures {
            let c = i % cols, r = i / cols
            figs.append(Fig(x: (Float(c) - Float(cols - 1) / 2) * dx + Float.random(in: -0.05...0.05, using: &rng),
                            z: -Float(r) * dz + Float.random(in: -0.06...0.06, using: &rng),
                            yaw: Float.random(in: -0.18...0.18, using: &rng),
                            phase: Int.random(in: 0..<keyCount, using: &rng),
                            scale: s * Float.random(in: 0.94...1.06, using: &rng)))
        }

        // Shared UVs, figure ids (texcoord channel 1) and indices.
        var uvAll = [Float](); uvAll.reserveCapacity(figures * vc * 2)
        var ids = [Float](); ids.reserveCapacity(figures * vc * 2)
        for f in 0..<figures {
            uvAll.append(contentsOf: uv)
            for _ in 0..<vc { ids.append(Float(f)); ids.append(0) }
        }
        let uvSource = SCNGeometrySource(data: uvAll.withUnsafeBufferPointer { Data(buffer: $0) }, semantic: .texcoord,
                                         vectorCount: figures * vc, usesFloatComponents: true, componentsPerVector: 2,
                                         bytesPerComponent: 4, dataOffset: 0, dataStride: 8)
        let idSource = SCNGeometrySource(data: ids.withUnsafeBufferPointer { Data(buffer: $0) }, semantic: .texcoord,
                                         vectorCount: figures * vc, usesFloatComponents: true, componentsPerVector: 2,
                                         bytesPerComponent: 4, dataOffset: 0, dataStride: 8)
        var elements: [SCNGeometryElement] = []
        for e in src[0].elements {
            var idx = [UInt32](repeating: 0, count: e.primitiveCount * 3)
            e.data.withUnsafeBytes { raw in
                for k in 0..<idx.count { idx[k] = raw.loadUnaligned(fromByteOffset: k * 4, as: UInt32.self) }
            }
            var all = [UInt32](); all.reserveCapacity(idx.count * figures)
            for f in 0..<figures {
                let off = UInt32(f * vc)
                for v in idx { all.append(v + off) }
            }
            elements.append(SCNGeometryElement(data: all.withUnsafeBufferPointer { Data(buffer: $0) }, primitiveType: .triangles,
                                               primitiveCount: all.count / 3, bytesPerIndex: 4))
        }

        var frames: [SCNGeometry] = []
        for k in 0..<keyCount {
            var p = [Float](repeating: 0, count: figures * vc * 3)
            var n = [Float](repeating: 0, count: figures * vc * 3)
            for (f, fig) in figs.enumerated() {
                let key = (k + fig.phase) % keyCount
                let sp = pos[key], sn = nrm[key]
                let cy = cos(fig.yaw), sy = sin(fig.yaw)
                let base = f * vc * 3
                for v in 0..<vc {
                    // Chunky, stocky figures (wider than the source mesh) so the ranks merge into a carpet.
                    let x = (sp[v * 3] - pivot.x) * fig.scale * Self.widen
                    let y = (sp[v * 3 + 1] - pivot.y) * fig.scale
                    let z = (sp[v * 3 + 2] - pivot.z) * fig.scale * Self.widen
                    p[base + v * 3] = x * cy + z * sy + fig.x
                    p[base + v * 3 + 1] = y
                    p[base + v * 3 + 2] = -x * sy + z * cy + fig.z
                    let nx = sn[v * 3], nz = sn[v * 3 + 2]
                    n[base + v * 3] = nx * cy + nz * sy
                    n[base + v * 3 + 1] = sn[v * 3 + 1]
                    n[base + v * 3 + 2] = -nx * sy + nz * cy
                }
            }
            let ps = SCNGeometrySource(data: p.withUnsafeBufferPointer { Data(buffer: $0) }, semantic: .vertex,
                                       vectorCount: figures * vc, usesFloatComponents: true, componentsPerVector: 3,
                                       bytesPerComponent: 4, dataOffset: 0, dataStride: 12)
            let ns = SCNGeometrySource(data: n.withUnsafeBufferPointer { Data(buffer: $0) }, semantic: .normal,
                                       vectorCount: figures * vc, usesFloatComponents: true, componentsPerVector: 3,
                                       bytesPerComponent: 4, dataOffset: 0, dataStride: 12)
            frames.append(SCNGeometry(sources: [ps, ns, uvSource, idSource], elements: elements))
        }
        self.frames = frames
        _ = rows
    }
}

/// Vertex shader snippet: figures whose bit is clear in the alive mask collapse to a point.
/// Twelve 16-bit words (three float4s) cover up to 192 figures per block.
private let hordeMaskShader = """
#pragma arguments
float4 maskA;
float4 maskB;
float4 maskC;
#pragma body
int fid = int(_geometry.texcoords[1].x + 0.5);
int slot = fid / 16;
float word = slot < 4 ? maskA[slot] : (slot < 8 ? maskB[slot - 4] : maskC[slot - 8]);
uint bits = uint(word + 0.5);
if (((bits >> uint(fid % 16)) & 1u) == 0u) {
    _geometry.position = float4(0.0, -50.0, 0.0, 1.0);
}
"""

@MainActor
final class HordeBlock3D: HordeVisual {
    let dummy = SKNode()
    var node: SKNode { dummy }
    let root = SCNNode()
    private let material = SCNMaterial()
    private var frames: [SCNGeometry] = []
    private var fps = 15.0
    private var words = [UInt16](repeating: 0, count: 12)
    private var maskDirty = false
    private var shownFrame = -1
    private var layoutDX: Float = -1
    private var layoutDZ: Float = -1
    private weak var art: Art3D?
    private let phase = Double.random(in: 0...1)
    static let figureHeight: Float = 1.0

    init(art: Art3D) {
        self.art = art
        // A bright, saturated red carpet like the reference horde: flat red with soft highlights
        // on the helmets instead of the skin texture's muddy detail.
        material.lightingModel = .blinn
        material.diffuse.contents = UIColor(red: 0.95, green: 0.08, blue: 0.08, alpha: 1)
        material.specular.contents = UIColor(white: 0.45, alpha: 1)
        material.shininess = 0.35
        material.emission.contents = UIColor(red: 0.38, green: 0.0, blue: 0.0, alpha: 1)
        material.shaderModifiers = [.geometry: hordeMaskShader]
        root.castsShadow = true
        root.isHidden = true
        art.scene.rootNode.addChildNode(root)
    }

    /// Builds (or, after a relayout changed the lane width, rebuilds) the frames so figures stay
    /// lined up with the logic's hit columns.
    private func ensureFrames() {
        guard let art else { return }
        let m = art.mapper
        let dx = Float(2 * GameScene.hordeSpan / CGFloat(HordeBlock.cols - 1) * m.halfWidth) * m.k
        let dz = Float(HordeBlock.rowSpacing) * m.kz
        guard dx != layoutDX || dz != layoutDZ || frames.isEmpty else { return }
        guard let t = HordeTemplate.shared(dx: dx, dz: dz, height: Self.figureHeight) else { return }
        layoutDX = dx
        layoutDZ = dz
        shownFrame = -1
        fps = t.fps
        frames = t.frames.map { g in
            let c = g.copy() as! SCNGeometry
            c.materials = [material]
            return c
        }
    }

    private func pushMask() {
        material.setValue(NSValue(scnVector4: SCNVector4(Float(words[0]), Float(words[1]), Float(words[2]), Float(words[3]))), forKey: "maskA")
        material.setValue(NSValue(scnVector4: SCNVector4(Float(words[4]), Float(words[5]), Float(words[6]), Float(words[7]))), forKey: "maskB")
        material.setValue(NSValue(scnVector4: SCNVector4(Float(words[8]), Float(words[9]), Float(words[10]), Float(words[11]))), forKey: "maskC")
        maskDirty = false
    }

    func configure(alive: Int) {
        ensureFrames()
        for w in 0..<words.count {
            var bits: UInt16 = 0
            for b in 0..<16 where w * 16 + b < alive { bits |= 1 << UInt16(b) }
            words[w] = bits
        }
        pushMask()
    }

    func kill(index: Int) {
        words[index / 16] &= ~(1 << UInt16(index % 16))
        maskDirty = true      // pushed once per frame in update, however many figures fell
        guard let art else { return }
        let c = index % HordeBlock.cols, r = index / HordeBlock.cols
        let m = art.mapper
        let x = Float((-GameScene.hordeSpan + CGFloat(c) * 2 * GameScene.hordeSpan / CGFloat(HordeBlock.cols - 1)) * m.halfWidth) * m.k
        let p = SCNVector3(root.position.x + x, 0, root.position.z - Float(r) * Float(HordeBlock.rowSpacing) * m.kz)
        art.spawnCorpse(at: p, scale: Self.figureHeight / 1.35)
    }

    func update(y: CGFloat, perspective: Perspective, time: Double) {
        ensureFrames()
        if maskDirty { pushMask() }
        guard let art, !frames.isEmpty else { return }
        root.position = art.mapper.world(CGPoint(x: art.mapper.centerX, y: y))
        let f = Int((time + phase) * fps) % frames.count
        if f != shownFrame {
            shownFrame = f
            root.geometry = frames[f]
        }
    }

    func setHidden(_ hidden: Bool) { root.isHidden = hidden }
}
