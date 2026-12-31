# Jerusalem Cat | Current handoff

Updated 31 December 2026, evening, by Claude (Opus 5.6). Branch `claude/native-ios-game`. Last source described here: the commit that leaves the retired courses out of the app, **local on one Mac and not pushed**: the server still ends at `3ebadb7`. This file is the current snapshot. [TASKS](../TASKS.md) owns all open work and the single live claim.

## Start here without a chat transcript

1. Read [agent rules](../AGENTS.md), then the **Working now** line and **Next, in this order** in [TASKS](../TASKS.md). Check the actual branch and local changes before claiming. Do not erase local changes. Do not publish native work to main or edit Android.
2. Read the [current direction, movement research, UI, device protocol](ROAMING.md) and the [original studio review and 60 checks](GAME_DIRECTION.md). Free exploration supersedes older numbered-course plans. Keep the archived research available for comparison.
3. Check [build instructions](../ios/README.md), [architecture](architecture.md), [asset regeneration](binary-regen.md), [street physics](realism.md), [population](living-things.md) and [neighborhood history](free-roaming.md) as needed. The [Muse snapshot](HANDOFF-2026-12-31.md) records earlier state only.
4. Claim in TASKS according to AGENTS. At each stopping point update the current snapshot, milestone ledger and queue, preserve decisions and evidence in Markdown, commit, push and verify. Leave the active owner as nobody when finished. Read-only reviewers should report gaps without claiming completed changes.

## What the owner wants

A native, single-player exploration game seen from a cat's height. Climbing, jumping and remaining fully supported are central. A recognizable Jerusalem courtyard should reward curiosity from street to roof and back. Keep the screen quiet, the controls readable and the world navigable without mandatory checkpoints. Finish Nahlaot first. Reuse proven mechanics across distinct locations later. The title and sunset cat icon in ROAMING are proposals only.

## Where work stopped

**Work is in progress.** The solid body, the way up and the first form of a new menu are in. Lanes work side by side on what is left, each in a temporary clone on the same Mac. Only what is committed on this branch counts.

| Lane | What it does | Files it owns |
|---|---|---|
| Walls | Close the gap in the roof walls, take out flat sheets and the badly built chair | `Data/Places/roaming.mesh`, new `tools/mend.py` |
| Models | A real chair, round props, real detail for the steps of the climb | `tools/loose.py`, `loose.things`, `LedgeModels` |
| Objects | Jump on, walk along and leave every object, roofs too | `solids.py`, `Nahlaot.json`, `Place`, `CourtyardLedges`, `Walker`, `Loose`, `RoofFloor`, `CatPose`, `tools/linux` |
| Kitten | The whole trip up and home, and what to do next | `Life`, `OtherCat`, `Courtyard`, `Antics`, `World/Album.swift` |
| Camera | Comfort, people in front of the lens, frames a second | `FollowCamera`, `Surfaces.metal`, how people are drawn |
| Menu, three lanes | Play and settings; opening, pause and daylight; kitten home, album and map | `Features`, `TouchPad`, `Style`, `Rendering/World.swift`, `Look`, `Sky` |
| Stone and ground | Block sizes, asphalt lanes, courts of small stones, the real tower behind the houses, glass | parts of `Surfaces.metal`, `ground_map.png` |
| Street | Dressed frames, bars, shutters, cables, pipes, letter boxes, number plates, street signs with their real names | new `tools/dress.py` |
| Park | Sharizli Park north of the start, which was an empty paved area | new `tools/park.py` |

The last three come from a comparison with photographs of these very lanes and with OpenStreetMap: the cat starts on Einayim LaMishpat street, and the open space north of it is Sharizli Park. The meshes are changed by tools that run in this order: `mend.py`, `cut.py`, `dress.py`, `park.py`, `solids.py`.

What fails or was not run at `6750c26`, so nobody takes it for green:

- `verify-native.sh` has not been run since `3ebadb7`. There it already ended with exit 1: 29 of 36 recordings matched (course 3 tilt, and courses 9 and 10 in all three ways, did not), and the scenarios `keys` and `bench` failed.
- The 36 recordings were replayed alone with the source of `3ebadb7` and of `6750c26`: the same result to the last digit, with the same seven that do not match. So this day's work did not touch the runs.
- `keys` still sends an old input. `bench` still counts posts that only stop the cat as places to stand on. Both belong to the lane Objects.
- The scenarios `objects`, `kitten` and `camera` are empty and fail on purpose until their lanes fill them.
- 48 to 56 pictures a second on an iPhone 18 Pro Max, the slowest 31 to 38 ms, read from the counter on the owner's phone. The cause has not been measured.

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

### The owner's decisions of this day

- The whole menu mock is approved: play screen, arrow, kitten home, pause with a sun to drag, opening, album, settings.
- Free roaming in Nahlaot is to be the perfect example, true to the real neighborhood in every respect. Every object can be jumped on and walked on as in life.
- A player finds a few minutes of play and always knows what to do next.
- Commits stay local. Installs come at finished steps, without launching the game.
- Later and still open: the cat's name, and leaving the retired courses out of the app.
- 1 January, 00:20: the look of the menus is left to the studio. Chosen: every button is a real thing from a Jerusalem street (doorway, painted shutter, enamel plates, electricity box, tile wall).

### Added from outside

The title letters are Frank Ruhl Libre, [SIL Open Font License 1.1](https://github.com/fontef/frankruhllibre), in `ios/Data/Fonts` with its license. No package was added.

## Earlier stopping point, 31 December 18:38 (ChatGPT)

A first two-way ascent has been implemented on the kitten house. The owner previously reported failed and partial bench mounts on an iPhone. The exact tested SHA is unknown. No newer device pass has been recorded. Do not mark this resolved until an actual build demonstrates controlled approaches, full contact, sustained rest, camera clearance, renewed movement, descent and return. Old wall climb is deliberately retained. The new layout is fictional gameplay dressing on a mapped wall. No city-wide coverage is implied.

First verification in a clean checkout on a Mac with Xcode and the Metal tools:

```sh
git status --short --branch
git log -5 --oneline
sh ios/tools/verify-native.sh
```

Look at individual results, including diagnostic sweeps that can print misses yet exit zero. Then test on iPhone using the [courtyard walkthrough](ROAMING.md#courtyard-ascent-and-evidence-31-december-2026). For bench reports record which mesh, approach angle, stick, jump timing and build. Preserve public summaries only. Record the result under the corresponding TASKS item.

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

## Verification at the handoff of 3ebadb7 (historical)

- Passed here: 16 Python contract and numerical tests including 364 bench projection cases and 1,616 facade trajectory samples, source audit (69 Swift files, 161 bilingual texts), fixture structure check (36 recordings, 217,616 steps), shell syntax and delimiter checks.
- Pending: compiler, Xcode build, actual Swift simulation including 20/30/60/120 Hz courtyard exercise, Metal and rendering, iPhone touch, performance, thermal load and audio. Fixture structure is not replay parity. The container had no Swift compiler or Xcode.
- For every future entry include agent, scope, base and delivered source, test commands, observed outcome, unverified cases, rollback boundary and a link to the next live task. To isolate this prototype compare with 166b123 in a separate checkout. Never reset another agent's working copy.
