# Evolve cycle 002 report (2026-12-08)

**Result: 5 of 5 iterations READY on `evolve/002/candidate`, all behind flags that are OFF in App Store builds.** Working time about 1 hour of the 6 hour cap (start 05:29Z, paused 26 s for the model switch). Seeds this cycle: https://last-z.com/#/en/news and https://apps.apple.com/us/app/age-of-origins-tower-defense/id1376515087, plus a refresh of 550 newer reviews from the cycle 1 apps (research/refresh-002.md).

Tests on the candidate: 114 run, 6 skipped (opt-in), 0 failures with all flags off; `AllExperimentsOnTests` covers flags on; the opt-in campaign sim (`TEST_RUNNER_THOUSAND_BALANCE=1`, 3 tests) passes. One full run early on reported TEST FAILED and I did not capture why; three later full runs were clean. Treat it as an unexplained one-off.

## How to try them
Settings > long-press the Version row > toggle each experiment (test builds only), or launch the Simulator with `-evolve_all YES`. Changes apply to the next level you start. Last Stand also needs level 20 cleared, or `-unlockAll`.

Reply with one line per card to decide, for example:
`approve next-goal, kill-ticker, hazard-telegraph; change last-stand: <what>; reject air-strike: <why>`
Approving removes the flag and defaults it on. Merging into main needs a separate explicit yes at that moment. App Store submission stays your step.

## The five
| Flag | What you will see | Evidence | Status |
|---|---|---|---|
| `exp_next_goal` | Results shows "Ready: Power-Up Time 1 (35 coins)" or "Fire Rate 4: 35 coins to go" with a bar; the defeat screen's Upgrade button fills gold when something is affordable | jcmpx: "diamonds and coins that have no meaningful use" (Count Masters, 2026-04-05); cycle 1 "nothing to spend them on" | READY. Unit tests plus a screenshot of the "Ready" state; the "coins to go" state is not shown in a screenshot |
| `exp_kill_ticker` | "302 DOWN" capsule under the level plate; pops every 100 kills | Age of Origins: "kind of fun in a brainless sort of way", "that part is a blast" | READY. The pop animation is not verified in a still |
| `exp_hazard_telegraph` | A minus tile in your lane within 1.5 s of travel pulses and its number grows 20% | Mob Control: "It's hard to see 1 enemy coming because you're focused on the clutter and you fail"; Last War "take away ALL YOUR UNITS" | READY. Screenshot taken with the distance widened to 30 s because on level 4 the -5 tile arrives after the level is won; the 1.5 s value is a guess |
| `exp_last_stand` | LAST STAND button on the map; endless waves until the squad falls; results show the wave reached | Age of Origins: "an unlimited mode would be awesome", "an infinite mode"; Crowd Evolution: "can you make an endless run mode?" | READY with a tuning gap, see below |
| `exp_air_strike` | One AIR STRIKE crate per level; shooting it open sends three jets sweeping the road (about 10% of figures on screen, boss capped at 5% of its health) | Age of Origins ad fantasy: "helicopter shooting stuff"; Count Masters: "the levels just keep on being the same thing" | READY. Campaign sim: all 20 levels still won first try with 3 stars; coins up to 10% lower on some levels |

`exp_reinforcements` (cycle 1) is still built and still off, waiting for you to play it.

## What is not right yet (read before approving)
- **Last Stand tuning misses its own target.** An unupgraded squad dies in wave 1, and a campaign-level squad and a fully maxed squad both fall at wave 10, because the 999 squad cap decides the run and upgrades barely matter. A 10-minute run pays about 20,000 coins, which is a farming problem. Fixing either is a design decision (scale contact damage or x2 tiles per wave; cap coins). I did not change the card's numbers beyond what the builder measured.
- **Not checked by a person:** all audio (air strike boom reuses the boss-hit sound), haptics, VoiceOver speech, Reduce Motion on screen, feel on a device, the 2D neon art set (shows the crate but no jets), performance at wave 6+.
- **Map layout with flags off:** the map always attaches an empty bottom inset for the Last Stand button. An empty inset should add no space, but I did not compare it pixel for pixel with the cycle 1 build.
- **Air strike** hits the horde behind a standing middle gate (the gate takes no damage), by design, otherwise an early crate kills nothing.
- Weak tests the reviewer called out: the "flag off by default" tests for kill ticker, hazard telegraph and next goal only read the flag; there is no test for the hazard card's "already shot" case.

## Review (Opus subagent on the full diff)
No blockers. Fixed in this cycle, one commit each: Last Stand's power lane never changed after wave 1 (test added, mutation-checked); a squad that fell during the breather was credited with the next wave; the hazard warning plane was allocated for every minus tile even with the flag off. Left as nits: flag lookups once per frame in the tile loop (cheap); weak "flag off" tests above. Verified clean: flags off leaves the power lane, level strings and haptics unchanged; no saved-data, permission, entitlement, dependency or IAP changes; Last Stand coins go through the existing `recordRun` with `won: false`, so stars, unlocks and current level are untouched.

## Needs your decision (not built)
- Save a best wave and a per-level personal best (new persisted field).
- iPad landscape (app-wide orientation contract).
- Store listing copy: "the game from the ads: no ads, no timers, no city building, plays offline". About 1 in 6 Age of Origins reviews and about 52 of 550 refresh reviews are the ad-mismatch complaint; both new seeds advertise our exact game and ship a city builder. This is listing work, not code.

## Also considered
New-enemy intro banner (one quote); date-seeded daily level (Last Z check-in, offline only; a streak needs a save field); named squad leaders; enemy counters hint; high-contrast pickups. See BACKLOG.md.

## Corrections and notes
- "Horde defeated 3753" on level 5 (cycle 1 report) is not a bug: level 5 has 7,800 figures; the counter shows kills so far.
- Research gaps: the App Store RSS feed returned empty pages after the first few, so 550 refresh reviews were read, not all; Hordefire has 7 ratings and no text; Reddit blocked automated access. Last Z's news article bodies did not open behind its cookie banner (left unanswered), so only titles and dates were read.
- The demo simulator's save was wiped by one `-resetProgress` launch during Last Stand screenshots.
- Branches: `evolve/002/next-goal`, `kill-ticker`, `hazard-telegraph`, `last-stand`, `air-strike`, merged into `evolve/002/candidate`. Nothing is on main; no remote exists.
