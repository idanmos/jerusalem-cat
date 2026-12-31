# The Android app

The native game for Android: Kotlin, drawn by [Filament](https://github.com/google/filament). It reads the same courses as the iPhone game and passes the same recorded runs. The phone to aim at is a weak one, the Xiaomi Redmi 15C. What is done and what is next: **Android** in [TASKS.md](../TASKS.md).

Now it is a trial: course 1, Nahlaot, in plain boxes, and behind volume up the real place with its baked light, surfaces and pictures, the cat with fur in layers, saving, sound and vibration. The boxes are still what it opens with, so the first test on the Xiaomi measures the same thing as before: the stick, the jump and the frames. Nothing here has run on a phone yet (Dec 31).

## Play it

- The right thumb leads with a stick that appears where it lands, the arrow on the left jumps, and holding it in the air glides.
- Orange is the cat, red cubes are all there is to collect, grey and brown boxes on the roofs are what it bumps into.
- At the top: pomegranates, hearts, the pictures drawn in the last second, and the longest wait between two of them in milliseconds.
- After the house, or without hearts, a touch starts again.
- Volume up switches between the plain boxes and the real place, and starts the run again; the line at the top says which of the two is on. The boxes are what it opens with. In the real place the surfaces and pictures are bound where they are ready, the cat has fur (volume down walks 6/8/10/12 layers), and the things of the course stand in their real shapes where the pack has them. The first switch to the real place takes a moment: its shapes are read then, and only then.

## Get the APK

Every push to `claude/android` that touches the app is tested and built by GitHub ([android.yml](../.github/workflows/android.yml)).

1. On the phone, signed in to GitHub: the repository, **Actions**, **Android**, the newest green run.
2. Under **Artifacts**, touch `jerusalem-cat.apk`. It is kept for 30 days.
3. Open the file, and allow the browser to install apps when Android asks.

Each build is signed with a new debug key, so remove the old app before installing a newer one.

## Build it yourself

Java 17, the Android SDK (platform 37), and `matc`, which makes the materials in `materials/` while the app is built. `matc` has to come from the Filament release of exactly the same version as the library in `app/build.gradle.kts`, now [v1.82.0](https://github.com/google/filament/releases/tag/v1.82.0): take the archive for your computer (`filament-v1.82.0-linux.tgz`, `filament-v1.82.0-mac.tgz` or `filament-v1.82.0-windows.tgz`), open it, and point `FILAMENT_MATC` at `filament/bin/matc` inside it. Or put `matc` at `tools/filament/bin/matc` in this folder, or on the `PATH`. If it is nowhere, the build takes `matc` from that pinned release into its build folder by itself; the phone never makes a material itself.

In this folder:

```sh
FILAMENT_MATC=/path/to/filament/bin/matc ./gradlew testDebugUnitTest assembleDebug
```

The APK is `app/build/outputs/apk/debug/app-debug.apk`.

## What is where

| Folder in `app/src` | What |
|---|---|
| `main/kotlin/com/jerusalemcat/play` | the rules, line by line from `ios/JerusalemCat/Play`. No Android in them |
| `main/kotlin/com/idanmoshe/jerusalemcat` | the app: `Run` is a run of sixty steps a second at any rate of the screen, `Boxes` makes the points of the boxes, `Pack` reads a place and turns its points into Filament's, `Picture` is all of Filament, `HandsView` the thumbs |
| `test` | the 36 recorded runs from `ios/tools/linux/runs`: every place within a centimetre, and the same events and score. Also that no jump is lost on a fast screen, that a run ends, and that every box is seen from outside |

The courses are copied from `ios/Data/Courses` and the shape of course 1 from `ios/Data/Places/1.mesh` when the app is built. Never keep a second copy of them here. The materials in `materials/` are compiled by `matc` into the APK when the app is built; never keep a compiled `.filamat` here either.
