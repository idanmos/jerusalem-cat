# Native verification

From the repository root with full Xcode and the Metal toolchain active. The Jan 2 host used macOS 27.0.1 on Apple Silicon, Xcode 27.3, Swift 6.4.4 and SDK 27.3. There is one JerusalemCat scheme, no Swift package dependency and no XCTest or UI test target. The app uses Swift 6. The independent simulation scripts still request Swift 5 compatibility where specified.

```sh
xcodebuild -list -project ios/JerusalemCat.xcodeproj
python3 ios/tools/audit.py
python3 ios/tools/check-fixtures.py
python3 ios/tools/native-regressions.py --swift
sh ios/tools/verify-native.sh
for destination in 'generic/platform=iOS Simulator' 'generic/platform=iOS' 'generic/platform=tvOS' 'platform=macOS,arch=arm64'; do
    xcodebuild -project ios/JerusalemCat.xcodeproj -scheme JerusalemCat -configuration Debug -destination "$destination" CODE_SIGNING_ALLOWED=NO build || exit 1
done
xcodebuild -project ios/JerusalemCat.xcodeproj -scheme JerusalemCat -configuration Release -destination 'generic/platform=iOS' CODE_SIGNING_ALLOWED=NO build
```

To replay a single scenario with the portable SIMD shim on the Mac, use a new work directory. See [app guide](../ios/README.md) for generator prerequisites and recording tools.

```sh
work=$(mktemp -d)
sh ios/tools/linux/run.sh "$work"
"$work/play" ios/Data/Nahlaot.json bench "$work"
"$work/play" ios/Data/Nahlaot.json kitten "$work"
"$work/play" ios/Data/Nahlaot.json camera "$work"
```

## Ground contact in the whole visit

Preview 43 adds groundCorner to every kitten invocation. It uses a synthetic trail on x = 14.5, the leader and companion positions from the first failing visit, and a stationary obstacle near (14.79, −0.15, 12.96). Cross 20, 30, 60 and 120 Hz with three lateral offsets and three body settings (empty, street cat, pedestrian). Require more than one metre of progress within six seconds and no hidden rescue. Ten standalone Swift 6 runs of this matrix all failed against 521298d, while the new follower cleared all 360 cases. This isolates the corner behaviour. The full visit still uses live traffic.

A second delay captured in the focused scenario before the change occurred at 152.9 s near (26.40, −0.21, 8.07). The follower stayed beside the same body at (26.72, −0.21, 8.47) while its trail index switched between 1965 and 1946. OtherCat now measures displacement independently of trail selection. A grounded follower separated by more than 3.2 m can attempt a short detour after 0.55 s within 30 cm, only when close to a wall and a body. It checks support and uses ordinary walking and contact resolution. This does not change the six-second idle threshold or the park wall descent.

Use `GROUND_RUNS=20 zsh ios/tools/scenarios.sh "$(mktemp -d)" kitten seam` to repeat whole visit 20 Hz, full stick, sweep seed 0 (Trip seed 2010). Every run uses a new crowd and the original player inputs, trail, calls and pass criteria. The summary reports the closest found kitten to (15.0054, −0.1488, 13.0288) anywhere in the visit and the longest idle timer within a metre. The first delay prints up to eight seconds of prior half-second samples plus the fault frame. Inspect the trail index, follower state, heading, positions, nearby bodies and wall correction. The trace is diagnostic and does not reconstruct crowd randomness from a seed. Keep the full sweep separate.

## Follower contact near the park

Preview 42 adds parkDescent to both kitten modes. A stationary leader at the recorded position alone allowed an immediate descent. A synthetic second cat at (−5.36, 0.58, −37.38) reproduced a switch of direction on every step as each cat blocked the other side. The original trace did not record that second position. Run the same follower from the roof at (−6, 6.319, −37.07) at 20, 30, 60 and 120 Hz. Require actual wall contact, no six-second stall, supported ground, clearance from both cats and no rescue. The pre-fix player failed all four rates. The corrected Swift 6 fixture passed twelve repeats at each rate.

Run the targeted player separately from the full sweep. The first command compiles the macOS player and runs the cabinet and park checks before the focused visits.

```sh
work=$(mktemp -d)
LANDING_RUNS=25 zsh ios/tools/scenarios.sh "$work" kitten
SEEDS=2 "$work/play" ios/Data/Nahlaot.json kitten "$work" > "$work/wide.txt"
```

Inspect kitten.txt for the first failed visit. The focused run stops on a fault. Each visit also prints the nearest found kitten to (−5.40, 1.36, −37.05) within five seconds of 503.10 s. The same newcomer seed generates different paths as the crowd varies. Compare the leader with the original position (−5.37, 0.63, −36.60) before counting a similar landing. A nearby sample alone cannot establish a stall.

Both modes append contact details at the first left-behind fault per trip. The wall probe uses a 20 cm radius on a copy of the position. Nearby bodies include outdoor pedestrians and street cats within three metres. Review the state, floor, timers and all kitten positions before adjusting movement. Keep the full sweep and market checks separate from the focused result.

## Round trip through the market

Run `zsh ios/tools/scenarios.sh "$(mktemp -d)" seam camera courtyard` on macOS. The default scenario list includes `seam`. Keep the mesh beside the JSON in its normal Data layout. Read the three market rows in seam.txt and the exit code for each scenario.

- At each of 30, 60 and 120 simulated steps per second, the same walker must reach 36 targets across Agrippas, through Mahane Yehuda and back. Keep maximum wall penetration below 1 cm and floor discrepancy below 10 cm.
- Sample the middle camera on every step. Require zero cuts, zero samples inside geometry or below the clearance limit and less than 0.4% of time each for occlusion and leaving the portrait frame. No continuous occlusion may reach 0.6 seconds.
- Inspect the turns near X −80 and −121 along Z −191. A side correction can put the lens beside a raised surface. Compare vertical motion and clipping in both directions. Test both one and three kittens. Each stays within 10 m without hidden recovery. The solo kitten must finish within 3.2 m immediately and both groups must be within 3.2 m after two seconds at rest. The scripted route excludes moving crowds. A simulation rate says nothing about achieved GPU frame rate.

## Visual smoke

Open ios/JerusalemCat.xcodeproj in Xcode, use JerusalemCat on an iPhone simulator. Remove launch overrides for ordinary play. Simulator-only CATSCREEN values include paused, map, races, race, album, settings, playing and home. NOHUD=1 hides exploration controls. For automated loading use CATSCREEN=tourRaces with an isolated simulator save. Expect twelve Race loaded messages with zero issues, then Race tour returned to Nahlaot. This checks the stage and album, not the final scores or every touch. Check English and Hebrew, both orientations, compact and large screens, island and home bar. Verify the top counter does not touch Pause including a bonus crown.

## Device matrix

Only install when authorized. The owner launches the game. Never uninstall over a live save. Keep team overrides, identifiers and logs private. Test on the primary iPhone 18 Pro Max and a smaller supported iPhone before a release. Repeat on iPad, keyboard, controller and TV remote before claiming those targets.

1. Upgrade an old save and compare the album. Wait 30 seconds with hands off. Walk without touching the camera, orbit manually, toggle auto turn and vibration separately, restart, disable both during a purr and pause. Check normal translation and necessary collision correction separately from drift.
2. Approach chairs, crates and a tank from 16 headings and several distances. Stand, walk, run, free-jump, hold two seconds, release before and after contact, reverse and jump away. Look at four paws, muzzle, tail and the ground shadow. Repeat on a wall-backed bench, curb, tree fork, narrow rail, parapet, overlapping tiles and low ceiling. Move, tip and remove support in flight. Record false acceptance, refusal, time to control, drift, invalid numbers and trapping. Repeat falls, successive jumps and recovery.
3. Climb and descend an entire courtyard both ways, including the cabinet corner near (-5.42, -31.57), at night and by day. Check kitten separation, contact, visible rescue and the next session. Check a narrow alley and the well for hiding, sudden zoom or cuts. Inspect the cape while standing, turning, falling, gliding and sitting.
4. Switch tabs repeatedly. Enter and finish a race, restart it, then return to exploration. Compare records and discoveries on relaunch. Verify sound interruption, mute, background, tilt, one hand, left hand, VoiceOver, Reduce Motion and larger type.
5. Run a ten-minute Release route from a cold start. Repeat three times at fixed brightness and similar thermal state. Capture median, p95 and p99 frame time, frames over 16.7 and 33.3 ms, load time and peak/residual memory after ten map switches. Use Instruments Time Profiler, Allocations/Leaks, Metal System Trace and Energy Log. Compare GPU time, draw calls, entities, material count, texture residency, shadow and fur cost, CPU waits, battery and thermal changes. Retrieve pace using ios/tools/pace.sh with private device and bundle arguments. Hold 120 Hz work until sustained 60 is demonstrated.

The tests span 20/30/60/90/120 Hz and irregular timing in selected scenarios. The complete object by input by rate matrix remains open. Never infer phone FPS from simulation throughput. Existing random occupants can change a run. Preserve failing coordinates and repeat before attributing a change.
