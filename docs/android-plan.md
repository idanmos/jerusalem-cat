# The Android plan

Written Dec 30, 2026, for somebody who was not here. The order of work and what counts as done for each step. What is being done now is only in [TASKS.md](../TASKS.md), how to build is in [android/README.md](../android/README.md).

**How to read it.** *(measured)*: counted or run here, from the files or on a computer. A link is a source. *(source: Gemini)*: from its research, not checked by us. *(guess)*: a number to start from, and the first measurement replaces it. **Nothing on this page has run on an Android device yet.**

## The game, and where we are

Jerusalem Cat: a cat with a red cape runs home over the roofs of today's Jerusalem. 12 places by number: 0 Mahane Yehuda, 1 Nahlaot, 2 Ramparts Walk, 3 Gazelle Valley, 4 Jaffa Street, 5 Yemin Moshe, 6 Ein Karem, 7 Old City, 8 Mount Scopus, 9 Sacher Park, 10 Biblical Zoo, 11 Mahane Yehuda in the evening. The first principle is in [AGENTS.md](../AGENTS.md): real physics, real streets, down to the small details.

**The iPhone version leads.** It is Swift and RealityKit in `ios/`. The Android version is a second app, Kotlin and [Filament](https://github.com/google/filament) 1.82.0, in `android/` on the branch `claude/android`. It takes the data from `ios/Data` and never keeps a second copy.

| There is | State |
|---|---|
| The rules of a course in Kotlin (`com.jerusalemcat.play`) | the 36 recorded runs come out the same *(measured)* |
| An app with course 1 in plain boxes, a stick, a jump, both ends of a run | GitHub builds the APK, 14.2 MB *(measured)*. **Never opened on a phone** |
| Everything else | this page |

**The phone to aim at**, Xiaomi Redmi 15C ([Xiaomi](https://www.mi.com/global/product/redmi-15c/specs)): Helio G81-Ultra (two Cortex-A75, the rest A55), GPU Mali-G52 MC2, 4 to 8 GB of memory, 1600x720 at up to 120 Hz, slow eMMC storage, an accelerometer and a compass but **no gyroscope**. OpenGL ES 3.2, Vulkan 1.3 *(source: Gemini)*.

**The aim there:** a steady 30, no frame above 50 ms in a run, no picture that looks broken. On a better phone 60. Steady comes before pretty, and pretty before more.

## Step 1. What the first try on the Xiaomi has to tell

Idan installs the APK (README) and plays course 1 twice, once upright and once on its side. Copy what the two lines at the top say in the middle of the run.

| Question | If the answer is | Then |
|---|---|---|
| Does it open? | yes, in up to 5 s | go on |
| | it stays on "Loading" for more than 5 s | the material is made on the phone. Make it in the build (step 2.1), which has to come anyway |
| | "The game could not start: ..." | the words after the colon name the cause. Fix that first |
| | it closes by itself | ask for the phone's own report (Settings, developer options, bug report), or go through the start one part at a time: Filament, the material, the surface |
| Is the picture right? | boxes with lit and shaded sides, a blue sky | go on |
| | hollow boxes | the order of the corners against the camera, `Boxes.SIDES` |
| | black, or the shade is black | the light: `IndirectLight`, the sun's direction, the camera's exposure |
| | upside down or stretched | the viewport and the field in `Picture.look` |
| Frames a second in plain boxes | 60 or more | there is room for the real course. Go on |
| | 30 to 60 | go on, but do step 2.6 (size of the picture) before the fur |
| | below 30, with about 5,500 triangles | something is wrong and not merely slow. Stop, measure the time of the processor against the graphics (Android's own GPU tools), and drop the edge smoothing and the tone mapping one at a time to find it |
| Longest wait | below 40 ms | go on |
| | often above 50 ms | our own small objects (`Run.places`) make the memory cleaner run. Keep them in arrays |
| The stick and the jump | feel right | keep the numbers of the Swift |
| | late | first the frame rate, then the easing in `Thumb` (9 a second), never the rules |
| | the thumb meets the edge of the phone or the system's back stroke | move the resting place inwards |
| Turning the phone, leaving and coming back, locking | all go on | go on |
| | black after coming back | `onNativeWindowChanged` and `onDetachedFromSurface` in `Picture` |

**Done when** every row has an answer, written in TASKS.md with the two numbers. **Stop here** if plain boxes do not reach 30 after the fixes: then this phone cannot carry the game, and Idan decides about the aim.

## Step 2. A real place

One place at a time, **Nahlaot first** (course 1): it is the lightest, and it was looked at the most on the iPhone. The way it is drawn there is in `ios/JerusalemCat/Scene/World.swift` and `Surfaces.metal`. Read both first.

What a place weighs *(measured)*:

| Place | Packed | Open | Pieces | Points | Triangles, all | Of them near the way |
|---|---|---|---|---|---|---|
| 1 Nahlaot | 14.4 MB | 47 MB | 135 | 0.88 M | 0.70 M | 0.54 M |
| 2 Ramparts Walk | 17.1 MB | 57 MB | 190 | 1.10 M | 0.76 M | 0.45 M |
| 5 Yemin Moshe | 24.9 MB | 72 MB | 137 | 1.43 M | 0.81 M | 0.60 M |
| 7 Old City | 23.2 MB | 79 MB | 185 | 1.49 M | 1.09 M | 0.74 M |
| Free roaming in Nahlaot | 29.7 MB, not packed | 30 MB | 107 | 0.56 M | 0.42 M | 0.24 M |
| City map | 7.9 MB | 43 MB | 36 | 0.81 M | 0.60 M | |

### 2.1 Materials made in the build

`matc`, from the release of **exactly** the same Filament version ([v1.82.0, Linux](https://github.com/google/filament/releases/tag/v1.82.0)), compiles `.mat` files in the workflow for mobile OpenGL. The `filamat-android` library goes away, and with it 9 MB of native code *(measured)* and the wait at the start.
**Done when** the boxes look the same with no `filamat` in the app, and a `.mat` with a mistake fails the build.

### 2.2 The shapes

A `.mesh` or `.things` file is: `CAT1`, the number of pieces, a head of 64 bytes for each (name of 24, first point, points, first index, indices, low corner, high corner), then all points, then all indices of 4 bytes. `Pack` in `World.swift` reads it. In `Places/` the file is squeezed with **bare deflate**, so in Java it is `Inflater(true)`. The name says the material and whether it is close: `ashlar.near.3`. Only close pieces cast a shadow, and never the ground.

A point is 44 bytes: place (3 floats), normal, tangent, bitangent (4 signed bytes each), uv0 (2 floats), colour (4 bytes), uv1 (2 floats).

**It cannot go to Filament as it is**, against what Gemini's research says. Filament has no normal, tangent and bitangent: it wants one quaternion, `TANGENTS`, that turns the axes to them, with the sign of w for the side of the bitangent. So:

1. A small tool in `android/tools`, run by the build, writes for each place a file with points of **40 bytes**: place, the quaternion as 4 normalized shorts, uv0, colour, uv1. Filament's own `SurfaceOrientation` does the same sum, and is the check. Indices are shorts where a piece has fewer than 65,536 points.
2. The app opens a piece at a time into a direct buffer, hands it to Filament and lets it go, so that a place is never in memory twice.
3. One entity a piece, with the corners from the head as its box, so that what is not seen is not drawn.

**Done when** the whole of course 1 stands there in one grey material, the runner's roofs lie under the cat's feet for a whole run, and a unit test shows that turning +Z, +X and +Y by the quaternions gives back the file's normal, tangent and bitangent within 2 degrees, for every point of the four courses.

### 2.3 The light that is baked in the points

The light from the walls around was worked out ahead (`ios/tools/bake.cpp`) and is in every point:

- `color.rgb` is the tint, kept as a square root: multiply it by itself.
- `color.a` is how much of the sky the point sees: the ambient occlusion.
- `uv1.x` is the light that comes back from the walls: times `WARM` (1.75, 1.36, 0.95) and the colour of the surface, added as emission.
- On a `facade` they mean something else: `uv1` is the length and height of the wall, `color.a` its number, and the two lights are fixed (0.82 and 0.10).

Everything ends in `finish()` in `Surfaces.metal`: the haze, the emission, the roughness. Port that one first, as a function that all materials include. The sun comes from (-0.573, 0.454, 0.683), colour (1, 0.81, 0.61). The sky's light is `Sky.floats`, 512x256 of 4 floats: it has to become a cube map with its blurred levels, by Filament's `cmgen` in the build.
The strength needs care: RealityKit's lux, sky and tone curve are not Filament's. Set the camera's exposure and the `ColorGrading` by eye, against pictures of the same place and moment from `ios/tools/linux/preview.sh`.
**Done when** three moments of course 1, side by side with the previewer's, show the same dark and light parts, and white plaster in the sun is not burnt out.

### 2.4 The surfaces

25 materials in `World.makeMaterials`, from about 20 functions in `Surfaces.metal`. Port in this order, by how much of course 1 they cover *(measured)*: plain (0.24 M triangles), prop, wall and ashlar, ground, plaster and roof, wood, then tiles, facade, metal, glass, bark, leaf with its wind, cloth, sign, hill, sky, glow, shade, person, feather, city.

- The stone's second look at its picture close to the eye (`near` in `stone()`) and the clouds of weather cost most, because most of the screen is stone. On the low level leave out the second look first, then two of the four cloud reads.
- Leaves are holes cut at 0.42: a masked material, drawn from both sides.
- Constants stay as in the Metal, with the same names, so that the two can be compared line by line.

**Done when** each material has a picture beside the iPhone's, and course 1 has none left in grey.

### 2.5 The pictures

All that course 1 needs, open and with the smaller sizes, is about 131 MB at 4 bytes a dot *(measured, from the sizes)*. That is too much for this phone.

- First with the JPEG and PNG files as they are, to see that everything is right. Numbers (names with `_n`, `ground_`, `map`, `sky0`, `clouds`) are read as numbers, the others as sRGB colour.
- Then ASTC, made in the build: 6x6 is a ninth of that, about 15 MB, 4x4 a quarter. 6x6 for stone and ground, 4x4 for normals and for `ground_map`, whose colours are numbers that choose the paving. Filament 1.82 takes both, and ETC2 *(measured: in its class file)*.
- Over 80% of the devices on Play read ASTC and over 95% ETC2 ([Android](https://developer.android.com/guide/playcore/asset-delivery/texture-compression)). Mali-G52 reads ASTC *(source: Gemini)*. Begin with ASTC alone; ETC2 as a second set only for the store.

**Done when** the memory of course 1 is below 400 MB *(guess of what is safe on 4 GB)*, and the pictures show no blocks from the cat's height.

### 2.6 Speed, before the next place

Measure after every sub-step, not at the end. Three levels, chosen by the first seconds of a run and changed only between runs. All numbers are *(guess)*:

| | Low (15C) | Middle | High |
|---|---|---|---|
| Frames a second | 30 | 60 | 60, 120 if steady |
| Triangles in view | up to 250,000 | 400,000 | all |
| Size of the picture | 720 wide, 0.8 of it if needed | full | full |
| Shadows of the sun | 24 m, 1024 *(source: Gemini)* | 36 m, 1024 | 46 m, 2048 |
| Stone | no second look | all | all |

What goes first on the low level, in this order: the second look of the stone, shadows of far things, the size of the picture (to 0.8), small `plain` pieces beyond 30 m, layers of fur. **Never** the windows, the light from the walls, or anything the cat stands on.

**Done when** course 1 without the cat's fur holds 30 on the 15C with 8 ms to spare for the cat, over a whole run and after ten minutes of warmth. **Stop** if it does not: then the shapes of a place need a lighter version for Android from `bake.cpp`, and that is asked of whoever works on the iPhone version, because the data is shared.

### 2.7 What stands and moves on a course

`Places/N.things` are shapes around their own zero, placed by `CourseThings.swift`: pomegranates, lanterns, carts, baskets on lines, jugs that tilt, cloths. Drawn with the same materials. Also the flat roofs beside the way, which the boxes leave out.
**Done when** nothing in the run is a box any more, and the 36 recordings still pass.

### The order of the places

1, then 7, 5, 2: they are ready. Then each one that the iPhone version finishes, in its order. For each: the build makes its file, six moments of a recorded run are looked at, the frame rate of a whole run is written in TASKS.md. A place that does not hold 30 on the 15C is not offered on the low level until it does.

## Step 3. The cat

Read `CatBody.swift`, `CatPose.swift`, `Cape.swift` and `Fur.metal`. This is the largest risk of the whole port, so **try the fur alone before anything else of the cat** (3.2).

`cat.body`: `BODY`, the number of parts, for each its points and indices, then the parts: points of 32 bytes (place in shorts, 6000 to a decimetre; eye; normal; the way the hair is combed; colour and length of the fur; 4 bones; 4 weights). Parts *(measured)*: the hero's skin and fur have 16,000 points and 25,079 triangles, the light body of the other cats 3,091 and 6,178, their eyes 850 and 1,536.

### 3.1 The body and the bones

Port `CatPose.swift` (256 lines, no Apple in it) and draw the skin alone. The 28 bones as matrices go to the material as one array, and the vertex block does what `growFur` does.
**Done when** the pose of the Kotlin and of the Swift agree for the same run. The Swift side can write its bones on Linux (`ios/tools/linux/run.sh`); that recording does not exist yet and has to be made.

### 3.2 The fur

On the iPhone a compute step writes all layers into a mesh once a picture: 15 layers on a course. On Android no compute step is planned: one mesh of the body is drawn as many times as there are layers, as instances, and the vertex block grows the layer from its number (`getInstanceIndex()`, [materials](https://google.github.io/filament/main/materials.html)). The hair is cut out in the fragment, cheapest question first, as in `furSurface`.

What it costs, corrected Dec 31: the iPhone already grows the hero's fur from the light body (part 1 of `cat.body`, 3,091 points, 5,723 furry triangles) in the hero's colours, and draws the fine part (16,000 points, 25,079 triangles) as the skin. So 10 layers are 57,230 fur triangles and the whole cat 82,309, not 250,000 *(measured from the file)*. Trial 2 below is already the design; what remains to try is the layer count, on the 15C, each with its milliseconds:

1. The full hero with 8, 10 and 12 layers.
2. A light hero of about 3,000 points with the hero's colours, made by `ios/tools/cat.mjs`: 10 layers are then about 60,000 triangles. On a course the cat is a tenth of the screen.
3. The light one with 6 layers and a longer hair on the outline.

Choose the best looking that takes **up to 8 ms**. Others (kittens, cats): 4 to 6 layers, and none beyond 15 m.
**Done when** a side by side with the iPhone's cat was sent to Idan, and Idan says that it is fur. **If no trial fits**: a skin with a painted fur picture and 3 or 4 layers only at the edges, and Idan is asked before it goes in, because it is a change in look.

To check while doing it, not known now: how Filament gives the vertex block a place in the world (it keeps the world near the camera), whether its own skinning can carry the comb of the hair, and whether many instances cost more than one long mesh on Mali.

### 3.3 The cape and the shade

`Cape.swift` (49 lines) works on the processor and is a small cloth: port it, and write its points into a vertex buffer every picture. The soft shade under the belly is a plane (`shadeSurface`).
**Done when** the cape opens in a glide and lies still on a standing cat.

### 3.4 The others

Kittens (`Troop.swift`), the dove and the flocks (`Birds.swift`, `birds.things`: 0.17 M triangles in 93 pieces *(measured)*), people (`Person.swift`). On the low level: half of the flock, and one kitten seen at a time.
**Done when** the frame rate of 2.6 still holds with all of them in a run.

### The budget of a picture on the 15C

33.3 ms, all *(guess)*: rules and poses 3, the place with its shadows 16, the fur 8, the other living things 2, the sky, the tone and the edges 3. To spare: 1.3. The first measured run rewrites this line.

## Step 4. All around the run

Each is a pushed step of its own. The Swift file named is the source.

| | What | Done when |
|---|---|---|
| 4.1 Saving | `Save.swift`: one small `save.json`, the same fields. Written beside the old one and then renamed, so that a write that was cut off spoils nothing. A file that cannot be read is put aside | killed while writing, it opens with the last good one |
| 4.2 Words | Hebrew and English. `Localizable.xcstrings` has 113 texts *(measured)*: a tool in the build makes both `strings.xml` from it, so that a text is written once. The Hebrew folder is `values-iw` | no text on the screen is only in one language |
| 4.3 Loading screen | the pictures in `Data/Loading`, and what is loaded so far | the first picture is there within a second |
| 4.4 Map | `CityMap.swift`, `CityView.swift`, `city.mesh`: the city, its pins, the credit of the map always visible. On the low level the city is thinned, 0.6 M triangles are too many | every place that is built opens from its pin |
| 4.5 Steering | stick, then strokes (`TouchPad.swift`), then tilt (`Tilt.swift`, `Lean.swift`). Tilt from the gravity sensor or the accelerometer alone. It is noisier than a gyroscope, so it needs its own easing. Keyboard and controller as in `Device.swift` | the recordings of all three ways pass (they do now), and each was played on the 15C |
| 4.6 Sound | 22 files, 3.3 MB *(measured)*. Short ones in `SoundPool`: how loud, and left or right, worked out from the place, as `Feel.swift` brings them to the ear. Birds, wind and music in a loop | a kitten can be found by ear, no sound is late by more than a frame or two, and all stop when a call comes in |
| 4.7 Vibration | jump, landing, claws, purring: `VibrationEffect` (from Android 8, our lowest). Without strength control only short taps | none on a phone that has it switched off |
| 4.8 Lesson | `Lesson.swift` | the first run on a new phone can be finished without a word from us |
| 4.9 Pause, result, album | as the iPhone version has them at that moment | the same buttons in the same order |
| 4.10 Evening, free roaming | after the iPhone version has finished them. Free roaming only on the middle level and up, until it holds 30 on the 15C | |

## Step 5. Weight

Play's limits, by what is downloaded ([Play](https://support.google.com/googleplay/android-developer/answer/9859372?hl=en), read in December 2026): the base 500 MB, one asset pack 1.5 GB, all that comes at once 4 GB, packs that come later 30 GB. Above 200 MB a player on mobile data gets a warning that can be passed. So nothing forbids our size, and the aim of **about 150 MB** at first is ours: it stays below that warning.

| | Weight today *(measured Dec 31, from the files the build copies)* |
|---|---|
| Shared pictures | 14.4 MB as JPEG and PNG |
| The cat, the city map, loading pictures, courses, sound | 1.9 + 9.4 + 4.6 + 2.7 + 3.6 MB |
| The others (dove 1.8, pigeons 2.3, people 6.6) | 10.7 MB |
| Each place, with its things, sheet and map | 1: 20.7, 7: 35.7, 5: 33.3, 2: 37.9 MB |
| **Assets with Nahlaot alone** | **about 68 MB** |
| **Assets with all four places of today** | **about 175 MB**, before the app itself |

Squeezing the packs again buys nothing *(measured)*: opening each place,
the city and the others and closing them again with deflate at its best
gives back the same size, 0.0% (the dove alone gives 0.2%, 4 KB), so they
stay stored uncompressed in the APK and the install does not pay to squeeze
what is already squeezed. The pictures are the same story in the other
direction: the gated ASTC form (`-PastcPictures=true`) is for the phone's
memory, and beside the JPEG and PNG files it makes the APK bigger, not
smaller; for the store it wants Play's texture compression targeting, so a
phone that reads ASTC is sent only the ASTC form.

- **At first (install-time):** the app, all that is shared, the others, the
  map, and Nahlaot: about 68 MB of assets, well under the 150 MB aim and
  the 200 MB warning.
- **Fast-follow:** the Old City (7, 35.7 MB), the next place in the order of
  a visit, arriving in the background while Nahlaot is played.
- **On-demand:** Yemin Moshe (5, 33.3 MB), the Ramparts Walk (2, 37.9 MB),
  and every later place as a pack of its own. Its pin on the map shows how
  far it is, and touching it brings it first. Packs can be deleted by the
  system: ask where they are every time, never keep the path.
- Packs exist only for an app that came from Play, in an app bundle. That
  wants the signing key and the Play account of step 7, which are Idan's,
  so the packs themselves are not begun: what is built today is the same
  split for a hand-installed APK, which carries its places inside - the
  test build takes the list of places as a Gradle property
  (`-Pplaces=1,7`, the rest in boxes) and can leave the others out
  (`-Pothers=false`). When Play comes, each place's files move from the
  base assets into its pack unchanged, and the app asks Play Asset Delivery
  where a place is instead of opening it from the assets.

**Done when** a phone that was installed from Play's internal test in flight mode after the first download can play Nahlaot, and a second place arrives while the first is played.

## Step 6. The same game on both

| Shared, from one file | Made for each |
|---|---|
| courses, shapes, pictures, light, cat, sounds (`ios/Data`, `ios/Sound`) | the drawing, the hands, sound, vibration, saving, screens |
| the 36 recorded runs (`ios/tools/linux/runs`) | the rules, written twice and proven by the recordings |
| texts (`Localizable.xcstrings`) | |

How it is kept the same:

1. **A rule is changed in Swift first**, with new recordings. Never in Kotlin alone.
2. At the start of every piece of work here: merge `claude/native-ios-game` into `claude/android` (merge, not rebase: the branch is public), and run the tests. A recording that fails names the rule that has to be ported.
3. `ios/` is not changed on this branch. What Android needs from there (a lighter hero, the bones of a run, a lighter place) is written in TASKS.md and asked of the iPhone side.
4. Of `ios/JerusalemCat/Play` (2,599 lines) about 1,030 are in Kotlin: Maths, Course, Rail, Runner, Pilot, Score, CourseCamera and the Thumb of Troop *(measured)*. The rest is ported when a step needs it, whole files at a time, with the same names.
5. **The living figures to come** (gazelles, birds, people and vehicles with a goal, a pace and an answer to the cat) will be written in `Play/`, without Apple in them. They need recordings of their own before they are ported: where each figure is, every so many steps, with fixed luck. Ask for them when the first one is finished, not after the last.
6. Physics of fruit, jugs and cloths answers the cat and never blocks it, so it needs no recording, only the same numbers.

**Done when** a change of a rule on the iPhone side turns the Android test red by itself.

## Step 7. Building, installing, signing

**Now:** a push to `claude/android` that touches the app is tested and built by `.github/workflows/android.yml` in about a minute and a half. The APK is an artifact of the run for 30 days, and only somebody who is signed in to GitHub can fetch it. The versions belong together, because Filament 1.82 asks for them: Android plugin 9.2.1, Gradle 9.4.1, Kotlin 2.4.0, SDK 37 *(measured)*. Change one only with a green build. Google's servers may be closed to an agent's own machine: then the rules and the code are checked there against the libraries from Maven Central, and only GitHub makes the APK.

**Weak point:** every run signs with a new debug key, so the old app has to be removed before a newer one goes in, and the saved game goes with it.

**For a signed version** all of this is Idan's to do or to decide, and none of it is begun:

1. A key that stays. Idan makes it, with a life of more than 25 years, and keeps it **outside the repository**, which is public. In GitHub only as a secret of the repository, and only in a workflow that others' code cannot start.
2. Either a Play developer account, with Idan's identity, the terms and a payment, or installing by hand.
   - **Play:** an app bundle, not an APK, with Play App Signing: Google keeps the key of the app, and a lost upload key can be replaced ([Android](https://developer.android.com/studio/publish/app-signing)). New apps have to aim at Android 16, SDK 36, since August 31, 2026 ([Play](https://support.google.com/googleplay/android-developer/answer/11926878?hl=en)). We do.
   - **By hand:** since September 30, 2026 Android blocks apps of developers who are not registered in four countries, and from 2027 in more. A free account for hobbyists serves up to 20 devices, and installing by cable stays open ([Android](https://android-developers.googleblog.com/2026/03/android-developer-verification-rolling-out-to-all-developers.html)). When it reaches Israel is not known. Look again before giving the game to others.
3. A release build: shrunk code, with rules that keep Filament and the serializer, and the 36 recordings run against it once.
4. Android TV is not planned. Tablets come by themselves; look at them once.

**Done when** a newer version goes in over the older one and the saved game is still there.

## Not decided

| Question | Who | What it waits for |
|---|---|---|
| Whether the 15C can carry the full hero with 8 to 12 layers, or a light hero is needed | measured, then Idan's eye | trial 3.2 |
| Whether places need a lighter version of their shapes for Android | measured | step 2.6 |
| How far to go before the iPhone version is finished | Idan. The iPhone comes first | step 1 |
| Play, or installing by hand | Idan: account, terms, money, key | not before step 4 |
| A second set of pictures in ETC2 | us | the store |

## Where this comes from

Gemini wrote the research (Dec 30) and the first Kotlin. Taken from it: Filament, 8 to 12 layers of fur, fur as the largest risk, the shadows by level, the facts of the phone that Xiaomi does not list. **Corrected here:** a `.mesh` cannot be read as it is (2.2), Play's limits were missing (5), and the versions had to be newer (7).
