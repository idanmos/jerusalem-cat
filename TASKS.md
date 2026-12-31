# Tasks: the native game

**Working now:** Claude, 3 Gazelle Valley. Dec 30, 07:45. (Rules: [AGENTS.md](AGENTS.md))

This is the only task list. The first open item under **Next** is the next step. Updated with every pushed step.

## Android (branch `claude/android`, Idan's word of Dec 30)

**Working now:** Pixel, merging `claude/native-ios-game` into this branch, then the Android plan from step 2. Dec 31, 08:00. The APK of 918ddad still waits for Idan's Xiaomi 15C test; the plain boxes and the frame meter stay for that test. All of it is in `android/` ([README](android/README.md)).

1. [x] The Gradle project, the rules in Kotlin, the 36 recordings as a test, and a build on GitHub that gives an APK. *Tested:* the recordings, on a computer. **Not run on any device.**
2. [x] **The first app:** course 1 in plain boxes with Filament, stick and jump, both ends of a run, pictures a second on the screen. Written by Gemini; Claude kept its camera, stick and touch pad and wrote the drawing and the loop again. *Tested on a computer:* the run at 30, 60, 90 and 120 pictures a second, a jump on a fast screen, both ends, the sides of the boxes on all 12 courses. **Never drawn anywhere:** the picture, the touch, turning the phone, and leaving and coming back were only read.
   - Left out: the flat roofs beside the way, which a cat that strays can stand on. There it seems to stand on air.
   - The material is made on the phone at the start. If that is slow, make it in the build with `matc`.
3. [ ] **On the Xiaomi 15C** (Idan's to try; what each answer leads to is step 1 of the plan): does it open and how long does it load, do the stick and the jump feel right, how many frames a second.
4. [ ] **A real place, then the cat, then all around them**: steps 2 to 7 of [the Android plan](docs/android-plan.md), in its order. The fur is tried alone and early (3.2). Go on only with a steady 30. Idan said on Dec 31 to work at full force before his Xiaomi test, so work that does not assume device numbers goes on, and the plain boxes with the frame meter stay for that test.
   - [ ] 2.1 Materials made in the build (Pixel, Dec 31): `android/materials/plain.mat` is compiled by `matc` v1.82.0 in the build (given by `FILAMENT_MATC`, or taken by the build itself from that pinned release, because the GitHub App that pushes here may not write workflow files - a 403 on `.github/workflows/android.yml`, Dec 31); `filamat-android` is gone from the app, so the phone no longer makes the material at the start. *Tested:* nothing yet - no Java, SDK or matc where Pixel works; the GitHub Android workflow on this push is the first check (unit tests with the 36 recordings, the APK built and its size). **Not tested:** the boxes looking the same, and the shorter start, on any device. Next: 2.2, the shapes.
   - [ ] 2.2 The shapes, first half (Pixel, Dec 31): `Pack.kt` reads a CAT1 pack as `World.swift` does and turns its 44-byte points into Filament's 40 bytes with the tangent quaternion; `PackTest` checks synthetic packs and, in CI, every point of courses 1, 2, 5 and 7 within 2 degrees. The converter design is in `android/tools/README.md`. *Tested:* the quaternion sum in a Python simulation of the same arithmetic (worst 0.70 degrees on 50,000 frames); no Java here, so CI on this push is the first compile and the first run on the real files. **Not tested:** course 1 standing in grey, which is the second half - one entity a piece in `Picture`, the pack carried as an asset, a grey material. Known risk, written in the test's failure message if it fires: bake's fallback tangents on smooth kinds are not always square to the normal, and no quaternion can then be within 2 degrees of all three stored directions.

## Next, in this order

Idan set the order on Dec 30. Each item is a pushed step of its own.

1. [ ] **3 Gazelle Valley**, true to the real place: its lakes and brooks, reeds, grass, gazelles. *Done when:* six moments of a recorded run look right, it weighs up to 25 MB packed, and its pin opens.
2. [ ] **Real physics for what the cat meets on a course.** Fruit that rolls and falls off the edge, jugs that swing, a cloth and an awning that give under the cat's weight, crates and pots that tip. Weight, friction and bounce by material. They answer the cat and do not block it: the recordings still say "same". People on the roofs' streets come with it.
3. [ ] **A round of details on the places that exist**, against the real ones: street names and signs, wear and stains where water runs, cables, laundry, dust, light. First a list here of what is missing, what the eye meets first on top, each with its source.
4. [ ] **The other places**, one at a time with the same tool (`ios/README.md`, "Making the data"). Built: 1 Nahlaot, 7 Old City, 5 Yemin Moshe, 2 Ramparts Walk. Left: 9 Sacher Park, 10 Biblical Zoo, 6 Ein Karem, 8 Mount Scopus, then 4 Jaffa Street and 0 Mahane Yehuda, which need the light rail drawn in `CourseThings`. The same *done when*.
5. [ ] **The evening in Mahane Yehuda** (11): lamps and puddles.
6. [ ] **Album.**
7. [ ] **Store pictures**, when the game is near release. Apple wants real screenshots there, taken on the devices or in the simulator, in both languages. `ios/tools/picture.py` draws the flying cat in any size for headers and promotion, not for the screenshots.

**Whenever they arrive, first:** build errors and remarks from Idan's devices.

## Waiting for a device

Nothing below was seen on a device since Idan's video of Dec 30. It passed the type check and the tests on Linux, and was drawn by the previewer.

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
- [ ] The birds: the beat of the wings, the sound of a flock that takes off, and what twenty pigeons cost.
- [ ] Keyboard and controller: a keyboard on an iPhone or iPad (or the simulator's), and on the Mac. **No controller was ever tried: Idan has none.**
- [ ] Sound and haptics.
- [ ] The packed points (`World.layout`): normals are packed into bytes. If the light looks wrong on every wall, look there first.

## Done

| When | What | How it was tested |
|---|---|---|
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
