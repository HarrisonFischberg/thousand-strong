# Reinforcements after repeat losses            Flag: exp_reinforcements   Status: PLANNED

**What changes for the user:** after losing the same level twice in a row, the retry starts with bonus soldiers (+3 at the 2nd loss, +6 from the 3rd), announced with a "REINFORCEMENTS +3" banner at the start. Winning, or playing a different level, resets it. Nothing is saved.
**Why (evidence):**
- "the frontline break through quests are HORRIBLE they are either super easy or impossible. Need way more enemies or way fewer." - Last War App Store review by App user30, https://apps.apple.com/us/app/id6448786147?see-all=reviews, 2025-05-04
- "Fun to play but the levels are too short and not balanced since it’s too easy or impossible to finish a level." - Real War: Not Fake App Store review 'Decent game' by Forever a gamer, https://apps.apple.com/us/app/id6753818799?see-all=reviews, 2026-12-02
- "There is no strategy. You play and lose enough times until you have the upgrades needed to win." - Arrow a Row Steam review, https://steamcommunity.com/profiles/76561197985918081/recommended/2495980/, 2026-03-01 (we soften the grind instead of forcing it)
**Where to see it:** `-level 8 -startSquad 1`, lose twice, retry.
**Build spec:** in-memory loss streak per level in the router/session layer that builds `RunConfig`; add bonus to `startSquad` when the flag is on; banner via existing `showBanner`. Stars still computed from peakSquad so no free 3 stars (bonus counts in peak). Balance sim (-progression) must stay unchanged with flag off.
**Rollback:** delete branch evolve/001/reinforcements; flag removal is one commit.
