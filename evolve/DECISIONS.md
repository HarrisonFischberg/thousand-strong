# Decisions (append only)

## Cycle 001, 2026-12-08
- APPROVED: upgrade-preview, near-miss, crowd-sounds, drag-hint. Flags removed, behavior on by default (one commit each on evolve/001/candidate).
- KEPT FLAGGED: reinforcements (`exp_reinforcements`, off). Reason: it changes difficulty; the user wants to play it before approving. Goes first in the next cycle's backlog.
- Not merged to main yet: needs an explicit yes at that moment.
- Open for the user: personal best per level (save field), Game Center / iCloud (capability), store listing copy.
- Untested by a person: crowd-sounds audio (checked as waveforms and unit tests only).

## Cycle 002, 2026-12-08
- APPROVED: next-goal, kill-ticker, hazard-telegraph. Flags removed, behavior on by default (one commit each on evolve/002/candidate).
- Hazard-telegraph's 1.5 s look-ahead is still an untuned guess; the user approved it without playing a minus tile on level 4 (it arrives after the win).
- NOT DECIDED yet (no reply): last-stand (tuning gap: unupgraded squad dies in wave 1, upgrades barely matter, ~20k coins per run), air-strike. Both stay flagged OFF.
- reinforcements (cycle 1) still flagged OFF.
- NEW REQUEST: "way above 20 levels... at least 100 for now". Taken as a campaign extension of the main game (not an evolve iteration). It changes the persisted stars array length (SaveData.stars), which the user has now explicitly asked for.
- Not merged to main: needs an explicit yes at that moment.
