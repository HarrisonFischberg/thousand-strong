# Backlog, cycle 002 (scores: evidence / impact / effort-fit for ~42m / identity; 0-3 each)

Carried: **reinforcements** (`exp_reinforcements`) stays built and flagged OFF in the candidate, waiting for the user to play it (DECISIONS cycle 001). Not rebuilt, not one of the five.

| # | Idea | Ev | Imp | Fit | Id | Total | Decision |
|---|---|---|---|---|---|---|---|
| 1 | **Last Stand (endless)**: after level 20 is cleared, a map button starts endless waves that scale up until the squad falls; results show the wave reached. No best score saved. | 3 | 3 | 1 | 3 | 10 | BUILD (insight 1, the strongest new signal; Opus builder) |
| 2 | **Kill ticker**: running "N DOWN" counter on the HUD with a pop every 100 | 2 | 2 | 3 | 3 | 10 | BUILD (insight 3, "brainless fun"; polish) |
| 3 | **Hazard telegraph**: minus tiles ahead in the squad's lane pulse red and grow their "-N" | 2 | 2 | 3 | 3 | 10 | BUILD (insight 6 + cycle 1 theme 6; polish) |
| 4 | **Next upgrade goal** on results: "Fire Rate 4: 12 coins to go" or "Ready to buy", Shop button highlighted | 2 | 2 | 3 | 3 | 10 | BUILD (insight 4, cycle 1 theme 8) |
| 5 | **Air strike crate**: new power-lane crate; jets sweep the road and blast a band of the horde | 2 | 2 | 1 | 3 | 8 | BUILD (insights 2+3: variety and the ad fantasy; Opus builder) |
| 6 | New-enemy intro banner (first tanks: "ARMORED: focus fire") | 1 | 1 | 3 | 3 | 8 | next up (one quote, AoO paradog) |
| 7 | Date-seeded daily level (Last Z check-in, offline only) | 1 | 2 | 1 | 2 | 6 | next up; a streak would need a save field |
| 8 | Best wave / per-level personal best saved | 2 | 2 | 2 | 3 | - | NEEDS DECISION: new persisted save field |
| 9 | iPad landscape | 1 | 1 | 0 | 2 | - | NEEDS DECISION: orientation support is an app-wide contract |
| 10 | Store listing: "the game from the ads: no ads, no timers, no city building, plays offline" | 3 | 3 | - | 3 | - | NOT CODE: listing work for the user (insights 3, 5) |

Lens notes: break-ui -> the kill ticker must not collide with the squad count at max Dynamic Type or with large numbers (99,999); review-animations -> telegraph pulse and ticker pop go static under Reduce Motion, air strike shake skipped under Reduce Motion.
UX baseline: results empty-state already has a next action; #4 strengthens it. No new haptics except the air strike (one heavy tap on call-in).
Mix: polish = #2, #3; top complaint = #1, #4; bigger swing = #1, #5. Nothing touches persisted data shapes, permissions, pricing, deep links or dependencies. Last Stand awards coins through the existing coin total (same field, existing path) and reads cleared-level progress read-only.
Shared files: #3 and #5 both touch GameScene+Spawning.swift and Art3D.swift; build #3 first, #5 last. #1 and #4 both touch ResultsView.swift: small, resolve at integrate.
