import SceneKit
import SwiftUI

/// Hosts the 3D art set: an SCNView with the overlay SKScene, a display link that drives
/// the (headless) logic scene, and horizontal drags forwarded to the squad.
struct Game3DView: UIViewRepresentable {
    let session: GameSession
    let art: Art3D

    func makeCoordinator() -> Driver { Driver(scene: session.scene) }

    func makeUIView(context: Context) -> HostView {
        let v = HostView(frame: .zero, options: [SCNView.Option.preferredRenderingAPI.rawValue: SCNRenderingAPI.metal.rawValue])
        v.scene = art.scene
        v.pointOfView = art.cameraNode
        v.overlaySKScene = art.overlay
        v.antialiasingMode = .multisampling4X
        v.preferredFramesPerSecond = 60
        v.rendersContinuously = true
        v.isPlaying = true
        v.backgroundColor = .black
        v.showsStatistics = LaunchOptions.current.showStats
        v.isAccessibilityElement = true
        v.accessibilityLabel = "Game field. Drag left or right to move the squad."
        art.projector.view = v
        let scene = session.scene
        let art = art
        v.onLayout = { [weak v] size in
            scene.startHeadless(size: size)
            if v?.pointOfView == nil { v?.pointOfView = art.cameraNode }
        }
        context.coordinator.start()
        let pan = UIPanGestureRecognizer(target: context.coordinator, action: #selector(Driver.pan(_:)))
        pan.maximumNumberOfTouches = 1
        v.addGestureRecognizer(pan)
        return v
    }

    func updateUIView(_ uiView: HostView, context: Context) {}

    static func dismantleUIView(_ uiView: HostView, coordinator: Driver) {
        coordinator.stop()
        uiView.isPlaying = false
    }

    final class HostView: SCNView {
        var onLayout: ((CGSize) -> Void)?
        override func layoutSubviews() {
            super.layoutSubviews()
            if bounds.width > 0 { onLayout?(bounds.size) }
        }
    }

    @MainActor
    final class Driver: NSObject {
        let scene: GameScene
        private var link: CADisplayLink?
        private var lastX: CGFloat = 0

        init(scene: GameScene) { self.scene = scene }

        func start() {
            let l = CADisplayLink(target: self, selector: #selector(tick(_:)))
            l.preferredFrameRateRange = CAFrameRateRange(minimum: 60, maximum: 60, preferred: 60)
            l.add(to: .main, forMode: .common)
            link = l
        }

        func stop() {
            link?.invalidate()
            link = nil
        }

        @objc func tick(_ link: CADisplayLink) {
            scene.update(link.timestamp)
        }

        @objc func pan(_ g: UIPanGestureRecognizer) {
            let x = g.translation(in: g.view).x
            switch g.state {
            case .began:
                lastX = x
            case .changed:
                scene.drag(by: x - lastX)
                lastX = x
            case .ended, .cancelled, .failed:
                scene.endDrag()
            default:
                break
            }
        }
    }
}
