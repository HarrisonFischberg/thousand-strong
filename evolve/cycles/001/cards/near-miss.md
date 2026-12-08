# Defeat screen shows how close you got            Flag: exp_near_miss   Status: READY

**What changes for the user:** after a loss, the results screen says how far you got ("You reached 82% of the level") and, on boss levels, the boss's health left ("Ash Dragon had 14% health left"), with a small progress bar.
**Why (evidence):**
- "I know it was too easy before and impossible now. Can’t we find something in the middle?" - Crowd Evolution App Store review by therelybare, https://apps.apple.com/us/app/crowd-evolution/id1613908087?see-all=reviews, 2023-06-16
- "the frontline break through quests are HORRIBLE they are either super easy or impossible." - Last War App Store review 'Balance' by App user30, https://apps.apple.com/us/app/id6448786147?see-all=reviews, 2025-05-04
- "This game is so rigged bro" - Count Masters App Store review by no duh basic, https://apps.apple.com/us/app/id1568245971?see-all=reviews, 2026-11-03
**Where to see it:** lose any level (e.g. `-level 5 -startSquad 1`), Results screen.
**Design:** a panel in the same style as the stat panel (DESIGN.md panel fill, 2.5pt edge), headline in rounded bold, boss line in the gold accent, thin cyan progress bar. Placed above the stats, only on a loss with the flag on.
**Accessibility:** the card is one VoiceOver element reading "You reached 42% of the level. Ogre Warlord had 86% health left" (bar hidden from VoiceOver as redundant). Text uses Dynamic Type styles and wraps. Never claims 100% on a loss.
**Tests:** NearMissTests (4): percent text and the 99% cap, boss line only when a boss is left, wins show nothing, and a real headless level-5 loss carries real progress from the scene. Full suite 64 tests, 0 failures, flags off. RunResult gained three in-memory fields with defaults; nothing is saved.
**Screenshots:** shots/near-miss-off.png, shots/near-miss-on.png (level 5, 14 soldiers, no steering)
**Risk / what it does not do:** progress is the HUD's own measure (horde cleared plus a quarter-weight boss), so it moves in steps when tanks die. It does not change stars or coins.
**Rollback:** delete branch evolve/001/near-miss; flag removal is one commit.
