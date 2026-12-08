# Kill ticker on the HUD            Flag: exp_kill_ticker   Status: READY   Builder: builder (Sonnet)

**What changes for the user:** during a run, a counter "1,240 DOWN" sits on the HUD and climbs as the horde falls; every 100 kills it pops (spring scale 1.0 -> 1.15 -> 1.0, 200 ms). Today kills are only shown on the results screen.
**Why (evidence):**
- "The zombie shooting aspect of the game is kind of fun in a brainless sort of way." - Age of Origins review by Phoetusdeloetus, https://apps.apple.com/us/app/age-of-origins-tower-defense/id1376515087?see-all=reviews, 2026-04-15
- "The actual combat element is super fun…you know the little tiny snippet you see in the ads. Yea that part is a blast but that part is literally 3% of the game" - Age of Origins review by Primopants47, https://apps.apple.com/us/app/age-of-origins-tower-defense/id1376515087?see-all=reviews, 2026-04-15
- Competitor behavior: Age of Origins/Last Z ads (research/age-of-origins.md, research/last-z.md) show big running kill counts as the core payoff.
**Where to see it:** any level with `-evolve_all YES`.
**Spec:** read GameScene.kills through the existing HUD snapshot; grouped number formatting (locale aware); place it so it never overlaps squad count / boss bar at max Dynamic Type and at 99,999. Monospaced digits so it does not jitter.
**Design:** DESIGN.md HUD type and gold/cyan accents; small, secondary to squad count.
**Accessibility:** accessibilityLabel "N enemies down"; not announced on every change (too chatty); pop disabled under Reduce Motion.
**Tests:** formatting (0, 999, 1000, 99,999); HUD snapshot exposes kills; flag off -> view absent.
**Rollback:** delete branch evolve/002/kill-ticker.
**Screenshots:** shots/kill-ticker-off.png (HUD as today) and shots/kill-ticker-on.png ("302 DOWN" capsule under the level plate, level 2 autoplay). Tests: KillTickerTests (3: formatting, flag-off snapshot has no kills, scene reports kills only with the flag), pass. The pop animation (every 100 kills) is not verified in a still image.
