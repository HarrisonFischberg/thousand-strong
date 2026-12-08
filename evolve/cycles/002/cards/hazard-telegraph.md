# Minus tiles warn before you hit them            Flag: exp_hazard_telegraph   Status: READY   Builder: builder (Sonnet)

**What changes for the user:** a minus (-N) tile that is ahead of the squad in the lane the squad is in, and close (about 1.5 s of travel), pulses red at about 2 Hz and its "-N" label grows ~20%. Steering away or shooting it stops the pulse. Tiles in other lanes stay as today.
**Why (evidence):**
- "It's hard to see 1 enemy coming because you're focused on the clutter and you fail" - Mob Control review by SausageFingers1m, https://apps.apple.com/us/app/id1562817072?see-all=reviews, 2026-11-19
- "sponging up all your bullets until you run into a barrel or the things that take away ALL YOUR UNITS!" - Last War review, https://apps.apple.com/us/app/id6448786147?see-all=reviews, 2025-03-09
- "when I had a lot of people and when I was going to the side to get more it took away some of my players" - Count Masters review by CJhhggufcGif L m, https://apps.apple.com/us/app/id1568245971?see-all=reviews, 2026-11-23
- "some of the weapons pads are hard to spot" - Age of Origins review by paradog, https://apps.apple.com/us/app/age-of-origins-tower-defense/id1376515087?see-all=reviews, 2019-06-29
**Where to see it:** level 4 (first -5 tile) with `-level 4 -evolve_all YES`.
**Spec:** the "is threatened" test is a pure function (tile x/y, squad x/y, lane width, look-ahead) in GameScene+Spawning; the 3D side-item node in Art3D gets an emissive pulse when flagged. No new sound or haptic. Autoplay unchanged.
**Accessibility:** colour is not the only signal (size change too); under Reduce Motion, a steady brighter red instead of a pulse.
**Tests:** pure threat function (ahead in lane -> true; behind, other lane, too far, already shot -> false); flag off -> never true.
**Rollback:** delete branch evolve/002/hazard-telegraph.
**Screenshots:** shots/hazard-telegraph-off.png (level 4 as today) and shots/hazard-telegraph-on.png (squad steered into the left lane: the -5 tile at the top of the column glows salmon and its label is 20% larger). Taken with the warning distance temporarily widened to 30 s so the tile was on screen (committed value 1.5 s of travel); the pulse itself is shown only as a still. Tests: HazardTelegraphTests (7, pure threat function), pass.
**Risk:** the committed 1.5 s look-ahead is a guess, and on levels 4-9 a -N tile can be blocked behind the +1 queue, so the warning only starts when it is released; tune after play.
