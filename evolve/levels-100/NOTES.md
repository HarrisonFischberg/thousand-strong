# 100 levels (branch feature/levels-100)

The campaign grows from 20 to 100 levels. Levels 1-20 are the hand-tuned table, unchanged
(a snapshot test pins every number and lane string). Levels 21-100 come from a pure,
deterministic generator: `ThousandStrong/Model/LevelGenerator.swift`.

## Generator

`LevelData.levels = handmade + (21...100).map(generated)`. Level n (k = n - 20, world w = (n-1)/10 + 1):

| Field | Formula | Why |
|---|---|---|
| enemyCount | `min(20400 + 480k, 160 * 168)` | grows until the 160-block cap (26880, level 34), then flat |
| enemyHP | `1.4 + 1.0 * (1 - e^(-k/45)) + 0.002k` (3 dp) | starts at level 20's 1.4, rises fast while the player still buys upgrades, then flattens toward what a maxed squad beats; the 0.002k term keeps every level strictly tougher. 1.42 at 21, 1.80 at 40, 2.07 at 60, 2.26 at 80, 2.39 at 100 |
| enemySpeed | 90 + sum of each world's per-level step, cap 120 | rush worlds (5, 7, 9) climb 0.6-0.8 a level, siege worlds (4, 6, 8) 0.1; 120 reached at level 95 |
| spawnDuration | 56 + w (57-66 s); boss levels 70 | only times the boss (0.8 of it) and bounds the swaps; boss levels use the full 70 so the boss lands on the horde's tail |
| tankEvery | per world: 4, 4, 3, 3, 3, 2, 2, 2 | brute count never drops (existing SideLaneTests invariant), so worlds can only add brutes |
| boss | every 5th level, kinds cycle in the hand-made order (Ogre, Slime, Colossus, Dragon) | |
| bossHP | `21000 + 800 * (k / 5)` (33800 at 100) | shallow on purpose, see tuning |
| gateHP | `1050 + 10k`; boss levels raised to `bossHP * (240 + 5n) / (950 * 8)` | the middle gate is 8x; the boss-level raise keeps the boss bar under 950 on screen (`displayScale`) |
| swaps | 3-5 (+1 from world 7, max 6) evenly over [8, duration - 8] with +-2 s jitter | |
| unit lane | 2 + world extra x2 tiles, 2 + world extra minus tiles of `-(50 + 5 * (k / 8))` + 0-15 (+10 on the last), boss levels +1 x2; 2-3 fillers from +5*3, +9*2, +1*8, +5*2 +9, ...; shuffled; first two phrases never a minus, never two minus tiles in a row | minus 55 at 21 to ~110 at 100 |
| power lane | `#gate $9*3 a b $9*3 c $99 d [e f]` from a shuffle of rapid/overcharge/spread/shield/arc/rocket/pulse; worlds 6+ add `$9*2 $99`; boss levels put shield first | |

Randomness is a SplitMix64 seeded with n (seed scrambled, so neighbouring levels are not shifted
copies of one stream). No system RNG, no state: `LevelData.generated(n)` is a pure function.

Worlds (chapters of ten): 3 the march goes on, 4 siege, 5 rush, 6 siege, 7 rush, 8 heavy siege,
9 gauntlet, 10 the last ten. Each differs in brute density, lane-speed climb and x2/minus mix.

## Other changes

- `LevelData.count = 100`, `LevelData.handmadeCount = 20`.
- Last Stand pinned to the hand-made 20: `LastStandWave.base` and `clearBonus` use
  `handmadeCount`, and the map's Last Stand gate reads level 20's stars. Behaviour identical; the
  LastStandTests are untouched and pass.
- `GameScene.maxUnitPanelHP = 84`: the unit lane's wall panel is `min(gate * 0.08, 84)`. Level 20's
  is exactly 84 (1050 * 0.08), so levels 1-20 are unaffected. Without the cap a generated level's
  thicker unit panel kept the squad at its starting 25 for the whole run (see tuning).
- `CampaignProgression`: checkpoints at 25 `[10,10,9,10,9,10]` arc and 35 all 10 arc. From 35 on
  the expected squad is fully upgraded.
- Level map: `LazyVStack` of rows instead of one eager `ZStack` of 100 positioned nodes; each row
  (and world header) draws the path links it touches clipped to its own frame, so the path has no
  holes and dashes line up. "WORLD n  a-b" badge before every ten levels. Boss levels keep their
  red disc + crown. `-screen map -level N` opens the map scrolled to N (debug/screenshots).
- `-level N` clamps to 100 through `LevelData.count` (unchanged code).

## Balance

Screenshots: `shots/` (map at 1, 60, 100; level 60 start and autoplay; boss level 95, Iron
Colossus, with `-progression -autoplay`).

Measured headless with the autoplay pilot (`BalanceSimTests.testLevelTable`, new, opt-in:
`TEST_RUNNER_THOUSAND_TABLE=21-100 TEST_RUNNER_THOUSAND_TRIES=3 xcodebuild test ... -only-testing:ThousandStrongTests/BalanceSimTests/testLevelTable`).
"Expected" = `CampaignProgression.at(level:)` (fully upgraded + arc from 35); "3 behind" = every
upgrade 3 levels lower (7/7/7/7/7/7 from 35), same weapon. Squad left and time are medians.
Non-boss rows: 3 tries each from the full 21-100 run (`_work/lv/full1.log`); boss rows: 5 tries
each with the final boss tuning (`_work/lv/boss4.log`). Non-boss levels did not change between the two.

| Level | Boss | Figures | HP | Speed | Expected: wins, squad left, time | 3 behind: wins, squad left, time |
|---|---|---|---|---|---|---|
| 21 | - | 20880 | 1.424 | 90.5 | 3/3, 117, 62.4s | 3/3, 122, 81.7s |
| 25 | Ogre Warlord | 22800 | 1.515 | 92.5 | 5/5, 175, 62.9s | 5/5, 146, 72.8s |
| 29 | - | 24720 | 1.599 | 94.5 | 3/3, 141, 67.8s | 3/3, 112, 84.1s |
| 30 | Slime Queen | 25200 | 1.619 | 95.0 | 5/5, 198, 67.2s | 5/5, 110, 85.2s |
| 31 | - | 25680 | 1.639 | 95.1 | 3/3, 454, 60.2s | 3/3, 109, 77.0s |
| 35 | Iron Colossus | 26880 | 1.713 | 95.5 | 5/5, 278, 64.6s | 5/5, 194, 79.8s |
| 39 | - | 26880 | 1.782 | 95.9 | 3/3, 379, 62.5s | 3/3, 338, 68.5s |
| 40 | Ash Dragon | 26880 | 1.799 | 96.0 | 5/5, 999, 67.0s | 5/5, 285, 73.7s |
| 41 | - | 26880 | 1.815 | 96.8 | 3/3, 394, 65.4s | 3/3, 142, 75.4s |
| 45 | Ogre Warlord | 26880 | 1.876 | 100.0 | 5/5, 135, 71.3s | 0/5, 0, 70.9s |
| 49 | - | 26880 | 1.933 | 103.2 | 3/3, 125, 67.6s | 3/3, 95, 81.5s |
| 50 | Slime Queen | 26880 | 1.947 | 104.0 | 5/5, 103, 77.2s | 0/5, 0, 72.9s |
| 51 | - | 26880 | 1.960 | 104.1 | 3/3, 554, 60.0s | 3/3, 123, 81.4s |
| 55 | Iron Colossus | 26880 | 2.011 | 104.5 | 5/5, 143, 73.7s | 5/5, 121, 97.7s |
| 59 | - | 26880 | 2.058 | 104.9 | 3/3, 168, 65.4s | 3/3, 109, 84.4s |
| 60 | Ash Dragon | 26880 | 2.069 | 105.0 | 5/5, 106, 75.3s | 0/5, 0, 67.6s |
| 61 | - | 26880 | 2.080 | 105.7 | 3/3, 196, 63.2s | 3/3, 130, 76.9s |
| 65 | Ogre Warlord | 26880 | 2.122 | 108.5 | 5/5, 129, 74.5s | 3/5, 147, 100.1s |
| 69 | - | 26880 | 2.161 | 111.3 | 3/3, 329, 57.5s | 3/3, 150, 72.3s |
| 70 | Slime Queen | 26880 | 2.171 | 112.0 | 5/5, 101, 72.9s | 5/5, 163, 94.1s |
| 71 | - | 26880 | 2.180 | 112.1 | 3/3, 152, 65.1s | 3/3, 128, 89.8s |
| 75 | Iron Colossus | 26880 | 2.215 | 112.5 | 4/5, 105, 82.2s | 0/5, 0, 69.9s |
| 79 | - | 26880 | 2.248 | 112.9 | 3/3, 134, 62.0s | 3/3, 117, 84.9s |
| 80 | Ash Dragon | 26880 | 2.256 | 113.0 | 5/5, 359, 61.9s | 5/5, 309, 66.9s |
| 81 | - | 26880 | 2.264 | 113.6 | 3/3, 107, 74.6s | 3/3, 128, 92.1s |
| 85 | Ogre Warlord | 26880 | 2.294 | 116.0 | 5/5, 215, 61.7s | 1/5, 0, 70.5s |
| 89 | - | 26880 | 2.322 | 118.4 | 3/3, 137, 76.4s | 3/3, 117, 92.2s |
| 90 | Slime Queen | 26880 | 2.329 | 119.0 | 5/5, 171, 78.7s | 5/5, 186, 103.9s |
| 91 | - | 26880 | 2.336 | 119.2 | 3/3, 174, 51.2s | 3/3, 143, 68.9s |
| 95 | Iron Colossus | 26880 | 2.361 | 120.0 | 5/5, 233, 61.7s | 5/5, 145, 84.8s |
| 99 | - | 26880 | 2.385 | 120.0 | 3/3, 423, 52.0s | 3/3, 197, 65.3s |
| 100 | Ash Dragon | 26880 | 2.391 | 120.0 | 5/5, 156, 78.5s | 0/5, 0, 67.7s |

Headlines:
- Expected squad: wins every non-boss level 21-100 3/3 in the full run (192/192), and 79/80 boss
  runs (L75 4/5). Time creeps from ~55-62 s (21-40) to ~65-78 s (60-100).
- 3 behind: wins every non-boss level but takes 15-30 s longer (often 85-105 s, the horde reaching
  the squad); loses boss levels 45, 50, 60, 75, 85, 100 outright (0-1/5) and 65 sometimes (3/5).
- Boss levels are the spikes: from 45 on, Ogre Warlord, Slime Queen and Ash Dragon levels are
  where a weaker squad dies; Iron Colossus 55/95 and Ash Dragon 80 stay easy (lane luck).
- Not achieved cleanly: squad-left margins do not shrink steadily on non-boss levels (medians
  ~120-450 early, ~100-420 late; the pilot's lane luck swamps the trend). The ramp shows up as
  run time and as the behind squad's boss losses, not as squad left.
- The full shop-driven campaign (`testCampaignIsWinnableWithNormalProgression`, opt-in) wins all
  100 levels on the first try with the final tuning (the air-strike variant also passed, on the
  bossStep 1000 build); see Economy for its coin numbers.

### What I tuned (and why)

1. First pass (HP x1.009 a level compounding, gate +40, boss +1500, minus tiles up to -250,
   boss levels like the hand-made ones): expected squad lost boss levels 60, 65, 70, 85, 90, 95,
   100 and runs reached 135 s.
2. Traces (`BalanceTraceTests`, now also printing the unit lane and swaps) showed the squad
   sitting at its starting 25 for 30+ s: it was chewing a 17-34k middle gate while the unit panel
   (gate x 0.08, up to 340) kept it off the tiles, then a -165 tile wiped it out.
   - unit panel capped at level 20's 84 (`GameScene.maxUnitPanelHP`, no effect on 1-20);
   - gate growth +40 -> +10 a level (boss levels still raised for the on-screen boss number);
   - minus tiles -(50 + 5k/8) instead of -(50 + 5k/2); never in the first two phrases;
   - HP curve made saturating (1.80 / 2.07 / 2.26 / 2.39 at 40 / 60 / 80 / 100);
   - boss levels: spawnDuration 70 so the boss lands on the horde's tail, an extra x2 tile and a
     shield first in the power lane.
3. Boss HP step: 600 made bosses no harder than their neighbours (behind squad won them),
   1200 made L60 lose (1/5), 1000 left L60 at 4/5 and lost it 3 times running in one shop
   campaign; 800 is the final value.


## Tests

Full suite: 117 tests, 0 failures, 7 skipped (the opt-in sims, as before). Before this branch: 111.

Added:
- `LevelDataTests.testHandmadeLevelsAreUnchanged`: levels 1-20 field by field against a verbatim
  copy of the hand-made table.
- `LevelDataTests.testGeneratorIsDeterministic`, `testGeneratedLevelsStayInBounds` (duration <= 70,
  speed <= 120, 3-6 distinct swaps, brutes, no minus opener, a $99 in every power lane, count cap),
  `testGeneratedLanesVary` (> 70 distinct unit and power lanes of 80, every power token and weapon
  appears, minus tiles grow, every level has x2 tiles, +5 and +9 filler, safe openers).
- `ProgressTests.testTwentyLevelSaveLoadsIntoHundredLevels`: a 20-star mid-campaign save (13
  unlocked, coins, upgrades, weapons) loads with all of it intact and 100 stars; a finished
  20-level save unlocks 21.
- `BalanceSimTests.testLevelTable` (opt-in): the expected-vs-behind table above.
- `BalanceSimTests.testCheckpointLevelsWinnable` (default run) now also plays levels 50, 75 and 100
  besides the checkpoints (now 1, 5, 10, 15, 20, 25, 35); it takes ~11 s.

Updated (literal 20 was outdated, invariants kept):
- `testTwentyLevelsNumberedInOrder` -> `testHundredLevelsNumberedInOrder` (1...100).
- `testBossesOnFiveTenFifteenTwenty` -> `testBossOnEveryFifthLevel` (5, 10, ... 100; first four
  distinct as before, plus the kinds cycle in order; bossHP > 0 exactly on boss levels as before).
- `testLaunchOptionsParsing`: `-level 99` now gives 99; `-level 150` clamps to 100.
- `testUnlockAll`: also checks level 100.
- `testCampaignIsWinnable*`: asserts at the checkpoints plus 50/75/100 instead of 1/5/10/15/20;
  the report line also prints the coin bank.
- Unchanged and still passing over all 100 levels: monotonic count/HP/speed/threat and boss HP,
  lane sanity, the 160-block cap, brutes never fewer than the level before, display-scale plates
  (boss reads 140-999), one air-strike crate per level, Last Stand tests.


## Not verified

- Feel: nobody has played 21-100 by hand. The pilot is a proxy; it is poor at grabbing tiles while
  the horde is held behind the middle gate, and a human will grow the squad much faster.
- Device performance: map and game checked in the Simulator only. The map no longer builds 100
  rows up front; I did not profile frame times on a device.
- Boss variety: the four bosses repeat five times each with more HP and no new attacks; Iron
  Colossus (beams) and Ogre Warlord are the ones that kill the pilot, Ash Dragon the easiest.
- Lane readability at speed 120 on a small phone.
- Map frame time: not measured. The old map built all rows eagerly (100 now); the lazy stack builds
  about a screenful plus a buffer. Scrolling in the Simulator looked smooth, nothing more.
- The long headless table run grew the test process to ~8.8 GB and slowed to ~1 level a minute
  (480 scenes in one process); the scenes are not freed between plays. Harmless for the game,
  but run the table in chunks.

## Open decisions

- Late levels are long (expected-squad runs 60-90 s, behind squads 90-110 s) because the horde
  is 160 blocks and HP carries the ramp. Shorter hordes with more HP per figure would be snappier.
- Whether to give later worlds new boss behaviour or new enemy types rather than only bigger numbers.
- Economy (below).

## Economy (recommendation only, not built)

From the shop-driven campaign sim (`testCampaignIsWinnableWithNormalProgression`, final tuning:
all 100 levels won on the first try, `_work/lv/balance2.log`). Coins per level are mostly in-run
pickups, not `clearBonus` (15 + 8n = 495 at level 60, 815 at 100):

| After level | Coins that run | Bank (nothing left to buy) |
|---|---|---|
| 20 | 3,209 | 4,630 (upgrades 10/10/10/10/9/10, arc owned) |
| 21 | 3,225 | 6,155 (every upgrade at 10) |
| 25 | 3,457 | 19,061 |
| 60 | 5,681 | 175,263 |
| 100 | 7,479 | 423,462 |

Every coin sink costs 25,485 in total: upgrades 24,035 (fire rate 3,560, damage 3,560, starting
squad 4,445, armor 4,010, coin bonus 5,345, power-up time 3,115) and weapon unlocks 1,450
(pulse 150, rocket 400, arc 900). A sensible player owns everything by level ~21, so coins mean
nothing for the last 79 levels; the coin counter on the map reads 175k by level 60.

Note `CampaignProgression` (used by the balance sims and `-progression`) is more conservative
than the real economy: it reaches all-10 at level 35, the simulated shopper at 21. The levels are
tuned against the conservative curve, so a real player is at least that strong.

Recommendation (not built): give coins a late-game job, e.g. (a) raise `UpgradeKind.maxLevel`
past 10 with a steeper cost curve so the ramp after 35 has a matching power curve, (b) a
consumable bought before a level (a reinforcement pack or a starting power-up), or (c) cosmetic
squad/weapon skins. Any of these changes the save shape or the shop, so it is a separate decision.

