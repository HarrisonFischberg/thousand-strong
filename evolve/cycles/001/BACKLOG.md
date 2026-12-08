# Backlog, cycle 001 (scores: evidence / impact / effort-fit for ~40m / identity; 0-3 each)

| # | Idea | Ev | Imp | Fit | Id | Total | Decision |
|---|---|---|---|---|---|---|---|
| 1 | **Upgrade preview**: shop rows show now -> next ("+20% -> +30% fire rate") | 3 | 3 | 3 | 3 | 12 | BUILD (top complaint, theme 2) |
| 2 | **How close you got**: defeat screen shows distance reached / boss health left | 3 | 2 | 3 | 3 | 11 | BUILD (theme 3) |
| 3 | **Reinforcements after repeat losses**: 2nd+ straight loss on a level starts the retry with bonus soldiers (in-memory, resets on win or leaving) | 3 | 3 | 2 | 3 | 11 | BUILD (bigger swing, theme 3) |
| 4 | **Crowd gain/loss sounds**: rising chime scaled by gain, low thud + haptic on loss (today every pickup plays the same gateBreak) | 2 | 2 | 3 | 3 | 10 | BUILD (polish, theme 5/6) |
| 5 | **Drag hint**: "drag to steer" hand prompt on levels 1-2 until the first drag (no save change) | 2 | 2 | 3 | 3 | 10 | BUILD (polish, baseline onboarding gap, theme 7) |
| 6 | Hazard telegraph: -N gates pulse red / warn when squad heads into a subtract gate | 2 | 2 | 2 | 3 | 9 | next up |
| 7 | Next shop goal on results ("15 coins to Fire Rate 3") | 1 | 2 | 3 | 3 | 9 | next up (one quote only) |
| 8 | Endless / challenge mode after level 20 | 2 | 3 | 0 | 3 | 8 | next up (too big for 40m) |
| 9 | Per-level personal best (squad size) on results | 2 | 2 | 2 | 3 | - | NEEDS DECISION: new persisted save field |
| 10 | Game Center leaderboards / iCloud backup | 1 | 2 | 0 | 2 | - | NEEDS DECISION: new entitlement/capability |
| 11 | Store copy + screenshots: "no ads, no energy, plays offline, what you see is the game" | 3 | 3 | - | 3 | - | NOT CODE: listing work for the user (theme 1, 9) |

Lens notes (design-lenses, ios-native rows): break-ui worst case -> long localized upgrade strings in #1 must wrap at max Dynamic Type; review-animations -> #5 hint fade must stop under Reduce Motion.
UX baseline: onboarding missing (#5); haptics on meaningful events only (#4 adds one on loss, gain stays sound-only to avoid spam).
Mix check: polish = #4, #5 (2); top complaint = #1, #2; bigger swing = #3 (1). No persisted data, permission, dependency or pricing touched.
