# Thousand Strong

A portrait iPhone crowd runner and squad shooter. Drag left and right to steer while your squad fires automatically. Choose gates that grow the squad, break through walls and collect power-ups before each boss fight.

<img src="screenshots/small/v8_l1_start.png" width="220" alt="Starting a run"> <img src="screenshots/small/v8_l5_boss.png" width="220" alt="Level five boss battle">

Earn stars by keeping the squad alive. Spend coins on upgrades or switch weapons in the Upgrade Bay. The campaign spans 100 levels. Progress and settings stay on the device in UserDefaults. No account or backend is required.

## Run locally

1. Clone the project and open the checked-in Xcode project.
   ```sh
   git clone https://github.com/HarrisonFischberg/thousand-strong.git
   cd thousand-strong
   open "Thousand Strong.xcodeproj"
   ```
2. Choose the ThousandStrong scheme and an iPhone simulator running iOS 17 or later. Press Command-R to play.
3. Press Command-U to run ThousandStrongTests. For a device build, select a development team in Signing & Capabilities.

## Code map

[Game](ThousandStrong/Game) combines SpriteKit gameplay with SceneKit rendering. [Views](ThousandStrong/Views) holds the SwiftUI menus and in-game interface. [Model](ThousandStrong/Model) defines the campaign, level generation and progression. See the in-game credits for the art and audio sources.
