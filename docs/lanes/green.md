# Green, round 2: hand-over (1 January 2027)

> **Half finished.** Commit `a27149f` is finished, `3fca078` is UNFINISHED: a kitten is thrown aside with it. Both in `refs/lanes/green`. Written by the agent of that lane (Claude), 1 January 2027. Folders named `$T`, `$S`, `team/` or `*.out` were temporary; their scripts and notes are kept in `.git/lanes/green` on the owner's Mac. Tasks are only in [TASKS](../../TASKS.md).

Clone `team/green`, branch `claude/native-ios-game`, on top of ccd7c8d. Tools only, no data: run the chain from its step "green" (`chain/round6.sh <name> green`). Brief: points 2, 5 and 6 of `team/eye.out/LIST.md`.

| Commit | What | State |
|---|---|---|
| a27149f | Point 6. The four cream trunks at x -4 to 3.5 and 11 to 20, z -79 to -86 are bark: 3,966 faces go from `plaster.far.0/1` to `bark.far.0/1`, no triangle more (`green.py`, `trunks`) | **Works**: twice the same to the byte, `--check` passes all 9, seen in the simulator from (-3.5, -14) and (-3.4, -30.5). Scenarios not run on it alone: the trunks stand outside the place |
| 3fca078 | Point 2. **UNFINISHED**: rows of things along 18 sunny walls (`green.py` `ROWS`, `SETS`, `rows`, `stand`, `free`; models in `greenery.py`, "What carries them") | One scenario fails, see below. To be without it leave the commit out: it also makes the boxes and tubs of round 1 2 to 4 cm higher |

**Numbers, round 1 -> with the rows:** green 55,430 -> 72,674 triangles (35,000 more were allowed); 97 things and what they carry; tops that carry a cat 315 -> 349. Leaves over the judge's 29 views, measured one run earlier, 12.62 -> 12.74 cards a dot: start +1 %, mainN +2 %; where there were none, at most 0.05 (view teal).

**Where:** first 30 m (-5.6, -6.8) (-4.6, -17) (-6.5, 4.7); lane by the park (-5.4, -36.2) (-5.1, -44.8) (-4.1, -60.2, only seen); Mazkeret Moshe (-28.7, -9.2) (-29.4, 1.7) (-30.1, 12.5); Rabbi Aryeh (-22.4, 12.5) (-15, 13.5) (14, 5.8); east and south (19.1, -8.3) (10.2, 19.5) (11.7, 29.4) (-13.5, -30.9) (5.6, 35.3) (-21.3, 38). Cupboards, planks, crates and the bare end of a trough carry a cat; racks and tins do not.

**Scenarios with the rows**, on the street of step r5-cars with solids.py alone after it (no roofs, panes or steps). "Before" is the joined tree at e9a20a3 with its whole chain. `kitten` FAILS: thrown aside twice in 60 trips at (-4.85, -39), beside what stands by the park; none before. `solid` passes, but 46 of 4,754 walks tremble and 47 are allowed (35 of 4,099 before). `objects` has the one line it had before (nose 8.5 cm inside, 10.0 before). `courts` passes. `green.py --check` passes all 9 on it, a second run is the same to the byte.

**Sources** (Wikimedia Commons, only looked at): File:PikiWiki_Israel_13160_Mazkeret_Moshe_Jerusalem.jpg: gold drum tins with geraniums on a low iron stand, a tall blue cupboard with painted doors, a padlock and a zinc trough on it, a low cream one with fly wire. File:123397_jerusalem_nachlaot_neighborhood_PikiWiki_Israel.jpg, for shelves, is the judge's. Sizes are ours, not from a source: cupboards 1.40 to 1.56 and 0.80 to 0.92 m, crates 50 x 31 x 30 cm, plank 1.24 m. Which house has what is chosen by dice.

**Missing:** point 5, the crowns: nothing in the code. Measured: about 25,600 near cards of 0.35 to 1 m, one normal for all four corners, and their sky light at its floor (89 of 255) on a quarter to three quarters of them. I take that for the cause of the dark flat patches; not tried.

**Next:** 1. Clear the place at (-4.85, -39), run `kitten`, then the whole chain and pictures. 2. Crowns without one triangle more: for every corner of a card its own light (leaves as a net of 0.35 to 0.5 m, half of a card lets light through, 26 ways out, times the light of the walls from `m.trace`) and its own normal, out of the crown; `src/crown_try.py` has the net. Mark them (72 in `b.w`) or a second run does it again; `finish` lights again whatever stands near a change. 3. Then smaller cards at the edge; about 17,000 triangles are left.

**Tried, did not work:** a shelf of boards on four posts (the cat walks in between; now one piece, a book case, but a cat that jumps onto it has its nose 15 cm inside, so `shelves` is not in `SETS`); crates of 26 cm (too near to a stair of 24: trembles, now 30); a crate right beside a higher one (no way off on that side); gaps of 7 to 32 cm between things (trembles); two small pots side by side on a plank; the earth of a trough in another material than its boards (no top for solids.py).

**To work with** (in `team/green.out`): `fast.sh` runs green and solids in `tree` on step r5-cars; `rules.sh <name> solid objects courts kitten`; `src/shake.py <solid.txt> <Nahlaot.json>` names the two bodies at every tremble and needs `play_new` built with one change in `tools/linux/main.swift`: print all `trembles`, not 8, each with `cat at x y z yaw`; `play_many` is that, from e9a20a3. `leaf/leaf.py <mesh> <mesh>` leaves per view, `src/room.py` what is free along a wall, `src/lineup3.py` the models. Pictures, one run before the last repair: `tour/r2_pairs.jpg`. Lines of round 1 for the documents: `DOCS.md`.
