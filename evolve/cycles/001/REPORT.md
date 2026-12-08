# Evolve cycle 001 report: Thousand Strong

**Elapsed:** about 27 minutes of working time (31 wall, minus a 4-minute pause for the Sonnet switch). Cap was 7 hours.
**Result (updated after your decision):** 4 approved and now on by default, reinforcements stays flagged OFF. Built as: 5 READY, 0 DEFERRED, 0 ABANDONED. Branch `evolve/001/candidate` (all five merged, flags all OFF by default). `main` was not touched; nothing was pushed.

| # | Iteration | Flag | Status | One line | Evidence |
|---|---|---|---|---|---|
| 1 | Upgrade preview | `exp_upgrade_preview` | READY | Shop shows "+12% → +24% fire rate" instead of only the current value | 3 |
| 2 | How close you got | `exp_near_miss` | READY | Defeat screen: "You reached 42% of the level", boss health left | 3 |
| 3 | Reinforcements | `exp_reinforcements` | READY | After 2 straight losses on a level the retry gets +3 soldiers (+6 from the 3rd) | 3 |
| 4 | Crowd sounds | `exp_crowd_sounds` | READY (not heard by a person) | Rising chime for bigger gains, thud + tap for running into a minus tile | 3 |
| 5 | Drag hint | `exp_drag_hint` | READY | Hand sweep + "DRAG TO STEER" on levels 1-2 until the first drag | 3 |

## How to test
The candidate is on the "NeonSurge Demo" simulator with every flag ON (launched with `-evolve_all YES`). On your iPhone:
1. Build the candidate (commands below), open Settings, long-press the "Version" line at the bottom: the Experiments screen has a switch per flag, "Turn all ON" and "Reset". Changes apply to the next level you start.
2. Handy debug launch args (Simulator): `-level 5 -startSquad 14` (a quick loss for iteration 2), `-level 5 -startSquad 1` then retry twice (iteration 3), `-screen shop -unlockAll` (iteration 1), `-level 1` (iteration 5).
3. In an App Store build all flags are always off and the Experiments screen is not reachable.

```bash
cd ~/projects/thousand-strong && git switch evolve/001/candidate && xcodebuild -project "Thousand Strong.xcodeproj" -scheme ThousandStrong -configuration Debug -destination id=00008150-001A79E91140401C -derivedDataPath _work/dddevice DEVELOPMENT_TEAM=KTV2G3Z883 -allowProvisioningUpdates build -quiet
```
```bash
xcrun devicectl device install app --device 00008150-001A79E91140401C ~/projects/thousand-strong/_work/dddevice/Build/Products/Debug-iphoneos/ThousandStrong.app
```
(Debug on purpose: flags can only be switched on in Debug or TestFlight builds, never in an App Store build.)

## Checks run
- Full suite on the candidate with every flag OFF (the default): 81 tests, 4 opt-in skipped, 0 failures.
- New test with every flag ON: all campaign checkpoint levels still win; a reinforced retry runs end to end.
- 20-level balance campaign with flags off: passes (2 tests, 0 failures).
- Independent Opus review of the whole diff: no blocking issues, save file untouched, flag-off behavior the same. Eight findings; I fixed the five that were real bugs or misleading (below).
- Mutation checks: removing the progress hand-off in `deliverResult` makes the near-miss test fail.

## Cards (full text in cards/*.md, screenshots in shots/)

---
# Shop shows what the next level gives            Flag: exp_upgrade_preview   Status: READY

**What changes for the user:** each Upgrade Bay row shows the current effect and what the next purchase gives, e.g. "+20% fire rate → +30%", with the gain in the accent colour; a maxed row keeps its old text and the MAX price pill, as before.
**Why (evidence):**
- "Damage and Fire Rate upgrades do literally nothing" - Crowd Evolution App Store review by PandaOptics, https://apps.apple.com/us/app/crowd-evolution/id1613908087?see-all=reviews, 2022-12-13
- "The upgrades mean absolutely nothing" - Count Masters App Store review by Dydccczcbbxf, https://apps.apple.com/us/app/id1568245971?see-all=reviews, 2022-03-12
- "Many of your stats (damage, speed etc.) are not shown on the screen." - Arrow a Row Steam review, https://steamcommunity.com/id/rashidy4/recommended/2495980/, 2023-08-24
**Where to see it:** Title → Shop (or win → Upgrade Bay).
**Design:** matches DESIGN.md: same caption size and rounded type; the new value uses the gold accent already used for prices; one line, no new component. Old text path is untouched when the flag is off.
**Accessibility:** the preview text is hidden from VoiceOver (it would read the arrow aloud); the price button's VoiceOver label now reads "Upgrade Fire Rate for 40 coins, from +0% to +12% fire rate" (flag on). Checked at accessibility-XXL text: the line wraps and the row grows, nothing clipped (screenshot reviewed). Contrast: gold on navy panel, same pair as the price pills.
**Tests:** UpgradePreviewTests (3): every next level shows a different value; real numbers (guards floating point: +20% not +19%); flag-off descriptions unchanged. Full suite 63 tests, 0 failures with all flags off (default).
**Screenshots:** shots/upgrade-preview-off.png, shots/upgrade-preview-on.png
**Risk / what it does not do:** the existing flag-off shop text truncates instead of rounding (Damage level 1 reads "+19%" but is really +20%); left as is so flag-off stays byte-identical. The preview rounds correctly, so on and off can differ by 1% at some levels. Listed in the report as a small fix to approve.
**Rollback:** delete branch evolve/001/upgrade-preview; flag removal is one commit.

---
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

---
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

---
# Crowd gain and loss sound different            Flag: exp_crowd_sounds   Status: READY (not heard by a person; see Screenshots)

**What changes for the user:** picking up +N / xN plays a bright chime that rises in pitch with the size of the gain; a -N gate or losing units plays a low thud with an error-light haptic. Today every pickup plays the same gate-break sound.
**Why (evidence):**
- "it makes a noise when you add and lose people" - Count Masters App Store review 'Satisfying' by The goaded game raider, https://apps.apple.com/us/app/id1568245971?see-all=reviews, 2026-11-28 (delight)
- "sponging up all your bullets until you run into a barrel or the things that take away ALL YOUR UNITS!" - Last War App Store review, https://apps.apple.com/us/app/id6448786147?see-all=reviews, 2025-03-09 (losses need to be felt)
- "when I had a lot of people and when I was going to the side to get more it took away some of my players" - Count Masters App Store review by CJhhggufcGif L m, https://apps.apple.com/us/app/id1568245971?see-all=reviews, 2026-11-23
**Where to see it:** any level; pass +/x gates and a -N gate.
**Design:** follows DESIGN.md's feedback rules: sound on every meaningful pickup, haptics only on meaningful events. Gains keep the existing light tap; only running into a minus tile adds a haptic (one tap from the heavy haptic generator at 0.6 intensity, never on shot-cleared tiles), so there is no new haptic spam. Gains tier by size: +1..4 two notes, +5..19 three notes, +20 or more (and big multipliers) four notes. Shooting a minus tile ("CLEARED") and power/weapon/coin pickups keep the old chime.
**Accessibility:** audio is additive; the Sound setting still mutes it (AudioManager.soundEnabled); the loss is also shown by the existing flash and floating "-N" text, so nothing depends on hearing it. Haptics follow the Haptics setting.
**Tests:** CrowdSoundsTests (5, one opt-in): tier thresholds and that the tier never drops as the gain grows; every new synthesized sound is audible, not clipped and under 0.5 s; the big chime is longer than the small one; every SFX still has a buffer; opt-in WAV dump (SOUND_DUMP_DIR). Full suite 64 tests, 0 failures with all flags off (default). Flag off: pickups call the same gateBreak sound and haptic as before.
**Screenshots:** shots/crowd-sounds-off.png (the current single chime, spectrogram, repeated) and shots/crowd-sounds-on.png (left to right: current chime, small, mid, big gain, squad loss): a spectrogram of the synthesized audio, since a sound has no UI. NOT HEARD by a person this cycle: please listen on a device and tell me if the thud feels too heavy.
**Risk / what it does not do:** a full squad (999) or an already decided run falls back to the old chime. The four new sounds are synthesized at launch for everyone, flag on or off (a few KB, background thread).  loss from enemy contact and horde hits (many per second) is deliberately left silent here to avoid a machine-gun of thuds; only minus tiles are covered. Pitch ladder thresholds (5 and 20) are a guess to tune.
**Rollback:** delete branch evolve/001/crowd-sounds; flag removal is one commit.

---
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

---
## Review findings and what I did
Fixed on the candidate (not on the individual branches; approving a card means taking it from the candidate):
- Near-miss scene test could pass with progress never set: now asserts progress > 0 (14-soldier squad); mutation-checked.
- Tests shared the flag store with the app, so a tester's "Turn all ON" would silently turn the "flags off" suite into flags on, and a test run wiped the tester's toggles. Under XCTest the flags now use their own store.
- Crowd sounds picked the tier from the requested gain, not the real one (x2 at a full squad of 999 played the big chime). Now a capped or finished run keeps the old chime.
- "Playing a different level resets the reinforcements streak" was not true (only a win or a loss elsewhere did). Starting another level now ends the streak; test added.
- Shop preview arrow was read aloud by VoiceOver: hidden (the price button already says it).
- Cards reworded to match the code (haptic is the heavy generator at 0.6; maxed rows keep the old text).

Left as is, for you to know:
- The four new sounds are synthesized at launch even with the flag off (a few KB, background thread). Strictly not "identical to base".
- No test for the flag-dependent pickup-sound choice itself (private function); tier selection and sound quality are tested, the routing is not.
- TestFlight and App Review installs can turn flags on (they carry a sandbox receipt). Real App Store installs cannot. `appStoreReceiptURL` is deprecated on iOS 18+ but works.
- Pre-existing, not changed: the flag-off shop text truncates instead of rounding (Damage level 1 reads "+19%", real value +20%); the preview rounds correctly so on and off can differ by 1%. Results shows "Horde defeated 3753" on level 5 with `-progression` and 14 soldiers, which looks too large for a 150-enemy level: worth a look (kills counter).

## Needs your decision (not built: touches a contract)
- Personal best per level (new field in the save file).
- Game Center leaderboards / iCloud backup (new capability).
- Store listing copy and honest screenshots: "No ads, no energy, plays offline, what you see is the game". Not code; it is the strongest finding of the research (ads are the top complaint in every competitor: Count Masters 509 of 769 reviews, Crowd Evolution 575 of 709, Last War 170 of 924).

## Questions
None open (evolve/QUESTIONS.md not needed). Reddit blocked automated access, so there are no Reddit quotes; Hordefire has no written reviews yet.

## Next up (backlog 6-8)
Hazard telegraph for minus gates; "next shop goal" on the results screen; endless/challenge mode after level 20 (too big for one slot). Also a small tuning item: bonus sizes (3/6), the pitch thresholds (5/20) and the near-miss wording are guesses worth tuning after you play.

## Reply with
`approve: <slug>, <slug> / reject: <slug> (why) / change: <slug> (what)`
Slugs: upgrade-preview, near-miss, reinforcements, crowd-sounds, drag-hint.
Approving removes the flag and merges into your integration branch; merging to `main` and pushing need your explicit yes at that moment. App Store submission is always your own step.
