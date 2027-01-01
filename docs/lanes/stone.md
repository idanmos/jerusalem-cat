# Track stone: what the houses are made of (point 1 of LIST.md, a little of point 9)

> **Finished, not joined.** Commits `ea51cce`, `1a527b3` in `refs/lanes/stone`. Written by the agent of that lane (Claude), 1 January 2027. Folders named `$T`, `$S`, `team/` or `*.out` were temporary; their scripts and notes are kept in `.git/lanes/stone` on the owner's Mac. Tasks are only in [TASKS](../../TASKS.md).

**State.** Two commits in `team/stone`, on top of ccd7c8d: `ea51cce` (the tool, the two pictures, the shader, World.swift) and `1a527b3` (houses taken from photographs, plaster, cement, seams,
stones round the painted windows of the outer houses, README line, table of preview.cpp). They belong together. Nothing is half done, so there is no UNFINISHED commit. The cost is not settled, see below.

**What changed.** Every wall wore one rock-faced stone. Now `ios/tools/finishes.py` gives each house one of eleven finishes and writes it as one number into uv1.y of its walls
(look below + 16 x look above + 256 x height of the seam in 5 cm steps; on the outer fronts 256 x look + their height). `madeOf` in Surfaces.metal reads it. 0 is the old stone,
so the courses, garden walls and steps are drawn as before. No draw call, triangle or body is added. New pictures: Data/walls.jpg and walls_n.jpg, 2.3 MB together.

**Where it runs.** `python3 ios/tools/finishes.py [mesh json]` after steps.py and before lamps.py, mast.py and cells.py; it may also run on the finished, cut street, and twice is the same as once.
`--check` only looks (one number a house, shares, neighbours, seams clear of windows, rows of the picture where the shader expects them and as pale as block.jpg). `--paint <folder>` makes the two pictures again.
The street itself is NOT in the commits: run the tool once on roaming.mesh. Without that the walls look as before, and only the painted windows of the outer houses change.

**Which house wears what.** Numbers as in Nahlaot.json. Left as they are: 34 (opening), 53 (climb, its steps are cut from that rock), 68, 69, 73, 75 (places of worship).
By address on a photograph: 5 terracotta (P1060257, 9 Rabbi Aryeh Levin), 32 dressed (P1060250, 10 Einayim La-Mishpat). Likely, the camera stood a few metres away (good to some 10 m): 58 worn (123397), 56 rock (123400),
7 rubble and 59 wide mortar (P1060249), 45 and 52 dressed, 43 cream (130679), 44 cement (123409), 62 dressed (123404), 64 worn (CC_wall), 19 cement (123393), 20 worn (P1060233), 80 wide (IMG_9601).
By hand: 49 wide mortar, it is in the first picture of the game. All others: dice with a fixed seed, in the shares counted on the photographs, touching houses different. That is NOT known to be so in reality.
Second finish on 7 of 46: 9 and 12 white foot under cream and ochre, 6 and 28 plaster over stone, 10, 11, 29 later stone over an older floor.

**Sources.** 77 photographs on Wikimedia Commons, counted twice by eye (ref/notes.json has page, author, licence; ref/geo.json the camera places). Stones: Poly Haven, CC0,
polyhaven.com/a/medieval_blocks_05, white_sandstone_blocks_02, medieval_blocks_03. One call to their list API was made with a generic name; its terms ask for the project's name.

**Cost: NOT settled.** GPU of this Mac at the start, 10:00, median of a picture. Calm moments: 5.91 ms with the finishes against 5.83 without (same code base), and 5.91 against 5.88 (older base): +0.03 to +0.08.
But the quietest tenth of the frames says 5.63 against 5.36, and the Mac was busy: six of the eight runs with the finishes read 6.7 to 8.9 ms, the seven without 5.8 to 7.1. That can be chance or a real cost.
The park was not measured. Under 0.15 is NOT proven.
Measure again when the Mac is quiet: `H=<pid of the SimMetalHost that works for the simulator> stone.out/gpu.sh 3 <x,y,z,yaw@hour>` (apps stone0 and stone; both were taken off the simulator, build them again).
If it is too much, take out first the sample for cement over rough stone (`look > 1.5 && fract(house * 0.29) < 0.4` in madeOf), then the colour sample of the plaster.

**Checked.** finishes, stones, light, contrast, `solids --check`, scenarios solid and roofs: all exit 0 on the joined code. It compiles for iOS, macOS and tvOS
(the last two before the rebase onto ccd7c8d, the simulator after it). Two runs give the same bytes; triangles the same, 135 points more (edges between houses). Pictures: stone.out/FINAL.jpg, eight places, 10:00 and 21:30,
before, after and the photograph each one follows.
Not checked: a device, Android, preview.sh (its table of pictures was extended, not run), 17:00.

**Missing.** Outside stairs, balconies, sheet metal and crazy paving (3 in 100 walls). House 53: 123396, taken before its south end, seems to show rubble beside dressed stone; it stays rock-faced for its steps.
The flakes, cement and seams are judged by eye. The dice houses could be settled by somebody who walks there with this list.

**Next.** 1. Ask the owner, who can walk there, about 47, 48, 50, 51, 54 and 57, and put the answers into SEEN. 2. Look at the low cement band at the foot of plastered houses (6 cm proud, was there before). 3. Real joints for the window frames of the outer houses.

**Tried, did not work.** Cutting walls at the seam or a distance code in the points (sparkle and cracks: one constant a house is clean). ashlar.jpg as second stone (the same stones as block.jpg).
medieval_blocks_02 (its relief is not readable from the normals). Flakes by cloud alone (spots as on a cow). The picture of stone seen again close up on cement (a woven grid). Random deals, best of 1,500 (rules hardly held): steady improvement holds all shares within 2.
