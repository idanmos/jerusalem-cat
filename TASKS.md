# Tasks: the native game

**Working now:** nobody. Stopped on Dec 31 at 08:55 after fixing the build failure Idan saw at 08:15; the fix still has to be built in Xcode by Idan. Next: "The night of Jan 1" below. (Rules: [AGENTS.md](AGENTS.md))

This is the only task list. The first open item under **Next** is the next step. Updated with every pushed step.

## Android (branch `claude/android`, Idan's word of Dec 30)

**Working now:** Pixel (Muse by Meta), merging `claude/native-ios-game` (5263df2) into this branch, then the Android plan from step 2 to the end. Dec 31, 09:10. The APK of 918ddad still waits for Idan's Xiaomi 15C test; the plain boxes and the frame meter stay for that test. All of it is in `android/` ([README](android/README.md)).

1. [x] The Gradle project, the rules in Kotlin, the 36 recordings as a test, and a build on GitHub that gives an APK. *Tested:* the recordings, on a computer. **Not run on any device.**
2. [x] **The first app:** course 1 in plain boxes with Filament, stick and jump, both ends of a run, pictures a second on the screen. Written by Gemini; Claude kept its camera, stick and touch pad and wrote the drawing and the loop again. *Tested on a computer:* the run at 30, 60, 90 and 120 pictures a second, a jump on a fast screen, both ends, the sides of the boxes on all 12 courses. **Never drawn anywhere:** the picture, the touch, turning the phone, and leaving and coming back were only read.
   - Left out: the flat roofs beside the way, which a cat that strays can stand on. There it seems to stand on air.
   - The material is made on the phone at the start. If that is slow, make it in the build with `matc`.
3. [ ] **On the Xiaomi 15C** (Idan's to try; what each answer leads to is step 1 of the plan): does it open and how long does it load, do the stick and the jump feel right, how many frames a second.
4. [ ] **A real place, then the cat, then all around them**: steps 2 to 7 of [the Android plan](docs/android-plan.md), in its order. The fur is tried alone and early (3.2). Go on only with a steady 30. Idan said on Dec 31 to work at full force before his Xiaomi test, so work that does not assume device numbers goes on, and the plain boxes with the frame meter stay for that test.
   - Merge of Dec 31 (Pixel, Muse by Meta): `claude/native-ios-game` at 5263df2 was merged into this branch locally (conflicts in AGENTS.md and docs/native-plan.md resolved as the union of both sides; "Android, when Idan says so" is now just "Android", begun Dec 30 on his word) and the 115 changed text files were pushed as a snapshot. **Not carried:** the 76 changed binary files (places' `.mesh`/`.things`, pictures, icons, about 445 MB) - the snapshot tool that pushes here takes UTF-8 text only, and there is no direct git push from where Pixel works, so the binary places on this branch are still the pre-merge ones and `ios/Data/Nahlaot.mesh`, renamed to `Places/3.mesh` on the iPhone side, still sits here. A true merge commit (a pull request, or a push from a machine with git access) is still owed; until then Android reads the new course data and recordings with the older place shapes. The 36 recordings changed for courses 1, 5 and 7 with the winding courses; whether Kotlin still passes them is the CI run on this push.
   - [ ] 2.1 Materials made in the build (Pixel, Dec 31): `android/materials/plain.mat` is compiled by `matc` v1.82.0 in the build (given by `FILAMENT_MATC`, or taken by the build itself from that pinned release, because the GitHub App that pushes here may not write workflow files - a 403 on `.github/workflows/android.yml`, Dec 31); `filamat-android` is gone from the app, so the phone no longer makes the material at the start. *Tested:* nothing yet - no Java, SDK or matc where Pixel works; the GitHub Android workflow on this push is the first check (unit tests with the 36 recordings, the APK built and its size). **Not tested:** the boxes looking the same, and the shorter start, on any device. Next: 2.2, the shapes.
   - [ ] 2.2 The shapes, first half (Pixel, Dec 31): `Pack.kt` reads a CAT1 pack as `World.swift` does and turns its 44-byte points into Filament's 40 bytes with the tangent quaternion; `PackTest` checks synthetic packs and, in CI, every point of courses 1, 2, 5 and 7 within 2 degrees. The converter design is in `android/tools/README.md`. *Tested:* the quaternion sum in a Python simulation of the same arithmetic (worst 0.70 degrees on 50,000 frames); no Java here, so CI on this push is the first compile and the first run on the real files. Second half pushed Dec 31 (Pixel, Muse by Meta): course 1 stands in one grey material behind volume up - one entity a piece in `Picture` with the head's corners as its box, close pieces casting shadows, `places/1.mesh` carried as an asset (APK grows by 14.4 MB), plain boxes still the default and the frame meter unchanged, so the Xiaomi gate test is untouched and the two modes' numbers compare directly. *Tested:* nothing compiled here (no Java); the Android workflow on this push is the first compile, the first `matc` run over `grey.mat`, and the first PackTest run on the real files. **Not tested:** the grey place seen anywhere, its frame rate, and the first switch's wait, all on the Xiaomi. Known risk, measured Dec 31 on all four courses and settled in the test: bake's fallback tangents on smooth kinds (plain, prop, leaf, hill, metal, glass, cloth) lean up to 26 degrees from square to the normal - 52,757 of course 1's 878,071 points - and no quaternion can then be within 2 degrees of all three stored directions. Pack keeps the normal exact and squares the tangent; PackTest checks the normal on every point, the tangent and bitangent where the file's frame is square, and that the turned tangent is square to the turned normal everywhere.

## Next, in this order

Idan set the order on Dec 30. Here is only the list; the steps, numbers and sources are in the plan that each line links.

1. [ ] **3 Gazelle Valley**, what is left of it. Everything is in the app and its pin opens, with rough light.
   - [x] Its light is baked in full (Dec 31, 26.4 MB).
   - [ ] Draw six moments of each recorded run (`view`, then the previewer) and look: gazelles from the way, birds from the side, the dam around the raised pond, reeds, the thin new grass (163,000 triangles, thin it further if it costs frames).
   - [ ] A picture for Idan.
2. [ ] **All animals, in every place, more realistic** (Idan, Dec 30: "תהפוך את הצבאים ובכלל כל החיות ליותר ריאליסטיות", "לכל חיה בכל מקום"). It comes before the free roaming. [docs/living-things.md](docs/living-things.md), "How the animals look".
   Done: gazelle, ducks and coots, pigeons, people on a real human base (second round). Street cats were looked at from close by and stay. Trees too (`tools/trees.py`: olive, carob, Jerusalem pine and cypress, grown branch by branch). Left: a softer duck, people that blink (Idan, Dec 30, playing: "האנשים לא נראים אמיתיים, העצים גם לא", neither looks real). The scarf of a sitting or lying cat now follows its back.

   Together with it, as Idan asked on Dec 30 ("תעשה הכל ביחד", do it all together; "הכל אמור להיות הרבה יותר יפה ולא בנאלי", everything much more beautiful and not banal). The lists are Claude's suggestion:
   - [x] Nahlaot, first round (Dec 31, `dress()` in `tools/export.js`): stone plinths and belts, coping, door lamps, blue number plates, mezuzot, pots, climbers, flower boxes, air conditioners, gas bottles, stone benches, cables. The cat goes around what stands on the ground. Drawn in the previewer; Idan has not seen it.
   - [ ] **Nahlaot to the full bar**, with pictures for Idan, and then the other places by the same measure: doors, shutters, balconies, pots, laundry, cables, signs, steps, worn edges, plants in corners, light and shade between the houses. Today there are bare walls with dark rectangles for windows, and a wide empty pavement.
   - [x] Nahlaot winds (Dec 31, `tools/winding.js`): 658 m between the real houses, 11.5 m between its lowest and highest roof (6.7 before), two long ropes from high roofs, zigzags of small ones. Won by all three ways of steering in new recordings, all 36 the same in Swift. Ways that part and meet again are not in it yet.
   - [x] The Old City and Yemin Moshe wind (Dec 31): 889 m in and out of the courts of the Jewish Quarter, straight over the covered markets as they are, round behind them and up along the Via Dolorosa; 764 m up and down between the rows of Yemin Moshe under the windmill. Won by all three ways of steering. The Ramparts Walk follows the real wall, and Gazelle Valley its paths, so they keep their lines.
   - [ ] **Courses that wind** ("מסלול מנקודה לנקודה - לא קו ישר ובנאלי", from point to point, not a straight and banal line): up to a roof, over a gap, down a stair, through a courtyard, round a corner to a view; ways that part and meet again; a landmark seen early and reached at the end; one moment of its own in each. Made from the real roofs, stairs and courtyards. The rules stay as they are, and a changed course gets new recordings of its own.
   - [ ] **The screens**: one design for the city map, choosing a place, menus, pause, result, loading and play, with moving transitions, in both languages and both directions.
     - [x] Written (Dec 31, `App/Style.swift` holds all of it): night, lit stone, lantern yellow and the red of the cape; menus are the arched window of an old house with a lantern in its top; pins are small arches; one red button on each screen says what comes next; paw prints light up while a place loads; the result comes one thing after the other. Type-checked for all three systems, sketched, not seen on a screen.
     - [ ] See it on the iPhone, upright and on its side, in both languages; then iPad, Mac, Apple TV.
     - [ ] The map at rest draws less (122% of a processor on the iPhone 18 Pro Max).
   - [x] **The app icon**: Idan chose on Dec 31 the leap at sunset for a dark phone, and the very same pose by day for a light one. `tools/icon.py` draws every size. On the Mac and on Apple TV the day one alone. Not seen in Xcode yet.
   - [ ] **The map screen at rest** draws at the full rate: CPU 122% on Idan's iPhone 18 Pro Max. Draw less often when nobody touches it.
   - [ ] **A round of feel.** Idan's bar is the new Mario games on the Switch: their polish, never their pictures, sounds or levels. The game has: a press just before landing and just after an edge, jump height by how long one holds, squash before a jump. Check on a device, then add what is missing: weight in landing, a small answer of picture, sound and vibration to everything the cat does, something to discover round every corner.
**The night of Jan 1, side by side** (Idan: "תמשיך לבצע את הכל במקביל על מנת שנסיים"). One helper to a lane, each on its own worktree and branch `night/<lane>`, joined by the leading session after the type check, the 36 recordings and the lane's own test. Nobody but the lane named touches its files; `Localizable.xcstrings`, `TASKS.md` and the Xcode project belong to the leading session, which gets the texts as a list.

| Lane | What, in order | Its files | Done when |
|---|---|---|---|
| A Screens | **The ceramic design on every screen** (Idan chose "קרמיקה", the first of four drawings: glazed white tiles with fine joints, a border painted blue, turquoise and brick red as on the street signs of the Old City, cobalt serif letters in Frank Ruhl Libre with its licence in the credits, one cobalt main button, white ones with a blue line, the cat looking over the top of the pause menu). Tiles are ready pictures, not drawn live; our own pattern. They settle in one after the other, not with Reduce Motion. In play the buttons stay light and small, with a touch of the blue. Then the map at rest | `App/Style.swift`, `GameView`, `MapScreen`, `LoadingScreen`, `LessonView`, `Drawing`, a new `tools/tiles.py` | every screen is drawn in Hebrew and English, upright and on the side, contrast 4.5 and more |
| B Being a cat | the second round of the solids, then **up a tree**, then every bench, low wall, step, sill and crate | `Play/Walker`, `Place`, `Leisure`, `FollowCamera`, `CatPose`, `tools/solids.py` | `solid` prints under 100, a climb up and down on every tree that carries |
| C Things | what hangs and what tips: laundry, jugs, awnings, pots, crates, first in the roaming, then on the courses (docs/realism.md, from step 4) | `Play/Loose`, `RoofFloor`, `Scene/CourseThings`, `tools/loose.py` | their tests, and the 36 recordings the same |
| D Album | the album and the small secrets of the roaming, checked against sources; screens only after lane A has its tiles | new `Play/Album`, `App/AlbumView`, `Play/Save` | found once, kept in the save, an old save still opens |
| E Hours | the day of 24 minutes in the roaming, with the evening's lamps (`Look.night`, `bake.cpp`) | `Scene/Look`, `Sky`, `World`, `Surfaces.metal` | four hours of the day drawn, no jump of light between them |
| F Places | Mahane Yehuda joined to Nahlaot as one world, then small details, then lighter 8 and 10 | `tools/export.js`, `dress()`, `pack.py`, `Data/Places` | the seam is walked without a loading screen, 8 under 100 MB open |

The round of feel comes last, by the leading session, since it touches B, C and the sounds. If the credit doesn't carry all, the order is A, B, C, D, E, F.

3. [ ] **Idan's asks of Dec 31, first in the free roaming, in this order:**
   - [x] **The cat must not go into things or through them**, first round (Dec 31): 190 small solids added from what is really drawn (`tools/solids.py`, run after pack.py), and the cat counts with its head and hind legs (`Walker.keepOut`). Test: `play Nahlaot.json solid`.
   - [ ] Second round: the 851 pictures of the test (of about 830,000) where the nose is still over 5 cm in, mostly in gaps narrower than the body; 21 of 3,458 walks that could not walk away at once; tail and cape; lying and washing at a wall; people and other cats as solids; the camera (2 pictures of 3,600 in a wall); then the same test on the courses.
   - [ ] **Up on a bench**: every bench one sees, and low walls, steps, sills and crates (the stone benches are in since c2ddbb6).
   - [ ] **Up a tree** (Idan: "כן, שיטפס על עצים"), after the solid things: up the trunk with its claws as it climbs walls, to a fork or a thick branch to sit and look around, down again backwards or by a jump from low down. Only trees that would carry it.
   - Idan saw the cat go through **a house, a bench and a tree**: these three are the first cases of the test above.
   Then the free roaming in Nahlaot as a part of the game in its own right: [docs/free-roaming.md](docs/free-roaming.md), steps 1 to 6. Its open questions go to Idan before step 2. The people have somewhere to go since Dec 31 (`Lanes.swift`, `Person.swift`). Gemini's logic was compiled and run: read "Written elsewhere" there first.
4. [ ] **The Mahane Yehuda market**, joined to it as one continuous world: the same plan, "The Mahane Yehuda market".
5. [ ] **Real physics on the courses**: [docs/realism.md](docs/realism.md), "Things with weight", from step 4. Round things roll since Dec 31; next are what hangs and what tips.
6. [ ] **The round of details** on the places that exist: the same plan, "The round of details". Bake course 5 again on the way: its gardens should be green.
7. [ ] **The other places**. Done Dec 31: 9, 6 and 8, drawn at six moments and open on the map; 8 is too heavy (50 MB). Then 4 and 0 with the light rail (`car<train>.<car>` in their things). Then 10 with its 43 animals. Then 11, the evening. **All twelve courses open now.** Still open here: make 8 and 10 lighter. The trains still lack doors that open and people inside. The dogs of Sacher Park are missing too. One at a time with the same tool (`ios/README.md`, "Making the data"): 9 Sacher Park, 10 Biblical Zoo, 6 Ein Karem, 8 Mount Scopus, then 4 Jaffa Street and 0 Mahane Yehuda with the light rail. *Done when*, for each: six moments of a recorded run look right, it weighs up to 26 MB packed, and its pin opens.
8. [ ] **The evening in Mahane Yehuda** (11): open since Dec 31. 140 lamps in place of the sun, bulbs, lit windows, a night sky with stars, a thin moon. Missing: puddles that mirror the lamps, light that falls on the cat from a lamp it passes, bars with people.
9. [ ] **Album**: what was found in each place, and the secrets of the free roaming.
10. [ ] **Store pictures**: [docs/native-plan.md](docs/native-plan.md), "The store".

All along: **everything that moves is alive** ([docs/living-things.md](docs/living-things.md) has the steps for each kind).

**Whenever they arrive, first:** build errors and remarks from Idan's devices.

## Open before the App Store

- [ ] **The cat's name.** Idan called it Tai Lung (טאי לונג) on Dec 31. It is also the name of a character in the film Kung Fu Panda, so it may be a rights problem at release. It stands in one place (`Name` in `App/Style.swift`, and its Hebrew in the catalog). Only the name: nothing of the film's look comes in.

## Waiting for a device

Nothing below was seen on a device since Idan's video of Dec 30. It passed the type check and the tests on Linux, and was drawn by the previewer.

- [ ] The round of Dec 30, noon: the three views and their button, the glide in the free roaming, the new buttons and what their glass costs, the smaller stick, red pomegranates, and whether music and wind are heard (they started before the scene could play them).
- [ ] Loading time. It was 8 seconds. The new time is in the copied numbers (touch the speed line at the top of the screen).
- [ ] Pictures a second, heat and memory. First a steady 60 with room to spare on iPhone 16 and iPhone 18 Pro Max, then see whether 120 on Pro models is worth it.
- [ ] The softer movement, the cape, the loading screen, the white numbers.
- [ ] The city map and the courses 7, 5 and 2.
- [ ] Landscape: turning the phone during a run, both ways, with a thumb on the stick and with tilt.
- [ ] English: long words on small screens, and the layout from left to right.
- [ ] The introduction: whether its sign is clear, and does not hide the way.
- [ ] iPad: reach of the thumbs, size of the words, a small window, and the frame rate at its larger picture. RealityView has no setting for a lower resolution, so an old iPad may need lighter drawing.
- [ ] Mac: it was never built, so the project's settings come first. Then the keys (no beep), the mouse, the wheel on the map, resizing, full screen, the icon, and that the loading picture is not upside down (`LayerView`).
- [ ] Apple TV: it was never built. First whether a thumb on the remote steers and presses well, whether Back pauses in a run and leaves the game on the map, whether the focus stays on the button of the map, and the frame rate. The console prints the numbers at every pause.
- [ ] Gazelle Valley: what the animals, the grass (163,000 triangles) and the water cost, and whether the gazelles' legs stay on the ground.
- [ ] **The night of Dec 31, all of it.** Nothing was built in Xcode, and Metal itself never compiled the new surfaces (they ran in the previewer, as C++). In this order:
  - it builds, and `Localizable.xcstrings` stays unchanged after a build;
  - every place opens from the map. The heaviest are 8 Mount Scopus (133 MB open) and 10 the zoo (127 MB): memory and pictures a second there, on the iPhone 16 too;
  - people, trees and animals from close by: gazelles, ducks, pigeons, and in the zoo the elephants, giraffes, zebras, rhinos and flamingos. Do feet slide?
  - the new screens and buttons in Hebrew and in English, upright and on the side;
  - the winding courses of Nahlaot, the Old City and Yemin Moshe: is the way always clear?
  - balls and oranges on the roofs and in the free roaming;
  - the light rail: does the cat stand still on a moving car?
  - the evening (11): is it too dark on a real screen, does the light around change when one goes from a day place to it and back, and does its sky show no seam?
- [ ] The birds: the beat of the wings, the sound of a flock that takes off, and what twenty pigeons cost.
- [ ] Keyboard and controller: a keyboard on an iPhone or iPad (or the simulator's), and on the Mac. **No controller was ever tried: Idan has none.**
- [ ] Sound and haptics.
- [ ] The packed points (`World.layout`): normals are packed into bytes. If the light looks wrong on every wall, look there first.

## Done

| When | What | How it was tested |
|---|---|---|
| Dec 31 | The build failure Idan saw in Xcode at 08:15: `Things` used itself (the nested `make` and its closures) before `people` was initialized, so Swift refused the whole initializer. `people` is now made right after `shapes`, before anything touches `self`; the order things are added to `root` is unchanged. `Localizable.xcstrings` and `InfoPlist.xcstrings` were checked and are sound JSON with every text in Hebrew and English; the catalog only lacked the final newline Xcode writes, now added. If Xcode still says the data is not in the correct format after pulling, the broken copy is the local one Xcode rewrote: restore the file from the branch and clean the build folder | read against Swift's two-phase initialization; both catalogs parsed and checked entry by entry (120 texts, no duplicates, states and format marks sound). **Not tested:** no Xcode on the machine that fixed it, so neither the Swift compile nor Metal nor a device run is proven - Idan's rebuild is the test. Signing still needs Idan's development team, his alone |
| Dec 31 | The free roaming: the cat no longer walks into houses, benches and trunks with its head. All that is drawn at the height of its body has a solid, and it stops with its nose, not with its middle | walks from 16 sides against every solid, corner and wall: pictures with the nose over 5 cm in went from 84,629 (of 1,875 walks) to 851 (of 3,458). Benches, cape, balls, people, resting and two random minutes pass |
| Dec 31 | The cat's name, Tai Lung, in one place for all texts | texts.py, type check |
| Dec 31 | The lines on the city map are not straight any more (Idan's ask): every course shows its true way, the picked one brighter, and the dotted order of a visit walks along the real streets near the places, and between houses and along slopes where we have no picture of the streets (`tools/ways.py`, `path` and `road` in City.json). Pins 1, 7 and 10 moved onto their courses | type check for the three systems, drawn in Python with the same camera and curve |
| Dec 31 | 11 The evening in Mahane Yehuda: the lamps of the browser's evening become light worked out ahead, with shadows and one bounce (`lamps.txt`, `bake.cpp`), their bulbs shine by themselves, windows are lit, the sky is the same clouds after sunset. `Site.night` and `Look.night` switch it. The last course of the browser game is open | all 36 recordings the same, type check for the three systems, a recorded run with nothing broken, 5 people walked ten minutes, six moments drawn |
| Dec 30 | After Idan played it on the iPhone 18 Pro Max: no task groups while loading (it had crashed there); three views in the free roaming, farther and higher by default, with a button, C and Y; the glide opens in the free roaming too when jump is held in a fall or pressed again; round buttons of glass with drawings of our own; a smaller, lower stick; the map credit on the loading screen; music and wind begin with the first picture; pomegranates in the free roaming are red (the exporter had taken their colour from the wrong place, so they were white) | `play Nahlaot.json cape`: opened from 18 of 18 roof edges, 11.6 m of flight against 5.7, never on level ground; two random minutes, the camera in no wall; `keys`; recordings of courses 1 and 11 the same; type check for the three kinds of device. Not built in Xcode, not seen on a device |
| Dec 30 | The plans for all that Idan decided today: free roaming and the market, living things, realism and physics | written only; links checked |
| Dec 30 | 3 Gazelle Valley in the app: four lakes and the brooks with moving water, reeds, grass and anemones in the wind, green ground, a low dam where a pond had been a pit; 23 gazelles in five herds, 12 ducks and 8 coots, the sound of hooves. One base for everything alive (`Npc.swift`). Sources in `docs/living-things.md` | `herds 3`, `lakes 3`, the three recordings "same", type check for all devices; the animals were drawn from close by, whole runs not yet since they joined. Light: a rough bake |
| Dec 30 | Apple TV, tvOS 26, from the same target. In a run the remote belongs to the game: a thumb strokes and presses, Back pauses. On the map it belongs to the system, so that Back leaves (`GCEventViewController` at the root). By itself the cat runs alone there, and can be led from the pause. Drawn in 1080p and enlarged on a 4K screen, larger letters and pins, an icon in three layers | `play … keys`: strokes and presses of the remote; type check against stand-ins (`check.sh … tv`). **Never built in Xcode, never seen** |
| Dec 30 | The cat of the loading screen was full of small holes: the previewer stepped over the skin where the hair is short. Mended there, and the picture was drawn again | drawn, its solid part looked at alone |
| Dec 30 | Mac, macOS 15 and up, from the same target: a window of its own that closes with the game, full screen, keys by their place on the keyboard, the mouse turns the view, the wheel or two fingers zoom the map, larger letters, an icon in the Mac's shape. All that differs between devices is in `Machine.swift`, `HandsView`, `PadAndKeys` and `Tilt` | type check against stand-ins of the Mac's parts (`check.sh … mac`), and the keys' rules as before. **Never built in Xcode, never seen** |
| Dec 30 | iPad: every screen asks one place how much room there is (`Room.swift`), so any window works, upright or on its side. Larger words, longer buttons, thumbs held higher at the sides, the words beside the city when the window is wide, the top row moves aside for the system's window buttons (iPadOS 26), all four directions | whole runs with an iPad's camera in both directions, drawn; the city's camera; type check. Not seen on an iPad |
| Dec 30 | Dishes and bowls that were open from behind have both sides (`bake.cpp`), and faces that turned over when points were merged are turned back. All built places were baked again | drawn from close by |
| Dec 30 | Pigeons: smooth backs, an arched tail, and room for each on its roof | `play … birds`, drawn |
| Dec 30 | The white dove leads the way, shows a kitten that waits, and carries the cat back by its scarf; four flocks of five pigeons take off when the cat comes near and come home when it is quiet. Behaviour first written by Gemini (`Birds.swift`), looks by Claude: `tools/birds.mjs` bakes the browser's own dove, every feather of it, and pigeons of the same bones in three coats. 3.8 MB | `play … birds` on all 12 courses, at 60 and 24 pictures a second; six recorded runs; drawn from close by, in flight, on a roof and with the cat. Left out: the tail does not spread in a turn, and a wing has 170 feathers instead of 247 |
| Dec 30 | A short introduction inside a course, written by Gemini, checked and joined by Claude: before the first gap time slows down and a sign shows what to do. Once for each way of steering, also when it is changed on the way, with words for a finger, for keys and for a controller | `play … lesson`: its rules, and six whole recorded runs, two for each way of steering. It ends in all of them. The sign itself was not seen: only its types were checked |
| Dec 30 | Keyboard and game controller, written by Gemini, checked and joined by Claude. The finger and the device keep apart (`Hands`), what a press means is plain Swift (`Device`), and only `PadAndKeys` knows GameController. A disconnect pauses, touch controls hide while it is in use, menus and map work without touch, tilt gives way to the stick | `play … keys`: checks of finger, keys and stick together; type check. Not tried with a real keyboard or controller |
| Dec 30 | Gemini's review of the graphics, checked by Claude: clouds without anisotropy, also for the ground and the hills; the fur asks the cheapest question first and skips bald triangles; kittens behind the camera are not drawn; the cape's points are replaced, not edited | the same pictures before and after; no kitten in the picture was left out in 8 runs. The gain is not measured |
| Dec 30 | Hebrew and English in the game, by the language of the device: `Localizable.xcstrings`, the app's name too. English is what the code says, Hebrew is in the catalog | `ios/tools/texts.py`: every text has both. Not yet seen on a screen |
| Dec 30 | Documents in English, on this branch only | links checked |
| Dec 30 | Landscape on every screen; a turn of the phone keeps the run, the finger's hold and the tilt's middle | runs on two courses with a wide camera; a simulated turn for the tilt; type check |
| Dec 30 | Courses 7 Old City, 5 Yemin Moshe, 2 Ramparts Walk | six moments of recorded runs, drawn |
| Dec 30 | Fixes after Idan's video (below) | measured on Linux; not on a phone |
| Dec 30 | City map: 9,000 real houses, 13,400 trees, pins, the way into a place | camera test, drawn |
| Dec 29 | The whole Nahlaot course: result, kittens, pause, three ways of steering | **built and played by Idan on an iPhone 18 Pro Max, Dec 30** |
| Dec 29 | Rules of all 12 courses, the course camera, the save | 36 recorded runs of the browser game, the same events and score, less than a tenth of a millimetre apart |
| Dec 29 | Free roaming in Nahlaot | **built and run by Idan, Dec 29** |

### Idan's video, Dec 30: what was found and what changed

*"יפה ממש ממש, חסר גלימה לחתול, תזוזות מעט אגרסיביות"* ("Really, really beautiful, the cat's cape is missing, movements a little aggressive"). iPhone 18 Pro Max, Nahlaot, 31 seconds. The sound was not heard.

| Seen | Cause | Changed |
|---|---|---|
| Abrupt movement | The thumb reached the cat as it was; the browser softens it. The body turned as fast as the rules said, up to 550° a second. The camera's height started and stopped at once | `Thumb` in `Troop.swift`, a spring for the body and one for the camera's height, a soft landing. The body's turn, 95% of the time: 156 → 69° a second; at most 553 → 111. The rules did not change |
| No cape | It had not been brought over | `Cape.swift`: the scarf opens into a cape in a glide |
| 8 seconds of black | About 220 separate waits (26 pictures, 22 sounds, 173 meshes), and RealityKit gives each one back only with the next picture; and every point was converted from 40 to 80 bytes | Pictures, sounds and sky load together, and points (44 bytes) are copied to the GPU as they are in the file |
| Words on black | | `LoadingScreen.swift`: the cat flies over the Old City, with a bar of what is really loaded. The place shows only after six quick pictures in a row (`Game.settle`) |
| 54 to 60 pictures a second, single ones of 25 to 33 ms | Not measured. Suspects: noise worked out for every dot of stone, 28 layers of fur on a small cat, shadows up to 64 m, a screen redrawn with every picture | The noise is a picture (`clouds.png`), 15 layers of fur on a course, shadows up to 46 m, pomegranates up to 60 m, bars in coarse steps. Nahlaot takes 46 MB open instead of 108 |
| The count of pomegranates was hard to read | Red on dark | White numbers; only the sign has a colour |

## Known, and left as it is

- In 3 of 36 runs the rules move the cat a whole metre in one step beside the last house (`stop` in `Runner.collide`). The browser has it too. The rule stays the same, and the drawing smooths it (`CourseCat.ease`).
- `tools/record.js` holds the rules of collecting as a hand-made copy (`tally`), because in the browser they are mixed into the drawing.
- When the free roaming's cat runs, its paws still slide a little on the ground (0.15 m a second at 1.8 m a second).
