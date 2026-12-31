# Android handoff - stopped Dec 31, 2026, 12:20 Israel

Idan stopped the work and will continue with another agent. This file is
the exact state. Agent: Pixel (Muse by Meta).

## Branch and build

- Branch: `claude/android`. Head before this handoff commit: `6c41759`
  ("Android: the others, the lesson check and the weight").
- CI: run #25 on `6c41759` SUCCESS, 2m 24s, testDebugUnitTest +
  assembleDebug on the runner:
  https://github.com/idanmos/jerusalem-cat/actions/runs/52945731503
- APK: `jerusalem-cat.apk` artifact in that run, 169 MB as shown,
  digest sha256:c6723cf05b4d95847750e679898fa91e7c122b00a398407a1344c2f8a3c6bf4a.
  Signed-in GitHub needed to download. Uninstall the old debug build
  first (each build has a new debug key), then install, allow installs
  from the browser.
- Earlier smaller APK: run #23 on `a3f276f`, 57,258,570 bytes,
  sha256 4d2eb5f3348a3037c6e9110049ad42d4521166d1d73f4518a3a5187baab9fff4,
  https://github.com/idanmos/jerusalem-cat/actions/runs/52939868672
- Tests: 82 unit tests pass locally at places milestone, 36 recorded
  runs among them (farthest deviation about 0.00008 m); CI runs the
  unit tests on every push and #25 passed. OthersTest added in 6c41759.
- NOT tested: anything on the Xiaomi Redmi 15C. No FPS, touch, tilt,
  controller, sound, vibration, map or real-place numbers exist.

## Done

- Real merge of iOS incl. binaries: PR #3 merged as `396a8b5`, iOS at
  `190677b`; `ios/Data/Nahlaot.mesh` deleted. iOS moved far past that
  since (lanes/milestones); re-merge is owed, see below.
- Plain boxes + FPS meter default (Xiaomi gate test), volume up = real
  place, volume down = fur layers 6/8/10/12.
- Real places 1, 7, 5, 2 (plan order) with baked light, 27 surface
  materials, pictures, quality Low/Middle/High, course things, flat
  roofs, glow lanterns and kits, both secrets of 5 and 7 drawn. One
  place held open at a time. Assets copied from `ios/Data` in the
  build, no second copy in the repo.
- Cat with cape and fur layers (about 82k triangles at 10 layers).
- Loading screen, city map with pins/credit (OpenStreetMap + Overture,
  clickable), pause/out/result, saving same save.json, catalog words
  HE/EN, stick/strokes/tilt/keyboard/controller, sound, vibration,
  joystick explanation only at start.
- Others (3.4): kittens, dove, flocks, people on footpaths in the real
  place, cheaper on Low. Lesson check (4.8): joystick only.
- Weight (step 5): measured, asset-pack split written in
  docs/android-plan.md; hand-installed APK takes -Pplaces/-Pothers.
- CI root causes fixed: matc needs GLIBC 2.43 (build downloads pinned
  glibc, runs matc through its loader); build script `java` is the
  extension, not the package (that hid every failure runs #6-#22);
  asset Sync tasks swept each other (now Copy + fixed order). Failure
  annotation in settings.gradle.kts names the failing task in run
  annotations, readable without sign-in. Keep it.

## Not done / in progress

- In progress when stopped: nothing half-written; 6c41759 was complete
  and pushed, CI green. Next planned: re-merge current iOS branch
  (album, evening/roaming 4.10, market join, ceramic screens if landed
  there), then remaining plan steps 6 (same game both) and 7 (release
  build prep; signing/stores are Idan's alone).
- Real places beyond 1,7,5,2 not in APK (weight); asset packs not built.
- Album: none on Android (iOS had none at 190677b; check current iOS).
- Roaming/evening on Android: not built (map pin disabled).

## Known bugs / risks

- `hooves.wav` named by Feel.swift, missing from ios/Sound, tolerated.
- awning4-6 were missing from the pack pre-merge; re-baked since.
- Map-first flow: Idan lands on map, chosen pin initially course 4 per
  Save.order, not straight into course 1 boxes for the gate test.
- City rendering/thinning, 43 MB city inflate, landscape/RTL, ASTC
  (off by default, -PastcPictures=true), quality calibration, tilt in
  landscape, controller axes, WASD on Hebrew layout: all unmeasured.
- APK grew to 169 MB with places+others; asset-pack split is written
  but not implemented.

## Waiting on Idan

- Xiaomi test numbers and the steady-30 gate decision.
- Signing key, Play account, payments. Cat name Tai Lung rights check.
- New instruction before restarting game work (stopped Dec 31 12:20).

## Working rules that matter

- Meaningful bundled commits only, one push per milestone; no small or
  note commits, no per-file connector calls (Idan, Dec 31 11:37-11:39).
- Attribution exactly: Agent: Pixel (Muse by Meta).
- Never force-push, never main (publishes the website), map credit
  stays, public repo: no personal details/keys/device media.
- Android reads ios/Data, never a second copy. No task groups while
  loading on iOS. Only Idan tests on a device; never claim otherwise.
