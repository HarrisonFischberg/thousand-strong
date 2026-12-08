import SpriteKit
import UIKit

/// Last Stand (experiment `exp_last_stand`): when a wave's horde is gone the run doesn't end.
/// The wave pays its bonus, a "WAVE N" banner gives a short breather while the lanes keep
/// refilling, and the next, bigger wave marches in. Squad, power-ups and weapon carry over.
/// Only reached when `config.lastStand` is set, so campaign levels never come through here.
extension GameScene {
    /// Called from `checkEnd` once the squad is known to be alive. Returns true when it handled
    /// the frame (a wave was cleared or the breather is running), so the campaign's victory
    /// check never fires in Last Stand.
    func updateLastStand(hordeDone: Bool) -> Bool {
        if let until = waveBreakUntil {
            if elapsed >= until { startNextWave() }
            return true
        }
        guard hordeDone else { return false }
        coinsRaw += Double(LastStandWave.clearBonus(wave))
        waveBreakUntil = elapsed + LastStandWave.breather
        AudioManager.shared.play(.win)
        Haptics.shared.play(.win)
        // `wave` is the wave being fought; it only advances when the next one starts, so a squad
        // that falls during the breather is not credited with a wave it never fought.
        showBanner(text: "WAVE \(wave + 1)", subtitle: "THE NEXT WAVE IS COMING", tone: .alert, arrows: false,
                   duration: LastStandWave.breather)
        UIAccessibility.post(notification: .announcement, argument: "Wave \(wave + 1)")
        return true
    }

    private func startNextWave() {
        waveBreakUntil = nil
        wave += 1
        config.level = LastStandWave.level(wave, startingAt: elapsed)
        plannedTanks = Self.plannedTanks(config.level)
        hordeSpawned = 0
        cleared = 0
        tanksFielded = 0
        nextSwapIndex = 0
        swapWarningUntil = nil
        // The new wave's lane script starts from its top (tiles already on the road stay).
        unitItemIndex = 0
        powerItemIndex = 0
        // The power lane follows the wave's level script too (and its air strike crate, when on).
        powerLane = Self.powerLane(for: config.level, airStrike: config.airStrike)
        // The middle gate goes back up at the new wave's strength, so the carpet forms behind it.
        if let gate = gates.first(where: { $0.isMiddle }) { buildWall(gate) }
    }
}
