# Crowd gain and loss sound different            Flag: exp_crowd_sounds   Status: PLANNED

**What changes for the user:** picking up +N / xN plays a bright chime that rises in pitch with the size of the gain; a -N gate or losing units plays a low thud with an error-light haptic. Today every pickup plays the same gate-break sound.
**Why (evidence):**
- "it makes a noise when you add and lose people" - Count Masters App Store review 'Satisfying' by The goaded game raider, https://apps.apple.com/us/app/id1568245971?see-all=reviews, 2026-11-28 (delight)
- "sponging up all your bullets until you run into a barrel or the things that take away ALL YOUR UNITS!" - Last War App Store review, https://apps.apple.com/us/app/id6448786147?see-all=reviews, 2025-03-09 (losses need to be felt)
- "when I had a lot of people and when I was going to the side to get more it took away some of my players" - Count Masters App Store review by CJhhggufcGif L m, https://apps.apple.com/us/app/id1568245971?see-all=reviews, 2026-11-23
**Where to see it:** any level; pass +/x gates and a -N gate.
**Build spec:** two synthesized SFX in `Services/Audio.swift` (squadGain with 3 pitch steps, squadLoss); in `GameScene.collect` (Spawning.swift:218) pick them when the flag is on, else keep gateBreak. Haptic only on loss (no haptic spam). Respect the Sound setting.
**Rollback:** delete branch evolve/001/crowd-sounds; flag removal is one commit.
