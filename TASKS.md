# Tasks: the native game

> **Current direction for all agents** - Read [Roaming, movement and interface](docs/ROAMING.md) before changing anything. Free exploration is the only player-facing activity. Historical course instructions are superseded. Keep saved records, reusable mechanics and tests. Follow [TASKS.md](TASKS.md) for the active queue.

> **Required reading for every agent before planning, editing or reviewing:** [Jerusalem Cat - game direction, research, courtyard playtest and 60 review checks](docs/GAME_DIRECTION.md). Proposals require approval. AGENTS governs the branch and TASKS remains the only work queue.

**Working now:** Claude (Opus 5.6), since 1 January, 03:50: the lanes of the [current handoff](docs/CONTINUE.md) are joined one after another: camera, street, kitten, opening, lamps, plants, clothes, then all checks. Local on one Mac, not pushed.

This is the only task list. The first open item under **Next** is the next step. Updated with every pushed step. What was done until 31 December, how it was tested, and the plan of the retired courses: [history](docs/HISTORY.md).

## Android (branch `claude/android`)

**Working now:** nobody. Stopped by Idan Dec 31, 12:20; he continues with another agent. Exact state - done, not done, in progress, known bugs, CI/APK, tests, what waits for Idan - is in [HANDOFF-ANDROID.md](https://github.com/idanmos/jerusalem-cat/blob/claude/android/HANDOFF-ANDROID.md). Head before the handoff commit: 6c41759, CI run #25 green, jerusalem-cat.apk 169 MB in that run, nothing tested on the Xiaomi 15C. All of it is in `android/` ([README](https://github.com/idanmos/jerusalem-cat/blob/claude/android/android/README.md)).

Its steps as they were recorded here: [history](docs/HISTORY.md#android-as-recorded-here).

## Now: a street that feels real - Claude (Opus 5.6), since 31 December 2026

What changed when, and what the owner said, is in the [running log](docs/CONTINUE.md#running-log-31-december-claude-opus-56). Here are the sources and what is open.

- [x] Benches, the old well and stopping on a raised top (`946d15e`, `94bc8bd`). The owner on the phone, `2f0bd5e`: it works. The sitting that was fixed after that is not confirmed yet.
- [x] Washing on lines (`2f0bd5e`). Washing across the courts of Nahlaot: [ESRA magazine](https://magazine.esra.org.il/esramagazine/look-into-it/latest-esramagazine/entry/nachlaot-magnetic-magical-neighborhoods-of-yesteryear-jerusalem.html), [Jerusalem Insiders Guide](https://jerusalem-insiders-guide.com/nahlaot.html).
- [x] A paw tile on every step (`49f563c`). Glazed ceramic street signs are real here: [Jerusalem Design](https://jerudesign.org/book/muslim-design-identities/chapter-g-ceramic-tiles/4-ceramic-street-signs/). A paw on one is the game's own idea.
- [x] Lamp and jug on wall arms (`4eba088`). **Not known:** which fixture really carries the lamps in these lanes. No source found.
- [x] The flow of the new menu in a first plain form (`6750c26`), as the approved mock has it.
- [x] The play screen: a paw for a pause, the meow above the jump, numbers that come for three seconds and leave, a ring where one touches and two when the cat calls, a halo on the jump when something is in reach. The places of the thumbs live in one file (`Gameplay/Thumbs.swift`), checked on sixteen screens by the scenario `layout`.
- [x] The settings: one thumb, two thumbs or tilt, tried at once on a strip of pavement, three sizes, left-handed, quiet screen, paw marks, camera, numbers for tests. **Not tried on a phone:** one thumb and tilt.
- [x] The gap in the roof walls and the flat sheets (`df43a63`, `ios/tools/mend.py`).
- [x] The chair, the loose things and the steps of the climb are real things (`tools/loose.py`, `tools/steps.py`, held by `tools/check-models.py`). The white chair is one moulded piece of 55 x 53 x 81 cm, the jug is 30.5 cm and not 46, the steps are dressed stone on carved consoles, tin canopies on iron frames and an air conditioner in its frame. A thing that is pushed over falls the way it was pushed and lies on the ground, and a swinging cord stays on its arm. Sources: chair [Grosfillex Miami, 53 x 57 x 81 cm](https://www.webstaurantstore.com/grosfillex-us282304-us023004-miami-white-lowback-stacking-resin-armchair/383US282304PK.html), sold in Israel as [this kind](https://www.homecenter.co.il/products/1213001059); jug [West Bank water pitcher, 30.5 x 17 cm](https://collection.internationalfolkart.org/objects/25985/water-pitcher); air conditioner [Tadiran, 83 x 54 x 32.5 cm](https://e-catalog.co.uk/TADIRAN-TAD-AL-12SDIFA.htm); [stone consoles of Jerusalem](https://jerudesign.org/book/christian/chapter-f-structural-decorative-stone-design/5-bracket-supports). **Judged, not measured:** flower pot, crate, lamp, the canopy's sheet and frame, and the drum (the common 200 litre size, no source link).
- [x] Walls, ground, glass and towers as in the real Nahlaot. Walls: courses of 28 cm (43 before), mud on the lowest 70 cm. Ground: grey patched asphalt in the lanes, small uneven stones in the courts, flags in Rabbi Aryeh, pavers in the park (`tools/streets.py` paints `ground_map.png`, run it after `pack.py`). Glass mirrors the sky, and the 417 windows are lit one by one, with curtains (`tools/panes.py`, run it last, after every tool that adds glass). The Clal Center is pale with 13 dark bands of windows, the two Etz Chaim towers have glass balconies at the corners. **Not known:** real width of the lanes (3.4 m is an estimate), where the real patches and iron covers lie, which other lanes are asphalt, exact stone sizes. Sources, looked at and nothing traced: stone courses [1](https://commons.wikimedia.org/wiki/File:Israeli_House_(17250887152).jpg); lanes and courts [1](https://commons.wikimedia.org/wiki/File:PikiWiki_Israel_13159_Mazkeret_Moshe_Jerusalem.jpg), [2](https://commons.wikimedia.org/wiki/File:130675_jerusalem-nahlaot_PikiWiki_Israel.jpg), [3](https://commons.wikimedia.org/wiki/File:130677_jerusalem-nahlaot_PikiWiki_Israel.jpg), [4](https://commons.wikimedia.org/wiki/File:Jerusalem_Nahlaot_P1060230.JPG), [5](https://commons.wikimedia.org/wiki/File:Jerusalem_Nahlaot_pergola_P1060263.JPG), [6](https://commons.wikimedia.org/wiki/File:Jerusalem_Nahlaot_pergola_P1060264.JPG); windows [1](https://commons.wikimedia.org/wiki/File:Windows_in_Nachlaot.JPG); Clal Center [1](https://commons.wikimedia.org/wiki/File:Mercaz_Clal_exterior2.jpg), [2](https://commons.wikimedia.org/wiki/File:Klal22.jpg); [Etz Chaim towers](https://ashtrom.co.il/en/projects/tree-of-life).
- [x] The light of the real hour: pale stone in the sun, cool shade, gold only before sunset, a blue sky with clouds all round. The sun loses its blue by the air before it (Kasten and Young, 1989). Before, our wall had a colour strength of 0.54, nine daylight photographs of the place give 0.10 to 0.42.
- [x] Open shade and asphalt by a [photograph of a lane here](https://commons.wikimedia.org/wiki/File:Jerusalem_Nahlaot_pergola_P1060264.JPG), held by `tools/light.py`: in the sun a street is about 4 times as light as in open shade, and the asphalt has the warm tone of its dust.
- [x] The street itself is that of Nahlaot. **Sharizli Park** (`tools/park.py`) lies where the map has it: pitch, playground, old trees, benches, pergola, cistern; edge and pitch from [OpenStreetMap](https://www.openstreetmap.org/), looks from [1](https://commons.wikimedia.org/wiki/File:Mazkeret_Moshe_P2080022.JPG), [2](https://commons.wikimedia.org/wiki/File:Mazkeret_Moshe_P2080023.JPG), [3](https://commons.wikimedia.org/wiki/File:Jerusalem_Nahlaot_pergola_P1060263.JPG), [4](https://commons.wikimedia.org/wiki/File:Jerusalem_Nahlaot_pergola_P1060264.JPG). **Courts** (`tools/court.py`) are closed by garden walls and gates: [1](https://commons.wikimedia.org/wiki/File:123389_jerusalem_nachlaot_neighborhood_PikiWiki_Israel.jpg), [2](https://commons.wikimedia.org/wiki/File:123413_jerusalem_nachlaot_neighborhood_PikiWiki_Israel.jpg), [3](https://commons.wikimedia.org/wiki/File:Jerusalem_Nahlaot_blue_door_P1060250.JPG). **Walls** (`tools/dress.py`): shutters, bars, pipes, cables, meters, letter boxes, house numbers, and the real street names in Hebrew, Arabic and English, redrawn from [1](https://commons.wikimedia.org/wiki/File:Jerusalem_Nahlaot_street_sign_P1060252.JPG) and P1060258, P1060302 and P2080019 on Wikimedia Commons; the emblem of the city is left out. **Parked cars** (`tools/cars.py`), one row close to the wall, as on 14 December 2025 in [Tavor](https://api.panoramax.xyz/#focus=pic&pic=37aa0a06-ba3e-428d-9d60-f119aaa62b01) and [Shomron](https://api.panoramax.xyz/#focus=pic&pic=0caacd94-ad24-4857-959f-d8906fa80c39), shapes of no maker. **Judged, not measured:** where a garden wall stands, what the playground has, where the park's gates are. Each tool names its sources beside each part and changes nothing when it runs twice. Order: `mend`, `dress`, `park`, `court`, `cars`, `solids --mesh`, `panes`, `steps`.
- [ ] Lamps at night: light on the walls and the ground around them, and a cat that is not darker than the ground it sits on.
- [ ] The mast on the Clal Center: a thin pole, top at y 61, near x 75 to 90, z -175.
- [x] The parts of the look: tin plates in six colours with one meaning each, a word in two languages, a breaker, a shutter. Play and settings wear them.
- [x] The look of the menus: the owner left the choice to the studio on 1 January. Every button is a real thing from a Jerusalem street: loading and the pause are a painted iron shutter as in the Mahane Yehuda market, the play buttons enamel plates, the settings an electricity box, the album a wall of tiles, home and the city map wear the same plates.
- [x] From a touch to the hands of the cat, medians on a Mac: a move of the stick 0.023 to 0.008 ms, a jump 0.077 to 0.015 ms. Not measured on a phone.
- [ ] The opening: a doorway in the lane with the live cat before it. It still wears the first plain form.
- [ ] Texts that no screen shows any more (`python3 ios/tools/texts.py`), once the opening and the kitten are in.
- [x] Every object, first round: every drawn piece is a body with a flat, sloping or round top (`tools/solids.py --mesh`), 418 of 908 carry a cat, and the cat gets on and off 196 of the 197 in its reach. The leap of 1.8 m is the top of what pet-care sites give for a grown cat from standing, [1.5 to 1.8 m](https://strangeanimals.info/pets/cats/how-high-can-cats-jump), five to six times its height; no study was found, so it is not known better.
- [ ] Every object, second round: the four that the scenario `objects` names, `bench` 11 of 12, under a bench and under a parked car, the tail in the shoulder of a tank, a paw over a narrow edge.
- [x] The things on the roofs are whole, second round of `mend.py`. Solar collectors here [look south](https://www.energy.gov/node/1265711), dishes to [4 degrees west](https://satbeams.com/satellites/2368-amos-3), bearing 237 by our own sum.
- [ ] The kitten's whole trip in a test, and always something to do next.
- [ ] A camera that never jumps close, and a steady frame rate. Measure on a phone.
- [x] The scenario `keys` passes again.
- [ ] Repair the scenario `bench`, then run all of `verify-native.sh`.
- [ ] Settings over the opening: listen with VoiceOver whether the buttons beneath are read. A candidate is `.isModal` on the sheet.
- [x] The retired courses are left out of the app and stay in the project (`ios/Retired.xcconfig`): 467 MB before, 72 MB after, in the simulator. The files in the two apps differ only by the courses. The opening, play and the city map look and report the same. Not on a device yet.
- [x] The rows of the settings are reached with keys and a game controller: a step goes to the next row, the button of the jump turns it to its next value. Seen in the simulator with `CATKEYS`, not with a real controller.

## Next, in this order

The owner retired courses. The native game now presents Nahlaot exploration. The numbered plan below is historical and must not re-enable routes. Keep original save IDs, assets and regression fixtures.

1. [ ] Build source 849b7dc or its documented successor. On Mac run `sh ios/tools/verify-native.sh`, then on iPhone walk across each bench, try crate, chair, tank and sill from all sides. Check head and feet against geometry, falls and input recovery. Test previous saves, muted play, controller and both languages.
2. [ ] Review the street-level prop pack in sunlight and shade. Check material response, contact, draw calls and memory against the previous build. Complete the courtyard return on a device before expanding.
3. [ ] Validate the first [two-way ascent](docs/ROAMING.md#courtyard-ascent-and-evidence-31-december-2026) without climbing the wall. Check the first bench, all eight surfaces, parapet, kitten and walk home, including the kitten following on descent. Record any failure by index, input, camera and build. Keep wall climbing until this and an alternative path are confirmed.
4. [ ] Audit untagged street objects and tree forks against the packed mesh. Author real support and collision bounds, grip and safe exits. Address paws, body and camera at each contact. Do not add invisible floors to guess at decorations.
5. [ ] Recheck audio startup and re-entry on iPhone. Separate listener failures from ray tracer, geometry, lighting and shader warnings. Measure sustained frame cost under the same conditions as 166b123.
6. [ ] Only after the owner confirms the Nahlaot quality gate, generalize the proven systems to another distinct neighborhood. Preserve the old course data, avoid a course selector.

## Open before the App Store

- [ ] **The cat's name.** Idan called it Tai Lung (טאי לונג) on Dec 31. It is also the name of a character in the film Kung Fu Panda, so it may be a rights problem at release. It stands in one place (`Name` in `App/Style.swift`, and its Hebrew in the catalog). Only the name: nothing of the film's look comes in.
- [ ] Store pictures, price and texts: [docs/store-pictures.md](docs/store-pictures.md) and [docs/native-plan.md](docs/native-plan.md), "The store".

## Waiting for a device

Nothing below was seen on a device since Idan's video of Dec 30. It passed the type check and the tests on Linux, and was drawn by the previewer.

- [ ] The round of Dec 30, noon: the three views and their button, the glide in the free roaming, the new buttons and what their glass costs, the smaller stick, red pomegranates, and whether music and wind are heard (they started before the scene could play them).
- [ ] Loading time. It was 8 seconds. The new time is in the copied numbers (touch the speed line at the top of the screen).
- [ ] Pictures a second, heat and memory. First a steady 60 with room to spare on iPhone 16 and iPhone 18 Pro Max, then see whether 120 on Pro models is worth it.
- [ ] The softer movement, the cape, the loading screen, the white numbers.
- [ ] Landscape: turning the phone during a run, both ways, with a thumb on the stick and with tilt.
- [ ] English: long words on small screens, and the layout from left to right.
- [ ] iPad: reach of the thumbs, size of the words, a small window, and the frame rate at its larger picture. RealityView has no setting for a lower resolution, so an old iPad may need lighter drawing.
- [ ] Mac: it was never built, so the project's settings come first. Then the keys (no beep), the mouse, the wheel on the map, resizing, full screen, the icon, and that the loading picture is not upside down (`LayerView`).
- [ ] Apple TV: it was never built. First whether a thumb on the remote steers and presses well, whether Back pauses in a run and leaves the game on the map, whether the focus stays on the button of the map, and the frame rate. The console prints the numbers at every pause.
- [ ] The birds: the beat of the wings, the sound of a flock that takes off, and what twenty pigeons cost.
- [ ] Keyboard and controller: a keyboard on an iPhone or iPad (or the simulator's), and on the Mac. **No controller was ever tried: Idan has none.**
- [ ] Sound and haptics.
- [ ] The packed points (`World.layout`): normals are packed into bytes. If the light looks wrong on every wall, look there first.

## Known, and left as it is

- In 3 of 36 runs the rules move the cat a whole metre in one step beside the last house (`stop` in `Runner.collide`). The browser has it too. The rule stays the same, and the drawing smooths it (`CourseCat.ease`).
- `tools/record.js` holds the rules of collecting as a hand-made copy (`tally`), because in the browser they are mixed into the drawing.
- When the free roaming's cat runs, its paws still slide a little on the ground (0.15 m a second at 1.8 m a second).
