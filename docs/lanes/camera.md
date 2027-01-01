# The eye and the speed: handoff, 1 January 2027

> **Finished, not joined.** Commits `5f60908`, `6bafca3`, `01072ee` in `refs/lanes/camera`. The fourth, `b438f05`, is a bench that the game does not use. Written by the agent of that lane (Claude), 1 January 2027. Folders named `$T`, `$S`, `team/` or `*.out` were temporary; their scripts and notes are kept in `.git/lanes/camera` on the owner's Mac. Tasks are only in [TASKS](../../TASKS.md).

Nothing here was measured on a phone. "Mac" is an M5 that others used at the same time: differences under 0.1 ms mean nothing.

## Commits, on top of ccd7c8d
| | | |
|---|---|---|
| 5f60908 | The eye stays out of the reach of a cat that jumps up at it; a crate counts as the open thing it is drawn as | FollowCamera.swift, tools/linux/camera.swift |
| 6bafca3 | The eye goes round a post that stands between it and the way of the cat, and stands behind the cat anew where it cannot follow | the same two |
| 01072ee | Surfaces that may open up come twice; what is over 9 m from the eye wears the one that cannot, so it hides things from the chip again | World.swift (`letOpen`), Surfaces.metal (`OPENS`, five `*Dots`; `wallSurface` is not touched) |
| b438f05 | UNFINISHED: the bench, ios/tools/bench. The game does not use it, it can be left out | three new files |

## The eye (scenario `camera`, 5,007 s of play: PASS on this tree)
- Nearest to the cat 0.44 -> 0.67 m. A rule holds it there (0.67 m of air round the cat), so the number is no finding.
- A house hides the cat in 0.28 % of the time (limit 0.4), 0.45 s at the longest (limit 0.6). The three places of the last report: (-4.5, -20.2) and (-6.9, 8.9) are crates, and one sees the cat through them; the low wall at (-12.3, 13.7) hid it 1.10 s, then 0.12 (not measured again after the last joins).
- Longest now (x, y, z of the cat): -16.6 -0.4 14.3 (0.45 s), 23.5 0.2 -27.1 (0.43), -24.5 3.5 -23.1 (0.38), 12.4 3.3 31.8 (0.37), -0.3 0.7 -17.9 (0.35).
- Left behind at the corner of a court (0.9, -37.9): 9.8 -> 4.4 m. In all walks 5.1 m on the map at most, and 8.1 m in all for a moment, when the cat falls from a house of ten metres.
- SEEDS=8, six hours by lot: **FAILS three lines.** (Run on f067eb3, one joined commit earlier.) Hidden 0.46 % (limit 0.4); 14 times stood anew (limit 8.5); once 7.3 m behind on the map (limit 6). And once the cat was hidden for 4.73 s, at -25.4 0.1 -7.6 with the eye at -27.64 0.92 -7.55: **not looked into, the first thing to do here.** All the others are 0.62 s or less.
- Open: flower pots are drawn in `plaster`, which never opens. In a gap between pot and wall only the ears are seen, for 1.3 to 3 s. That is for greenery.py and loose.py (another material), not for the eye.

## What a picture costs (Mac, ms, before the furnished roofs of ccd7c8d; fur / shadows / points / dots / last pass)
| | 1320 x 2868 | 1122 x 2438 (85 %) | no antialiasing, 100 % |
|---|---|---|---|
| start | .09 .72 .93 3.23 .26 = 5.23 | .09 .69 .86 2.46 .21 = 4.31 (-18 %) | 4.57 (-13 %) |
| roof | .11 .50 .52 2.46 .25 = 3.84 | .09 .48 .54 2.01 .20 = 3.32 (-14 %) | 3.23 (-16 %) |
| park | .11 .68 .66 3.58 .26 = 5.29 | .09 .70 .62 2.72 .21 = 4.34 (-18 %) | 4.71 (-11 %) |

- 01072ee, before -> after: start 5.45 -> 5.11, roof 4.11 -> 3.95, well 4.67 -> 4.54, park 5.51 -> 5.30, lane 4.15 -> 3.88. In a flight of 146 pictures 0.13 % of the dots differ at most.
- In motion: **nothing the bench can see costs more.** Against the same view with nothing moving in it, the chip needs up to 0.2 ms more while the cat runs, and as much while it stands (half of it is the fur). The main thread needs 0.1 to 0.3 ms more.
- **What the bench cannot see: motion blur.** A RealityView on iOS is an ARView inside, and none of its effects is switched off (read in the simulator: no `disableMotionBlur`, `disableCameraGrain`, `disableDepthOfField`, `disableHDR`). Apple's text says that motion blur is on by default, follows the movement of the camera, costs, and does not exist on macOS. The simulator draws the same three passes whatever one asks for. So that it is what costs in motion is a guess, and only the phone can tell. It would fit: the log says 59 at rest and 49 in motion from one and the same spot.

## Next, for 60 on the phone, by what I expect to gain
1. In `Game.start`, before anything is added: `content.renderingEffects.motionBlur = .disabled` (and `.cameraGrain`, `.depthOfField`). Three lines, they compile everywhere. Then the same walk and the log of Pace. Ask the owner: movement looks sharper.
2. If it is still late: `Machine.sharp` lower, and only while pictures are late. 0.85 saves 14 to 18 % here; 0.75 by reckoning 21 to 25 %.
3. Shadows, 0.5 to 0.75 ms: small far things cast none (0.12 to 0.21 ms, a few dots change).
4. Leaves: the inner cards beyond 25 m out of the mesh (0.2 to 0.4 ms at the start, up to 4 % of the dots change). Needs a tool that runs on the finished street.

## The bench
`export BENCH=<a folder>`; `ios/tools/bench/build.sh ios now` (40 s); with `before` built from another clone: `HOUR=14.4 ios/tools/bench/turns.sh 6 "before now now:1122x2438" start=-4,-0.094,6,0 roof=12,7.9,1,2.6`. Running against standing: `$BENCH/now/bench move 6 start=-4,-0.094,6,0 0,1`. All modes are at the top of main.swift. It changes copies of three files (Feel, CatBody, Roaming) by their text and stops when they look different. Always compare in turns, never one run after the other.

## Tried, and not taken
No gain: a reach of 4.5 m instead of 9; the order of the leaf cards; cards cut to their leaves; `return` after discard; small plain parts left out. The eye: turning to the nearest side from which it sees the cat; looking further ahead at corners; counting crates as walls (that made the scenario pass and fail by lot).
