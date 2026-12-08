# "Drag to steer" hint on the first levels            Flag: exp_drag_hint   Status: PLANNED

**What changes for the user:** on levels 1 and 2 a hand icon sweeps left-right under the squad with "DRAG TO STEER" until the player's first drag in that run, then fades. Nothing is saved; no tutorial screens.
**Why (evidence):**
- "when it says drag to move it just says play now" - Count Masters App Store review by bunby1989, https://apps.apple.com/us/app/id1568245971?see-all=reviews, 2026-11-21
- Competitor behavior: Crowd Evolution shows a "hold and move" start prompt ("hold and move button to begin the game", research/crowd-evolution.md), https://apps.apple.com/us/app/crowd-evolution/id1613908087?see-all=reviews
- UX baseline gap: no onboarding or control hint anywhere in the code (APP_PROFILE.md).
**Where to see it:** `-level 1` (not with -autoplay).
**Build spec:** SwiftUI overlay in `GameContainerView` driven by a "has dragged" signal from `GameScene.touchesBegan` via HUD snapshot; levels 1-2 only; Reduce Motion: static hand, no sweep. VoiceOver: the game field label already says "Drag left or right"; hint is accessibilityHidden.
**Rollback:** delete branch evolve/001/drag-hint; flag removal is one commit.
