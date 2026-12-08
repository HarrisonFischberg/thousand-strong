# Shop shows what the next level gives            Flag: exp_upgrade_preview   Status: PLANNED

**What changes for the user:** each Upgrade Bay row shows the current effect and what the next purchase gives, e.g. "+20% fire rate → +30%", with the gain in the accent colour; maxed rows say MAX.
**Why (evidence):**
- "Damage and Fire Rate upgrades do literally nothing" - Crowd Evolution App Store review by PandaOptics, https://apps.apple.com/us/app/crowd-evolution/id1613908087?see-all=reviews, 2022-12-13
- "The upgrades mean absolutely nothing" - Count Masters App Store review by Dydccczcbbxf, https://apps.apple.com/us/app/id1568245971?see-all=reviews, 2022-03-12
- "Many of your stats (damage, speed etc.) are not shown on the screen." - Arrow a Row Steam review, https://steamcommunity.com/id/rashidy4/recommended/2495980/, 2023-08-24
**Where to see it:** Title → Shop (or win → Upgrade Bay).
**Build spec:** `ShopView.upgradeRow` + `UpgradeKind.effectDescription(level:)` (Upgrades.swift:52-57). Add a now→next line only when the flag is on; old Text untouched when off. Accessibility label includes "next level: …". Wrap at max Dynamic Type (break-ui lens).
**Design / Accessibility / Tests / Screenshots / Risk:** filled in after build.
**Rollback:** delete branch evolve/001/upgrade-preview; flag removal is one commit.
