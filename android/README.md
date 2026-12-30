# The Android app

The native game for Android: Kotlin, drawn by [Filament](https://github.com/google/filament). It reads the same courses as the iPhone game and passes the same recorded runs. The phone to aim at is a weak one, the Xiaomi Redmi 15C. What is done and what is next: **Android** in [TASKS.md](../TASKS.md).

Now it is a placeholder: it runs five seconds of course 1 and writes where the cat got to.

## Get the APK

Every push to `claude/android` that touches the app is tested and built by GitHub ([android.yml](../.github/workflows/android.yml)).

1. On the phone, signed in to GitHub: the repository, **Actions**, **Android**, the newest green run.
2. Under **Artifacts**, touch `jerusalem-cat.apk`. It is kept for 30 days.
3. Open the file, and allow the browser to install apps when Android asks.

Each build is signed with a new debug key, so remove the old app before installing a newer one.

## Build it yourself

Java 17 and the Android SDK (platform 36). In this folder:

```sh
./gradlew testDebugUnitTest assembleDebug
```

The APK is `app/build/outputs/apk/debug/app-debug.apk`.

## What is where

| Folder in `app/src` | What |
|---|---|
| `main/kotlin/com/jerusalemcat/play` | the rules, line by line from `ios/JerusalemCat/Play`. No Android in them |
| `main/kotlin/com/idanmoshe/jerusalemcat` | the app |
| `test` | the 36 recorded runs from `ios/tools/linux/runs`: every place within a centimetre, and the same events and score |

The courses are copied from `ios/Data/Courses` when the app is built. Never keep a second copy of them here.
