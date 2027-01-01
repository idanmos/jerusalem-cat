# Jerusalem Cat | Native recovery, January 2, 2027

Codex. Source acceptance point `be22426`. See the [reproduction guide](TESTING.md), [handoff](CONTINUE.md) and [one queue](../TASKS.md).

## Evidence and preservation

The verified native remote was 624d64024785836e64b5065a24e9fb25ca967849, Downloads was 83f3d54abaf2575065c95e7091cb77ebb55ff0b9. Merge base 3ebadb7aca2400c8845b296197712c7e5c049521, 68 local and 16 remote commits. A separate 12-commit lane stack was prepared but not in that working tree. Historical checkout 83463ab was an ancestor with private settings. Those were preserved before removing the redundant checkout at the owner's explicit request.

Before edits, a private timestamped copy including .git, a 3,267-file checksum comparison, index and worktree patches, local refs including two stashes, and verified local and remote bundles preserved rollback. Signing overrides belong in ignored ios/Team.xcconfig. Local Xcode catalog extraction, workspace and user settings remain private. Do not clean, reset or stash the owner's changes. The GitHub copy cannot reconstruct those private files.

First parent follows the native remote via ea0ed6c. Recovered local trees entered via 8892d2a and prepared work via 7640271. Unpublished session trailers were removed before publication. Commit authorship and dates were retained. [All 80 original and publishable commits](RECOVERED_COMMITS.csv) were paired by identical tree. Older IDs in the history can be looked up there.

[Path ledger](RECOVERY.csv) compares the five trees at the source checkpoint, before this documentation refresh. Columns include blob prefixes, byte sizes, same-content paths and final modes. Base 670 files, local 822, remote 671, prepared 827 and candidate 830. Local versus remote had 569 identical paths, 152 local-only, one remote-only, 49 local edits, 30 remote edits and 29 divergent edits. No tracked remote path was dropped. Matching bytes do not make separate resource names interchangeable.

## Other lines of work

The native line already includes the screens history (PR 4), zoo work (PR 1) and earlier contributions from the cat, things, album, hours, places and animals branches. Relevant incorporation points include 8f4ffd2, aba1cb9, 63077ee and 98c0322. PR 2 closed, PR 3 was Android. Keep the web main, Android, Pixel Android port, controls, concept, ceramic and project-thread branches separate. The separate market experiment b357038 reports 251 houses, about 34 MB and 1.6 million triangles over unfinished ground. It lacks validated streaming and a walkable return. Preserve the source experiment outside the active street.

## Decisions by subsystem

| Area and ancestry | Resolution |
|---|---|
| App shell, save, input and navigation | Local SwiftUI screens and RealityKit lifecycle lead. Keep 260064a observation fixes, 2ce5d6b HUD and street behavior, 1721b76 listener after camera installation. Defend older optional control fields and out-of-range sizes. Restore races only as an explicitly selected map tab. Save.order drives 12 offline choices. Album and race records stay separate. |
| Previous gameplay | Keep 9e3052b lighting, cloth and transition work, f48b2ef reverse tree climb, 4bb2ddb score-once and race camera, 35ea2d4 rescue, fd1ac64 support and roaming, daeef59, ad24aaf and 166b123 compact landings, sustained touch and clearance. Preserve the two-way courtyard and visible supports of 50c6534 and 849b7dc, plus the research and handoff work of d2df9d0, cee2b0a and 3ebadb7. |
| Pixel and Muse | Preserve the steering and HUD lineage of 323c559 and sky work of 078548a. Keep useful contact and feedback work of e03aad7 with event consumption and opt-in vibration. Disable automated roaming turns by default. The supplied feline notes motivate a route experiment in [art direction](ART_DIRECTION.md). |
| Remote 37d84ed, 3040ce1, 624d640 | Preserve historical coordination and market evidence in Git. Replace stale active state. |
| 517a1be, eac068a | Keep the recording-compatible Course, park collision rules and courses 3, 9, 10. Preserve platform fixes, verbatim numeric output, fallen item recovery and separate controller thresholds. Keep the working text audit instead of importing a reference to an undefined variable. |
| 1bcbe23, bfd88b3 | Preserve intent of curb versus hop and accurate tops through newer local swept paths, four-paw support, compact seats, held-input brake and 0.24 m step. Avoid reverting to a simple height check. Guard the follower trail, forbid resting rollback onto absent support and retry a blocked route before emergency relocation. |
| 65cadc9, project | Keep private team include. Use Swift 6, isolate font access, snapshot the pause sky, keep AppKit events inside their monitor and make mutable platform state runner-local. Explicit Info.plist only. All four processed plists matched their pre-change values. Retain existing iOS 18 minimum because of RealityView and mesh APIs. No new packages, targets, task-group loading or account changes. |
| d120f25, 2379fc5 | Retain reduced sky and material writes, update the dark boundary and use the local cloth mesh tracking and time-of-day lighting. Preserve local baked lamp, specular and moving figure work. Inspect evening animals on device. |
| f1afec5, bbb3808, 21671b5 | Retain compact numbered geometry and crowd avoidance. Numbered meshes went from 382,929,358 to 291,120,278 bytes. Keep photographic street generation, the local furniture, plants, laundry and stone work. |
| 690ee7f, c4fed80, 51f3776 | Retain offline exporter history and reusable dressing. The skyline fallback and lamp channel conflict with the current Clal geometry, ground maps, normals and baked lighting. Never mix those vertex encodings or superimpose both streets. |
| Tests and tooling | Portable SIMD support now mirrors missing vector, quaternion and matrix operations. Host app compiles its own Apple SIMD implementation. Add saved-control, stationary landing, orbit, follower and simulator map round-trip cases. |

## Content and runtime audit

The browser, JS exporters, tools/lion/head.blend and Python street generators are authoring inputs. The app loads native data without running those tools. World.Pack checks CAT1, bounded 64-byte piece headers, 44-byte points and index ranges. The ten-part cat.body, Fur.metal, CatBody and Surfaces.metal form one versioned rendering path. Keep the meshes, texture coordinates, ground lamp data, rules and collision source together. Production regeneration yielded 863,637 triangles and 172 pieces with rules byte-identical to the recovered lane. [Stone sources and licenses](NAHLAOT.md) and credits.txt cover provenance. Keep the two added Poly Haven CC0 textures.

A three-balcony export reached 271/272 eligible tops and stranded three isolated kittens. A chair impaired a railing exit and a cabinet conflicted with a side rail. Keep experiments in source, disabled in production. Loading artwork is excluded. All 123 other Data files compared byte-for-byte with the signed app. The signed bundle occupies about 395 MiB locally versus 87 before restoring races. These are filesystem measurements. The cost of offline courses warrants a later delivery review.

## Results and residuals

- Independently replayed 624d640. Its 5,029 walks had 24 blocked straight exits. Its test reached 111/125 tops, and 36 recordings matched. Current object definitions and denominators differ.
- Final verify-native.sh exited 0. 17 regressions, seven malformed packs plus a valid one, 203 bilingual texts, 36 matching runs (217,616 recorded steps), lesson, map, scenarios and real unsigned Debug build. The portable shim on macOS passed bench and kitten. No separate Linux host result.
- Bench 18/18 up and down. Object scan 271/271 eligible tops, 1,660/1,784 approaches, 371/371 along and 1,660/1,660 descents. Maximum nose intrusion 2.49 cm in that specific test. Separate stress sweep had 4,099 walks, 18 blocked straight exits, zero trapped on all sides, 34 oscillations and a worst corner probe of 20.2 cm. Do not treat either metric as clearance of the entire animated body. Tile layers, tails and blocked approaches still need visual review.
- A newcomer test exposed 15 unsupported samples near the cabinet. A broad release during navigation broke completed trips and was rejected. Release now applies while resting. A subsequent long run exposed emergency relocation. Retry pathfinding first. Final isolated followers 200/200, other kittens 32/32, trips 60/60, complete visits 8/8. The exact suspended start has a regression. Crowds vary and hidden recovery remains possible.
- Camera over 5,007 simulated seconds was hidden 0.25%, longest 0.42 s, out of frame 0.02%, zero inside or under, 11 swallowed samples and one cut. Automatic yaw is optional. Following and avoiding a wall can still move the eye.
- Swift 6 builds passed on iOS device, simulator, macOS and tvOS Debug, plus signed iOS Release with Metal. On the iPhone 18 Pro simulator, reviewed opening, rescue, roaming, pause, album, settings, map, selector and race. Corrected overlapping Hebrew counters. Final tour entered all 12 stages with zero load issues and returned with the album unchanged. Preview 17 and 18 were installed and verified, never launched by Codex on hardware.
- No current phone performance trace. Earlier 46–53 moving FPS is historical. Measure per-frame pose and cloth work, material changes, upload stalls, overdraw, memory after repeated map transitions and time spent on the main actor. Avoid concurrent loading until the historical crash has a reproduction. Pending physical checks and untested combinations are in [TESTING](TESTING.md).

## Rollback

Use a new detached worktree at 624d640 for original remote, e820648 for recovered local, 7640271 for merged lanes or 7dad2d1 for preview 17. Keep a copy of saves before testing an older reader. Restore original unpublished identities and Xcode state from the private verified bundle and filesystem copy in a separate directory. Never publish the raw backup. For shared rollback, revert the smallest failing commit in a review branch, run the full checks and fast-forward via normal review. Do not rewrite remote history.
