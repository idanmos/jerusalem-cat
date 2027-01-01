# Jerusalem Cat | Current handoff

Updated 1 January 2027, 07:15, by Claude (Opus 5.6). Branch `claude/native-ios-game`. All of this work is **local on one Mac and not pushed**: the server still ends at `3ebadb7`. This file is the current snapshot. [TASKS](../TASKS.md) owns all open work and the single live claim.

## Start here without a chat transcript

1. Read [agent rules](../AGENTS.md), then the **Working now** line and **Next, in this order** in [TASKS](../TASKS.md). Check the actual branch and local changes before claiming. Do not erase local changes. Do not publish native work to main or edit Android.
2. Read the [current direction, movement research, UI, device protocol](ROAMING.md) and the [original studio review and 60 checks](GAME_DIRECTION.md). Free exploration supersedes older numbered-course plans. Keep the archived research available for comparison.
3. Check [build instructions](../ios/README.md), [architecture](architecture.md), [asset regeneration](binary-regen.md), [street physics](realism.md), [population](living-things.md) and [neighborhood history](free-roaming.md) as needed. The [Muse snapshot](HANDOFF-2026-12-31.md) records earlier state only.
4. Claim in TASKS according to AGENTS. At each stopping point update the current snapshot, milestone ledger and queue, preserve decisions and evidence in Markdown, commit, push and verify. Leave the active owner as nobody when finished. Read-only reviewers should report gaps without claiming completed changes.

## What the owner wants

A native, single-player exploration game seen from a cat's height. Climbing, jumping and remaining fully supported are central. A recognizable Jerusalem courtyard should reward curiosity from street to roof and back. Keep the screen quiet, the controls readable and the world navigable without mandatory checkpoints. Finish Nahlaot first. Reuse proven mechanics across distinct locations later. The title and sunset cat icon in ROAMING are proposals only.

## Where work stopped

**Work is in progress.** Lanes work side by side on what is left, each in a temporary clone on the same Mac. Only what is committed on this branch counts.

**Only one simulator at a time.** On 1 January four of them on a Mac with 24 GB ran it out of memory: for 25 minutes every app stopped at its first picture, and nothing in the game was the cause.

| Lane | What it does | State on 1 January, 06:50 |
|---|---|---|
| Walls, models, stone and ground, all menus, park, clothes, plants, cars, courts | `mend.py`, `workshop.py`, `loose.py`, `court.py`, `park.py`, `people.py`, `green.py`, `cars.py`, `DesignSystem`, `Features` | Joined |
| Camera | Comfort, people in front of the lens (`FollowCamera`) | Joined, second part too. Now the last three places that hide the cat, then what leaves and plain things cost |
| Speed | What a picture costs | Measured on a Mac. The street is cut into pieces (`cells.py`, joined). The shadows are no way to save: 3 % at the most. No number from a phone since the new street |
| Objects | Jump on, walk along and leave every object (`solids.py`, `Place`, `Walker`, scenarios `objects`, `solid`) | Third round joined. Now 18 drawn tops without a body under them, one nose in a thing, the last wall of 56 |
| Kitten | The whole trip up and home, and what to do next (`Life`, `OtherCat`, `Courtyard`, scenario `kitten`) | Joined. Now three small faults, then the longest stretch with nothing new to find (302 s at worst) |
| Lamps | Light of the lamps at night, the mast on the Clal Center (`lamps.py`, `mast.py`) | Joined. Both are made again on the next street |
| Street | A real door for the opening, the lamp over it, shutters (`dress.py`) | Joined, and the street is made again with it. Now balconies, closed porches, outside stairs and awnings |
| Stone | Houses of different stone: rubble, smooth courses, plaster, cement patches | Begun at 06:40 |
| Green | More along the walls, lighter crowns of trees (`green.py`, second round) | Begun at 06:40 |

The cat starts on Einayim LaMishpat street, and the open space north of it is Sharizli Park. The mesh is changed by tools that run in this order: `mend.py`, `cut.py`, `dress.py`, `park.py`, `court.py`, `cars.py`, `green.py`, `solids.py`, `panes.py` (it numbers the glass), `steps.py`, and `cells.py` last of all. A finished street is joined again with `cells.py <mesh> 0` before any of them runs on it. `mend.py --check` counts about 20,000 faces seen from behind since there are parked cars: it puts 111 of its eyes inside them. From outside it is about 270, and no open hole was found.

### Stopped at 02:25 on 1 January, and how to go on

Work went on at 03:50. What is joined since then is in the running log above; the table below is the state at the stop.

Work stopped because the usage limit was reached, not because it was done. About 72 % by our own weights. Every lane is kept in this clone's git storage as `refs/lanes/<name>` (see it with `git log refs/lanes/objects`). They are no branches and are never pushed. The last commit of a lane named "Unfinished work" holds files that were open: nobody has checked them. Briefs, notes and the scripts that build, photograph and install lie in `.git/lanes`, on this Mac only.

| Lane | Kept in | State |
|---|---|---|
| `camera` | `9cd5c21` | Finished: a softer camera, people before the lens fade, thinner fur from afar. Its base is old: join by hand, its lines in `Surfaces.metal` apart. Its closing report never came |
| `walls` | `5bbf7f8` | Finished: `mend.py` with heaters in place of black tanks. Ran on a copy, mesh whole |
| `street` | `7d34149` | Finished: `dress.py`, `Places/roaming.jpg`, one line in `World.swift`. Adds 97,000 triangles |
| `park` | `84099d8` | Finished: `park.py`. Adds 95,000 triangles |
| `models` | `d3a6b26` | `court.py` is in, its last round of photographs was open |
| `cars` | `49073d2` | `cars.py` is in, and a later fit of tops and tyres is unfinished |
| `objects` | `e24dd1c` | Joined up to `5382caa`. Open: straight stretches for bent pipes in `solids.py` (needed before `dress.py` is measured), beneath a bench and a car |
| `kitten`, `people`, `eye`, `green` | last commit | Unfinished: the kitten's trip and what to do next, winter clothes, lamps at night, plants |
| `look`, `ui-album`, `ui-sun` | | Joined. Not begun in earnest: the doorway of the opening |

Next, in this order: 1. join `camera`. 2. Finish the straight stretches in `objects`. 3. On a copy, run `mend.py`, `dress.py`, `park.py`, `court.py`, `cars.py`, `solids.py --mesh`, `panes.py`, `steps.py`, then the scenarios. 4. Measure the frame time before that mesh joins: with walls and park it grows from 549,000 to 719,000 triangles. 5. The kitten, the opening, lamps, plants, clothes.

What fails or was not run, so nobody takes it for green:

- `verify-native.sh` has not been run since `3ebadb7`. There it already ended with exit 1: 29 of 36 recordings matched (course 3 tilt, and courses 9 and 10 in all three ways, did not), and the scenarios `keys` and `bench` failed.
- The 36 recordings were replayed alone with the source of `3ebadb7` and of `6750c26`: the same result to the last digit, with the same seven that do not match. So this day's work did not touch the runs.
- `keys` passes since 1 January: its stick stood outside the dead middle. `bench` passes too: 18 places of 18.
- Measured again after every drawn top became a body (the street of 1 January, 07:40): of the scenarios `objects` fails by one place where the nose is 10 cm inside something (32.56, 11.13), and `kitten` by one picture in which a kitten moves too far, at (-25.5, -6.6); all trips come home. `roofs` climbs 55 of 56 walls. `camera` passes again, but it stands on a knife's edge: on the street before, the eye came as near as 0.44 m once (the limit is 0.45).
- The pace is not steady: on an iPhone 18 Pro Max 57 to 59 pictures a second at rest, 46 to 53 in motion, the slowest 33 to 42 ms, on the streets of installs 12 and 13 alike (`tools/pace.sh`). The game's own work is 0.4 to 1.6 ms of that. In the simulator the main thread needs 2.5 ms a picture whether the cat moves or not, so the drawing is the suspect, **a hypothesis** until the next log from the phone.

## Running log, 31 December (Claude, Opus 5.6)

"Owner" means seen and said by the owner on the phone. Everything else was checked on a Mac or in the simulator only.

| Time | Source | What changed | What is known about it |
|---|---|---|---|
| 21:06 | `946d15e` | Benches and the old well have their real height, so the cat jumps on, walks along and leaves. A running cat leaps from farther away. Hard falls land on the roof | Rule tests. Nose inside a wall or a top: 4,630 cases in the sweep at the start of the day, 403 after `49f563c` |
| 21:06 | `2f0bd5e` | Washing on real lines with posts, ropes and pegs instead of floating sheets. The pot no longer hides the cat at the start | Simulator pictures |
| 21:09 | `2f0bd5e` on the phone | | **Owner:** it works. The cat sits slightly above the ground |
| 21:53 | `94bc8bd` | Paws and rump on the ground (hind feet were 4.7 cm up). A cat that stops on a raised top keeps its whole body on it (0 of 440 stops past the edge). A jump reaches 1.2 m from a stand and 1.6 m at a run | Rule tests, simulator. Owner has not said |
| 21:56 | `94bc8bd` on the phone | | **Owner:** lamp and jug hang in the air, a gap in the roof wall, the solar heater cannot be climbed, the chair is badly built |
| 22:06 | `49f563c` | A glazed paw tile on every step of the climb, the next one glows until the first kitten is home. Leaves between the camera and the cat fall away | Scenario `courtyard`, simulator pictures of every step |
| 22:06 | `4eba088` | Lamp and jug hang from iron arms on a house wall | Scenario `loose`, simulator pictures. On the phone since 22:09, owner has not said |
| 22:10 | `6188e93` | Pictures of any spot in the simulator, see [ios/README](../ios/README.md) | No effect outside the simulator |
| 22:27 | `6750c26` | One flow: the game opens on a roof in Nahlaot instead of the city map, then play, pause, kitten home, album, settings, each in a first plain form. The first day starts at 8:42 instead of 14:24, which was dusk after a few minutes in winter | Simulator pictures of six screens in Hebrew, a Mac build. On the phone since 22:30, owner has not said. "Left-handed" and "Quiet screen" are drawn but do nothing yet |
| 22:55 | `Leave the retired courses out` | The app is 72 MB instead of 467 in the simulator | File lists compared, three screens compared, Mac and Apple TV builds. Not on a device |
| 23:15 | `df43a63` | The gap in the roof walls is closed, real washing hangs between posts, five houses have their missing wall, 44 tiled roofs have rafters and a gutter (`tools/mend.py`) | `mend.py --check`, scenarios courtyard, roofs, solid, loose, simulator pictures before and after. 53,600 more triangles, cost not measured. On the phone since 23:19, owner has not said |
| 23:47 | `e6183db` | The arrow at the edge of the screen was there all the time: every lost kitten calls every few seconds, and each call was taken for an answer. It now shows for 5 s at the start of a visit, after a meow, after 40 s without finding anything, and on the climb while the next step is out of the picture (`Gameplay/Guide.swift`). The sound order check looked for the city map as the first place, which is now the roof | Scenario `guide` (5 checks), 12 simulator pictures of a cat standing still: 0 with an arrow, 7 before. Not on a device yet. Whether a player finds it enough is not known |
| 00:05, 1 January | `4a8c96a` | The white chair, jug, bucket, drum, crate, lamp and the steps of the climb are rebuilt at real sizes (`tools/workshop.py`, `loose.py`, `steps.py`), and the web game's old chair is out of the street (`tools/cut.py`). The glow on the parapet was hidden 5 mm inside the wall on the way down, now it shows. The crate stands where it can be seen | `check-models.py` 78 checks, scenarios `models`, courtyard, loose, roofs, solid, tree, cape, guide; `bench` fails as before. Simulator pictures. About 75,000 more triangles, frame rate not measured, the 36 recordings not replayed yet. Not on a device yet |
| 00:05, 1 January | no code | Two older saves opened in the new build, one written with the code of `3ebadb7` and one with the first four fields only: on the opening, in play, in the album and in the settings nothing was lost | Compared field by field in the simulator |
| 00:13, 1 January | `4a8c96a` on the phone | Installed on the iPhone 18 Pro Max, not launched: the arrow rule, the rebuilt loose things and the climb | Build and install exit 0. The 36 recordings and the lessons replayed on the Mac with this state: identical to `95a6e03`, so the smaller jug changed no recorded run. The owner has not said yet |
| 00:15, 1 January | no code | Eight complete styles for the menus and buttons were drawn, four screens each, for the owner to choose from | Pictures only, nothing of them is in the game |
| 00:35, 1 January | `6564027` | Asphalt lanes and hand laid courts, courses of 28 cm, windows with bars, curtains and the sky in them, the pale office tower, and the light of the real hour: pale stone, cool shade, blue sky | 16 regression checks, `stones.py`, `streets.py --check`, `panes.py --check`, simulator pictures at 9, 12, 16 and 21. The Linux previewer of the shaders needs seven more stand-ins. Frame time measured on a Mac only: about 0.1 ms more. See the next line |
| 00:41, 1 January | `6564027` on the phone | Installed on the iPhone 18 Pro Max, not launched | Build and install exit 0. The owner has not said yet. Known: narrow lanes are too dark in the shade |
| 00:52, 1 January | `84f94d7` | The play screen (pause and meow, numbers that come and leave, one layout for the thumbs) and the settings (one thumb, two thumbs, tilt, sizes, left-handed, quiet screen). The stones of the climb lost their swirls | Scenario `layout`: 16 screens, no fault. `check-models.py`, 16 regression checks, simulator pictures in both languages. One thumb and tilt were not tried on a phone |
| 00:59, 1 January | `84f94d7` on the phone | Installed on the iPhone 18 Pro Max, not launched | Build and install exit 0. The owner has not said yet |
| 01:02, 1 January | `3cddd9c` | Keys and a controller reach every row of the settings (`CATKEYS` presses them in the simulator). The scenario `keys` passes again | Simulator pictures in both languages. No real controller |
| 01:20, 1 January | `46d47b6` | Short documents: what was done until 31 December moved word for word to [HISTORY](HISTORY.md) | Compared line by line, every link checked |
| 01:24, 1 January | `3e03ca6` | Tin plates, a breaker switch and an iron shutter (`DesignSystem/Street.swift`, drawn by `tools/street-art.py`). Play and settings wear them | `contrast.py`: every pair of words above 4.5. Simulator pictures of five screens. How the ticks feel, iPad, Mac window and phone: not checked |
| 01:28, 1 January | `3e03ca6` on the phone | Installed on the iPhone 18 Pro Max, not launched | Build and install exit 0. The owner has not said yet |
| 01:40, 1 January | `ffa5f5a` | Every wall in the shade was half as light as it should be: the half of the sky that a wall can see was counted twice. Asphalt is pale with dust | `tools/light.py`: the street in the sun is 3.1 to 3.8 times as light as in open shade (a photograph of a lane gives about 4). Simulator pictures at 8:42, 10, 12, 16 and 21. The walled lane is still a little darker than on photographs. No frame time measured |
| 02:00, 1 January | `7936b50` | `tools/solids.py` measures the drawn street piece by piece: 908 bodies, 418 of them carry a cat, and 184 recesses of windows and doors. The cat climbs solar heaters, tank lids, sills, crates, cabinets and the skylight, lies along a sill and with a slope, slips off pots, meets a shelf with its head. It leaps up to 1.8 m. The jump button glows when a jump would land on something. `mend.py`, second round: heaters, dishes, chairs and crates have their legs and pipes again, all heaters look south, 92,500 faces that nobody can see are gone | Rule tests: nose more than 5 cm inside of something in 387 pictures: things 204, corners 104, walls 59, trees 11, benches 9 (403 before, 4,630 at the start of 31 December). An earlier note here said 59, which was the walls alone. 16 random players: 3 jolts (36 before), none over 20 cm. 196 of 197 things in reach are climbed and left again. Scenario `objects` names 4 at the far edge, `bench` 1 of 12. The glow costs 0.13 ms ten times a second on a busy Mac |
| 02:15, 1 January | `07ab131` | Loading is the closed shutter of a shop with the name painted on it, and its sun fills as the game loads; the first slow pictures pass behind it. A pause is that shutter before the street, with a sun that turns the day, a padlock that holds the hour, and plates for album, map and settings. Settings are an open electricity box. Home shows both faces, and a new tile is pressed into the album, a wall of twelve tiles of our own. The city map keeps the lanes waiting behind it, so the way back loads nothing | Real touches, the presses of a controller and Reduce Motion in the simulator, iPhone and iPad, both languages, both ways up. iPhone, Mac and Apple TV build. Scenario `home`: 2,880 visits, 12 with a small fault. Not verified: a device, a real controller, a hardware keyboard, VoiceOver by ear, the look on a Mac and a television |
| 02:22, 1 January | `07ab131` on the phone | Installed on the iPhone 18 Pro Max, not launched | Build and install exit 0. The owner has not said yet. First on a device: the climbable objects, the mended roofs, the lighter shade, loading, pause, settings, home, album and city map |
| 04:10, 1 January | `b9d047e` | The camera goes round corners with the cat, glides, and things between the eye and the cat open in even dots. Far cats have fewer layers of fur | Scenario `camera`, 4,356 seconds: no throw at a walk, 25 of over 10 m/s when a falling cat jumps again. Fails one line: on one roof a house hides the cat for 0.93 s. Not felt on a phone |
| 04:15, 1 January | `66b64c1` | The street is that of Nahlaot: dressed walls (shutters, cables, pipes, letter boxes, signs with the real names of the lanes), Sharizli Park, the first courts, parked cars. 834,000 triangles against 549,000, 1,662 bodies, 631 carry a cat | `solid`: 30 of 3,523 walks end where the cat cannot get away, 5 of 1,835 before. Simulator pictures by day and at 20:00. The same 29 of 36 recordings match. Frame time not measured |
| 04:58, 1 January | `b8f2819` | The opening is a doorway in the lane: the board on the door, the cat on its step and the free street lead in, and map, album and breakers hang beside it. They take the light and shadow of the hour | iPhone, Mac and Apple TV build, sixteen screen sizes with the real Swift, contrast in three lights, simulator pictures in both languages. VoiceOver not by ear, no device |
| 05:07, 1 January | `d938d24` | People wear coats, scarves and closed shoes from November 15 to March 15. The old flat cap is cloth and no helmet, the kippa lies on the hair | `check-people.py`, 50 checks, simulator pictures. 7.49 MB for both halves of the year, 6.61 before. Judged by eye only: how the coats look |
| 05:06, 1 January | `bcbb720` | Garden walls and gates close the courts, the doorway behind the climb is walled up, and the first step of the climb is a stone shelf on brackets | Scenario `courts`: 105 climbs, 96 walks over pillars, 5 gates, 1,122 ways between doors, nobody through a wall. The walls are chosen, not surveyed |
| 05:10, 1 January | `f50e815` | No walk ends where the cat cannot get away. It walks on along a bench, keeps its way on a sill and climbs into a fork without a leap in one picture | `solid`: 0 of 3,522 caught on every side. `bench` 18 of 18. `roofs` 55 of 56 walls, 28 of 28 houses. Still failing: `objects` (named faults), `camera` (three lines). The nose is over 5 cm inside something in 544 pictures: things 267, corners 132, benches 79, walls 63, trees 3 |
| 05:20, 1 January | `5c69e17` | What grows here in January: pots, tins and tubs at the doors, bougainvillea, a lemon tree, a bare vine, a real young palm. A parked car is climbed to its roof without a stop. 840,650 triangles, 1,755 bodies and 145 parts of cars | `green.py`, `court.py` and `cars.py --check`, scenarios `cars` and `courts`, simulator pictures. Failing: `solid`, 8 of 4,010 walks end in two gaps between pots and a wall, where only a jump leads out; `objects` and `camera` (named faults) |
| 05:22, 1 January | `c5fb276` | Five texts that no screen shows any more are gone | `texts.py`, `audit.py` and `contrast.py` pass. Mac and Apple TV builds of `5c69e17` succeed, nobody looked at them |
| 05:34, 1 January | `f3a4195` | The street is drawn in 172 smaller pieces, and the game keeps its own speed at every pause | Same triangles before and after. 0 to 0.3 ms less a picture on a Mac, no phone measured. The log was read from the simulator |
| 05:38, 1 January | `f3a4195` on the phone | Installed on the iPhone 18 Pro Max, not launched: everything since `07ab131` | Build and install exit 0, the street in the built app is the one of the commit. The owner has not said yet |
| 05:41, 1 January | `d4cf190` | No summer hem stretches into a spike when somebody waves: 92 cm before, 12 at the most now. Summer is held to the same limit as winter | `check-people.py`, 50 checks. Six people drawn before and after with a viewer of our own, not looked at in the game: it is winter there until March 15 |
| 05:47, 1 January | `e07c1e2` | A fence is nothing to the eye, it is never left behind a gate, it passes beneath what hangs, and a parked car opens up before the cat | Scenario `camera` passes for the first time. With it 14 of 16 scenarios pass; `solid` and `objects` fail as before. Not seen on a phone |
| 06:05, 1 January | The lamps, the commit after `e07c1e2` | After dark every lane is lit by its own lanterns and street lamps, with their shadows, and the light that went with the cat is gone. The Clal Center has its head and its mast | `lamps.py`, `mast.py` and `streets.py --check`, simulator build. Night pictures were taken on the lane before it was joined; the joined tree has not been looked at, because the simulator hung |
| 06:20, 1 January | `102ec76` | Between two things the cat comes to rest, out of a gap it hops, and on a wall it moves aside no faster than three metres a second | `solid` passes for the first time: 4,010 walks, none ends caught. Eight places at night and the start by day looked at in the simulator, street, lamps and mast together |
| 06:25, 1 January | `37b6754` | A found kitten goes after the cat on its own legs, round closed courts, over roofs and low walls, up where he went up, and finds its own way down from a height | Scenario `kitten`: 60 of 60 trips come home, in 8 of 8 whole visits all three do, the cat waits for it 16.9 s at most. It still fails on named small faults: a kitten moves too far in one picture, three times |
| 06:37, 1 January | `93ecf2c` | The eye finds its way back to the cat and never rises into the sky. Across a narrow gap the cat stands on its front and hind paws, and a hop turns beside a wall and not through it | 13 of 17 scenarios pass. Failing: `camera` (nearest 0.44 m, limit 0.45), `objects` (nose 10 cm inside something at one place), `kitten` (above), `courts` (a pot on the doorstep of the opening, gone with the next street). In hours of play by lot the eye stands behind the cat anew once in 2,500 s at most |
| 06:45, 1 January | `1796bb8` | On the first start after an install nothing is missing when the shutter opens. The cat of the opening sits on its step and no longer hangs over a pot | Filmed in the simulator with programs this Mac had never seen: the first picture of the opening and of the lanes is whole. Not seen on a phone |
| 06:50, 1 January | `93dad9b` | The street is made again: doors of old wood with two leaves, hinges and a letter slot, lanterns with an iron cap and arm, and the cabinet no longer hangs behind the album. Stone beside a lantern no longer burns out to white. At night the lights of the town glow low in the sky, and about two hundred stars are left | Every tool ends without a fault, its `--check` too. 14 of 17 scenarios, `courts` among them again. Opening and twelve places looked at in the simulator at 10:30 and 21:30. 843,269 triangles. Not seen on a phone |
| 06:50, 1 January | `93dad9b` on the phone | Installed on the iPhone 18 Pro Max, not launched. 85 MB | Build and install exit 0, the street in the built app is the one of this commit. The same build lying on its side was looked at in the simulator: opening, pause and settings are whole |
| 07:15, 1 January | The two commits after `93dad9b` | Shirts, trousers, socks and sheets on the lines instead of striped towels, and on iron arms under three upper windows | Scenario `loose`: each of the 25 pieces hangs free of its neighbour and over the ground. Seen from five places in the simulator |
| 07:15, 1 January | The same | The finest screens are drawn with 85 % of their dots along each side. The speed log counts late pictures and the work of the processor | The same picture with all, 85 % and 70 % of the dots side by side, dot for dot: no difference at a normal distance. No gap at the edges. iOS simulator, macOS and tvOS build. What it brings on a phone is not known yet |
| 07:30, 1 January | The four commits after `82fb0d5` | A kitten finds its own way down from any roof, tiled ones too. A cat that swings round a wall in the middle of a hop swings back at three metres a second instead of all at once | Scenario `kitten` passes without a fault for the first time: 60 of 60 trips, 999 of 1,000 kittens set down alone. `courtyard`, `home`, `guide`, `bench`, `tree`, `keys`, `cape`, `loose`, `courts`, `cars` pass, `roofs` 55 of 56 walls. The 36 recordings are the same as before the change |
| 07:30, 1 January | The same | The next visit knows which secrets were found, and the voice no longer leads to them again. They were kept in the save all along, but not handed on | `native-regressions.py` holds the two lines. Not played over two visits |
| 07:30, 1 January | The same | The paint and glass of the parked cars mirror sky, houses and road | Five places in the simulator before and after. What it costs is not measured |
| 07:45, 1 January | The commits after `7aa75f8` | Every drawn top is a body now: 11 pots on a slope, planks on legs, a table, beds of earth. 19 of 1,899 tops lay on nothing, now none, and `solids.py` ends with an error if there is one | `solids.py --check`, scenarios `objects`, `solid`, `bench`, `courtyard`, `roofs`, `tree`, `courts`, `cars`, `loose`, `camera`, `guide`, `home`. `objects` and `kitten` fail by one place each, see above |

### The owner's decisions of this day

- The whole menu mock is approved: play screen, arrow, kitten home, pause with a sun to drag, opening, album, settings.
- Free roaming in Nahlaot is to be the perfect example, true to the real neighborhood in every respect. Every object can be jumped on and walked on as in life.
- A player finds a few minutes of play and always knows what to do next.
- Commits stay local. Installs come at finished steps, without launching the game.
- Later and still open: the cat's name, and leaving the retired courses out of the app.
- 1 January, 00:20: the look of the menus is left to the studio. Chosen: every button is a real thing from a Jerusalem street (doorway, painted shutter, enamel plates, electricity box, tile wall).

### Added from outside

The title letters are Frank Ruhl Libre, [SIL Open Font License 1.1](https://github.com/fontef/frankruhllibre), in `ios/Data/Fonts` with its license. The letters on plates and iron are Rubik, [SIL Open Font License 1.1](https://github.com/googlefonts/rubik), there too. No package was added.

## Code map

| Responsibility | Primary source |
|---|---|
| Loading, scene transitions, listener and ambient playback | [Game](../ios/JerusalemCat/App/Game.swift), [Feel](../ios/JerusalemCat/Services/Feel.swift) |
| Thumb coordinates, world direction, prop snapshot, NPC interaction | [Roaming](../ios/JerusalemCat/App/Roaming.swift), [Life](../ios/JerusalemCat/World/Life.swift) |
| Surface selection, collision, moving props | [Place](../ios/JerusalemCat/World/Place.swift), [Loose](../ios/JerusalemCat/Gameplay/Loose.swift) |
| Movement, landing, posture and camera | [Walker](../ios/JerusalemCat/Gameplay/Walker.swift), [CatPose](../ios/JerusalemCat/Gameplay/CatPose.swift), [FollowCamera](../ios/JerusalemCat/Gameplay/FollowCamera.swift) |
| Facade layout, material batches and kitten activity | [CourtyardLedges](../ios/JerusalemCat/World/CourtyardLedges.swift), [LedgeModels](../ios/JerusalemCat/Rendering/LedgeModels.swift), [Courtyard](../ios/JerusalemCat/Gameplay/Courtyard.swift) |
| Static checks, movement harness, Mac entry point | [Python](../ios/tools/native-regressions.py), [Swift](../ios/tools/linux/main.swift), [verification](../ios/tools/verify-native.sh) |

## Milestone ledger

Use `git log --format='%h %s%n%b' -- ios docs AGENTS.md TASKS.md` for the complete record including claims. The rows below summarize verified commit messages and context, not authorship of every underlying line.

| Source | Agent | Change |
|---|---|---|
| Through abcda50 | Claude began native work per owner, Pixel (Muse by Meta) recorded the handoff | Historic scene, physics and project notes. See dated snapshot for scope and limitations. |
| 9e3052b, f48b2ef, 4bb2ddb | ChatGPT (OpenAI) | Lighting, cloth, scene lifetime, touch, tree descent, scoring and camera |
| 2ce5d6b, 260064a | ChatGPT (OpenAI) | HUD syntax, street cat branch, observation declarations |
| 35ea2d4, d2df9d0 | ChatGPT (OpenAI) | Courtyard kitten and return, design review and research |
| fd1ac64, cee2b0a | ChatGPT (OpenAI) | Roaming-only entry, props, initial mount, UI and legacy web separation |
| daeef59, 1721b76, ad24aaf | ChatGPT (OpenAI) | Mount probes, listener timing, alignment along wall-backed benches |
| 166b123 | ChatGPT (OpenAI) | Compact contact, four support samples, held input, prop loss, tree hold, fast falls |
| 50c6534, 849b7dc | ChatGPT (OpenAI) | Eight visible surfaces, reverse traversal, camera framing, real roof edge, plinth contact and tests |
| 946d15e to 6750c26 | Claude (Opus 5.6) | Real bench and well heights, washing lines, sitting and stopping, paw tiles on the way up, wall arms, simulator pictures, the new flow of screens. See the running log above |

Older stopping points and checks: [history](HISTORY.md).
