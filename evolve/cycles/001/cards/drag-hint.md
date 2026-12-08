# "Drag to steer" hint on the first levels            Flag: exp_drag_hint   Status: READY

**What changes for the user:** on levels 1 and 2 a hand icon sweeps left-right under the squad with "DRAG TO STEER" until the player's first drag in that run, then fades. Nothing is saved; no tutorial screens.
**Why (evidence):**
- "when it says drag to move it just says play now" - Count Masters App Store review by bunby1989, https://apps.apple.com/us/app/id1568245971?see-all=reviews, 2026-11-21
- Competitor behavior: Crowd Evolution shows a "hold and move" start prompt ("hold and move button to begin the game", research/crowd-evolution.md), https://apps.apple.com/us/app/crowd-evolution/id1613908087?see-all=reviews
- UX baseline gap: no onboarding or control hint anywhere in the code (APP_PROFILE.md).
**Where to see it:** `-level 1` (not with -autoplay).
**Design:** DESIGN.md's in-game shout style: ALL CAPS in the outlined ChunkyText face, white hand glyph with a soft shadow, no new colours; one gesture cue, not a tutorial screen. Sweeps ±70 pt over 0.9 s ease-in-out, fades in 0.2 s when the first drag lands. Sits between the gates and the squad so it never covers the squad badge.
**Accessibility:** purely visual and hidden from VoiceOver (the game field already announces "Drag left or right to move the squad"). Reduce Motion: the hand stays still, only the text shows. Does not intercept touches (allowsHitTesting off) and goes away after 10 points of drag, so a tap's jitter does not dismiss it. Text is ChunkyText, which is already capped at accessibility-1 Dynamic Type.
**Tests:** DragHintTests (3): shows only on levels 1-2, only with the flag on and not on autoplay; dismisses after real drag travel (7 points of jitter does not, 12 does) and fires once; flag off leaves it inactive and flag on activates it. Full suite 63 tests, 0 failures, flags off.
**Screenshots:** shots/drag-hint-off.png, shots/drag-hint-on.png (level 1). Also checked live in the Simulator: a swipe moved the squad and the hint disappeared.
**Risk / what it does not do:** it appears on every fresh run of levels 1-2 until the first drag (nothing is saved, so a returning player sees it briefly each time on those two levels). Not tested with VoiceOver on a device. Not measured against real first-time players.
**Rollback:** delete branch evolve/001/drag-hint; flag removal is one commit.
