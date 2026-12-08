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
    /// The 3D art set, or nil when running the 2D neon set (`-neon`).
    let art3D: Art3D?
    let hud = HUDModel()
    /// Separate from `hud` so the hint view isn't redrawn with every HUD update.
    let dragHint = DragHintModel()
    @Published private(set) var isPaused = false
    var onFinish: ((RunResult) -> Void)?

    init(config: RunConfig) {
        if LaunchOptions.current.neon {
            art3D = nil
            scene = GameScene(config: config)
        } else {
            let art = Art3D(level: config.level)
            art3D = art
            scene = GameScene(config: config, art: art)
        }
        scene.gameDelegate = self
        if DragHintModel.shouldShow(level: config.level.number, autoplay: config.autoplay) {
            dragHint.active = true
            let model = dragHint
            scene.onFirstDrag = { model.dragged = true }
        }
    }

    static func config(level: Int, store: ProgressStore, autoplay: Bool) -> RunConfig {
        if Experiments.isOn(.reinforcements) { LossStreak.noteStart(level: level) }
        let bonus = Experiments.isOn(.reinforcements) ? LossStreak.bonus(forLevel: level) : 0
        return RunConfig(
            level: LevelData.level(level),
            weapon: store.data.equippedWeapon,
            fireRate: UpgradeEffects.fireRate(store.level(of: .fireRate)),
            damage: UpgradeEffects.damage(store.level(of: .damage)),
            startSquad: (LaunchOptions.current.startSquad ?? UpgradeEffects.startSquad(store.level(of: .startSquad))) + bonus,
            unitHP: UpgradeEffects.unitHP(store.level(of: .unitHP)),
            coinBonus: UpgradeEffects.coinBonus(store.level(of: .coinBonus)),
            powerDuration: UpgradeEffects.powerDuration(store.level(of: .powerDuration)),
            autoplay: autoplay,
            reduceMotion: UIAccessibility.isReduceMotionEnabled,
            stress: LaunchOptions.current.stress,
            reinforcements: bonus)
    }

    /// Last Stand (experiment): wave 1 with the player's upgrades. No loss-streak bookkeeping.
    static func lastStandConfig(store: ProgressStore, autoplay: Bool) -> RunConfig {
        RunConfig(
            level: LastStandWave.level(1),
            weapon: store.data.equippedWeapon,
            fireRate: UpgradeEffects.fireRate(store.level(of: .fireRate)),
            damage: UpgradeEffects.damage(store.level(of: .damage)),
            startSquad: LaunchOptions.current.startSquad ?? UpgradeEffects.startSquad(store.level(of: .startSquad)),
            unitHP: UpgradeEffects.unitHP(store.level(of: .unitHP)),
            coinBonus: UpgradeEffects.coinBonus(store.level(of: .coinBonus)),
            powerDuration: UpgradeEffects.powerDuration(store.level(of: .powerDuration)),
            autoplay: autoplay,
            reduceMotion: UIAccessibility.isReduceMotionEnabled,
            stress: LaunchOptions.current.stress,
            lastStand: true)
    }

    func pause() {
        guard !isPaused else { return }
        isPaused = true
        scene.setPaused(true)
        art3D?.scene.isPaused = true
    }

    func resume() {
        isPaused = false
        scene.setPaused(false)
        art3D?.scene.isPaused = false
    }

    func scene(_ scene: GameScene, updated hud: HUDSnapshot) {
        if self.hud.snapshot != hud { self.hud.snapshot = hud }
    }

    func scene(_ scene: GameScene, finished result: RunResult) {
        onFinish?(result)
    }
}
