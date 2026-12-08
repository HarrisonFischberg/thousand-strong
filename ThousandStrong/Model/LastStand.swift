import Foundation

/// Last Stand (experiment `exp_last_stand`): endless waves after the campaign. Pure numbers only;
/// the scene plays each wave as a boss-less `LevelDef` built here. Nothing about it is saved.
enum LastStandWave {
    /// Waves are cut from level 20's horde (the last hand-made level), without its boss.
    static let base = LevelData.level(LevelData.handmadeCount)
    /// Wave w fields `countBase + countStep * w` of level 20's horde...
    static let countBase = 0.35
    static let countStep = 0.1
    /// ...at `hpGrowth^(w - 1)` times its figure HP. Geometric: the squad keeps its soldiers
    /// between waves and reaches the 999 cap by wave 3-4, so a linear ramp never catches it
    /// (measured: +6% or even +80% HP a wave left a capped squad standing past wave 13).
    static let hpGrowth = 2.0
    /// Seconds between a cleared wave and the next one marching in.
    static let breather = 2.0

    static func enemyCount(_ wave: Int) -> Int {
        Int((Double(base.enemyCount) * (countBase + countStep * Double(max(wave, 1)))).rounded())
    }

    static func enemyHP(_ wave: Int) -> Double {
        base.enemyHP * pow(hpGrowth, Double(max(wave, 1) - 1))
    }

    /// The side lanes (and wall HP) cycle through the scripts of levels 16-19.
    static func laneLevel(_ wave: Int) -> LevelDef {
        LevelData.level(16 + (max(wave, 1) - 1) % 4)
    }

    /// Coins for clearing wave w: the clear bonus of level min(20, 10 + w).
    static func clearBonus(_ wave: Int) -> Int {
        LevelData.level(min(LevelData.handmadeCount, 10 + max(wave, 1))).clearBonus
    }

    /// Wave w as a level the scene can play. `startingAt` (scene seconds) shifts the lane-swap
    /// times, which the scene reads against its run clock.
    static func level(_ wave: Int, startingAt start: Double = 0) -> LevelDef {
        let lanes = laneLevel(wave)
        return LevelDef(number: base.number, enemyCount: enemyCount(wave), enemyHP: enemyHP(wave),
                        enemySpeed: base.enemySpeed, spawnDuration: base.spawnDuration, tankEvery: base.tankEvery,
                        boss: nil, bossHP: 0, swapTimes: lanes.swapTimes.map { $0 + start },
                        unitLane: lanes.unitLane, powerLane: lanes.powerLane, gateHP: lanes.gateHP)
    }

    /// The map shows the LAST STAND entry only with the flag on, once level 20 is cleared
    /// (or with the `-unlockAll` debug argument).
    static func isAvailable(flagOn: Bool, levelTwentyStars: Int, unlockAll: Bool) -> Bool {
        flagOn && (levelTwentyStars > 0 || unlockAll)
    }
}
