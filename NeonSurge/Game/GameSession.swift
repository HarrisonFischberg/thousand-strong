import SpriteKit
import UIKit

@MainActor
final class HUDModel: ObservableObject {
    @Published var snapshot = HUDSnapshot()
}

/// Owns one run's scene and bridges it to SwiftUI. HUD updates go to a separate
/// `HUDModel` so the SpriteView's parent doesn't re-render ten times a second.
@MainActor
final class GameSession: ObservableObject, GameSceneDelegate {
    let scene: GameScene
    let hud = HUDModel()
    @Published private(set) var isPaused = false
    var onFinish: ((RunResult) -> Void)?

    init(config: RunConfig) {
        scene = GameScene(config: config)
        scene.gameDelegate = self
    }

    static func config(level: Int, store: ProgressStore, autoplay: Bool) -> RunConfig {
        RunConfig(
            level: LevelData.level(level),
            weapon: store.data.equippedWeapon,
            fireRate: UpgradeEffects.fireRate(store.level(of: .fireRate)),
            damage: UpgradeEffects.damage(store.level(of: .damage)),
            startSquad: UpgradeEffects.startSquad(store.level(of: .startSquad)),
            unitHP: UpgradeEffects.unitHP(store.level(of: .unitHP)),
            coinBonus: UpgradeEffects.coinBonus(store.level(of: .coinBonus)),
            powerDuration: UpgradeEffects.powerDuration(store.level(of: .powerDuration)),
            autoplay: autoplay,
            reduceMotion: UIAccessibility.isReduceMotionEnabled,
            stress: LaunchOptions.current.stress)
    }

    func pause() {
        guard !isPaused else { return }
        isPaused = true
        scene.setPaused(true)
    }

    func resume() {
        isPaused = false
        scene.setPaused(false)
    }

    func scene(_ scene: GameScene, updated hud: HUDSnapshot) {
        if self.hud.snapshot != hud { self.hud.snapshot = hud }
    }

    func scene(_ scene: GameScene, finished result: RunResult) {
        onFinish?(result)
    }
}
