# Reinforcements after repeat losses            Flag: exp_reinforcements   Status: READY

**What changes for the user:** after losing the same level twice in a row, the retry starts with bonus soldiers (+3 at the 2nd loss, +6 from the 3rd), announced with a "REINFORCEMENTS +3" banner at the start. Winning, or playing a different level, resets it. Nothing is saved.
**Why (evidence):**
- "the frontline break through quests are HORRIBLE they are either super easy or impossible. Need way more enemies or way fewer." - Last War App Store review by App user30, https://apps.apple.com/us/app/id6448786147?see-all=reviews, 2025-05-04
- "Fun to play but the levels are too short and not balanced since it’s too easy or impossible to finish a level." - Real War: Not Fake App Store review 'Decent game' by Forever a gamer, https://apps.apple.com/us/app/id6753818799?see-all=reviews, 2026-12-02
- "There is no strategy. You play and lose enough times until you have the upgrades needed to win." - Arrow a Row Steam review, https://steamcommunity.com/profiles/76561197985918081/recommended/2495980/, 2026-03-01 (we soften the grind instead of forcing it)
**Where to see it:** `-level 8 -startSquad 1`, lose twice, retry.
**Design:** reuses the existing banner (DESIGN.md: all-caps in-game shout, gold "reward" ribbon, 2 s); no new component. Soldiers simply start in the squad, so the HUD and badge show the real count (4).
**Accessibility:** the banner is drawn in the game view like LANE SWAP (no VoiceOver text exists for in-game banners today; same as existing banners). Reduce Motion: banner behaviour unchanged from other banners.
**Tests:** ReinforcementsTests (4): bonus is 0 after one loss, +3 after two, +6 from three (capped); a win or a different level resets it; GameSession.config adds the bonus only with the flag on and a flag-off config is identical to base. Balance campaign (flags off) unchanged: full suite 63 tests, 0 failures. Streak lives in memory only; nothing saved.
**Screenshots:** shots/reinforcements-on.png (3rd attempt: banner, squad 4 after -startSquad 1 + 3), shots/reinforcements-off.png (2nd attempt, no bonus: what every attempt looks like with the flag off; flag-off equality is proven by the config test rather than a separate capture)
**Risk / what it does not do:** it makes a hard level easier after repeated losses, so stars on those runs are earned with extra soldiers (the 3-star ratio is survivors / peak squad, and the bonus is part of the peak, so it does not inflate stars directly). It is a balance change; this is the one iteration the user should play before approving. The bonus values (3 and 6) are a guess to tune.
**Rollback:** delete branch evolve/001/reinforcements; flag removal is one commit.
