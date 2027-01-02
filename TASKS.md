# Jerusalem Cat | Native work queue

**Working now:** Codex 01:51 local. Cat and courtyard realism, matched comparison and device preview.

[Current handoff](docs/CONTINUE.md) · [Rules](AGENTS.md) · [Integration](docs/INTEGRATION_REPORT.md) · [Archive](docs/QUEUE_SNAPSHOT.md)

Completed by Codex, January 2. Recovered 68 local and 12 lane commits, joined the native branch, regenerated Nahlaot, restored 36 recordings, made vibration and auto turn optional, repaired cape visibility and follower support, added 12 optional offline races, moved the app to Swift 6 and installed preview 18. Device gameplay is unverified.

Preview 19, January 2. Codex installed the signed courtyard prototype without launching it. The iron fan, plant and pot are original art inspired by the courtyard study. Their dimensions are artistic estimates. The sealed arch and landing dimensions follow court.py and CourtyardLedges.swift. See [art direction](docs/ART_DIRECTION.md).

Codex, January 2. Simulator build passed. Captured a controlled baseline with CATHOUR=15.3 and CATPOS=5.5,0,6.8,0,5.55,0.18,6.07,5.5,0.17,6.59,37 (cat xyz and yaw, eye xyz, target xyz, field). Next compare coat and ground contact. No device changes in this step.

Codex, January 2. Player input now requires jump for assisted mounts. Autonomous paths retain their own assistance. Simulator build and courtyard test passed at 20, 30, 60, 90 and 120 Hz including held approach, planter clearance and ascent and descent. Next check movable props and cape fit on a device.

Codex, January 2. Simulator build and native courtyard test passed with a blocked pot at the nose. Fallen and broken objects remain exempt. Next compare the cape and fur. Physical contact needs field testing.

Codex, January 2. Debug build passed. Compared folded cloth from the side and rear against the measured cat.body profile. Flight keeps its original full extension. Next inspect contact and fur, including device motion.

Codex, January 2. Simulator portrait reviewed and rebuilt with softer flank stripes. Hero markings follow the mesh, layer count unchanged. Next verify paw contacts and inspect device frame cost.

Codex, January 2. Contact shadows reviewed in simulator at eye level and from behind. Up to four extra small planes on the roaming hero only. Next compare the courtyard and check performance on hardware.

Codex, January 2. Regenerated and inspected the sealed niche from the approach in simulator. Brass pins, original shutters and flowers are artistic choices from the owner-selected courtyard concept. Next test damp paving.

Codex, January 2. Simulator comparison passed for the localized limestone treatment. Reduced dark speckles after the first review. Kitten checks are being repeated with the previous tank landing clearance before device refresh.

Codex, January 2. Added solidPlayer alongside solid. Same 4099 approaches produced 53 oscillations before damping and 27 after, 20 straight exits blocked versus 14 before, zero trapped in every direction. Nose penetration persists. Debug build and controller approach then jump passed. Next review follower checks.

Codex, January 2. Reset stale supports and restored original tank step. A shallow landing at the wall near (-11.7, 16.3) failed in repeated descents. Require support for both forepaws and the first stride. After rebuild the isolated route passed 36 repeats. Kitten, home, feel, courtyard and solidPlayer passed. Simulator and signed Release builds succeeded. Next install without launching.

## Next

1. Owner and QA. Validate preview 19 using [the device matrix](docs/TESTING.md). Ten minutes of exploration, camera, vibration, folded cape, rescue, map, race and return. Save private frame traces. Compare p95 with 16.7 ms before adding rendering work.
2. Art and UX. Capture the face, paws at landing and folded cape in motion. Test the courtyard icons on device, smaller screens and controller focus. Check contact shadows, fur and cloth against the courtyard study before extending the treatment to the map and album.
3. Gameplay. Reproduce the remaining 34 oscillations, 18 blocked straight exits, nose and tail penetration, tile overlap, camera cuts and rare kitten fallback with controlled crowd seeds. Complete the rate and support matrix in TESTING. No weakened thresholds.
4. Research playtest. Five uncoached players, four independent rescues. Compare the direct roof route and plausible intermediate steps. Verify six uncertain stone facades and balcony clearances before enabling experiments.
5. Only after these gates, revisit the market export, streaming, offline package size and the store checklist in the archived queue. New districts, monetization, Android and major art or control changes need owner approval.
