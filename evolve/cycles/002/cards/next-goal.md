# Next upgrade goal on results            Flag: exp_next_goal   Status: READY   Builder: builder (Sonnet)

**What changes for the user:** results shows one line under coins earned: "Ready: Fire Rate 4 (120 coins)" when something is affordable, else "Fire Rate 4: 35 coins to go" for the cheapest next upgrade, with a small progress bar. When something is affordable the Shop button gets the gold filled style. All upgrades maxed -> line hidden.
**Why (evidence):**
- "I completed the map, reached level 100, got to income level 37, unlocked all skins, and ended up with a huge amount of diamonds and coins that have no meaningful use." - Count Masters review by jcmpx, https://apps.apple.com/us/app/id1568245971?see-all=reviews, 2026-04-05
- "nothing to spend them on" - Count Masters review (cycle 001, research/count-masters.md)
- "The upgrades mean absolutely nothing" - Count Masters review (cycle 001 INSIGHTS theme 2)
**Where to see it:** `-screen results -evolve_all YES`, and a real win from level 2.
**Spec:** pure `UpgradeGoal.next(coins:levels:) -> (kind, level, cost, affordable)?` choosing the cheapest next level across UpgradeKind (ties: enum order); reads the store, writes nothing. Reuses previewNoun/title from cycle 1.
**Accessibility:** one combined label; bar hidden from VoiceOver; wraps at max Dynamic Type.
**Tests:** affordable, short, all maxed, tie-break; flag off -> no line and Shop style unchanged.
**Rollback:** delete branch evolve/002/next-goal.
**Screenshots:** shots/next-goal-off.png (results as today) and shots/next-goal-on.png (adds "Ready: Power-Up Time 1 (35 coins)" under the stats; the demo save has 5,000 coins). **Tests:** UpgradeGoalTests (5), pass.
**Note:** on a win, Continue already leads to the shop, so only the defeat screen's "Upgrade Squad" button is filled gold when something is affordable. The "coins to go" variant (with progress bar) is covered by unit tests but not shown in a screenshot.
