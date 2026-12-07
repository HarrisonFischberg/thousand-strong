import SceneKit
import SpriteKit
import simd

/// A flipbook of pre-skinned poses baked by Tools/bake_poses.py. All frames share UVs and
/// indices; swapping `node.geometry` between frames animates a character for the cost of
/// a static mesh, which is what lets hundreds of them run at 60 fps.
final class PoseSet {
    let frames: [SCNGeometry]
    /// Per-frame model-space matrix of the socket joint (e.g. right hand), if baked.
    let sockets: [simd_float4x4]
    let fps: Double
    /// Model-space bounds of frame 0.
    let minBound: SIMD3<Float>
    let maxBound: SIMD3<Float>
    var height: Float { maxBound.y - minBound.y }

    init(frames: [SCNGeometry], sockets: [simd_float4x4], fps: Double, minBound: SIMD3<Float>, maxBound: SIMD3<Float>) {
        self.frames = frames
        self.sockets = sockets
        self.fps = fps
        self.minBound = minBound
        self.maxBound = maxBound
    }

    func frame(at time: Double, offset: Double = 0) -> Int {
        guard frames.count > 1 else { return 0 }
        let i = Int((time + offset) * fps) % frames.count
        return i < 0 ? i + frames.count : i
    }

    /// Same meshes with different materials (geometry copies share vertex data).
    func reskinned(_ materials: [SCNMaterial]) -> PoseSet {
        let copies = frames.map { g -> SCNGeometry in
            let c = g.copy() as! SCNGeometry
            c.materials = materials.count == g.materials.count ? materials : g.materials.indices.map { materials[min($0, materials.count - 1)] }
            return c
        }
        return PoseSet(frames: copies, sockets: sockets, fps: fps, minBound: minBound, maxBound: maxBound)
    }
}

enum PoseLoader {
    enum LoadError: Error { case missing(String), corrupt(String) }

    /// Loads `<name>.pose` from the bundle. `texture` names a PNG in the bundle; without one
    /// the baked per-primitive colors are used.
    static func load(_ name: String, texture: String? = nil) throws -> PoseSet {
        guard let url = Bundle.main.url(forResource: name, withExtension: "pose") else { throw LoadError.missing(name) }
        let data = try Data(contentsOf: url)
        var off = 0
        func u32() -> Int { defer { off += 4 }; return Int(data.withUnsafeBytes { $0.loadUnaligned(fromByteOffset: off, as: UInt32.self) }) }
        func f32() -> Float { defer { off += 4 }; return data.withUnsafeBytes { $0.loadUnaligned(fromByteOffset: off, as: Float.self) } }
        guard data.count > 28, data.prefix(4) == Data("POSE".utf8) else { throw LoadError.corrupt(name) }
        off = 4
        let version = u32()
        let vc = u32(), fc = u32(), pc = u32()
        let duration = f32()
        let hasSocket = version >= 2 ? u32() == 1 : false
        var prims: [(start: Int, count: Int, color: UIColor)] = []
        for _ in 0..<pc {
            let s = u32(), c = u32()
            let r = f32(), g = f32(), b = f32(), a = f32()
            prims.append((s, c, UIColor(red: CGFloat(r), green: CGFloat(g), blue: CGFloat(b), alpha: CGFloat(a))))
        }
        let ic = u32()
        let indexData = data.subdata(in: off..<(off + ic * 4)); off += ic * 4
        let uvData = data.subdata(in: off..<(off + vc * 8)); off += vc * 8
        let uvSource = SCNGeometrySource(data: uvData, semantic: .texcoord, vectorCount: vc, usesFloatComponents: true,
                                         componentsPerVector: 2, bytesPerComponent: 4, dataOffset: 0, dataStride: 8)
        let elements = prims.map { p in
            SCNGeometryElement(data: indexData.subdata(in: (p.start * 4)..<((p.start + p.count) * 4)),
                               primitiveType: .triangles, primitiveCount: p.count / 3, bytesPerIndex: 4)
        }
        let materials: [SCNMaterial] = prims.map { p in
            let m = SCNMaterial()
            m.lightingModel = .lambert
            if let texture, let image = UIImage(named: texture) {
                m.diffuse.contents = image
            } else {
                m.diffuse.contents = p.color
            }
            return m
        }
        var frames: [SCNGeometry] = []
        var sockets: [simd_float4x4] = []
        var lo = SIMD3<Float>(repeating: .greatestFiniteMagnitude), hi = -lo
        for f in 0..<fc {
            let posData = data.subdata(in: off..<(off + vc * 12)); off += vc * 12
            let nrmData = data.subdata(in: off..<(off + vc * 12)); off += vc * 12
            if f == 0 {
                posData.withUnsafeBytes { raw in
                    for i in 0..<vc {
                        let v = SIMD3<Float>(raw.loadUnaligned(fromByteOffset: i * 12, as: Float.self),
                                             raw.loadUnaligned(fromByteOffset: i * 12 + 4, as: Float.self),
                                             raw.loadUnaligned(fromByteOffset: i * 12 + 8, as: Float.self))
                        lo = simd_min(lo, v); hi = simd_max(hi, v)
                    }
                }
            }
            if hasSocket {
                var cols: [Float] = []
                for _ in 0..<16 { cols.append(f32()) }
                sockets.append(simd_float4x4(SIMD4(cols[0], cols[1], cols[2], cols[3]), SIMD4(cols[4], cols[5], cols[6], cols[7]),
                                             SIMD4(cols[8], cols[9], cols[10], cols[11]), SIMD4(cols[12], cols[13], cols[14], cols[15])))
            }
            let pos = SCNGeometrySource(data: posData, semantic: .vertex, vectorCount: vc, usesFloatComponents: true,
                                        componentsPerVector: 3, bytesPerComponent: 4, dataOffset: 0, dataStride: 12)
            let nrm = SCNGeometrySource(data: nrmData, semantic: .normal, vectorCount: vc, usesFloatComponents: true,
                                        componentsPerVector: 3, bytesPerComponent: 4, dataOffset: 0, dataStride: 12)
            let g = SCNGeometry(sources: [pos, nrm, uvSource], elements: elements)
            g.materials = materials
            frames.append(g)
        }
        let fps = duration > 0 ? Double(fc) / Double(duration) : 1
        return PoseSet(frames: frames, sockets: sockets, fps: fps, minBound: lo, maxBound: hi)
    }
}

/// A node that plays a PoseSet, normalised to a target height with feet at y = 0.
final class PoseActor {
    let root = SCNNode()
    let body = SCNNode()
    private(set) var poses: PoseSet
    private var shownFrame = -1
    var timeOffset: Double = 0
    var speed: Double = 1

    init(poses: PoseSet, height: Float, facing yaw: Float = 0) {
        self.poses = poses
        root.addChildNode(body)
        setPoses(poses, height: height)
        body.eulerAngles.y = yaw
    }

    func setPoses(_ p: PoseSet, height: Float) {
        poses = p
        let s = height / max(p.height, 0.0001)
        body.scale = SCNVector3(s, s, s)
        let c = (p.minBound + p.maxBound) * 0.5
        body.pivot = SCNMatrix4MakeTranslation(c.x, p.minBound.y, c.z)
        shownFrame = -1
    }

    @discardableResult
    func animate(time: Double) -> Int {
        let f = poses.frame(at: time * speed, offset: timeOffset)
        if f != shownFrame {
            shownFrame = f
            body.geometry = poses.frames[f]
        }
        return f
    }

    /// Socket matrix (model space) for the frame last shown, mapped into `body`'s parent space.
    func socketTransform() -> simd_float4x4? {
        guard shownFrame >= 0, shownFrame < poses.sockets.count else { return nil }
        return body.simdTransform * simd_float4x4(body.pivot).inverse * poses.sockets[shownFrame]
    }
}
