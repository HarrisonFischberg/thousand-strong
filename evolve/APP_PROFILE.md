# App profile: Thousand Strong (cycle 001, 2026-12-08)

Premium-style iOS crowd-runner / army shooter. iPhone only, portrait, iOS 17+.
SpriteKit game logic, SceneKit 3D render (Kenney/Quaternius CC0 models), SwiftUI menus.
No ads, no IAP, no backend, no analytics. ~8.9k lines of Swift. Not yet on the App Store.

## Screens (from code + runs in the Simulator)
- **Title** (`Views/TitleView.swift`): THOUSAND STRONG, coin badge, settings gear, Play Level N, Levels, Shop.
- **Level map** (`LevelMapView.swift`): 20 levels, stars per level, boss levels marked.
- **Shop / Upgrade Bay** (`ShopView.swift`): 6 upgrades (Fire Rate, Damage, Starting Squad, Unit Armor, Coin Bonus, Power-Up Time), 4 weapons (Blaster, Pulse Rifle, Rocket Launcher, Arc Laser) bought with coins.
- **Game** (`GameContainerView.swift` + `Game/`): drag left/right to steer; squad auto-fires.
  Lane has +N / xN / -N gates and gate walls with HP (shoot to break), power crates
  (Rapid Fire, Overcharge, Spread Shot, Shield), weapon pickups, coin pickups.
  Units on one side, power-ups on the other; LANE SWAP banner when they switch.
  Enemy hordes (grunt, tank, runner). Bosses on boss levels (Ogre Warlord, Slime Queen,
  Iron Colossus, Ash Dragon) with a gate the squad must break first.
  Pause menu: Resume / Restart / Quit to Map. HUD: level, progress bar, boss health bar.
- **Results** (`ResultsView.swift`): win/loss, 1-3 stars (squad survival ratio 30%/60%), coins, Continue / Replay / Retry.
- **Settings** (`SettingsView.swift`): Sound, Music, Haptics, Credits, Reset Progress (undo toast); Experiments (test builds).
- **Credits** (`CreditsView.swift`).

## Systems
- Save: `ProgressStore` (UserDefaults `thousandstrong.save.v1`): levels, stars, coins, upgrades, weapons, settings.
- Worlds: levels 1-10 bridge over water, 11-20 desert.
- Haptics, SFX, music (original). Reduce Motion respected for shake/flash.
- Debug launch args (fixture/demo mode): `-level N -progression -autoplay -unlockAll -maxUpgrades -screen NAME -resetProgress -startSquad N -showStats -stress`.

## Gaps noticed (not yet evidence; checked against code)
- No first-run tutorial or control hint (no "drag to move" prompt anywhere in code).
- No Game Center / leaderboards, no iCloud backup of progress.
- No daily/endless mode; 20 levels then the campaign ends (last-level win goes to Upgrade Bay).
- Results screen shows stars/coins/kills only; no "best squad size" or records.
- Stars depend only on survivors at the end.

## Not exercised this cycle
- Device performance beyond one install on an iPhone 17 Pro (Release build, 2026-12-07); finger feel not measured.
- VoiceOver walkthrough of the game screen.
