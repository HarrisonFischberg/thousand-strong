import CoreGraphics

/// Perspective mapping shared by game logic and the art layer. Entities live in lane space
/// (wx in -1...1 across the road, y in screen points) and are projected each frame.
struct Perspective {
    /// Side lanes are |wx| > laneEdge; the horde fills the middle. Like the reference, each tile
    /// column takes under a fifth of the bridge and the horde's carpet the wide middle.
    static let laneEdge: CGFloat = 0.64

    var width: CGFloat = 400
    var horizonY: CGFloat = 700
    var bottomHalf: CGFloat = 200
    var topHalf: CGFloat = 80
    /// How much sprites shrink toward the horizon (0 for a flat lane space that a 3D camera projects).
    var depthShrink: CGFloat = 0.48

    init() {}

    /// Flat lane space: no fake perspective, the renderer's camera supplies it.
    static func flat(size: CGSize) -> Perspective {
        var p = Perspective(size: size)
        p.topHalf = p.bottomHalf
        p.depthShrink = 0
        return p
    }

    init(size: CGSize) {
        width = size.width
        horizonY = size.height * 0.84
        bottomHalf = size.width * 0.5
        topHalf = size.width * 0.19
    }

    func t(_ y: CGFloat) -> CGFloat { min(max(y / horizonY, 0), 1) }
    func halfWidth(_ y: CGFloat) -> CGFloat { bottomHalf + (topHalf - bottomHalf) * t(y) }
    func x(_ wx: CGFloat, _ y: CGFloat) -> CGFloat { width / 2 + wx * halfWidth(y) }
    func scale(_ y: CGFloat) -> CGFloat { 1 - depthShrink * t(y) }
    func wx(screenX: CGFloat, y: CGFloat) -> CGFloat { (screenX - width / 2) / halfWidth(y) }
    /// Screen width of one side lane at depth y.
    func laneWidth(_ y: CGFloat) -> CGFloat { halfWidth(y) * (1 - Self.laneEdge) }
}
