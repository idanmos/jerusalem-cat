# Jerusalem Cat | Game direction and playtest guide

> **January 2, 2027, current direction.** Exploration first, with a separate optional Races tab in the map. Automatic orbit and vibration default off, including legacy saves. Keep manual orbit, collision correction, readable takeoff and an always-visible folded cape. The owner is reviewing a courtyard-inspired interface, icon and title. Prior instructions to retire all races or freeze the menus are historical. Read [studio decisions](ART_DIRECTION.md), [feline evidence](FELINE_MOVEMENT.md), [street references](NAHLAOT.md), [comparative research](STUDIO_RESEARCH.md) and [device gates](TESTING.md).

## Earlier design record

> **Update** - [Roaming, movement and interface](ROAMING.md) supersedes all proposals for player-facing courses and prior UI direction. The following is the original research record. Read the update and TASKS first.

31 December 2026 • Native Apple game • Design review at `2ce5d6b` • Courtyard prototype at `35ea2d4`

**Read before planning, coding or reviewing.** [AGENTS.md](../AGENTS.md) governs the branch. [TASKS.md](../TASKS.md) owns priorities and verification. This is a design review, not a second backlog. Only the courtyard experiment below was commissioned for implementation. Further changes to modes, controls, art, platforms or business model require a decision. All studio comparisons are independent analysis of published work.

## The decision to test

Experience present-day Jerusalem through a cat's eyes. Can someone learn one courtyard well enough to come home by a different route? Can they tell a friend about the kitten afterwards without mentioning a counter?

The strongest opportunity is a familiar neighborhood seen at three heights. A wall is a route. The roof reveals the street the player just crossed. Coming back gives that street meaning. The cape, glide and pomegranates remain expressive exceptions in a grounded city. Preserve authored courses for people who enjoy mastery. Revisit a shared city only after demonstrating one journey at street scale.

### Play the slice

1. Select **free roaming** on the map. The numbered Nahlaot course is a different activity. Start a fresh visit. Stay on the ground within 2.4 m of the starting point and meow before finding the nearest rooftop kitten.
2. A reply is scheduled after 0.45 simulation seconds. A seven-second pill indicates bearing relative to the camera and elevation, including with audio muted. Starting at yaw zero, look right and a little forward. This is a bearing, not a path through walls. A second meow refreshes it after a 1.6 second cooldown. Ordinary contextual actions keep priority.
3. Approach the wall facing it, keep moving toward it and jump. Reach the kitten within the existing 0.8 m join radius. Pick a way home. The house cue lasts nine seconds, then meowing recalls it. No forced camera turn, countdown or fail state.
4. Land in the original courtyard. The hero must be within 2.4 m horizontally and less than 1 m vertically of the start. The follower must be grounded and less than 3 m away. The finish records the visit and the best active time. Look for **Two sets of pawprints** in the album. Pause and restart for a fresh attempt. No score is transferred to a course.
5. Control case: leave without calling. Find the kitten normally. No timed result is due. Starting after it has joined needs a new visit. This deliberate boundary keeps scores comparable within a small starting area. Position within that area and random pedestrians can still change times. This is a personal record only.

Source map under `ios/JerusalemCat/`: [Courtyard](../ios/JerusalemCat/Gameplay/Courtyard.swift) owns the state machine, [Life](../ios/JerusalemCat/World/Life.swift) selects the nearest elevated spawn and delivers events, [OtherCat](../ios/JerusalemCat/World/OtherCat.swift) animates the reply, [Roaming](../ios/JerusalemCat/App/Roaming.swift) passes the bearing and a single finish to [Game](../ios/JerusalemCat/App/Game.swift). [GameView](../ios/JerusalemCat/App/GameView.swift) presents eight screen-relative directions. [Album](../ios/JerusalemCat/World/Album.swift), [Save](../ios/JerusalemCat/Services/Save.swift) and [AlbumView](../ios/JerusalemCat/Features/Album/AlbumView.swift) retain the result. The optional field defaults to nil on earlier saves. Time uses active frame deltas before simulation clamping. The visit itself is transient.

**Measured in data.** [Life.json](../ios/Data/Life.json) starts at (-4, -0.094, 6). Target 1 is at (12.09, 7.821, 1.166), about 16.8 m away horizontally and 7.915 m higher. Its footprint contains the target at top 7.821 in [Nahlaot.json](../ios/Data/Nahlaot.json). Walker's maximum wall rise is 14. Data checks establish a plausible target. Actual approach, occlusion, audio distance, follower arrival, timing after interruption and camera recovery require play.

**Why the basket is absent from this first trip.** Testing whether the cat can reach home independently is useful before offering transport. If everyone gets lost at the same corner, improve that corner first. If people see the way and want an alternative, a single credible pulley can earn its place there. Preserve all course rides while testing.

## What six production teams teach us

The sources describe products or developer choices. The proposed experiments and tradeoffs are ours. No studio evaluated this project.

| Team and evidence | Decision and its value | Transfer, cost and test |
|---|---|---|
| Nintendo EPD, [Tears of the Kingdom developer interview, chapter 4](https://www.nintendo.com/en-za/News/2023/May/Ask-the-Developer-Vol-9-The-Legend-of-Zelda-Tears-of-the-Kingdom-Chapter-4-2383838.html), [Breath of the Wild GDC](https://gdcvault.com/play/1024562/Change-and-Constant-Breaking-Conventions) | Combining a character ability with many environmental possibilities can yield different journeys on a familiar map. | Give one climb at least two uses, such as reaching a kitten and finding an overlooked return route. Show the lower courtyard before takeoff. Keep alternate solutions valid. Do not take on a universal construction simulator. Count unprompted route changes. |
| Ubisoft Bordeaux, [Mirage level design interview](https://news.ubisoft.com/en-gb/article/7eOzoQpAyuvsN3U0kqJiyR) | The team describes readable unmarked parkour routes and dedicated polishing after beta. Architecture and movement need joint review. | Walk the trip both ways with a thumb. Mark every stop caused by unreadable edges, missing collisions or camera cuts. Tune one approach and one exit by hand. Generated map coverage alone says little about traversal. |
| Rockstar, [RDR2 horse AI talk](https://gdcvault.com/play/1027230/), [production slides](https://media.gdcvault.com/GDC%2B2021/making_horses_gdc2021.pdf) | The horse must sustain a relationship as well as carry the player. The movement inventory shows the production investment behind credibility. | Spend the next animation budget on anticipation, paw contact, responsive ears and a follower settling beside the hero. Look for the player stopping to check on it. A large crowd with generic behavior is a weaker test of attachment. |
| Sucker Punch, [Ghost of Tsushima effects](https://blog.playstation.com/?p=345372) and [world creation](https://blog.playstation.com/2020/07/09/crafting-the-world-of-tsushima/) | An existing wind system became a navigation signal. Local field recordings and scans grounded the world. | Use a kitten's actual call as a clue. Keep a brief equivalent when muted and test with the screen rotated. A bearing can point into a wall. Compare sound alone, sound with the pill and a visible moving silhouette. Reserve wind for physically consistent movement. |
| Insomniac, [traversal interview](https://blog.playstation.com/2018/09/06/insomniac-interview-the-tech-behind-marvels-spider-man/) | Tagged physical anchors let the system preserve momentum while choosing plausible connections. | Validate each potential basket's endpoints, rope clearance, sag, mount corridor and exit against real geometry. An authored safe landing beats automatic capture through a parapet. Test deliberate misses as well as successful mounts. |
| Playground Games, [Horizon Oval Circuit](https://forza.net/news/forza-horizon-5-high-performance) | One physical venue supports several event formats including timed Rivals. | Reuse a learned place for a voluntary personal best. Keep elapsed time quiet until the finish. Global rankings would require deterministic conditions, timing integrity and support capacity. Defer those costs. |

### The nearest competitors

[Little Kitty, Big City](https://www.nintendo.com/us/store/products/little-kitty-big-city-switch/) already combines self-paced urban exploration, animal friendships, mischief and customization. Hats and errands alone will not differentiate this game. [BlueTwelve's description of Stray](https://blog.playstation.com/2022/07/15/getting-to-know-strays-leading-feline-out-july-19/) documents direct observation of real cats for animation. Build an original reference library for paw placement, anticipation, shoulder movement and head turns. Compare silent side views at quarter speed. The differentiator to test here is recognizing a real Jerusalem street by its sound and shape, then finding a path a human would miss.

## The 35 baskets and the rest of the rooftops

At the review snapshot, counting the arrays in [Courses](../ios/Data/Courses) produced the following inventory. Counts refer to authored records, not verified visibility or reachability.

| Course ID | Place | Lines | Assigned pomegranates |
|---|---|---:|---:|
|0|Mahane Yehuda|3|24|
|1|Nahlaot|5|40|
|2|Ramparts Walk|4|32|
|3|Gazelle Valley|2|16|
|4|Jaffa Street|1|8|
|5|Yemin Moshe|3|24|
|6|Ein Karem|2|16|
|7|Old City|4|32|
|8|Mount Scopus|4|32|
|9|Sacher Park|2|16|
|10|Biblical Zoo|2|16|
|11|Evening in Mahane Yehuda|3|24|
|Total|12 course files|35|280|

Each line has exactly eight pomegranates. All item-to-line references are in range. There are 3,312 items of all types, including these 280. Reproduce by grouping each file's items by non-null line index, including zero. See [Course.swift](../ios/JerusalemCat/World/Course.swift#L108) lines 108 and 114.

- [Runner.swift](../ios/JerusalemCat/Gameplay/Runner.swift#L316) lines 316-348 compute lateral lean, damped swing, speed, jump or automatic fling, return and capture. [Score.swift](../ios/JerusalemCat/Gameplay/Score.swift#L35) lines 35-37 award ten once per rope per score instance on automatic fling with every linked item already taken. Jumping even with all eight gives a jump event. A buffered jump wins on the final tick. A player may reasonably expect the bonus either way. Show the intended rule before changing recorded behavior.
- Scoring checks events before proximity. A synthetic pickup at the exit could miss the bonus. The final authored item's projected distance to the endpoint is at least 2.58 course units across these lines, greater than its 1.25 horizontal reach. This weakens the same-tick theory in normal play. Test extreme steps and early exits before classifying a defect.
- [Troop.swift](../ios/JerusalemCat/Gameplay/Troop.swift#L7) sets the course display scale to 1/0.3. [Walker.swift](../ios/JerusalemCat/Gameplay/Walker.swift#L40) uses run 4.8 and jump 5.9. Runner line 21 uses 8.5 and 7.6. At upward acceleration 13 the ideal held-jump rises are about 1.34 and 2.22 in respective simulation units, ignoring discrete integration, boosts, ledge assists and release. These are not interchangeable landing envelopes.
- [Game.swift](../ios/JerusalemCat/App/Game.swift#L95) lines 95-112 replace the stage. Changing modes in place means solving coordinates, collision, camera size, save identity, reset, audio and loading. A button that merely turns off the timer leaves every one of those issues open.

**Policy to try later.** Keep all 35 in courses. In roaming, ordinary roofs keep usable physical features when supported by references. A real load-bearing pulley needs a believable use, slack, counterweight or operator and safe dismount. Never claim an invented installation exists in Jerusalem. Floating prompts, streak multipliers, compulsory lines of fruit, checkpoints, hearts and retries belong to an activated challenge. A real awning, rail or ledge stays consistent before and after it. Keep existing roaming pomegranates, golden fruit, kittens, secrets and cape. Do not relocate existing progress or remove features as part of a prototype. A failed shortcut must leave a route on foot.

## Independent product review

Early playable systems, low release confidence. These are editorial priorities from source review. They are neither measured device performance nor predicted review scores. The second number is the ambition if this direction succeeds.

| Dimension | Current / potential out of ten | What would change the judgment |
|---|---|---|
| Originality | 9 / 10 | Players describe a place and a cat action unique to it. |
| Identity | 8 / 10 | Recognizable local silhouette without labels. |
| World | 6 / 10 | One route rewards a second look at a different hour. |
| Graphics | 6 / 9 | Stone, fur, shade and contact survive a close camera. |
| Architecture | 7 / 9 | A second activity needs no new stage or duplicated input stack. |
| Physics | 6 / 9 | Predictable edges and stable contact across frame rates. |
| Animation | 7 / 10 | Paws anticipate and absorb a landing without skating. |
| Controls | 5 / 10 | New players reliably stop on a narrow ledge by touch. |
| Camera | 5 / 10 | Landing and return remain visible through a tight climb. |
| AI | 5 / 9 | A repeat visitor remembers an encounter. |
| Sound | 5 / 10 | Listeners can distinguish alley, roof and market. |
| Gameplay | 6 / 9 | The trip is fun even with score hidden. |
| Discovery | 6 / 10 | Players initiate a detour without a marker. |
| Emotion | 4 / 10 | Players voluntarily wait for a follower. |
| Open world | 4 / 10 | Two connected areas sustain exploration and return. |
| UI | 6 / 9 | No overlap or repeated lessons on small displays. |
| Performance | 5 / 9 | Low-confidence placeholder until measured on device. |
| Maintainability | 6 / 9 | Save and movement changes have reproducible test coverage. |
| Tests | 5 / 9 | Motion replays and actual app compilation gate milestones. |
| Release readiness | 3 / 9 | Clean build, device evidence, launch and migration soak. |

### Five pillars and three timescales

**Be a cat.** Tiny corrections, ear direction, blink, narrow squeeze, body stretch, paws on an edge, glance at birds and a tail that balances. **Living Jerusalem.** Places have rhythms and local voices. **Everything reacts.** Prioritize what the paw can reach. **Freedom of discovery.** Returning, lingering and ignoring a goal are valid. **Authenticity.** Use evidence, respect protected sites and distinguish fantasy from geography.

Every 5-30 seconds, offer a satisfying movement decision or reaction. Every 2-10 minutes, close a small story, rescue or discovery. Over hours, keep relationships, familiar routes, a personal album and optional times. A player who enjoys sitting still should hear and see change. A player who practices should find seconds through better choices.

### Alternatives and how to choose

| Direction | Why it might win | Main cost or failure | Cheapest discriminating experiment |
|---|---|---|---|
| Neighborhood rescue and recognition | Emotional reason to return | Fetch-quest repetition | After the first reunion, let the kitten greet the player next visit. Ask who they remember. |
| Rooftop mastery | Reuses runs, glide and rope mechanics | Touch precision, camera, scale | Offer one untimed shortcut and an optional personal best in the same footprint. Count voluntary retries. |
| Systemic market | Surprising shareable moments | CPU, chaos and unfair obstruction | One crate spills three oranges, pigeons scatter, merchant turns, another cat investigates. Cap propagation and reset offscreen. |
| Quiet observation and album | Accessible reward for careful exploration | Becomes a checklist | Recognize the same courtyard from two heights, reveal one sourced detail and allow an optional photo. Test recall without pins. |
| A changing day | Familiar geography feels different | Lighting cost, missed events | Compare one scene at morning and dusk with consistent weather and saved discoveries. Never require a real-world wait. |
| Extended narrative | Stronger arc and motivation | Writing, localization, staging and branching | One silent encounter with a visible consequence. Expand only if players look for a sequel. |
| Seamless city | Long-term freedom | Streaming, continuity, collision and navigation risk | Cross one real seam in both directions while following a kitten. Measure peak memory before promising more. |

The first and second can share one trip. Add the market reaction only if players enjoy touching things. The album can remember both. Test whether showing a best time changes a leisurely return into unwanted pressure. If so, keep it on the album page or offer it on repeat attempts only.

### Environment and direction

The following are design hypotheses pending local reference checks. The existence of a course does not establish free-roaming coverage.

| Location | Distinct verb | Legibility and restraint |
|---|---|---|
| Nahlaot | Find a path back | Recognizable courtyard, side ledge, roof sightline |
| Mahane Yehuda | Weave and investigate | Food, crates, awnings, changing crowd at dusk |
| Jaffa Street | Time a crossing | Bell, rails, visibly safe waiting area |
| Ramparts and Old City | Read the skyline and discover lanes | No traversal on holy buildings, protect sensitive places |
| Yemin Moshe and Ein Karem | Descend, pause, listen | Steps, gardens, bends, sourced landmarks |
| Gazelle Valley and the zoo | Observe quietly | Respect actual habitats and boundaries |
| Sacher Park | Play | Ball rolls, distant picnics, limited interacting groups |
| Mount Scopus | Read wind and glide | Clear landing and return on foot |

Design four layers where real geometry allows them. Start under a bench or parked vehicle, pass through the street, step onto an intermediate railing or ledge, emerge onto a roof with verified fixtures and doves. Aim for a safe route, a skillful route and a curious detour when the area supports them. Never invent climbable air conditioners or suspended cables to meet a quota.

### Feel, life and material response

- **Motion.** First prove slow approach, acceleration, pre-jump compression, two-paw catch, climb transition and credible landing. Then try rail balance, branches, stealth, balcony access and crawling. Open windows require authored interiors and an exit. Check posture at the instant control changes.
- **Camera.** Review idle, walk, sprint, jump, climb, glide, confined alleys and lookout. Preserve thumb intent on recenter. Track vertical landing space before showing skyline. During wall recovery record clipping, forced turns and moments without a visible destination. Never rotate the world just to reveal a clue.
- **Touch.** Use [Apple's touch-first design discussion](https://developer.apple.com/videos/play/wwdc2024/10085/) as a test prompt. Compare floating and fixed stick, reach, left-handed arrangement and opacity. Retain jump buffering, coyote time and immediate cancellation. A contextual interaction must communicate when it replaces a meow. Validate dragging while jumping, remote, tilt, controller and keyboard independently.
- **Population.** Start with identity, perception, intent, navigation, animation and one memory. A merchant unpacks, serves, notices fallen fruit, recognizes the cat and closes. A territorial cat guards space. A social one approaches. Birds respond to speed, scatter and return. Illustrative simulation bands are full detail within 10 m, reduced decisions to 30 m, navigation to 80 m, then abstract state. Profile before adopting and avoid visible state jumps.
- **Art.** Prioritize hero, contact shadow, foreground floor, walls and reachable props before distant skyline. Warm local stone needs joints, wear and plausible scale. Layer rust, cables, signs in appropriate local languages, laundry and variations from source references. Reconcile weather, time, wind, season and neighborhood rhythm. Avoid generic filters.
- **Sound.** Test with eyes closed. Try claws on metal, pads on stone, soft purring, alley reflections, train, market, air conditioners, birds and wind increasing with exposure. Verify spatial direction as the camera turns. Preserve a silent equivalent. Avoid ear fatigue from repeated notifications.

| Contact | Visible response | Sound and constraint |
|---|---|---|
| Stone, glass | Stable paws, believable highlights | Short tap, no casual shattering |
| Wood, metal | Different flex and rebound | Dull knock versus ringing claws |
| Cloth, cardboard | Sag, flutter, compression | Rustle, limited deformation |
| Wet ground, sand | Ripple or temporary prints | Splash or muted step, bounded decals |
| Grass and leaves | Bend, settle, disturb a bird | Local movement, shared wind |

### Engineering and release

Keep RealityKit and Metal until a measured constraint requires replacement. Existing areas are App, Core, Gameplay, World, Rendering, Features, DesignSystem and Services. Extract orchestration from Game incrementally. Keep deterministic simulation, navigation, movement and interactions independent of presentation. Rendering owns materials, visibility, animation and resources. World owns districts, time and spatial data. Share cloth, collision queries and asset loaders. Isolate perception, behavior and relationships when a second consumer appears. Audio and input consume explicit events. Activities, discoveries, progression and their views should be testable without running the renderer. Avoid a wholesale engine rewrite.

Candidate targets, all unverified: stable 60 Hz (16.67 ms), optional 120 Hz (8.33 ms) only with headroom, CPU under 8 ms and GPU under 13 ms at 60 Hz with pipelining. Measure actual presentation intervals. Aim for first interactive frame within four seconds, working footprint below 1 GB on the target device and no visible seam. Log cold and warm starts separately, device model, resolution, OS, build, p50/p95/p99 frame times, allocations, resident memory, thermal state and energy after 30 minutes. Use [Metal performance HUD](https://developer.apple.com/documentation/xcode/monitoring-your-metal-apps-graphics-performance/) and Instruments. Inspect idle, crowd, market transition, sky update, pause and repeated restart. Reduce distant animation, visibility and overdraw before compromising input. No crash, Metal error or lost save is acceptable.

An offline exploration game may appeal to cat lovers, families, platform players, visitors and locals. A premium release with a trial is a hypothesis. Test willingness to return before spending on expansions, sync or more geography. Avoid ads in motion, paid advantage, energy meters and artificial waits. Store decisions stay with the owner. No revenue or audience size is inferred from the comparison games.

### A playtest that could overturn the recommendation

Use five unfamiliar players as a formative sample. Observe one silent attempt per player before explaining anything. Give two the muted version first and alternate the order next round. Use a fresh visit, the same camera preset and the same starting hour. Record only consented observations locally.

- 0-1 minute: do they notice the call and understand that a roof is reachable?
- 1-3 minutes: count wrong walls, failed climbs, unintended camera turns, repeated calls and whether they locate the kitten.
- 3-5 minutes: can they identify the courtyard from above and return? Watch whether they turn around to wait. Ask what they would do next.
- Then offer an unprompted extra minute. Distinguish a faster retry, a detour, a quiet stop and quitting. Ask which landmark and living character they remember.

Provisional gates: four of five return unaided in five minutes, three voluntarily explore or retry, zero unrecoverable states. Small samples guide iteration only. If they miss the call, improve invitation or sound. If they know where to go but fail the climb, fix movement and framing. If they finish and immediately leave, test recognition or a new vantage point before enlarging the map. If they ignore the score but return to the kitten, prioritize relationships. Compare the next build against the same route and a control visit without the activity.

## Review checklist for every agent

Use these checks within the scope of the task. Existing branch rules remain authoritative. Aspirations here do not grant permission for new work.

### Place and behavior

1. Verify real Jerusalem details against a map, photograph or primary local source.
2. Record the source and uncertainty in TASKS for each new factual claim.
3. Keep fictional activity distinct from local history.
4. Respect holy buildings and roof occupancy rules.
5. Give each moving participant a purpose and a credible reaction.
6. Match movement and habitat to species.
7. Respect material, mass, friction and rebound.
8. Give meaningful contact visible or audible feedback.
9. Reward curiosity without forcing a checklist.
10. Keep characters, art, music and sounds original or properly licensed.

### Code and data

11. Test time steps, including a hitch, at multiple frame rates.
12. Consume simulation events once across substeps.
13. Keep rendering from writing gameplay state.
14. Avoid heavy synchronous main-thread work.
15. Keep asset loading off the frame path.
16. Reuse meshes, textures, buffers and shared behavior.
17. Avoid unsafe force unwraps in mutable state.
18. Validate binary versions, lengths, offsets, strides and indices.
19. Give each task an owner and cancellation plan.
20. Reject stale results after changing scenes.
21. Preserve the branch ban on task groups during loading.
22. Measure before and after changing a hot path.
23. Read older saves, preserve stable IDs and unknown discoveries.
24. Search for shared implementations before duplicating one.
25. Justify dependencies, document licensing and keep offline behavior.

### Picture and sound

26. Check for floating props at street and roof height.
27. Test camera and body clipping at corners.
28. Check paw skating and contact through turns.
29. Check missing textures and fallback materials.
30. Inspect detail changes at transition distances.
31. Match shadows to light and hour.
32. Keep wind consistent across cape, cloth, plants and particles.
33. Vary repeated models within the local reference.
34. Document each significant asset's measured cost.
35. Verify spatial sound and mute behavior with the camera turning.

### Player experience

36. Aim for visible response on the next frame.
37. Preserve manual camera intent.
38. Avoid recurring tutorial interruptions.
39. Check safe areas and supported orientations.
40. Review Hebrew and English including RTL and LTR.
41. Preserve accessibility labels and alternatives to sound or color.
42. Respect Reduce Motion when adding camera or UI effects.
43. Verify interruption, background, resume and saving.
44. Explain consequential failure in terms the player can act on.
45. Keep retry quick, predictable and free of stale input.

### Collaboration and evidence

46. Read AGENTS, TASKS and this guide at the current branch head.
47. Verify the current owner, branch and remote revision before editing.
48. Stay within the user-authorized scope and platform.
49. Leave main, browser and Android work alone.
50. Never force push or overwrite another agent's work.
51. Keep private device captures, credentials and personal data out of git.
52. Retain map credit on loading and linked attribution on the map.
53. Commit cohesive, reviewable steps with English agent attribution.
54. Update TASKS with sources, checks, gaps and the next step.
55. Run the compiler before claiming a build, including accessor macro expansion.
56. Report measured performance with the device and scenario.
57. Separate a code observation from a judgment about play feel.
58. Never equate implementation with acceptance.
59. Never weaken a failing test to turn a milestone green.
60. Add a regression check for each bug and state what it cannot prove.

## Evidence and document map

Report the strongest true milestone: planned, in progress, implemented, statically checked, compiled, automated tests passed, device verified, performance verified, accepted. Mark blocked checks explicitly. A Python model cannot validate Swift macros. Use `sh ios/tools/verify-native.sh` on a Mac with Xcode and the Metal toolchain. It includes the courtyard scenario, recordings and generic iOS build. Also play the actual route. A scripted state test does not climb the wall.

Keep a single source for each concern. Use [architecture](architecture.md) for boundaries, [native plan](native-plan.md) for platform and performance, [roaming](free-roaming.md) for district work, [living things](living-things.md) for intelligence, [realism](realism.md) for contact and materials, [winding courses](winding-courses.md) for traversal, [binary regeneration](binary-regen.md) for assets, [iOS README](../ios/README.md) for tooling and [handoff](HANDOFF-2026-12-31.md) for historical context. Art direction, world references, camera, controls, research decisions and playtest criteria live here until substantial separate specifications exist. Keep known issues and work status in TASKS. Link new specialist documents from AGENTS when they earn a separate file.

Recommended sequencing after existing commitments: prove build, controls, collision and courtyard on hardware. Then prove one continuous market boundary with one memorable interaction. Consider more districts, weather, broader stories and release work only after the first two tests justify them.
