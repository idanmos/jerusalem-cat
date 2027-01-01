# Tasks: the native game

> **Start with [CONTINUE](docs/CONTINUE.md)**: what the game is now, how to build, look and test, what fails, and where unfinished work is kept. [AGENTS](AGENTS.md) has the rules. This file is the only task list.

> Free exploration of Nahlaot is the only thing a player does ([why](docs/ROAMING.md)). The numbered courses are retired: keep their data, recordings, save keys and tests, and never bring back a course menu. Proposals need the owner's yes ([research and 60 checks](docs/GAME_DIRECTION.md)).

**Working now:** Codex, 2027-01-01 22:22 UTC. Recover the native branch, reconcile Nahlaot and verify traversal in an isolated checkout.

What was made until then, with every source: [history](docs/HISTORY.md#the-night-of-31-december-2026-to-1-january-2027-claude-opus-56).

> Codex preview, January 2. Manual orbit and opt-in vibration, legacy save decoding and safer kitten trail. Simulator and unsigned iOS Debug builds passed. Camera stress checks and refreshed street pending. Optional race tab authorized.

## The plan that the owner approved on 31 December

| Step | Who | State |
|---|---|---|
| 1. A solid body: nothing goes through things, every step works | agent | Done but for item 3 below |
| 2. The first minute: nothing hides the cat | agent | Done |
| 3. The kitten comes home with the cat | agent | Done in tests: 60 of 60 trips. Not seen by the owner yet |
| 4. Ten minutes of play on the owner's phone | **owner** | Open. Install 16 (`ea7109b`, the game of `ccd7c8d`) is on the iPhone 18 Pro Max since 08:21, 1 January |
| 5. Five new players without any help, four of them bring a kitten home | **owner** | Open |
| 6. Retired courses out of the app, short documents | agent | Done: 467 MB before, about 85 MB now |
| 7. The Mahane Yehuda market on foot | agent | **Only after 4 and 5** |
| 8. The store: the cat's name, price, pictures | **owner**, an agent helps | Open |

Not now: Android, Apple TV, more neighborhoods, new animals. Wished for on the way and in: the whole new menu, a street true to Nahlaot, every object to jump on and walk on, something to do for a few minutes.

## Next, in this order

1. [ ] **Take in the finished lanes.** Twelve commits are joined and tested in git as `refs/lanes/next`; the four commands are in [CONTINUE](docs/CONTINUE.md#work-that-is-not-in-the-game-yet). What each lane holds: [docs/lanes](docs/lanes). *Done when* the street is made again with `ios/tools/street.sh`, `ios/tools/scenarios.sh` says what the page promises, and the place was looked at with `ios/tools/look.sh`. The houses wear the stone of their photographs then, but for six of them nobody knows it: ask the owner what 47, 48, 50, 51, 54 and 57 are made of ([stone page](docs/lanes/stone.md)).
2. [ ] **60 pictures a second in motion.** Measured on the owner's iPhone 18 Pro Max with installs 12 and 13: 57 to 59 at rest, 46 to 53 in motion, the slowest picture 33 to 42 ms, never warm. Since install 14 the game draws 85 % of the dots along each side and writes down late pictures and the work of the processor. After the owner has played install 16, read the log: `sh ios/tools/pace.sh <device> com.idanmoshe.jerusalemcat`. If the number rises, the graphics chip was the limit (**a hypothesis until then**): let `Machine.sharp` follow the pace of the last visit, for older phones. **First thing to try:** RealityKit draws motion blur on an iPhone unless it is told not to, and nothing in the game turns it off. In `Game.start`, before anything is added: `content.renderingEffects.motionBlur = .disabled`, the same for `.cameraGrain` and `.depthOfField`. It fits 59 pictures at rest against 49 in motion, which is a guess until the phone tells. Movement will look sharper, so ask the owner how it feels. Then what each part costs, and the next three steps: [camera page](docs/lanes/camera.md). The log itself never goes into the repository.
3. [ ] **Every object, the last faults.** In the game today: the nose is 10 cm inside something at (32.564, -0.227, 11.133), the last wall of 56 is house 51 wall 4 at (-9.93, 9.34), and what hangs higher than 3.2 m is no body. All three are mended in the lane `objects`, not joined yet. Left after that: 34 of 4,099 walks tremble between two things, the tail of a sitting cat in a thing, paws that sink where two layers of tiles lie over each other: [objects page](docs/lanes/objects.md).
4. [ ] **The camera's last places.** In the game today three spots hide the cat for 0.8 to 1.5 s, and the eye once came as near as 0.44 m. Mended in the lane `camera`, not joined yet: [camera page](docs/lanes/camera.md). The limit of 0.4 % hidden time is met by luck: played three times as long it is 0.45 %. In 1 of 8 runs, among people, the cat was hidden for 2.3 s at (-4.5, -20.1), with the eye at (-3.35, 1.51, -18.26).
   - [ ] In 2 of 8 runs of the scenario `kitten` a kitten stands inside the cat for 3 to 43 pictures, once as it comes home at (8.34, 11.12), once on a thing 0.48 m high at (-4.61, -31.51). Give the scenario a fixed seed so that a run can be repeated: people, cats and kittens take `.random` from the system.
5. [ ] **Something new in the quiet minutes.** A newcomer with the arrow has found everything after about seven minutes. Proposal: the wish then leads on to neighbours and street cats that the cat has not met. About 12 lines, no new text or save field, **needs the owner's yes**: [kitten page](docs/lanes/kitten.md).
6. [ ] **Look at what only tests have seen.** The new ways down of a kitten (backwards from tiles, out between pots), the furnished roofs at night (one was seen), found secrets over two visits, the mirrors on parked cars at dusk, one thumb and tilt, a real controller, VoiceOver by ear.
7. [ ] **Still unlike the real Nahlaot**, most seen first. Sources: [realism](docs/realism.md#nahlaot-against-the-real-one).
   - [ ] Nothing is written on the walls but street names and numbers: no notices, charity boxes, blue boards of the city, paint. **The wording needs the owner's yes.**
   - [ ] Parked cars from two metres: wheels with corners, flat lamps, few models, no seats.
   - [ ] Doors and shutters are mostly one turquoise and one green. Real ones are also white, grey, brown and bare iron.
   - [ ] No balcony, closed porch, outside stair or awning (begun: [street page](docs/lanes/street.md)). One stone everywhere (done, not joined: [stone page](docs/lanes/stone.md)). Too little along the walls, flat crowns of trees (begun: [green page](docs/lanes/green.md)).
   - [ ] People: skirts have no inner side.
8. [ ] **Run all of `verify-native.sh`.** Its parts were run one by one on 1 January ([what passed](docs/CONTINUE.md#what-passes-and-what-does-not)), the whole script was not. Seven of the 36 recordings do not match, the same seven as at `3ebadb7`: course 3 with tilt, courses 9 and 10 in all three ways. Find out why before anybody calls it green.
9. [ ] **Mac and Apple TV.** Both were built several times on 1 January and nobody looked at them. Build them again after every joined lane.
10. [ ] The market of Mahane Yehuda on foot, **after steps 4 and 5 of the plan**: [how the two places join](docs/free-roaming.md#the-mahane-yehuda-market). Reuse the systems, no course selector.

## Waiting for the owner

- [ ] Play install 16 for ten minutes, then say what feels wrong. Said so far on the phone: the first install works great (31 December, 21:09). The faults reported after that (sitting in the air, lamp, jug, gap in the wall, heater, chair, the arrow) are mended, and the owner has not confirmed it. Nothing since 05:38 on 1 January has a word yet.
- [ ] Yes or no: the quiet minutes (item 5), the wording of notices on the walls (item 7).
- [ ] The cat's name. The owner called it Tai Lung (טאי לונג) on 31 December. It is also the name of a character in the film Kung Fu Panda, so it may be a rights problem at release. It stands in one place (`Name` in `App/Style.swift`, and its Hebrew in the catalog). Nothing of the film's look comes in.
- [ ] Five new players.

## Open before the App Store

- [ ] Pictures, price and texts: [store pictures](docs/store-pictures.md), [the store](docs/native-plan.md#the-store). The pictures have to be taken again: the street and all menus changed.
- [ ] Signing, accounts and payments are the owner's alone. The signing team in the project file is never committed.

## Waiting for a device

Nobody has seen these on a device. They pass the tests, and were looked at in the simulator where that is possible.

- [ ] Loading time. It was 8 seconds on 30 December. The new time is in the copied numbers (touch the speed line at the top of the screen, when it is switched on).
- [ ] The first start after an install: nothing may be missing when the shutter opens (`Game.makePrograms`).
- [ ] The opening, home, album, settings and city map in both languages, upright and on its side.
- [ ] Landscape: turning the phone during play, both ways, with a thumb on the stick and with tilt.
- [ ] iPad: reach of the thumbs, size of the words, a small window, the frame rate at its larger picture.
- [ ] Mac: the keys (no beep), the mouse, the wheel on the map, resizing, full screen, the icon.
- [ ] Apple TV: whether a thumb on the remote steers and presses well, whether Back pauses, the frame rate.
- [ ] Keyboard and controller. **No real controller was ever tried: the owner has none.**
- [ ] Sound and haptics, a visit with the sound off, a save of an older version.
- [ ] iPhone 16: the frame rate. Then see whether 120 on Pro models is worth it.
- [ ] One line of the owner's console to watch: "EnvironmentResource with no skybox texture is no longer supported" (`Sky.swift`). It was never seen in the simulator, and the log showed no crash.

## Android (branch `claude/android`)

**Working now:** nobody, since 31 December, 12:20. Not before the owner says so. Exact state: [HANDOFF-ANDROID.md](https://github.com/idanmos/jerusalem-cat/blob/claude/android/HANDOFF-ANDROID.md). Its steps as they were recorded here: [history](docs/HISTORY.md#android-as-recorded-here).

## Known, and left as it is

- In 3 of 36 runs the rules of the old courses move the cat a whole metre in one step beside the last house (`stop` in `Runner.collide`). The browser has it too. The rule stays the same, and the drawing smooths it (`CourseCat.ease`).
- `tools/record.js` holds the rules of collecting as a hand-made copy (`tally`), because in the browser they are mixed into the drawing.
- When the free roaming's cat runs, its paws still slide a little on the ground (0.15 m a second at 1.8 m a second).
- Beneath a parked car the cat cannot go: its back is 26 cm high by the rules, the floors are at 18.5 to 20 cm.
- A kitten set down alone on the ledge at (-17.24, 8.38, 11.88) stays there. Of 1,000 places it is the only one.
- The ball pitch of the park has one way out on foot, its south-west gate.
