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
