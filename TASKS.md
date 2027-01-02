# Jerusalem Cat | Native work queue

**Working now:** nobody.

[Current handoff](docs/CONTINUE.md) · [Rules](AGENTS.md) · [Integration](docs/INTEGRATION_REPORT.md) · [Archive](docs/QUEUE_SNAPSHOT.md)

Completed by Codex, January 2. Recovered 68 local and 12 lane commits, joined the native branch, regenerated Nahlaot, restored 36 recordings, made vibration and auto turn optional, repaired cape visibility and follower support, added 12 optional offline races, moved the app to Swift 6 and installed preview 18. Device gameplay is unverified.

Preview 19, January 2. Codex installed the signed courtyard prototype without launching it. The iron fan, plant and pot are original art inspired by the courtyard study. Their dimensions are artistic estimates. The sealed arch and landing dimensions follow court.py and CourtyardLedges.swift. See [art direction](docs/ART_DIRECTION.md).

Preview 20, January 2. Codex installed the signed iOS build from `ff1f7c9` and verified the bundle without launching on hardware. The player presses jump to mount the bench or furniture. The folded cape follows the shoulder, the hero has finer tabby fur and foot shadows, and the courtyard has a shuttered niche, planted pot and localized stone shading. The camera and haptics defaults are unchanged.

Preview 21, January 2. Codex installed and verified the signed Release from `0a0599b` without launching on the phone. The hero has a sculpted nose, shaded lids, evening sky fill and a fitted wool collar and cape. A sconce lights the courtyard niche. The race map shows route and difficulty. Selected flat roof gaps have paired takeoff and landing paint under the marks setting. The race camera dampens impacts and corrects framing near the edge.

Preview 22, January 2. Codex installed and verified signed Release `cb7dee7` without launching it on hardware. Races default to Sprint. Full route remains selectable. Jaffa Road requires landing on two distinct trains and gives a five-second credit for the existing golden side roof. The other eleven finish on ground after 20% progress. Existing obstacle meshes and full-course records remain intact.

Preview 23, January 2. Codex installed and verified signed Release `611774e` without launching on hardware. The race cape now stays folded over the shoulders and collides in the same coordinate system as the rendered body. Jaffa Road has an optional side roof cue, return prompt and a verified five-second golden credit. Fruit shares a flared crown and pickups leave shorter amber trails.

Preview 24, January 2. Codex moved the Mahane Yehuda daytime sprint finish to the roof beyond the first cable. The existing market course and its recorded physics determine the crossing. A full basket ride saves two seconds. Leaving early preserves a valid landing. The old short record is retained separately. Hebrew map, HUD and results checked in Simulator. Signed Release prepared only. Preview 23 remains on the phone.

Preview 25, January 2. Codex adjusted guide flight using the recorded race trajectories and existing rescue physics. A portrait replay check found 542 frames within one course unit of the cat sightline across 21 recordings before the change and zero across all 36 after it. This measures the guide center outside rescues. No change to camera input. Signed Release staged. Preview 23 remains on the phone.

Preview 26, January 2. Codex moved full race notices into the route strip and improved depleted heart contrast and Hebrew. Old City 7-swipe frame 1140 now shows both ears during the rescue. Portable tests also check playable endings. Of 36 reference matches, 35 runs finish and 1-swipe runs out of hearts at step 3284 as in Simulator. Signed build staged. Preview 23 remains on the phone.

Preview 27, January 2. Codex separated the visible rescue arc from recorded physics. Compare full Nahlaot swipe steps 1490 and 3260. In 36 portrait traces the body sightline was blocked on 26 of 3,390 carry samples, down from 457. All remaining cases were in the initial pickup. Signed build staged. Preview 23 remains on the phone.

Preview 28, January 2. Codex refined the shared feline eye shader. Iris fibres fade with distance, daylight narrows the pupil and the surface reflects the lane model with the viewing angle. Matched frontal and additional side captures in Simulator at 15.3 and 18.1 hours. Signed Release prepared only. Preview 23 remains installed.

Preview 29, January 2. Codex fitted the shoulder seam to the actual cat.body scarf and added room under the binding. In the portable view test over 36 recordings the worst distance to three sampled collar vertices fell from 32.89 to 4.71 mm at life scale. Matched seven views in Simulator and captured the bench jump and turn. Signed Release staged. Preview 23 remains installed.

Preview 30, January 2. Codex preserved manual orbit on courtyard landings within 0.55 radians of the facade normal. The four-second bench test at 60 Hz measured 20.58 degrees of drift before and under 0.01 degrees after. Verified the full climb and descent, two simulator approaches and signed Release. Preview 23 remains installed.

Preview 31, January 2. Codex fixed race pickup visibility at the roof edge. The 36 full portrait traces now have zero blocked body rays across all 3,390 rescue frames, down from 26. Three wider aspect ratios passed too. Matched Old City simulator captures, signed Release staged. Preview 23 remains installed.

Preview 32, January 2. Codex reduced overlap between the rescue dove and counters in the Nahlaot race. Portrait samples with the attached dove center in the top 18 percent fell from 144 to 13 of 2,638. Matched simulator steps, four aspect ratios tested and signed Release staged. Preview 23 remains installed.

Preview 33, January 2. Codex installed signed Release 795f336 after checking that the game was closed. Verified the bundle without launching. The market basket shows the two-second incentive and actual cable progress. Tested on a 375-point iPhone SE Simulator in Hebrew and English. The owner launches on hardware.

Preview 34, January 2. Codex installed and verified signed Release fc7433e without launching on hardware. Directional fur, ear and eye detail, blink easing, courtyard light, pedestrian sight checks and the Jaffa roof label. The stick and tilt bonus routes pass.

Codex, January 2. The owner prioritizes continuous free exploration wherever built streets meet. Connect Agrippas and the market first. Pace.swift now saves the build and ten-second scene interval percentiles locally on pause. Simulator Debug built. Swift 6 checks covered empty, single and reversed 100-sample windows. Use pace.sh privately after play. Sustained device performance is unverified.

Codex, January 2. Prepared rectangular light sampling in Surfaces.metal and shop visibility in World.swift (64 m in, 80 m out). connect-market.py combines the street from cbee1b3 with the full bake and contact shapes from b357038. Debug built. Portable linux/main.swift seam now walks both ways. The combined fixture passed 36/36, zero wall depth, up to 6.5 cm of floor difference. Next verify the packaged scene and device load.

Codex, January 2. Connected exploration from Nahlaot across Agrippas to Mahane Yehuda. See [the rebuild notes](docs/ROAMING.md). OtherCat now routes across the whole ground and looks below steep tiled ridges for a descent. SPOTS=200 improved from 196 to 200 arrivals. Round trip 36/36, no wall penetration, peak floor discrepancy 6.5 cm. Debug and Simulator market tour, fixtures, audit and native regressions passed. Camera varied with crowds (0.92 s obstruction on one run, repeat passed). Physical performance remains open. Next check jumps with rescue only in sprints.

Preview 35, January 2. Codex verified build 35 from 2f97483 on the phone without launch. Signed Release and strict signature check passed. The larger street adds 45.6 MB to the mesh. OtherCat now rotates wall probes independently of random calls. Debug and the full kitten scenario passed including 60 trips. An isolated repeat missed one tilted roof at (-10.075, 6.696, 22.578). Recheck varied headings before closing this issue.

Codex, January 2. Game, Run and Score select rescue-only flight for sprints. Runner retains jump height control, the fall penalty and dove recovery. A missed long gap can land on a nearby stationary roof ahead. Full courses and roaming retain cape controls. The test player uses retimed sprint inputs for the shorter jumps. All 40 sprint scenarios and 36 unmodified full replays passed at each of four shapes, including Jaffa, the market cable and 3,390 unobstructed full-course rescue rays per shape. Lesson, audit, Debug, signed Release 36 and strict verification passed. Next verify installation without launch and repeat the tilted roof.

Codex, January 2. OtherCat remembers a blocked roof approach and tries a different exit. The tank-side regression reached home from seven of seven starting headings, up from four. Three optimized kitten runs passed all 200 placements each.

Preview 36, January 2. Codex installed signed Release 519ded1 and verified build 36 on the phone without launching. Debug and Release built, strict signature verification passed. Device feel and frame pacing remain unverified.

Codex, January 2. Updated the native plan, free roaming guide and both READMEs to match 519ded1. Simulator build 36 with CATSCREEN=tourRaces loaded each race 0 through 11 with zero issues and returned to exploration with the album intact. The private pace file still predates preview 35. Check camera visibility along the market route next.

Codex, January 2. FollowCamera checks 25 cm above the lens after lateral corrections and anticipates a raised edge by up to 70 ms or 45 cm. Added seam to scenarios.sh and verify-native.sh with the camera.swift geometry checks. See TESTING.md for the command. Before the change the route recorded 3, 14 and 31 low samples at 30, 60 and 120 Hz. Afterward all three reached 36/36 with zero low samples, wall penetration or cuts. Peak 120 Hz jolt measured 27.2 originally, 38.3 with clearance alone and 23.1 with anticipation. The 5,025 s general camera test passed with one cut, 11 mesh overlaps and 0.42 s maximum occlusion. Keep investigating occasional occlusion and the separate newcomer 15 delay near the cabinet in the preview 36 baseline.

Preview 37, January 2. Codex installed signed Release b437440 and verified build 37 without launch. iOS Debug, Release, strict signature, mesh comparison, fixture checks, audit and native Swift regressions passed. Mac and tvOS Debug builds passed before the camera change. The final seam, camera, courtyard, bench, feel, home and kitten scenarios passed once. Kitten included 60 trips, 32 solo returns, eight complete visits and 200 placements. A separate local probe of newcomer 15 passed 13/15. Two trials flagged low support near (0.56, 0.44, −30.6) after 467 and 503 seconds. The earlier cabinet wait did not recur. Neither intermittent fault is closed. No new phone timing data.

Codex, January 2. Added a following kitten to the seam scenario in linux/main.swift. Optimized Swift ran the round trip at 30, 60 and 120 Hz with 36 targets each, peak gap 4.25 m, final gap under 0.87 m and no hidden rescue. Next check support at the park step and a full group.

Codex, January 2. Walker and OtherCat now restore a grounded kitten’s paw height after lateral contact, limited to an ordinary step and available headroom. Added the park step to linux/kitten.swift at 20, 30, 60 and 120 Hz. Debug and signed Release 38 built. Kitten, bench, courtyard, home, feel and seam passed. A temporary pointed Trip.newcomer 15 probe passed 32/32 with the new code. Random crowds still vary. Investigate three followers drifting 12.1 m behind at Agrippas.

Codex, January 2. Added the walking route to CityView, CityMap and MapScreen. Game exposes the paused cat location. The seam test shares the same street coordinates. Simulator Debug built. Checked Hebrew and English portraits, plus a paused Hebrew market visit with a position dot. The map simulation kept all points in frame for both directions and four aspect ratios. The audit found 226 bilingual entries. Check group spacing next.

Codex, January 2. OtherCat now narrows the group on level streets and restores space as levels diverge. Walker resolves embedded grounded contact after crowd corrections. Added the cabinet regression to kitten.swift and three simultaneous followers to the seam run. Full kitten passed, including 60 trips and 200 placements. A temporary ten-minute pointed newcomer 15 probe passed 20/20 after the cabinet fix. Prior trials saw rare unsupported contact and recovery, so mixed crowd runs remain open. Debug and signed Release 39 built. The round trip peaked at 7.82 m from 12.11 m before, with all three within 0.47 m two seconds after arrival at all rates and no hidden rescue. Next verify installation and profile the same walk after device play.

Preview 39, January 2. Codex installed signed Release e3e0ed7 and verified the installed build with devicectl without launch. Preview 38 was internal. Strict signature and roaming mesh comparison passed. The final portable player passed the map, 36 recordings and 40 sprint scenarios on each of four screen shapes. Camera framing and position dot were inspected on Simulator. Debug builds on Mac and tvOS preceded the last cabinet adjustment. The phone timing file predates preview 35. No physical play result yet.

## Next

1. Follower contact. Run the wider crowd sweep with SEEDS=2 and the kitten scenario. Trace any remaining unsupported descent or recovery around the park cabinet. Keep the park step and cabinet regressions, solo and group market tests, and the original idle and collision limits. Capture the first failure before changing movement.
2. Continuous streets. Inspect stall edges, lighting and camera motion on the return trip. Map any adjacent built areas to the common terrain before joining. Check protected roof exclusions, return routes and follower access. Race scenes still have separate scales. See [ROAMING](docs/ROAMING.md).
3. Owner and QA. Validate preview 39 using [the device matrix](docs/TESTING.md). Ten minutes of exploration, camera, vibration, folded cape, rescue, map, race and return. Save private frame traces. Compare p95 with 16.7 ms before adding rendering work.
4. Race follow-up. Test the Jaffa cue with new players. Review landscape framing, the tight gap on 7-swipe 1124 and the drop onto street level on 8-stick 1883. Keep the dove attached to the scarf. Preserve free look.
5. Art and UX. Capture the face, paws at landing and folded cape in motion. Test the courtyard icons on device, smaller screens and controller focus. Check contact shadows, fur and cloth against the courtyard study before extending the treatment to the map and album.
6. Gameplay. Track 27 oscillations and 20 blocked straight exits on the new player paths, 34 oscillations and 18 blocked straight exits on assisted paths, nose and tail penetration, tile overlap, camera cuts and rare kitten fallback with controlled crowd seeds. Complete the rate and support matrix in TESTING. No weakened thresholds.
7. Research playtest. Five uncoached players, four independent rescues. Compare the direct roof route and plausible intermediate steps. Verify six uncertain stone facades and balcony clearances before enabling experiments.
8. After these gates, revisit offline package size and the store checklist in the archived queue. Prioritize built streets and realistic movement. Payments, store submission and Android remain outside this delivery.
