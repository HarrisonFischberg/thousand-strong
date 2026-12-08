# Thousand Strong: Design System (as shipped)

Taken from the built code on 2026-12-07. The code is the source of truth. When this file and the code disagree, the code wins and this file gets updated. Paths are relative to `ThousandStrong/`.

## 1. World

There are two art sets, chosen at launch (`Views/Theme.swift:28-31`, `UITheme.neon = LaunchOptions.current.neon`):
- **Toy-box (default, shipped).** A bright cartoon world: blue sky, a cobbled bridge, glossy candy-coloured slabs with thick navy outlines, and chunky rounded italic lettering. The screenshots (`screenshots/v11_edge_375_t14.png`, `screenshots/wip/l5d_6s.png`) show this set.
- **Neon (`-neon` launch flag).** Synthwave: near-black night, outlined glow buttons, Avenir Next Heavy Italic titles.

Every menu component branches on `UITheme.neon`. A new component must render in both sets. Pick accents by their `neon*` names and pass them through `UITheme.glossy(_:)` for the toy-box set. Do not hard-code the glossy hex values.

## 2. Palette

Accent tokens (`Views/Theme.swift`). Each neon accent has a glossy stand-in (`Theme.swift:33-42`):

| Token | Neon hex | Line | Glossy hex | Line | Role |
|---|---|---|---|---|---|
| `neonCyan` | #33F2FF | 4 | #5CD129 (green) | 35 | primary action, progress, equipped |
| `neonMagenta` | #FF38BF | 5 | #298FFF (blue) | 36 | secondary action, headings |
| `neonPurple` | #9E4DFF | 6 | #8F52F2 | 38 | tertiary, "Level Map" or "Quit" |
| `neonGold` | #FFCC40 | 7 | #FFAD14 | 37 | coins, stars, shop, power chips, toast action |
| `neonRed` | #FF4052 | 8 | #EB3333 | 39 | destructive, boss, defeat |

Surfaces:
- `night`: neon #03030A, glossy #1A4DB8 (`Theme.swift:10`). Screen background and text on filled buttons and chips.
- `panel`: neon #0F0D24, glossy #172B6B (`Theme.swift:11`). Row and card fill.
- `panelEdge`: neon `neonPurple` at 40%, glossy white at 85% (`Theme.swift:12`).
- `ink`: #0D1438 (`Theme.swift:14`). Navy outline for toy-box text, buttons, discs and lips.
- Toy sky base: #3894FF (`Theme.swift:347`). Sky gradient from #2975FA to #80D1FF (`Theme.swift:356`).
- Blend helper: `Color.blend(_:_:)` (`Theme.swift:19-25`). Highlights use `.blend(.white, 0.35)` and lips or tails use `.blend(.black, 0.4)`.

In-game tones (`Game/Rendering3D/Art3D.swift:50-61`, `Art3D.color(tone, forText:)`):

| Tone | Fill | Text fill |
|---|---|---|
| squad | #338CFF | #8CDBFF |
| enemy | #FF4733 | same |
| armored | #FF8C33 | same |
| reward | #FFC740 | white |
| danger | #FF3833 | same |
| explosive | #FF9926 | same |
| weapon | #80FF73 | same |
| alert | #FFD933 | same |

Banner ribbon fills (`Game/Rendering3D/Overlay3D.swift:408-413`):
- Colours: danger #C71F24, reward #ED9E14, alert #E67314, default/squad #295CDB.
- Ribbon stroke: white at 90%. Tails use the ribbon fill blended 35% toward black, with a white stroke at 70% (`Overlay3D.swift:414-419`).
- Subtitle: #FFE666. Arrows: #FFD933 (`Overlay3D.swift:421-423`).

Other in-game values:
- Outline stroke: #141414 for live labels (`Overlay3D.swift:38`) and #1A1A1A for baked 3D label images (`Overlay3D.swift:48`).
- Squad count: #8CD9FF (`Overlay3D.swift:295`).
- Hit vignette: red #FF140D at 85% alpha at the edges (`Overlay3D.swift:316`).

## 3. Typography

- **UI face:** `Font.neon(style, weight: .heavy)` is SF Rounded with Dynamic Type text styles (`Theme.swift:46-48`). The default weight is heavy. Lighter weights are used for secondary text.
- **Titles:**
  - Neon `GlowTitle`: AvenirNext-HeavyItalic relative to `.largeTitle`, white with three cyan/magenta glow shadows at radius 2, 10 and 24 (`Theme.swift:192-200`).
  - Toy-box `ChunkyText`: system rounded black italic. Fill runs from white to tint. The outline is 12 ink copies offset by `max(2, size/14)`, with a drop shadow at 1.4x that offset (`Theme.swift:211-226`).
  - Both titles use `lineLimit(1)` with `minimumScaleFactor(0.5)`.
- **In-game numerals:** `OutlinedText` is system black rounded (`Overlay3D.swift:32-36`).
  - Live labels use stroke width -7 (`Overlay3D.swift:39`).
  - Baked images draw a stroke pass at width 16, then a fill pass (`Overlay3D.swift:52-61`).

Ramp as used:

| Use | Spec | Source |
|---|---|---|
| Title logo | 68 pt (two lines, magenta then cyan) | `Views/TitleView.swift:20-21` |
| Results title | 42 pt, `ribbon: true` | `Views/ResultsView.swift:21-22` |
| Pause title | 40 pt | `Views/GameContainerView.swift:199` |
| Screen header | 26 pt `.title2`, ribbon | `Views/SettingsView.swift:13`, `Views/ShopView.swift:13`, `Views/LevelMapView.swift:37` |
| Stat value | `.neon(.title3)`, monospaced digits | `Views/ResultsView.swift:98` |
| Button label | `.neon(.headline)` (neon) or rounded black `.headline`/`.title3` when filled (glossy) | `Theme.swift:71`, `Theme.swift:105` |
| Row title | `.neon(.headline)` | `ShopView.swift:72` |
| Row detail | `.neon(.caption, weight: .medium)` at 70% white | `ShopView.swift:73-75` |
| Section header | `.neon(.caption, .bold)`, tracking 2, caps | `ShopView.swift:50-53` |
| HUD level label | `.neon(.caption, .heavy)`, tracking 2 | `GameContainerView.swift:80-82` |
| Power chip | `.neon(.caption2, .bold)` | `GameContainerView.swift:121` |
| Footnote | `.neon(.footnote, .medium)` at 60% white | `SettingsView.swift:27-28` |
| Banner title / subtitle / arrows | 34 / 13 / 30 pt outlined | `Overlay3D.swift:420-423` |
| Gate number | 48 pt outlined, white | `Art3D.swift:1259` |
| Boss bar number | 17 pt, stroke -6 | `Art3D.swift:1514` |
| Floating text | size x 1.15 (14 to 26 at call sites) | `Overlay3D.swift:269` |
| Squad count | 22 pt | `Overlay3D.swift:295` |

Numbers that change (coins, costs, stats) always use `.monospacedDigit()` (`Theme.swift:168`, `ShopView.swift:90`).

## 4. Components and states

- **`NeonButtonStyle(color:filled:)`** (`Theme.swift:51-126`). Full width, 52 pt minimum height.
  - Neon set: corner radius 14, 2 pt stroke, fill at 10% (25% while pressed), solid fill when `filled`, glow radius 10 (4 while pressed), scales to 0.97 when pressed, 40% opacity when disabled.
  - Glossy set: corner radius 16, gradient slab, gloss highlight on the top half, 3 pt ink stroke, darker lip offset 5 pt that drops to 1 pt while the slab moves down 4 pt when pressed, 45% opacity when disabled. A filled button is 60 pt tall with a `.title3` label.
  - Hierarchy: one `filled: true` cyan primary per screen, then magenta, gold or purple outlines (`TitleView.swift:39-53`, `ResultsView.swift:55-77`). Destructive actions use `neonRed` (`SettingsView.swift:47`).
- **`IconButton(symbol:label:color:)`** (`Theme.swift:129-161`). Round, 44 pt (neon) or 46 pt (glossy). Plays `uiTap` before its action and always sets `accessibilityLabel`. The glossy version has a 3 pt ink lip.
- **`CoinBadge`** (`Theme.swift:163-177`). Capsule at least 36 pt tall, 12 pt horizontal padding, gold `dollarsign.circle.fill`, panel fill at 90%, stroke gold 1.5 (neon) or ink 3 (glossy). VoiceOver reads "N coins".
- **`GlowTitle` / `RibbonBanner`** (`Theme.swift:179-281`). Ribbon has a 6 pt radius band, folded tails and a 3 pt ink stroke. Use it for screen headers in the toy-box set.
- **Toggle row** (`SettingsView.swift:79-90`). SF Symbol label, cyan tint (glossy green), 56 pt minimum height, panel fill, radius 14, `panelEdge` stroke at 1 (neon) or 2.5 (glossy).
- **Shop row** (`ShopView.swift:60-139`). 40 pt tinted icon disc at 12% opacity, title and detail, five 12x5 level pips, and a capsule price button at least 64 or 76 by 44 pt.
  - Price button states: affordable (gold fill, `night` text), unaffordable (white 8% fill, 60% text, disabled), MAX, EQUIP (cyan fill), EQUIPPED (cyan 12% fill with cyan stroke, disabled).
- **Level node** (`LevelMapView.swift:65-141`). 60 pt disc, 74 pt for boss levels. Boss levels are red with a crown (glossy) or burst (neon). Done levels are cyan, open ones magenta, locked ones grey with `lock.fill`. The current level gets a 5 pt white ring plus an ink halo. Three stars sit underneath. The connecting path is dashed.
- **Toast** (`App/RootView.swift:33-54`). Pinned to the bottom, panel fill, radius 14, gold stroke at 60%. The optional action button is gold and at least 44x44. It auto-dismisses after 6 s (`App/ThousandStrongApp.swift:46-52`). Its main use is Undo for Reset Progress (`SettingsView.swift:43`).
- **HUD** (`GameContainerView.swift:66-146`).
  - Top row: pause `IconButton`, a black 62% capsule (`LEVEL N` plus a 120 pt cyan `ProgressView`), and `CoinBadge`.
  - The boss bar is a 10 pt red-to-magenta capsule with a red glow of 6, shown only when the art set does not draw its own.
  - Power chips are gold capsules with `night` text that wrap in a centred `ChipFlow` with 6 pt spacing.
  - A black scrim (78% to 45% to clear) covers the top 150 pt. Floating text keeps out of that 150 pt band (`Overlay3D.swift:143`).
- **Pause overlay** (`GameContainerView.swift:190-213`). Black 65% scrim, magenta "PAUSED", and Resume (filled cyan), Restart (magenta) and Quit to Map (purple), at most 340 pt wide.
- **Banner** (`Overlay3D.swift:332-450`).
  - Arched ribbon 64 pt tall with a 3 pt stroke. Width is the smaller of 86% of the screen and 380 pt. It sits at 56% of screen height.
  - The tone sets the fill. `<` and `>` arrows appear for lane swaps.
  - Victory shows a gold crown and defeat shows an axe-and-shield crest (`Overlay3D.swift:454-553`).
- **Floating text** (`GameScene+Effects.swift:39-51`, `Overlay3D.swift:205-273`). Lives 0.9 s, rises 40 pt/s and fades over the last 0.4 s. `TextLayout` places each label in a free slot, stepping by 0.9 x the label height and keeping 6 pt from the edges.
- **Gate / squad labels.**
  - Gates show white 48 pt outlined numerals on a steel plate. The text is re-rendered at most every 0.1 s (`Art3D.swift:1250-1259`).
  - Pickup gates show "+N" or "xN" with a baked 64 pt image (`Art3D.swift:859-865`).
  - The squad count hovers above the squad's heads (`Overlay3D.swift:276-297`).
- **Hit flash.** Red edge vignette at alpha 0.9 that fades out over 0.35 s (`Overlay3D.swift:325-329`).

## 5. Spacing, radius, stroke

- Screen padding: 24 pt horizontal for menus (`TitleView.swift:57`, `ResultsView.swift:80`), 16 to 20 pt for list screens (`ShopView.swift:18`, `SettingsView.swift:64`), 14 pt for the HUD (`GameContainerView.swift:132`).
- Stack spacing: 12 to 14 pt between buttons, 10 to 12 pt between rows, 18 pt on Results.
- Radius: 14 for buttons, rows and toasts. 16 for glossy buttons and the Results card. 6 for the ribbon band. Badges, chips and price buttons are capsules.
- Stroke: neon uses 1 pt for panels and 2 pt for buttons. Glossy uses 2.5 pt for panels and 3 pt ink for buttons, icons, ribbons and banner shapes.
- Glossy depth: a hard lip offset 3 to 5 pt sits under every pressable slab and disc. This is the toy-box material, and it compresses on press.

## 6. Motion

- Neon button press: spring with response 0.2 and damping 0.7 (`Theme.swift:87`). Glossy press: response 0.18, damping 0.7 (`Theme.swift:124`).
- Screen change: easeInOut 0.2 s with an opacity transition (`App/ThousandStrongApp.swift:37`). The toast slides in from the bottom and fades.
- Title pulse: scale 1.03, easeInOut 1.6 s, repeats with autoreverse (`TitleView.swift:62`).
- Results stars: one every 300 ms, spring with response 0.3 and damping 0.5, with a `gateBreak` sound on each (`ResultsView.swift:86-90`).
- Banner: fades in over 0.15 s while scaling from 0.4 to 1 over 0.22 s (easeOut), holds for `max(0.2, duration - 0.5)`, then fades out over 0.3 s (`Overlay3D.swift:442-448`).
  - Arrows sway 10 pt every 0.22 s.
  - The crest scales from 0.2 to 1.12 to 1 over 0.12 + 0.18 + 0.1 s.
  - Durations: lane swap uses `warnLead`, boss intro 2.0 s, defeat 1.4 s, victory 1.2 s.
- Screen shake: random offset that decays by x0.85 per frame (`GameScene+Effects.swift:97-103`).
- **Reduce Motion:**
  - Shake and hit flash are turned off (`GameScene+Effects.swift:53-61`).
  - The banner skips its scale pop, sway and crest pop and only fades (`Overlay3D.swift:428,436,445`).
  - Backdrops freeze (`Theme.swift:292,341`).
  - The title pulse is off (`TitleView.swift:61`) and stars appear immediately (`ResultsView.swift:85`).
  - Settings tells the player this happens (`SettingsView.swift:26`).

## 7. Haptics

Haptics fire only for meaningful moments and can be turned off in Settings (`Services/Haptics.swift:7-26`):

| Event | Haptic | Triggered at |
|---|---|---|
| `gateBreak` | light impact, intensity 0.8 | `Game/GameScene+Walls.swift:161`, `Game/GameScene+Spawning.swift:225` |
| `bossHit` | heavy impact | `Game/GameScene+Combat.swift:72`, `Game/GameScene+Boss.swift:285` |
| `win` | success notification | `Game/GameScene.swift:420` |
| `lose` | error notification | `Game/GameScene.swift:407` |

There are no haptics on UI taps, shots or hits.

## 8. Sound

`SFX` (`Services/Audio.swift:4-23`), synthesized unless a bundled file of the same name exists.
- Session: ambient category, mixes with other audio (`Audio.swift:45`). 8 voices. Music volume 0.35.
- `uiTap` (1.4 kHz, 40 ms) plays on every menu button and `IconButton`.
- `gateBreak` (rising three-note chime) plays on gate breaks, purchases and each star on Results.
- `warning` (alternating 660/880 Hz square wave, 0.9 s) plays on lane swaps and boss intros.
- `shot` and `hit` are rate-limited to 70 ms and 50 ms at volumes 0.35 and 0.4. Everything else plays at 0.9.
- `win` is a rising C major arpeggio. `lose` is a falling saw arpeggio.
- Music is an 8 s loop at 120 bpm in A minor (`Audio.swift:191-210`).
- Sound and Music are separate toggles.

## 9. Accessibility

- Every icon-only control passes `label:` to `IconButton` (`Theme.swift:159`).
- Composite readouts collapse into one element with a spoken sentence: coins, stars, boss health ("NAME health N percent"), and level nodes ("Level N, boss: X, 2 of 3 stars" or "locked") (`LevelMapView.swift:143-148`).
- Titles carry `.isHeader`. Decorative backdrops, icon discs and pips are `accessibilityHidden`.
- Hints explain consequences: "Starts the next level right away", and "Clears levels, stars, coins and upgrades. You can undo for a few seconds."
- Touch targets are at least 44x44 everywhere: icon buttons, price capsules, level nodes, toast action and the version row.
- Dynamic Type is capped at `.xxLarge` in the HUD (`GameContainerView.swift:144`) and `accessibility1` for chunky titles (`Theme.swift:227`).
- Destructive actions offer an Undo toast instead of a confirmation dialog.
- The game field label explains the gesture: "Drag left or right to move the squad." (`GameContainerView.swift:37`).

## 10. Voice and copy

- In-game shouts are ALL CAPS and short, many ending in "!": "LANE SWAP", "BREAK THE GATE!", boss name, "VICTORY", "DEFEAT", "OPEN!", "CLEARED", power names (`GameScene+Spawning.swift:347`, `GameScene+Boss.swift:106,121`, `GameScene.swift:409,421`, `GameScene+Walls.swift:159`).
- Banner subtitles are caps and give a plain reason: "UNITS AND POWER-UPS TRADE SIDES".
- Screen titles are caps: "SETTINGS", "UPGRADE BAY", "LEVELS", "PAUSED". Neon uses its own sci-fi names: "SECTOR MAP", "SECTOR CLEAR", "SQUAD LOST", "Aliens destroyed".
- Buttons, rows and toasts use Title Case verbs: "Play Level 5", "Upgrade Squad", "Quit to Map", "Progress reset".
- Power chips use Title Case with a countdown: "Rapid Fire 12s".
- Number deltas are signed: "+7", "-12", "x2 +28".
- The tagline is calm and imperative: "Hold the road. Grow your army."
