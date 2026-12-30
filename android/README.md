# The Android app

The native game for Android: Kotlin, drawn by [Filament](https://github.com/google/filament). It reads the same courses as the iPhone game and passes the same recorded runs. The phone to aim at is a weak one, the Xiaomi Redmi 15C. What is done and what is next: **Android** in [TASKS.md](../TASKS.md).

Now it is a trial: course 1, Nahlaot, in plain boxes. It is there to feel the stick and the jump and to measure the frames, not to look at.

## Play it

- The right thumb leads with a stick that appears where it lands, the arrow on the left jumps, and holding it in the air glides.
- Orange is the cat, red cubes are all there is to collect, grey and brown boxes on the roofs are what it bumps into.
- At the top: pomegranates, hearts, the pictures drawn in the last second, and the longest wait between two of them in milliseconds.
- After the house, or without hearts, a touch starts again.

## Get the APK

Every push to `claude/android` that touches the app is tested and built by GitHub ([android.yml](../.github/workflows/android.yml)).

1. On the phone, signed in to GitHub: the repository, **Actions**, **Android**, the newest green run.
2. Under **Artifacts**, touch `jerusalem-cat.apk`. It is kept for 30 days.
3. Open the file, and allow the browser to install apps when Android asks.

Each build is signed with a new debug key, so remove the old app before installing a newer one.

## Build it yourself

Java 17 and the Android SDK (platform 37). In this folder:

```sh
./gradlew testDebugUnitTest assembleDebug
```

The APK is `app/build/outputs/apk/debug/app-debug.apk`.

## What is where

| Folder in `app/src` | What |
|---|---|
| `main/kotlin/com/jerusalemcat/play` | the rules, line by line from `ios/JerusalemCat/Play`. No Android in them |
| `main/kotlin/com/idanmoshe/jerusalemcat` | the app: `Run` is a run of sixty steps a second at any rate of the screen, `Boxes` makes the points, `Picture` is all of Filament, `HandsView` the thumbs |
| `test` | the 36 recorded runs from `ios/tools/linux/runs`: every place within a centimetre, and the same events and score. Also that no jump is lost on a fast screen, that a run ends, and that every box is seen from outside |

The courses are copied from `ios/Data/Courses` when the app is built. Never keep a second copy of them here.
