# Jerusalem Cat | Native handoff

Codex, 2 January 2027. Native home is `claude/native-ios-game`. Open `ios/JerusalemCat.xcodeproj`, scheme JerusalemCat. Latest installed source is `e3e0ed7`. Read [AGENTS](../AGENTS.md) and claim work in [TASKS](../TASKS.md), the only active queue. Check the current branch and upstream before editing. Leave owner metadata in place.

Explore Nahlaot, Agrippas and Mahane Yehuda as an orange cat and bring three kittens home. Default free exploration has no timer. Optional races live on the map. Work through the [testing guide](TESTING.md) and [integration decisions](INTEGRATION_REPORT.md). The [art review](ART_DIRECTION.md) separates the prototype from future work. The owner launches physical installs personally.

Preview 44, January 2. Codex built and signed 87e06af. World.swift and Surfaces.metal now open wooden market counters around the hero. The Hebrew middle-view Simulator sequence in ROAMING.md showed the cat through both displays. Fruit still overlapped part of the tail at one angle. A temporary four-heading camera probe reported zero hidden frames even before the fix. Its 60 m mesh limit makes rendered verification essential. No device timing or physical play. Device unavailable, last confirmed install 39. Install the latest tested build only when home availability is confirmed and never launch it on the phone.

Preview 43, January 2. Codex added GROUND_RUNS in 57b5d8c, then the grounded bypass and groundCorner in dfefcdb (OtherCat.swift and kitten.swift). See TESTING.md. Before the fix one of 73 visits flagged a second corner. The synthetic Swift 6 matrix failed 10/10 runs on 521298d and passed all 360 cases after the fix. Three batches of GROUND_RUNS=25 passed. SEEDS=2 zsh ios/tools/scenarios.sh with kitten and seam passed all 120 trips, 64 solo returns, 200 placements, 12 whole visits and the 36-point market round trip at each rate. These are samples with fresh crowd movement. Both previews passed xcodebuild Simulator and iOS Debug, signed iOS Release, strict codesign and native-regressions.py --swift.

Preview 42, January 2. Codex built and signed 521298d. OtherCat.swift maintains the kitten's lateral direction past a crowded landing. The new parkDescent in kitten.swift failed on the previous code at all four rates and passed 48 controlled descents after the change. The second cat is synthetic. See TESTING.md. Simulator and device Debug, Release, strict codesign, native-regressions.py --swift and LANDING_RUNS=25 passed. The seam passed with one and three kittens. See ROAMING.md for stall return and the separate camera occlusion at x = −89. Device unavailable. Preview 39 remains installed as last verified. Preview 42 has an open test failure.

SEEDS=2 zsh ios/tools/scenarios.sh with kitten and seam returned failure for kitten. All 120 trips, 64 solo returns, 200 placements and 12 whole visits completed. Whole visit 20 Hz, stick 1, seed 0 recorded one ground idle at 174.006 s. Kitten 1 at (15.0054, −0.1488, 13.0288) touched a wall with a body at (14.7902, −0.1488, 12.9579). Hero at (9.2599, −0.2886, 41.1687). A fresh trail containing only the stationary hero plus the two preceding positions as obstacles did not reproduce it in 144 Swift 6 probes at four rates with no body or radius 0.18 or 0.24. Maximum time to move a metre was 4.26 s. Next capture the preceding trail and moving crowd before changing ground motion.

Codex, January 2. Test player cdd41bd adds LANDING_RUNS and first delay contact details in ios/tools/linux/kitten.swift. Reproduction in docs/TESTING.md. The macOS build and 25 ten-minute newcomer 19 visits passed. Of 25 closest samples, one kitten came within 0.5 m of the old delay while the hero was 5.75 m from the old leader position. SEEDS=2 passed 120/120 trips, 200/200 isolated placements, 64/64 solo returns and 12/12 whole visits without a recorded fault. The seam player reached 36/36 targets at 30, 60 and 120 Hz with zero camera cuts or wall penetration and no rescues for one or three followers. No change to gameplay, thresholds or signed preview 41. Device unavailable.

Preview 41, January 2. Codex built and signed 911905f. PlayView, Place, Roaming and Game now share a circular street map and a pause shortcut. See docs/ROAMING.md for reproduction. Hebrew portrait Simulator captures covered a lane and market. CATSCREEN=tourStreetMap restored the same visit and coordinates. native-regressions.py --swift, xcodebuild Simulator Debug and iOS Debug and Release, and codesign --verify --strict passed. Device unavailable. Preview 39 remains the last confirmed install. When home availability is confirmed, install the latest tested build without launch and verify its version. Touch and frame pacing remain unverified on hardware.

Preview 40, January 2. Codex built and signed 309baed. Simulator captures at 14:00 and 21:00 on the same market lane show the lamp pool on stone and coat after dark. Device unavailable during install. Preview 39 is the last confirmed phone version. Only install the latest tested build when home availability is confirmed. Never launch on the phone. Verify the installed build before updating this ledger.

Preview 39, January 2. Codex installed signed Release e3e0ed7 and verified the installed build with devicectl without launch. Preview 38 was internal. Strict signature and roaming mesh comparison passed. The final portable player passed the map, 36 recordings and 40 sprint scenarios on each of four screen shapes. Camera framing and position dot were inspected on Simulator. Debug builds on Mac and tvOS preceded the last cabinet adjustment. The phone timing file predates preview 35. No physical play result yet.

Codex, January 2. Added a following kitten to the seam scenario in linux/main.swift. Optimized Swift ran the round trip at 30, 60 and 120 Hz with 36 targets each, peak gap 4.25 m, final gap under 0.87 m and no hidden rescue. Next check support at the park step and a full group.

Codex, January 2. Walker and OtherCat now restore a grounded kitten’s paw height after lateral contact, limited to an ordinary step and available headroom. Added the park step to linux/kitten.swift at 20, 30, 60 and 120 Hz. Debug and signed Release 38 built. Kitten, bench, courtyard, home, feel and seam passed. A temporary pointed Trip.newcomer 15 probe passed 32/32 with the new code. Random crowds still vary. Investigate three followers drifting 12.1 m behind at Agrippas.

Codex, January 2. Added the walking route to CityView, CityMap and MapScreen. Game exposes the paused cat location. The seam test shares the same street coordinates. Simulator Debug built. Checked Hebrew and English portraits, plus a paused Hebrew market visit with a position dot. The map simulation kept all points in frame for both directions and four aspect ratios. The audit found 226 bilingual entries. Check group spacing next.

Codex, January 2. OtherCat now narrows the group on level streets and restores space as levels diverge. Walker resolves embedded grounded contact after crowd corrections. Added the cabinet regression to kitten.swift and three simultaneous followers to the seam run. Full kitten passed, including 60 trips and 200 placements. A temporary ten-minute pointed newcomer 15 probe passed 20/20 after the cabinet fix. Prior trials saw rare unsupported contact and recovery, so mixed crowd runs remain open. Debug and signed Release 39 built. The round trip peaked at 7.82 m from 12.11 m before, with all three within 0.47 m two seconds after arrival at all rates and no hidden rescue. Next verify installation and profile the same walk after device play.

Codex, January 2. The wider SEEDS=2 kitten sweep finished 120/120 trips, 64/64 solo returns and 12/12 whole visits but failed one idle limit for newcomer 19 at 503.10 s near (−5.40, 1.36, −37.05). Investigate a blocked landing. Simulator 39 returned from all twelve races with the album intact. The 21:00 market capture was dark. Corrected the rectangular ground dimensions in lamps.py and separated imported baked light from local park emitters using the origin tags in connect-market.py. The historical b357038 bake.cpp writes continuous lantern irradiance to imported vertices. lamps.py --check verified 1,098,780 imported samples and the local fixtures. Next restore use of the ground bake at night.

Codex, January 2. World.swift and Surfaces.metal share the existing rectangular light texture with fur and wool. The ground and coat sample lantern intensity from the blue channel beyond the Nahlaot square. Source and capture protocol in ROAMING.md. Simulator and iOS Debug, signed Release 40, strict signature and Swift native regressions passed. A temporary Trip.newcomer 19 probe passed 20/20. The earlier delay is unresolved. Verify installation next.

Preview 37, January 2. Codex installed signed Release b437440 and verified build 37 without launch. iOS Debug, Release, strict signature, mesh comparison, fixture checks, audit and native Swift regressions passed. Mac and tvOS Debug builds passed before the camera change. The final seam, camera, courtyard, bench, feel, home and kitten scenarios passed once. Kitten included 60 trips, 32 solo returns, eight complete visits and 200 placements. A separate local probe of newcomer 15 passed 13/15. Two trials flagged low support near (0.56, 0.44, −30.6) after 467 and 503 seconds. The earlier cabinet wait did not recur. Neither intermittent fault is closed. No new phone timing data.

Preview 37 follow-up, reproduce the intermittent follower contacts using [TASKS](../TASKS.md#next). Use the [device matrix](TESTING.md#device-matrix) for private timing after owner play.

Codex, January 2. FollowCamera checks 25 cm above the lens after lateral corrections and anticipates a raised edge by up to 70 ms or 45 cm. Added seam to scenarios.sh and verify-native.sh with the camera.swift geometry checks. See TESTING.md for the command. Before the change the route recorded 3, 14 and 31 low samples at 30, 60 and 120 Hz. Afterward all three reached 36/36 with zero low samples, wall penetration or cuts. Peak 120 Hz jolt measured 27.2 originally, 38.3 with clearance alone and 23.1 with anticipation. The 5,025 s general camera test passed with one cut, 11 mesh overlaps and 0.42 s maximum occlusion. Keep investigating occasional occlusion and the separate newcomer 15 delay near the cabinet in the preview 36 baseline.

Codex, January 2. Updated the native plan, free roaming guide and both READMEs to match 519ded1. Simulator build 36 with CATSCREEN=tourRaces loaded each race 0 through 11 with zero issues and returned to exploration with the album intact. The private pace file still predates preview 35. Check camera visibility along the market route next.

Codex, January 2. The owner prioritizes continuous free exploration wherever built streets meet. Agrippas and the market are connected in preview 35 and later. Pace.swift now saves the build and ten-second scene interval percentiles locally on pause. Simulator Debug built. Swift 6 checks covered empty, single and reversed 100-sample windows. Use pace.sh privately after play. Sustained device performance is unverified.

Codex, January 2. Prepared rectangular light sampling in Surfaces.metal and shop visibility in World.swift (64 m in, 80 m out). connect-market.py combines the street from cbee1b3 with the full bake and contact shapes from b357038. Debug built. Portable linux/main.swift seam now walks both ways. The combined fixture passed 36/36, zero wall depth, up to 6.5 cm of floor difference. Next verify the packaged scene and device load.

Codex, January 2. Connected exploration from Nahlaot across Agrippas to Mahane Yehuda. See [the rebuild notes](ROAMING.md). OtherCat now routes across the whole ground and looks below steep tiled ridges for a descent. SPOTS=200 improved from 196 to 200 arrivals. Round trip 36/36, no wall penetration, peak floor discrepancy 6.5 cm. Debug and Simulator market tour, fixtures, audit and native regressions passed. Camera varied with crowds (0.92 s obstruction on one run, repeat passed). Physical performance remains open. Next check jumps with rescue only in sprints.

Codex, January 2. Game, Run and Score select rescue-only flight for sprints. Runner retains jump height control, the fall penalty and dove recovery. A missed long gap can land on a nearby stationary roof ahead. Full courses and roaming retain cape controls. The test player uses retimed sprint inputs for the shorter jumps. All 40 sprint scenarios and 36 unmodified full replays passed at each of four shapes, including Jaffa, the market cable and 3,390 unobstructed full-course rescue rays per shape. Lesson, audit, Debug, signed Release 36 and strict verification passed. Next verify installation without launch and repeat the tilted roof.

Codex, January 2. OtherCat remembers a blocked roof approach and tries a different exit. The tank-side regression reached home from seven of seven starting headings, up from four. Three optimized kitten runs passed all 200 placements each.

Preview 36, January 2. Codex installed signed Release 519ded1 and verified build 36 on the phone without launching. Debug and Release built, strict signature verification passed. Device feel and frame pacing remain unverified.

Preview 35, January 2. Codex verified build 35 from 2f97483 on the phone without launch. Signed Release and strict signature check passed. The larger street adds 45.6 MB to the mesh. OtherCat now rotates wall probes independently of random calls. Debug and the full kitten scenario passed including 60 trips. An isolated repeat missed one tilted roof at (-10.075, 6.696, 22.578). Recheck varied headings before closing this issue.

Preview 34, January 2. Codex installed the signed Release from fc7433e after confirming the game was closed. The bundle was verified without launch. The owner opens the game. Use local Courtyard34.html for simulator comparisons and Jaffa34.png for the Hebrew sprint cue.

The hero has directional coat detail, shaded ear interiors and eye contours, eased blinks and transient ear turns. Courtyard paving has angle-dependent sky fill and contact shading. Residents sample visibility every 0.16 seconds during attention, tested across the modelled corner at (8.1, 6). Thin geometry may be missed. This checks occlusion only. Street details remain artistic estimates.

Jaffa now names the roof next to the physical arrow. Stick and tilt approaches can already be airborne so there is no extra jump prompt. Derived runs check the advance cue, five-second bonus and grounded return without rescue. Verified the Hebrew strip at frames 310 and 355 on the compact simulator. Removed the temporary replay setup and reinstalled normal Debug. Xcode builds, signature verification, audit, fixtures, native regressions, 36 recordings and 40 sprints per shape across four shapes, birds, lesson, courtyard, bench, keys, models, feel and camera passed. Device frame times, tactile controls and remaining collision issues still need real play.

Preview 33, January 2. Codex installed signed Release `795f336` after verifying the previous game process was absent. The install succeeded and the bundle was present in the device app list. No launch on hardware. The owner prefers periodic installs of meaningful tested improvements and launches the game personally. Check the process list before each install, leave an active game alone and report the changes since the last successful install.

Since installed preview 23, the market gained a cable finish, a full ride credit and live basket feedback. The guide anticipates takeoff. Score messages share a strip with route progress. Rescues lift before crossing, avoid walls and street level, and keep more room above the dove. Eyes respond to lighting and distance. The cape follows the scarf, and manual camera angles survive courtyard landings within the clearance arc. Local Morning33.html contains the ten simulator comparisons.

During the first market ride, Sprint.MarketCue carries the cable percentage. RunView displays a gold bar and the two-second incentive, with a shorter fallback and a spoken percentage. The timer only shows the credit after a natural release. Matched 0-swipe at 1456, 1510, 1580 and 1606 on the 375-point iPhone SE Simulator. Also checked English at 1510. The replay driver was removed and normal Debug restored. Local Basket33.html contains the comparison.

Xcode Debug, signed Release, strict signature check, audit, fixtures, native regressions, birds and lesson passed. The portable run command passed 36 traces and 40 sprints at each of four shapes with 3,390 clear rescue rays per shape. Full and early rides check progress and credit on all three control modes. Next test Jaffa detours with tilt and stick, landscape framing, close wing overlap and physical performance. No device gameplay or frame timings were collected.

Preview 32, January 2. Codex staged signed Release `3e910dc`. No phone operations. Preview 23 remains installed. CourseCamera now uses the exact critically damped height response during rescue only. This reduces lag without altering zoom, yaw, scarf contact or ordinary jumps. Faster settings caused a blocked body ray on 7-swipe and were rejected.

Local Flight32.html and Flight32.png compare 1-swipe at 1482, 3255, 3257 and 3260. At 3255 the raised wing now fits under the counters. On 7-swipe 1124 the bird still fills much of a tight alley. In 2,638 attached samples the dove center entered the top 18 percent 144 to 13 times on portrait phone, 353 to 85 on portrait tablet and 402 to 137 on both landscape shapes. This metric excludes the wing tips. Eight baseline recordings failed the new portrait top five percent limit and none failed after the change.

Correction to the Preview 31 verification. The earlier wider runs supplied a path instead of a bare screen name, repeating portrait. Codex reran both revisions at all four aspect ratios. Each passed all 3,390 body rays and 36 event and score traces at every ratio. The run tool now accepts pad, lying or padlying after the recording list. Landscape still has some cropped frames. Xcode Debug, signed Release, strict signature check, audit, fixtures, native regressions, birds, lesson and 40 sprints passed. Normal Debug restored in Simulator. Device feel is untested. Next check compact Hebrew market prompts.

Preview 31, January 2. Codex staged signed Release `665883f`. Preview 23 remains installed. No hardware operations. The first eight pickup frames on 2-tilt 4584, 4-tilt 9101 and 7-swipe 1117 began inside the footprint of a neighboring building. CourseCat.ease now sweeps the rendered approach against roof sides, respects dry street height on roof courses and eases back to the rescue arc. The collision and score traces are unchanged. CourseCamera checks the line to the airborne body, retaining the higher pivot in narrow gaps. This cleared the two remaining obstructed samples at 7-swipe 2106 and 2107.

The portable run test now includes every carry frame, even before scarf contact. At 60 Hz, 36 recordings and 40 sprints passed. Portrait roof and platform obstructions fell from 26 to zero in 3,390 rescue samples. The same traces also passed at 0.75, 4:3 and 852:393. Birds, lesson, audit, fixtures, native Swift regressions, Xcode Debug and signed Release passed. Strict signature verification used a clean copy.

Local Rescue31.html and Rescue31.png compare the same simulator steps on 7-swipe at 1106, 1117, 1124 and 2106. The external replay driver was removed and normal Debug reinstalled on Simulator. Geometry checks exclude wings and HUD coverage. Review 1-swipe 3255, 7-swipe 1124 and the street height correction on 8-stick 1883 next. Device timing and physical gameplay remain untested.

Preview 30, January 2. Codex staged signed Release `c868624`. Preview 23 remains installed. No device operations. FollowCamera used to align with the wall after a 1.6 second grace period even with automatic turning disabled. Manual orbit now preserves yaw and pitch within 0.55 radians of facing the facade. Wider angles still trigger clearance alignment after the grace period. A drag interrupts that turn. The view still pulls back to show the next landing. Removing alignment entirely let the camera get within 0.88 m of the cat and clipped the frame on the steps. Keeping only a partial correction also failed clearance.

Run the portable courtyard test at 20, 30, 60, 90 and 120 Hz. Four seconds after a 60 point drag at 60 Hz the manual drift fell from 0.35915 radians to under 0.000001. Assisted alignment error stayed at 0.00085 radians. The camera test at 30, 60 and 120 Hz recorded at least 2.04 m clearance on the steps with zero hidden or cropped time. Bench, keys, audit, fixtures, native Swift regressions, Xcode Debug and Release passed. Verified the signature on a clean copy.

Local Camera30.html and Camera30.png compare simulator runs at CATHOUR=15.3, CATVIEW=close, CATKEYS=up*1.15,jump*0.45 and CATPOS=6.23,0,5.9,-1.08 or 6.23,0,5.34,-1.508. Check thumb feel and the pullback on hardware when awake. Next inspect the race starts listed in TASKS.

Preview 29, January 2. Codex prepared signed Release `b4be179`. No hardware operations. Preview 23 remains installed. Cape.swift now blends neck and chest motion at the neckline using the measured geometry and bone weights of the existing scarf. The join sits under the wrap, the folded binding clears more shoulder fur and the blend distance stays fixed while the cape unfolds. The legacy kerchief cut is unchanged.

Evidence from ios/tools/linux/main.swift. Run the portable view command on each recording with an existing output directory. It compares the first cape row at both edges and the center to the skinned collar vertices 9080, 9876 and 10616 in ios/Data/cat.body. Refresh those samples if the mesh is rebuilt with new topology. Across 36 full traces the worst sampled distance at life scale fell from 32.89 to 4.71 mm. Zero violations of the 6 mm seam and existing reach checks. This measures three anchors, not all cloth contacts. Xcode Debug and signed Release passed, including strict codesign verification on a metadata-free copy. Also passed audit.py, check-fixtures.py, native-regressions.py --swift, cape, courtyard, models and camera. Device timing is unverified.

The local Shoulders29 comparison uses seven matched simulator stops plus movement captures. Reproduce the overhead view with CATPOS=5.5,0,6.8,0,5.5,0.61,6.76,5.5,0.16,6.72,37 at CATHOUR=15.3. Next investigate the sudden angle change observed after jumping onto the bench. Use CATPOS=6.23,0,5.34,-1.508 with CATVIEW=close and CATKEYS=up*1.15,jump*0.45,jump*0.35. No camera gesture was scripted. Check the saved camera mode and repeat with one jump before drawing conclusions.

Preview 28, January 2. Codex prepared signed Release `14284d2`. No phone operations. Preview 23 remains installed. Surfaces.metal shades the shared eye mesh with distance-filtered radial pigment and a soft amber collar around the pupil. [Banks et al. on pupil shape](https://pmc.ncbi.nlm.nih.gov/articles/PMC4643806/) informed the lateral compression in daylight. The aperture values, colours and highlights are artistic choices. The camera-dependent reflection reuses laneAround and two directional highlights. It approximates the surroundings without sampling actual buildings.

Reproduce with simulator CATVIEW=close, NOHUD=1, CATPOS=5.5,0,6.8,0,5.55,0.18,6.07,5.5,0.18,6.59,30 and CATHOUR=15.3 or 18.1. Compared the same seven views before and after, then six more angles with the revised shader. See local Eyes28 outside Git. Xcode Debug Simulator and signed Release passed, including strict signature verification on a metadata-free copy. Ran audit.py, check-fixtures.py, native-regressions.py --swift and the unchanged portable cape, courtyard, models and camera checks. No GPU timing or hardware validation. The shared shading affects kittens too, so check small faces at ordinary distances.

Next check the shoulder join on the folded cape. Use CATPOS=5.5,0,6.8,0,6.23,0.25,6.48,5.5,0.11,6.75,57 as the side control, then check moving poses. Preserve the rescue arc and contact tests.

Preview 27, January 2. Codex prepared signed Release `5a84783`. No phone operations. Preview 23 remains installed. Runner exposes a visual offset that leads with a vertical lift before the horizontal crossing. Troop applies it to the rendered cat and clears it on reentry. Birds blends onto the scarf and separates before landing. CourseCamera follows height faster only during the carry. Collision positions, 0.7-second rescue, input, yaw, lens and damage rules remain unchanged.

Reproduce in full Nahlaot with the 1-swipe recording at one 1/60 second step per update. At rendered steps 1490 and 3260 the old feet were 1.19 and 0.90 course units below the intersecting roof. The new path clears both. Local Roof27 comparisons include the Old City 7-swipe control at step 1140. The temporary simulator input and screenshot driver is outside Git.

A local 60 Hz portrait probe tested the segment from rendered body center (feet + 0.5) to camera with CourseCamera.clearFraction on all 36 complete traces. In 85 pickup starts and 3,390 carry samples, obstructions fell from 457 to 26. The peak camera step during carry dropped from 13.07 to 2.52 course units. These are geometry checks, not pixel coverage or performance. All 26 residual samples were in the first nine steps. The permanent ios/tools/linux/main.swift run test checks the attached phase, all 2,638 frames clear, and exact release. All 36 traces matched, 35 playable finishes and the expected Nahlaot loss. All 40 sprints passed.

Codex ran Xcode Debug Simulator and signed Release, strict codesign on an attribute-free copy, audit.py, check-fixtures.py, native-regressions.py --swift and portable run, birds and lesson. Next inspect the face and shoulder fabric in the courtyard. Early pickup occlusion, wings crossing the HUD, wider displays and device timing remain open.

Preview 26, January 2. Codex prepared signed Release `9603d40`. Preview 23 remains on the phone. GameView now shows a full-course event and route percent in one strip, restores the streak display after the event and outlines empty hearts against a dark background. Localizable.xcstrings shortens Hebrew heart feedback. Race notices use accessibility announcements where available. Sprint objectives stay visible. No changes to the camera, audio, haptics, rewards or damage.

Evidence from Hebrew simulator input replay. Compare full Old City 7-swipe before and after at step 1024 (streak), 1140 (ears now visible above the cape), 1160 (return to roof). Nahlaot 1-swipe, one fixed 1/60 second step per update, confirmed the previous early ending. The runner survives three falls after regaining a heart, loses the last one at index 3242 and ends on the return at index 3284. The web reference continues after that. In ios/tools/linux/main.swift `d7c80dc`, portable run checks the first terminal state against recorded heart counts and return events separately from whole-trace parity. 36 trace matches mean 35 playable wins and one expected loss. All 40 sprints passed.

Xcode Debug Simulator and signed Release passed, including strict signature verification on a metadata-free copy. Codex also ran audit.py, check-fixtures.py, native-regressions.py --swift and portable run, birds and lesson. Local Rescue26 comparisons are outside Git. VoiceOver delivery, compact layouts and hardware performance remain unverified. No phone interaction.

Next fix the roof obscuring the returning cat on 1-swipe, especially rendered steps 1490 and 3260. Inspect Runner carry interpolation, CourseCat.ease and CourseCamera obstruction handling. Reproduce with a simulator-only input driver and compare identical steps. Preserve all rescue times, collision behavior, swipe input and steering.

Preview 25, January 2. Codex staged signed Release `fbdda86`. Preview 23 remains installed. Birds.swift leads the guide by up to six course units, anticipates takeoff and gradually leaves a kitten behind as the player passes. Rescue flight retains its own spring. No changes to camera, collision, scoring or controls. The guide is a fictional mechanic tuned to the recorded jumps.

The previous market overlap did not recur when flight and physics used the same clock. Old City did show the dove alongside the tail at frame 1024. With the current visual position correction, the old guide center passed within one course unit of the eye-to-cat segment in 542 non-carry frames across 21 of 36 portrait recordings. The new count is zero. This is a proximity test, not a pixel test for wing tips. The portable ios/tools/linux/main.swift run check now fails on this condition and includes birds in its timing.

Codex ran xcodebuild Debug and signed Release, strict codesign verification of a copy without Finder attributes, audit.py, check-fixtures.py, native-regressions.py --swift, portable run (36 matches, 40 sprints), birds and lesson. Matched simulator captures used a temporary fixed-clock replay of 7-swipe on the full course and 0-swipe on the sprint. Local Sightline25 comparison stays outside Git. The restored Debug app reopened the Hebrew race map. No hardware interaction.

Next reproduce the loss banner over the cat on 7-swipe around step 1140. An exploratory accelerated 1-swipe simulator replay ended before step 3296 despite a complete portable run. Verify steering and restart timing at normal speed before attributing it to gameplay. Hardware acceptance remains open.

Preview 24, January 2. Codex prepared signed Release `bdd54fc`. Preview 23 remains installed. No device operations overnight. The daytime Mahane Yehuda sprint now ends on solid ground beyond the first cable (about 38% of the course). A natural basket release saves two seconds. An early jump can still finish at full time. Rescue cancels the credit. This uses the existing course 0 geometry and Runner events. The basket is game fiction. Full routes and free exploration are unchanged.

Score derives the threshold from the cable exit and path. Save keeps the old one-fifth record separate. Run, Stage, GameView, MapScreen and Localizable.xcstrings provide directions, result and record lookup. Reproduce from Map → Races → Mahane Yehuda → Sprint. Compare riding to the end with jumping after four fifths of the cable. The Linux main.swift replay covers both options across swipe, tilt and stick, legacy save decoding and ties.

Codex ran xcodebuild Debug for Simulator and signed Release for iOS, codesign --verify --strict on an attribute-free copy (Finder metadata on the synced build directory), audit.py, check-fixtures.py, native-regressions.py --swift and the portable run and lesson checks. All 36 full runs matched and 40 sprints passed. Accelerated Hebrew simulator replay with the same swipe inputs showed 12.70 seconds at the old finish and 24.33 after the longer crossing including the credit. Local Market24 comparison captures are outside Git. The ordinary Debug tourRaces loaded 12 courses with zero reported issues and returned to Nahlaot. Next inspect the bird crossing the camera near the basket. Device timing, compact layouts and uncoached play remain open.

Preview 23, January 2. Codex installed and verified signed Release `611774e` without launching on hardware. The race cape now stays folded over the shoulders and collides in the same coordinate system as the rendered body. Jaffa Road has an optional side roof cue, return prompt and a verified five-second golden credit. Fruit shares a flared crown and pickups leave shorter amber trails.

Race contact regression was visible above the tram. The floor callback returned cat-scale coordinates for a course-scale cape, stretching the hem towards the sky. Run and the portable player now use CourseCat.updateRaceCape in Troop.swift. Replay each file with the portable player using `ios/Data/Courses view <recording> <existing-output-dir>`. All 36 passed, measuring every cloth vertex with maximum observed reach 1.789 course units against a 2.4 guard. The bound catches extreme stretches, not every intersection. In the simulator an accelerated input replay confirmed the red vertical spike disappeared. The harness is not in the app. Sprint cues use local coordinates of the first side platform on course 4. The added golden branch in linux/main.swift exercises approach, landing, return, no carry, two trains and the time credit. Recorded swipe elapsed 30.38 seconds and result 25.38. The direct swipe clock was 27.30 with different inputs. The crown dimensions are artistic estimates based on the baked 4.things fruit bounds.

Debug and Release builds passed, 12 simulator course loads returned to exploration, 36 full runs, 37 sprints, lesson, native regressions, audit, fixtures, cape, courtyard, home and feel passed. Hardware performance and the complete native suite remain unverified. Side guidance needs stick, tilt and landscape review.

Preview 22, January 2. Codex installed and verified signed Release `cb7dee7` without launching it on hardware. Races default to Sprint. Full route remains selectable. Jaffa Road requires landing on two distinct trains and gives a five-second credit for the existing golden side roof. The other eleven finish on ground after 20% progress. Existing obstacle meshes and full-course records remain intact.

Score.swift, Save.swift and linux/main.swift cover short scoring and isolated records. Game.swift, Run.swift, Stage.swift, GameView.swift, MapScreen.swift and the localization catalog expose selection, timing, guidance and retry. Debug and Release xcodebuild passed. Run the portable player from verify-native.sh with `ios/Data/Courses run ios/tools/linux/runs/*.json` and repeat with `lesson`. All 36 short runs and 36 original runs passed including independent save round trips. Jaffa Road took 26.88 to 39.83 seconds. A temporary simulator input harness replayed the swipe recording at accelerated speed and showed 27.30 at finish. No harness shipped. CATSCREEN=races, race, fullRace and tourRaces exercise the screens. The clean simulator build loaded all 12, reported zero course issues and returned to Nahlaot with one IOSurface notification warning. Audit, fixtures, native regressions, courtyard, cape, home and feel passed. Full native suite and device performance remain unverified. The sprint map uses approximate route fractions. No captured run verifies the bonus detour.

Preview 21, January 2. Codex installed and verified the signed Release from `0a0599b` without launching on the phone. The hero has a sculpted nose, shaded lids, evening sky fill and a fitted wool collar and cape. A sconce lights the courtyard niche. The race map shows route and difficulty. Selected flat roof gaps have paired takeoff and landing paint under the marks setting. The race camera dampens impacts and corrects framing near the edge.

Debug and Release builds passed. Checked models, fixtures, audit, native regressions, courtyard, cape, home and feel. All 36 recorded portrait races matched events and scores. Runner center beyond the 95% margin fell from 12 frames to zero after framing correction. Lesson passed. The portable player uses the verification script's Swift 5 mode because its existing trace flag fails Swift 6 isolation. The app remains Swift 6. Simulator loaded all 12 courses with zero reported course issues and returned to Nahlaot, with one IOSurface notification warning. Verified a held bench approach and separate jump. No full suite rerun or hardware frame measurements.

Preview 20, January 2. Codex installed the signed iOS build from `ff1f7c9` and verified the bundle without launching on hardware. The player presses jump to mount the bench or furniture. The folded cape follows the shoulder, the hero has finer tabby fur and foot shadows, and the courtyard has a shuttered niche, planted pot and localized stone shading. The camera and haptics defaults are unchanged.

## Preview 20 validation

The first full native verification failed the kitten scenario. No test thresholds changed. Restored tank step clearance, reset visit supports and checked both the release and first stride of high wall descents. Final targeted runs passed courtyard, solidPlayer, kitten, home and feel. The complete suite was not rerun after the last follower change. The isolated route from (-8.882469, 5.711639, 24.501411) to the golden pomegranate passed 36 repeats after intermittent falls. The final kitten run passed 200 starts and 60 trips home. Random crowd paths may still produce failures. Direct control oscillations fell from 53 to 27 in 4099 paths after damping. Blocked straight exits rose from 14 to 20. All could leave in another direction. Nose and tail clipping remain open.

Run the portable player with the Nahlaot map and `solidPlayer` for direct input, or `solid` for the original assisted policy. The movement test covers a held approach and a separate press at each level at 20, 30, 60, 90 and 120 Hz. In the simulator use CATHOUR=15.3 and CATPOS=5.5,0,6.8,0,5.55,0.18,6.07,5.5,0.17,6.59,37 for a portrait. For the bench use CATPOS=6.23,0,5.34,-1.508 and CATKEYS=up*4,jump*0.18. Direct controller input and the portrait were inspected on the simulator. No hardware gameplay or frame capture.

## January 2 ledger

| Source | Codex delivery | Evidence |
|---|---|---|
| 87e06af | Sight line through wooden counters | Preview 44 signed, device unavailable |
| dfefcdb | Grounded crowd bypass and corner regression | Preview 43 signed, full kitten and seam sweep passed |
| 57b5d8c | Whole visit ground contact trace | Test player only |
| 521298d | Park wall descent | Preview 42 signed, separate ground idle and market camera investigation open |
| cdd41bd | Follower contact replay | Test player only, see TESTING.md and TASKS.md |
| 911905f | Circular street map and return check | Preview 41 signed, installation pending |
| 309baed | Market night lighting | Preview 40 built and signed, installation pending |
| e3e0ed7 | Group spacing, park contact, walking route and paused location | Preview 39 installed and verified without launch |
| b437440 | Anticipate market counter edges and check the return route at three rates | Build 37 installed and verified without launch |
| 519ded1 | Dove rescue in sprints and alternate kitten descents | Build 36 installed and verified without launch |
| 2f97483 | Continuous exploration through Agrippas and the market | Build 35 installed and verified without launch |
| fc7433e | Courtyard shading, cat attention, pedestrian visibility and named Jaffa roof | Preview 34 installed without launch, simulator captures and detour checks |
| 795f336 | Market cable progress and reward instructions | Preview 33 installed and verified without launch, compact Hebrew and English simulator checks |
| 3e910dc | Rescue height response and screen-specific tests | Preview 32 staged, four aspect ratios and two simulator recordings |
| 665883f | Roof wall and terrain clearance during race pickups | Preview 31 staged, 3,390 body rays clear per aspect and matched Old City captures |
| c868624 | Courtyard manual orbit and edge-on clearance | Preview 30 staged, five-rate drag check and two simulator approaches |
| b4be179 | Skinned collar seam and folded binding clearance | Preview 29 staged, 36 cloth replays under 6 mm and matched simulator views |
| 14284d2 | Filtered iris detail and moving corneal reflections | Preview 28 staged, day and dusk simulator views and signed build verified |
| 5a84783 | Visible rescue arc, dove grip and vertical camera response | Preview 27 staged, 2,638 attached frames clear and matched roof comparisons |
| 9603d40, d7c80dc | Inline race messages and playable ending checks | Preview 26 staged, matched Old City frames and verified Nahlaot loss at 3284 |
| fbdda86 | Guide flight over jumps and sightline regression | Preview 25 staged, 542 to zero near crossings, Old City and market simulator captures |
| 317e2c9, bdd54fc | Market basket sprint, separate best, Hebrew route and time credit | Signed preview 24 staged, 40 sprints including three early exits and 12 simulator loads |
| bc43765, 0672d80, 611774e | Bonus guide, course-scale cape contacts and shorter pickup trails | Preview 23 verified on phone, 36 cloth checks and 37 sprint runs |
| 1fbfadc, 9164f23, cb7dee7 | Sprint scoring, race interface, map and timed transfer | Preview 22 verified on phone, 72 recorded runs passed |
| 8892d2a, 7640271 | Recovered street, app, lanes, recordings and compatible remote work | [Tree map](RECOVERED_COMMITS.csv) |
| 6eb8823, c9e18d5, 7dad2d1 | Controls, legacy saves, well collision, street regeneration, folded roaming cape | Preview 17 installed, simulator images |
| 3c28135, faa9860, c882902 | Races, controller focus, scaled counters, comfort settings | All 12 stages loaded in simulator, exploration album preserved |
| 77cebb6 | Follower support and bounded navigation retry | Portable and native kitten cases passed |
| 08e448c, be22426 | Swift 6 app, AppKit isolation, single explicit plist | Four Debug destinations, signed Release, full native verification, preview 18 installed without launch |
| 7af60cc through 80ed8f9 | iOS icons, entry, pause, preferences, HUD, cape and daylight pupils | Native verification passed. Inspected simulator views including English and Hebrew entry and restart confirmation. |
| a3d09df | Trellis and wall planter | Regenerated steps, simulator inspection, signed Release, bundled mesh comparison and verified installation of preview 19. Owner to launch. |

Next action is device acceptance. Read [known residuals](INTEGRATION_REPORT.md) before reporting quality. No FPS claim for preview 20. All references below to local-only work, old versions, retired courses, unmerged lanes and assignments belong to the earlier handoff.

---

## Historical handoff, superseded in full


Written 1 January 2027, 08:40, by Claude (Opus 5.6), for the next agent. Nobody works on it now. Branch `claude/native-ios-game`, **local on one Mac and not pushed**: the server still ends at `3ebadb7`. This page is the state of things. [TASKS](../TASKS.md) is the only list of work.

> Codex preview, January 2. Manual orbit and opt-in vibration, legacy save decoding and safer kitten trail. Simulator and unsigned iOS Debug builds passed. Camera stress checks and refreshed street pending. Optional race tab authorized.

## Recovery in progress by Codex

See [integration](INTEGRATION_REPORT.md). The following is the January 1 snapshot.

## In one minute

A native game for iPhone: an orange cat explores Nahlaot in Jerusalem, from the lane to the roofs, looks for three lost kittens and brings them home. No courses, no timer, no way to fail. It builds for iPhone, iPad, Mac and Apple TV from one target, without any package. The owner tests on an iPhone 18 Pro Max. Install 16 (`ea7109b`, built from this folder by `phone.sh`, the same game as `ccd7c8d`) is on it since 08:21 on 1 January. Nobody has said yet how it plays.

The street is made by our own tools out of the real map. All menus are new since 1 January. By our own weights about 91 % of what the owner asked for on 31 December is in.

| Part | Done | What is missing |
|---|---|---|
| Menus and signs | 100 % | a device |
| The climb to the roof | 100 % | |
| Walking and jumping | 97 % | one wall of 56 |
| Solid things | 96 % | one place where the nose goes in, and what hangs above 3.2 m |
| True to Nahlaot | 95 % | balconies, houses of different stone, more along the walls |
| Camera | 88 % | three places where a house hides the cat |
| Things to do | 63 % | something new after seven minutes |
| Speed | 25 % | 46 to 53 pictures a second in motion, 60 is the aim |

## Start here

1. Read [AGENTS](../AGENTS.md), then **Next** in [TASKS](../TASKS.md). Write your name in **Working now** before you begin.
2. Look at `git status`. Two files with changes and one folder belong to the owner and are **never committed, reset or stashed**: `ios/JerusalemCat.xcodeproj/project.pbxproj` (the signing team), `ios/JerusalemCat/InfoPlist.xcstrings`, `ios/JerusalemCat.xcodeproj/project.xcworkspace/`. Two old stashes named "autostash" stay too.
3. Commit in small steps, here on this Mac. **Do not push** and open no pull request until the owner says so.
4. Work that several agents do at once: one clone for each, files split between them, and never more than one simulator.

## Commands

Run from the root of the repository. `W` is a folder for what they leave behind, outside the repository.

| You want | Command |
|---|---|
| All rules, played without the app, and sixteen random players | `zsh ios/tools/scenarios.sh $W/rules` (about 6 minutes), or with names: `... $W/rules kitten objects` |
| The app in the simulator, and pictures of any spot or screen | `SIM=<id> zsh ios/tools/look.sh $W/look -4,-0.094,6,0 11.5,7.83,1.6,-0.6`. With `screen:settings:en` instead of a spot: that screen |
| The street made again from its tools | `PY=<python> zsh ios/tools/street.sh $W/street` (about 10 minutes, in a copy), with `bring` at the end to take it into `ios/Data` |
| The app on a phone, never opened | `PHONE=<device> zsh ios/tools/phone.sh $W/phone` |
| How fast it really ran on the phone | `sh ios/tools/pace.sh <device> com.idanmoshe.jerusalemcat` after the owner has played and paused |
| Static checks | `python3 ios/tools/native-regressions.py`, `audit.py`, `texts.py --check`, `contrast.py`, `light.py`, `check-models.py`, `check-people.py` |
| Everything at once | `sh ios/tools/verify-native.sh` |

A device is named by `xcrun devicectl list devices`. Python needs numpy, Pillow, scipy, scikit-image, matplotlib and fast-simplification; none of them is in the app.

## How the owner wants it

Said between 30 December and 1 January. The principles are in [AGENTS](../AGENTS.md).

- Every object is like in real life: the cat can jump on it, walk on it and get off again.
- Nahlaot is to be the perfect example, true to the real neighborhood in every respect. Look at real photographs first, note the source, and write down what is not known.
- A player finds a few minutes of play and always knows what to do next.
- The look of the menus is chosen and final: every button is a real thing from a Jerusalem street. Buttons are opaque.
- Installs on the phone from time to time, at finished steps, **without opening the game**. Each report is short: what is new, and how much is done overall in per cent.
- Answers are short, in plain English, with a table where things are compared. Say what was not tested.
- Still open: the cat's name, the wording of notices on walls, what fills the quiet minutes.

## What passes and what does not

Measured on 1 January with the street of this commit, on a Mac. Nothing here says how it feels on a phone.

| Check | Result |
|---|---|
| `kitten` | 60 of 60 trips and 8 of 8 whole visits end at home, every time. **Fails by chance**, 2 runs of 8: a kitten stands inside the cat for 3 to 43 pictures. People and cats decide by real dice, so no two runs are the same |
| `camera` | **Fails by chance**, 2 runs of 8: a house hides the cat for 0.38 to 0.45 % of the time, 0.4 is allowed, and once it did so for 2.3 s. Run both three times before you believe a change made them better or worse |
| `keys` `cape` `tree` `bench` `solid` `courtyard` `loose` `guide` `models` `layout` `home` `courts` `cars` `feel` | Pass |
| `objects` | **Fails** by one place: the nose 10 cm inside something at (32.564, -0.227, 11.133) |
| `roofs` | 55 of 56 walls, house 51 wall 4 is left. All 28 houses are reached |
| The 36 recordings of the old courses | 29 match. Course 3 with tilt and courses 9 and 10 in all three ways do not. At `3ebadb7` (31 December) the same seven did not, to the last digit |
| Static checks above | Pass |
| `verify-native.sh` as a whole | **Not run** since `3ebadb7`, where it ended with 1 |
| iPhone | Built and installed from `ea7109b` |
| Mac and Apple TV | Both build from the final code (08:40). Nobody looked at them |
| On a phone | The owner has said nothing yet about anything after 05:38 on 1 January |

## Work that is not in the game yet

Five lanes worked until the handoff. Each is kept in this clone's git as `refs/lanes/<name>` (no branch, not pushed) and has a page in [lanes](lanes). Look first, then take single commits: `git log --oneline HEAD..refs/lanes/stone`, `git cherry-pick <commit>`. A commit that begins with "UNFINISHED" is only kept, nobody has checked it. Leave `ios/Data/Places/roaming.mesh` and `Nahlaot.json` out and make them again with `street.sh`.

| Lane | What it brings | State |
|---|---|---|
| [objects](lanes/objects.md) | The last wall of 56, the last nose inside a thing, no falling through the slit between two pots, and a body for everything that hangs higher than 3.2 m | Finished: `f54f9f6` `85e710e` `ae7f84b` `d602034`. 16 of 17 scenarios pass. `camera` is hidden 0.40 % of the time where less than 0.4 is allowed, by the luck of the dice |
| [camera](lanes/camera.md) | The eye stays 0.67 m away (0.44 before), goes round posts, and two of the three hiding places are gone. 0.1 to 0.3 ms less a picture on a Mac | Finished: `5f60908` `6bafca3` `01072ee`. The bench `b438f05` is UNFINISHED and not needed by the game |
| [stone](lanes/stone.md) | Houses of rubble, dressed stone, plaster and cement beside the rock-faced ones, and stone frames round the windows of the outer houses | Finished: `ea51cce` `1a527b3`. Brings two pictures from Poly Haven (CC0), 2.3 MB: tell the owner. Costs 0.03 to 0.08 ms a picture on a Mac in calm moments; that it stays under the agreed 0.15 is not proven |
| [street](lanes/street.md) | No climb starts under something the cat cannot get round, and the first three balconies | `c3326d0` finished. `07ff281` has one open fault: the floor of the balcony at 12/5 is not reached from one place beside it. `7afe29e` (the higher balconies, closed porches) UNFINISHED |
| [green](lanes/green.md) | Four cream trunks are bark. Cupboards, crates and troughs along the sunny walls | `a27149f` finished, `3fca078` UNFINISHED: a kitten is thrown aside twice in 60 trips |
| [kitten](lanes/kitten.md) | Joined. The page holds the proposal for the quiet minutes | Needs the owner's yes |

**The finished ones are joined already, for a trial, in `refs/lanes/next`:** twelve commits on `ea7109b` (`objects`, `camera`, the bark, the climb rule, the three balconies, `stone`), with the two lines solved in which `c3326d0` collides with the lane `objects` (`Walker.swift` and the list of scenarios). All 19 scenarios passed there in one run, `roofs` climbs 1,097 of 1,097 places, and the app builds for the simulator. Not done: the street is not made again with them, so balconies, stones and bark are not to be seen yet, and nobody has looked at it. To take it in:

1. `git cherry-pick ea7109b..refs/lanes/next`
2. `PY=<python> zsh ios/tools/street.sh $W/street bring`. **Not run yet:** the street tools of these lanes never ran together, nor with `roofs.py`, and neither the word `bring` nor the step `finishes.py` in this script was ever used. Read what it prints.
3. `zsh ios/tools/scenarios.sh $W/rules`. `objects` will name the balcony at 12/5: [why](lanes/street.md).
4. `look.sh`: the first view, the three balconies and a lane of houses, by day and at 21:30. Then `phone.sh`.

## Traps

- **The order of the street's tools** is fixed and written in `ios/tools/street.sh`. It starts from `ios/tools/street/start.*`, never from the finished street: that one is cut into pieces (`cells.py`) and has every layer on it already. `roofs.py`, `green.py`, `court.py` and others mark their own points, so a second run replaces what the first one made.
- `tools/pack.py` writes `Life.json` anew and brings the old pomegranates back. They must be laid again; the scenario `kitten` says which.
- **No `withTaskGroup` while the game loads.** It brought the app down on the phone.
- The effect that draws over the whole picture (RealityKit's post process) crashes in the simulator. Do not use it.
- RealityKit compiles its programs at first sight. What is new in a scene has to be known to `Game.makePrograms`, or it pops in on the first start.
- Four simulators at once ran this Mac (24 GB) out of memory, and every app stopped at its first picture. One at a time.
- After a new build the first picture is lost behind the shutter. `look.sh` knows it.
- The first install after a while may end with "the tunnel was interrupted". The same command a second time worked.
- Map credit (OpenStreetMap contributors, Overture Maps Foundation) stays on the loading screen and the city map.
- The repository is public: no device ids, logs, pictures from the owner's phone, or names.

## Facts of the place

x is east, z is south, y is up, in metres. Yaw 0 looks along -z (north). The cat starts at (-4, -0.094, 6) on Einayim LaMishpat street. Kittens wait at (12.09, 7.82, 1.17), (-9.48, 5.98, -38.34) and (21.2, -0.06, -34.81), the golden pomegranate at (-23.3, 10.79, 8.65). The climb begins at the stone shelf by (7.63, 5.25). The doorway of the opening is number 16 of Einayim La-Mishpat, at (-5.55, -36.2). The real streets in these numbers: [realism](realism.md#the-real-streets-in-the-games-metres). A day lasts 24 minutes, the first visit starts at 8:42, and it is winter until 15 March.

## Code map

| Responsibility | Primary source |
|---|---|
| Loading, scene transitions, listener and ambient playback | [Game](../ios/JerusalemCat/App/Game.swift), [Feel](../ios/JerusalemCat/Services/Feel.swift) |
| Thumb coordinates, world direction, prop snapshot, NPC interaction | [Roaming](../ios/JerusalemCat/App/Roaming.swift), [Life](../ios/JerusalemCat/World/Life.swift) |
| Surface selection, collision, moving props | [Place](../ios/JerusalemCat/World/Place.swift), [Loose](../ios/JerusalemCat/Gameplay/Loose.swift) |
| Movement, landing, posture and camera | [Walker](../ios/JerusalemCat/Gameplay/Walker.swift), [CatPose](../ios/JerusalemCat/Gameplay/CatPose.swift), [FollowCamera](../ios/JerusalemCat/Gameplay/FollowCamera.swift) |
| Facade layout, material batches and kitten activity | [CourtyardLedges](../ios/JerusalemCat/World/CourtyardLedges.swift), [LedgeModels](../ios/JerusalemCat/Rendering/LedgeModels.swift), [Courtyard](../ios/JerusalemCat/Gameplay/Courtyard.swift) |
| Static checks, movement harness, Mac entry point | [Python](../ios/tools/native-regressions.py), [Swift](../ios/tools/linux/main.swift), [verification](../ios/tools/verify-native.sh) |

## Milestone ledger

Use `git log --format='%h %s%n%b' -- ios docs AGENTS.md TASKS.md` for the complete record including claims. The rows below summarize verified commit messages and context, not authorship of every underlying line.

| Source | Agent | Change |
|---|---|---|
| Through abcda50 | Claude began native work per owner, Pixel (Muse by Meta) recorded the handoff | Historic scene, physics and project notes. See dated snapshot for scope and limitations. |
| 9e3052b, f48b2ef, 4bb2ddb | ChatGPT (OpenAI) | Lighting, cloth, scene lifetime, touch, tree descent, scoring and camera |
| 2ce5d6b, 260064a | ChatGPT (OpenAI) | HUD syntax, street cat branch, observation declarations |
| 35ea2d4, d2df9d0 | ChatGPT (OpenAI) | Courtyard kitten and return, design review and research |
| fd1ac64, cee2b0a | ChatGPT (OpenAI) | Roaming-only entry, props, initial mount, UI and legacy web separation |
| daeef59, 1721b76, ad24aaf | ChatGPT (OpenAI) | Mount probes, listener timing, alignment along wall-backed benches |
| 166b123 | ChatGPT (OpenAI) | Compact contact, four support samples, held input, prop loss, tree hold, fast falls |
| 50c6534, 849b7dc | ChatGPT (OpenAI) | Eight visible surfaces, reverse traversal, camera framing, real roof edge, plinth contact and tests |
| 946d15e to 07ab131 | Claude (Opus 5.6) | Real heights, washing, paw tiles on the way up, the whole menu as real things of the street, the light of the hour, every drawn thing a body, retired courses out of the app |
| b9d047e to 93dad9b | Claude (Opus 5.6) | The street of Nahlaot: dressed walls, park, courts, cars, plants, lamps, winter clothes, the doorway of the opening; the camera; the kitten's whole trip |
| 4328872 to the handoff | Claude (Opus 5.6) | Clothes on the lines, 85 % of the dots, mirrors on cars, a body under every top, a kitten's own way down, furnished roofs, tools and documents for the next agent |

What the session of 31 December and 1 January did, in short: [summary](SUMMARY-2027-01-01.md). Its running log, line by line, and older stopping points: [history](HISTORY.md).

Codex built a signed Release with the red shoulder cape. The former mesh disappeared whenever glide fell below 4%. The short cut stays above the spine without applying airborne collision queries to every grounded vertex. Simulator review confirmed a gold-edged red back in roaming. Race kerchief unchanged.

## January 2, Codex preview 17

Signed Release 7dad2d1 was installed wirelessly and its presence verified. It was not launched on the phone. All 19 simulation scenarios passed. The next change adds the map tabs, still launching into Nahlaot. Race entry requires a deliberate choice and releases the cached street. Returning from a race starts a fresh visit with saved discoveries, not the exact previous position. Simulator Debug rendered both tabs, the Jaffa Street race and the home screen with a staged kitten. Debug simulator bundle grew from 108 to 416 MiB. The race counters need narrow-screen review.
