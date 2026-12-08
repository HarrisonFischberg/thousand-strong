# Defeat screen shows how close you got            Flag: exp_near_miss   Status: PLANNED

**What changes for the user:** after a loss, the results screen says how far you got ("You reached 82% of the level") and, on boss levels, the boss's health left ("Ash Dragon had 14% health left"), with a small progress bar.
**Why (evidence):**
- "I know it was too easy before and impossible now. Can’t we find something in the middle?" - Crowd Evolution App Store review by therelybare, https://apps.apple.com/us/app/crowd-evolution/id1613908087?see-all=reviews, 2023-06-16
- "the frontline break through quests are HORRIBLE they are either super easy or impossible." - Last War App Store review 'Balance' by App user30, https://apps.apple.com/us/app/id6448786147?see-all=reviews, 2025-05-04
- "This game is so rigged bro" - Count Masters App Store review by no duh basic, https://apps.apple.com/us/app/id1568245971?see-all=reviews, 2026-11-03
**Where to see it:** lose any level (e.g. `-level 5 -startSquad 1`), Results screen.
**Build spec:** add optional in-memory fields to `RunResult` (progress 0-1, boss name + health 0-1), filled in `GameScene.deliverResult`; `ResultsView` shows them only when the flag is on and the run was lost. No save change.
**Rollback:** delete branch evolve/001/near-miss; flag removal is one commit.
