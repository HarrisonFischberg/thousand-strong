# Last Stand: endless waves after the campaign            Flag: exp_last_stand   Status: PLANNED   Builder: senior-builder (Opus)

**What changes for the user:** once level 20 is cleared (or with -unlockAll), the level map shows a LAST STAND button under the level list. It starts a run that never ends on its own: each time a wave is cleared the next wave marches in, bigger and tougher, and the squad keeps its soldiers and power-ups. When the squad falls, results show "Wave N" reached and the coins earned. Nothing new is saved: no best wave (that is a save field, listed under Needs your decision).
**Why (evidence):**
- "Also an unlimited mode would be awesome as well." - Age of Origins review 'Tower defense' by Belliott08, https://apps.apple.com/us/app/age-of-origins-tower-defense/id1376515087?see-all=reviews, 2019-07-05
- "One of the things that I think would make it better, is to have an infinite mode like defense tower." - Age of Origins review 'Zombie resistance' by Kpen82, https://apps.apple.com/us/app/age-of-origins-tower-defense/id1376515087?see-all=reviews, 2019-11-12
- "There is no end game. It's pointless and you have to watch an ad every 20-30 seconds." - Crowd Evolution review by Rescendant, https://apps.apple.com/us/app/id1613908087?see-all=reviews, 2024-01-23
- "I quickly ran out of things to do" - Count Masters review by Cats cab us dog, https://apps.apple.com/us/app/id1568245971?see-all=reviews, 2026-05-16
- "The title is one thing but also can you make an endless run mode? Then I will change my rating" - Crowd Evolution review by GhostE3E3, https://apps.apple.com/us/app/id1613908087?see-all=reviews, 2024-02-02
**Where to see it:** launch with `-unlockAll -evolve_all YES`, open the map, tap LAST STAND.
**Spec:**
- Waves are built from level 20's numbers without the boss: wave w has enemyCount x (0.35 + 0.1 w), enemyHP x (1 + 0.06 (w-1)), same speed, lanes cycle through the scripts of levels 16-19. Tune so wave 1 is easy for a maxed squad and an unupgraded squad falls by about wave 3-5; record the numbers you chose.
- A short "WAVE N" banner between waves (existing ChunkyText style), about 2 s breather with lanes refilling.
- Coins: each wave cleared pays the clearBonus of level min(20, 10 + w) through the existing coin award path (no new save field). Results shows wave reached in place of stars; Retry restarts Last Stand; Next is hidden.
- Flag off: no button, no code path reachable. ProgressStore is read only (has level 20 been cleared).
**Design:** match DESIGN.md: map button uses NeonButtonStyle in neonMagenta (danger mode), label "LAST STAND", subtitle "Endless waves. How long can you hold?".
**Accessibility:** button label + hint; wave banner posted as a VoiceOver announcement; banner static under Reduce Motion.
**Tests:** wave generator is pure and tested (monotonic threat, wave 1 lighter than level 20); a headless run with a tiny squad ends with wave >= 1 and won == false; flag off hides the entry (map model). Full suite with flags off unchanged.
**Risk:** coin farming in endless (bounded by difficulty ramp); longer runs stress performance (watch -showStats at wave 6+).
**Rollback:** delete branch evolve/002/last-stand.
