# Jerusalem Cat | Native work queue

**Working now:** Codex 02:28 local. Hero portrait, scarf and courtyard light, comparison and device review.

[Current handoff](docs/CONTINUE.md) · [Rules](AGENTS.md) · [Integration](docs/INTEGRATION_REPORT.md) · [Archive](docs/QUEUE_SNAPSHOT.md)

Completed by Codex, January 2. Recovered 68 local and 12 lane commits, joined the native branch, regenerated Nahlaot, restored 36 recordings, made vibration and auto turn optional, repaired cape visibility and follower support, added 12 optional offline races, moved the app to Swift 6 and installed preview 18. Device gameplay is unverified.

Preview 19, January 2. Codex installed the signed courtyard prototype without launching it. The iron fan, plant and pot are original art inspired by the courtyard study. Their dimensions are artistic estimates. The sealed arch and landing dimensions follow court.py and CourtyardLedges.swift. See [art direction](docs/ART_DIRECTION.md).

Preview 20, January 2. Codex installed the signed iOS build from `ff1f7c9` and verified the bundle without launching on hardware. The player presses jump to mount the bench or furniture. The folded cape follows the shoulder, the hero has finer tabby fur and foot shadows, and the courtyard has a shuttered niche, planted pot and localized stone shading. The camera and haptics defaults are unchanged.

Codex, January 2. Preview 21 portrait. Regenerated cat.body with a nasal patch anchored to the head. Compared two simulator passes and softened the mouth. Fixture and Debug build passed. Next fit the scarf to the cape.

Codex, January 2. Compared the folded cloth twice from three sides. Reduced gloss and tuned clearance at the hem. Body fixture and Debug passed. Existing steps.things had five baseline geometry check failures with decorative surfaces. Next separate those from the structural climb.

Codex, January 2. Preview 21 courtyard pass. Simulator build and check-models passed, including solid foliage and landing clearance. Next check evening fur and signed build.

Codex, January 2. Evening portrait compared in simulator. Release and Debug built. Next review race controls and route readability.

Codex, January 2. Race camera verification. Twelve margin misses across two recordings before aim correction, zero after across all 36 portrait replays. Event streams and scores match. Next verify all course loads and install.

## Next

1. Owner and QA. Validate preview 20 using [the device matrix](docs/TESTING.md). Ten minutes of exploration, camera, vibration, folded cape, rescue, map, race and return. Save private frame traces. Compare p95 with 16.7 ms before adding rendering work.
2. Art and UX. Capture the face, paws at landing and folded cape in motion. Test the courtyard icons on device, smaller screens and controller focus. Check contact shadows, fur and cloth against the courtyard study before extending the treatment to the map and album.
3. Gameplay. Track 27 oscillations and 20 blocked straight exits on the new player paths, 34 oscillations and 18 blocked straight exits on assisted paths, nose and tail penetration, tile overlap, camera cuts and rare kitten fallback with controlled crowd seeds. Complete the rate and support matrix in TESTING. No weakened thresholds.
4. Research playtest. Five uncoached players, four independent rescues. Compare the direct roof route and plausible intermediate steps. Verify six uncertain stone facades and balcony clearances before enabling experiments.
5. Only after these gates, revisit the market export, streaming, offline package size and the store checklist in the archived queue. New districts, monetization, Android and major art or control changes need owner approval.
