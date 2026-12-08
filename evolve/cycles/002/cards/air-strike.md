# Air strike crate            Flag: exp_air_strike   Status: PLANNED   Builder: senior-builder (Opus)

**What changes for the user:** with the flag on, each level's power lane gets one AIR STRIKE crate (inserted after its first power-up). Shooting it open calls a strike: three jet shadows sweep up the road over ~1.2 s and a line of blasts tears through the horde, killing figures in a band ahead of the squad (about 10% of what is on screen; never hits the boss for more than 5% of its HP). One heavy haptic and a boom on call-in.
**Why (evidence):**
- "The ads were its like your in a helicopter shooting stuff or the slide left to right to get stronger are in the game but not as good as the ads but it's not the base game" - Age of Origins review by Meow moo49, https://apps.apple.com/us/app/age-of-origins-tower-defense/id1376515087?see-all=reviews, 2025-08-04
- "The game is fun; but the levels just keep on being the same thing, and that makes it boring." - Count Masters review by Cooking mama critic, https://apps.apple.com/us/app/id1568245971?see-all=reviews, 2026-04-12
- "it becomes the same thing all the time" - Mob Control review by hydran87, https://apps.apple.com/us/app/id1562817072?see-all=reviews, 2026-11-15
- Competitor behavior: Age of Origins ads show helicopter fire support over a horde (research/age-of-origins.md, https://apps.apple.com/us/app/age-of-origins-tower-defense/id1376515087).
**Where to see it:** `-level 3 -evolve_all YES`.
**Spec:** new SideItem case (token "air") parsed only when inserted by the flag (level strings unchanged); damage through the existing horde splash path so kill counting, coins and display HP stay consistent; balance check: BalanceSimTests campaign must still pass with the flag on (record win-rate change).
**Design:** original art only (simple jet silhouettes/shadows built from SceneKit primitives, existing explosion effects); no copied assets.
**Accessibility:** "Air strike" accessibility announcement; camera shake skipped under Reduce Motion; haptic follows the Haptics setting.
**Tests:** insertion (flag on: exactly one crate per level, flag off: none); strike kills > 0 and respects the boss cap; campaign sim with flag on.
**Rollback:** delete branch evolve/002/air-strike.
