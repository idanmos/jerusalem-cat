# Nahlaot | Roaming, movement and interface

**Preview 41, January 2.** Codex added a circular map opposite Pause in free exploration. The centre arrow shows the cat's heading. The street plan rotates with the camera unless Reduce Motion keeps north up. Gold follows the city map's market walk. Building outlines come from collision geometry and do not guarantee a passable path. Notices, pickup counters and performance numbers take priority. Tap the circle to pause and open the city map, then enter exploration to resume in place.

On Simulator set CATSCREEN=tourStreetMap and CATPOS=-98,0.15,-191,1.57. Check the console for Street map restored true. This exercises the button action and return, leaving touch accuracy and frame pacing for device review.

> **January 2, 2027, current direction.** Exploration first, with a separate optional Races tab in the map. Automatic orbit and vibration default off, including legacy saves. Keep manual orbit, collision correction, readable takeoff and an always-visible folded cape. The owner is reviewing a courtyard-inspired interface, icon and title. Prior instructions to retire all races or freeze the menus are historical. Read [studio decisions](ART_DIRECTION.md), [feline evidence](FELINE_MOVEMENT.md), [street references](NAHLAOT.md), [comparative research](STUDIO_RESEARCH.md) and [device gates](TESTING.md).

## Continuous exploration, January 2

The owner opened adjacent built areas for walking. The playable rectangle is 208 by 338 metres. From the courtyard head north along the lane just west of the park, turn west across Agrippas and follow the market lanes. No course transition or time limit. The race assets use separate scales, platforms and lighting. Do not treat their backdrop as collision data.

Preview 39 shares City.marketWalk between the gold map line and the round-trip scenario. The basket marks the market end, the paw marks Nahlaot and a dot shows the paused cat. This is a static route in city map coordinates. It does not reroute around crowds. Test both one and three followers using [the route checks](TESTING.md#round-trip-through-the-market).

Rebuild in isolation with prepare-export.sh on the original cbee1b3 street. Take export.js, bake.cpp, pack.py and the separate solids.py from [the market experiment](https://github.com/idanmos/jerusalem-cat/tree/b357038/ios/tools). Use the Node bench or chunk the base64 geometry in Chromium. Run export.js raw without ALONE, pack.py raw joined, then the historical solids.py raw on a copy of joined for contacts. Run the current connect-market.py with the original ios/Data, joined, contacts and a clean output directory. Only bring back Nahlaot.json, Places/roaming.mesh and ground_light.png together. Keep the current local light, lettering, save coordinates, objects and courtyard ledges. Re-run the portable seam scenario and inspect CATPOS=-124,0.014,-221,0 and -98,0.15,-191,1.57 in Simulator.

The shared map follows g/c0.json and the original terrain. [Market notes and references](https://github.com/idanmos/jerusalem-cat/blob/b357038/docs/market.md) explain the shop types and artistic estimates. The 750 meshes include 388 detail groups eligible for distance culling. All load at startup. Check memory, boundary joins, roof edges, lighting after dark, vendors, stall undersides and rare camera occlusion before release. This supersedes the single-district restriction below.

## Market sight line, preview 44

Codex repeated the obstructed view in Hebrew portrait using CATPOS=-89,0.32,-191.5115,3.14159, CATVIEW=middle and CATHOUR=14. Keep the cat stationary through the initial clearance turn. Inspect both the yellow and red produce displays. The earlier view lost the entire cat behind the wood even after the fruit opened. World.swift selects shopWood for wood.near.shop groups only. Surfaces.metal uses the existing dithered foreground opening with extra room below the body. The counter still supports the cat and the camera controls are unchanged.

The portable camera check at the same spot reported no hidden frames for four headings. Its Insides mesh filter skips triangles more than 60 m from the local origin, and the collision rays miss the surface of these counters. Use rendered captures for this gate. Recheck free orbit and physical frame time when a device play session is available.

## Market return inspection, preview 42

Codex inspected Hebrew portrait Simulator at 21:00 with CATPOS=-121,0.15,-189.8,-1.51 and -80,0.15,-192,-1.51. Lamps lit the paving, fruit edges and coat. The display remained clear of the paws and the corner notice yielded to the circle. The 36-target seam passed at 30, 60 and 120 Hz. Worst continuous camera occlusion was 0.10 s. There were no camera cuts, wall entries or follower rescues.

A temporary Swift 6 Walker probe sampled x from −121 through −80 every 0.5 m at z = −191 − (x + 98.3) × 0.055, yaw −1.51. Walk along each Z direction for one second, then reverse for up to three seconds. Across three rates 497 of 498 paths came back to within 0.5 m of the lane axis or crossed it. Maximum floor discrepancy was 0.087 m and depth at 20 cm above the paws was zero.

At 120 Hz, x = −89 toward positive Z reached a 0.78 m support at (−89.246, −188.628). Straight reversal remained blocked. Either lateral input for 0.75 s followed by negative Z for 1.25 s returned to the lane without jumping. Preserve the stall contacts. At CATPOS=-89,0.32,-191.5115,3.14159 and CATHOUR=14 the opposing display and fruit hid the cat in two Simulator captures. The centreline test misses this yaw. Check stationary orbit and the imported zero-thickness supports in Place.depth before changing the lens. No inference about physical device frame pacing.

## Market after sunset

The [original joined bake](https://github.com/idanmos/jerusalem-cat/blob/b357038/ios/tools/bake.cpp) stores square-root lantern irradiance divided by the square root of three in ground_light.png blue. World.swift binds that texture to the ground, fur and cape. Surfaces.metal fades in its contribution between 61 and 65 m from the centre along either axis. The local lamp atlas still supplies the courtyard. Warmth, height falloff and exposure are artistic estimates. Ground light on the coat is an approximation and can spill onto low elevated surfaces.

Run `python3 ios/tools/lamps.py --check` with the existing asset environment. Compare simulator captures at CATPOS=-98,0.15,-191,1.57 with NOHUD=1 and CATHOUR=14 then 21. Check the shadow between stalls, tile detail and readability of the cat. The extra night texture sample on moving fur and wool needs device timing.

## Earlier design record

31 December 2026. Start with [AGENTS](../AGENTS.md) and [TASKS](../TASKS.md). This file supersedes the course recommendations in [the earlier review](GAME_DIRECTION.md). The original analysis remains available for comparison. Code milestone [fd1ac64](https://github.com/idanmos/jerusalem-cat/commit/fd1ac64994926978c117abbfda5d15de77820cbd).

> **State on 1 January 2027.** The gate below still holds: no second district before the owner confirms Nahlaot on a phone. What changed since this page was written: the cat gets on, along and off every drawn thing up to 3.2 m high (`tools/solids.py`, `Place`, `Walker`), leaps 1.8 m, and a stone shelf replaced the first bench of the climb. All screens were made anew, so the table under "Interface concept" is history: the look is decided and described in [AGENTS](../AGENTS.md), the parts are in `DesignSystem/Street.swift`. What passes and what is open: [CONTINUE](CONTINUE.md) and [TASKS](../TASKS.md).

## Single district release gate

Keep Nahlaot as the only playable proving ground. No district conversion until the owner confirms a device pass on movement, camera, interaction readability, sound, sustained frame pacing and the return loop. Once proven, reuse the systems and author each distinct location for free exploration. Merge overlapping course variants. Do not duplicate the whole neighborhood.

Working title proposal only: **על גגות ירושלים** (Jerusalem Rooftops). Icon concept: a single dark cat with a notched ear on a Jerusalem limestone arch against an apricot sunset. No type or small ornaments. Check silhouette at notification size. No change to shipping identity or bundle ID.

## Traversal is a release requirement

Each new object must define where the paws can stand, which approaches are clear and how to leave. If an object cannot carry the cat, the shape and reaction must communicate that. Test ascent, free-jump landing, four paw samples, head clearance, a two-second hold, release, reverse and loss of support. Test the visible model as well as the collision shape. A point on the correct plane alone is insufficient. The current map has four reconstructed planks and two explicitly tagged tree forks. Untagged scenery remains unverified. Include high roofs and fast drops in every district review.

## Studio decision

One continuous adventure seen from the height of a cat. The current playable neighborhood is Nahlaot. The entrance map, journal and controller no longer offer numbered runs. Never restore a course browser by adding pins, completion lights, difficulty ratings, timed gates or empty district tabs. Keep old save keys intact. The original simulation, source data, packed scenes and recordings are retained as a reference library. Removing the public entry points does not remove those assets from the bundle or prove a smaller install.

A single spatial skill should be useful in several situations. A chair is a place to rest, an intermediate step and a vantage point. A kitten is a character to recognize by sound. When a player ignores the invitation the courtyard should still be rewarding. Earn the next district with five interesting minutes in this one.

### Reuse policy

| Existing work | Suitable role in exploration | Constraint |
|---|---|---|
| Basket, lean, pendulum | A supported goods lift with a return on foot | Author both anchors and dismounts at cat scale. No resurrection of the 35 challenge lines. |
| Lanterns and fruit | Local cues, bird or merchant interactions, occasional keepsakes | Avoid trails of icons and compulsory sets. |
| Glide and wind | Short escape to a recognizable ledge | Show the landing and distance. Keep the cape as intentional fantasy. |
| Trains, crowds, market | Timing and changes in neighborhood rhythm | Verify geography, safety and performance before expanding. |
| Existing personal time | Optional record on a courtyard visit | Test moving the time entirely into the journal if it feels competitive. No ranked runs. |

## Movement research archive

Source A is the owner-supplied Muse research *How a cat really moves through the world*, dated 31 December 2026. The shared document lists 22 references. This public engineering summary preserves the relevant observations, uncertainty and design translation. It omits the share token, private content and third-party illustrations. The entire bibliography was not independently verified.

### Independent cross-checks

- [McVea and Pearson, obstacle memory](https://pubmed.ncbi.nlm.nih.gov/16436604/) studied how cats step after the forelegs pass an obstacle and the animal pauses. A useful animation model is to retain a contact after the head clears it until the rear paws clear it too. The study does not establish the dimensions of a game collider.
- [Wang et al., kinetic analysis of landings](https://pubmed.ncbi.nlm.nih.gov/31737447/) measured seven cats landing passively from 30, 50, 70 and 90 cm. Peak vertical forces increased with height. Use impact speed to tune the duration of compression, sound and recovery. These observations do not establish a safe fall height or a maximum voluntary jump.
- [Apple game controls](https://developer.apple.com/design/human-interface-guidelines/game-controls) and [touch-first game design](https://developer.apple.com/videos/play/wwdc2024/10085/) are platform references for the interface tests. The sizes, colors and behavior below are project choices.

### What to simulate

1. Stalk and walk. Let the gaze lead the head, shoulders rotate with the next paw, and hind feet use the remembered front contact. At low stick deflection the player should be able to stop on a sill. At speed lengthen the stride before increasing cadence. Record braking distance per input method.
2. Jump. Scan the intended direction, compress the hindquarters, extend the spine, then bring front paws toward a reachable lip. Preserve steering and distinguish a step, a short hop, an edge catch and sustained climbing. A miss must restore air control immediately.
3. Ascend. Rough bark, deep joints and accessible edges may support a claw or paw. Smooth glass, polished stone and uninterrupted sheet metal should offer only real edges. Grip depends on shape and material. A wet roof should change braking more than heading. Test rather than assuming a universal friction coefficient.
4. Descend. Evaluate the way back before the player commits. Allow a backward descent on suitable trunks, a turn at a stable fork or a short controlled drop. A narrow, flexing branch can signal uncertainty before the cat transfers weight. Use the tail and lowered posture to communicate balance. Avoid scripted turns while a player is aiming.
5. Balance and squeeze. Shoulder and pelvis clearance matter separately. Give rails a stable direction, gentle inward correction and a deliberate exit. Do not infer body width from whiskers. Test a narrow horizontal gap separately from a low vertical opening.
6. Land. Forequarters absorb the first contact, hind legs settle, tail catches balance and the camera preserves the next destination. Righting in air does not imply immunity. A game recovery to a nearby stable surface is preferable to an uncontrolled camera, injury simulation or a forced replay.
7. Explore. A cat's preferred route can differ from the highest possible jump. Favor cover, wide stable landings, a view, a way down, a familiar scent or a sound. For NPCs weight startle, confidence, exposure and time of day. A moving target should change ears and eyes before it changes the path.

### Tuning hypotheses from the shared research

These are candidate game parameters, not population limits or physical safety advice.

| Situation | Working proposal | What to test |
|---|---|---|
| Body scale | About 0.50 m body, 0.25 m shoulder | Compare mouth, chest, paws and rump against the same physical proxy. |
| Low rise | 0.30-0.60 m | Keep hands free for steering. Current assist probes rises above 0.14 m up to 0.50 m. |
| Comfortable upward jump | 0.8-1.2 m | Current short assist probes to 1.2 m with jump. Validate landing depth and headroom. |
| Edge catch | 1.3-1.6 m | Require a lip and room for the torso. Future two-paw pull-up. |
| Blank wall above 1.8 m | Find intermediate supports | Current legacy wall climb still permits up to 14 m. Do not cap it globally before proving reachable roof routes. |
| Chain | Rise 0.6-1.1 m, horizontal spacing 0.5-1.5 m | Author more than one approach when the real place permits. |
| Same-level gap | 0.8-1.4 m comfortable, 1.5-2.0 m demanding | Model both departure and arrival width. Avoid assuming 2.2 m is a biological cutoff. |
| Long descent | Above 2.5 m consider intermediate steps or recovery | Validate with feel tests. No scientific damage threshold is inferred. |

No verified universal sprint speed, braking distance, slope cutoff, whisker rule, optimum takeoff angle or safe fall limit was established. Record surface coefficients and thresholds as authored parameters. Preserve the distinction between an observation, a prototype and a device result.

## Why the head crossed a bench

The archived exporter models a 1.44 m by 0.40 m plank with its surface 0.42 m above the base. In [Nahlaot.json](../ios/Data/Nahlaot.json) four seats have three samples each. Centers are roughly 0.50 m apart with radius 0.20 m. This leaves two 0.10 m gaps per seat. Even the original 0.07 m floor allowance per radius leaves scalloped edges off the centerline. The walker also allowed obstacles below 0.50 m through its horizontal push but waited for center support before raising the body. All four centers are approximately 0.24 m from the nearest house outline, closer than the 0.30 m forward check. Approaching square to the wall can therefore reject the center. The walker now turns along the plank in flight, constrains its center to the inner 0.80 m and tests both ends. These are geometry measurements and implementation decisions. Device reproduction of the exact reported pose remains open.

[Place.swift](../ios/JerusalemCat/World/Place.swift) reconstructs a continuous seat from aligned triples, recognizes upright resting furniture and keeps prop physics separate from the walking floor. [Walker.swift](../ios/JerusalemCat/Gameplay/Walker.swift) samples multiple distances ahead, checks both sides and the nose, and favors deeper support. A stationary jump targets the cat's facing direction. Compact targets use a directional hold instead of a timer. A continued approach stays on the support while the camera moves. Release and re-engage, change direction by about 46 degrees or press jump to leave. Other assisted steps retain a brief brake. The player stick is separate from NPC navigation. Test both continued input and a stationary tap. The short assisted arc raises the body before moving the chest across the edge. Support is checked again during travel. [Life.swift](../ios/JerusalemCat/World/Life.swift) snapshots supporting objects. [Loose.swift](../ios/JerusalemCat/Gameplay/Loose.swift) separates standing from a lateral shove.

- Static tops, thresholds and sills participate through floor queries. A modeled surface needs an actual collider. An untagged decoration cannot support the cat.
- A resting chair uses its seat at 0.47 m, an upright crate 0.32 m and a tank 0.90 m. A tipped, moving or broken object loses support. Pots, buckets, jugs, fruit, hanging objects and cloth keep their own reactions. Their hollow or unstable surfaces cannot serve as a reliable floor.
- The new check samples support rather than solving continuous paw IK or complete swept collision. Risks include sliding during a turn, the back of a chair, nearby walls, thin rails, NPC interference, repeated assist and a support waking mid-hop. The old wall and tree controllers remain active. The next generalization should use explicit local top polygons, clearance volumes, material, stability and allowed approach directions per mesh variant.
- Example journeys for future authoring: courtyard to seat to sill, crate to awning, rough trunk to fork to balcony, balcony to parapet, narrow roof to a lower terrace, and a reverse descent to a shaded lane. Keep at least one safe return. No assumption that these paths already exist on the current map.

## Art review and reproducible preview

![Packed courtyard objects, with independent scale per cell](roaming-props.png)

The previous compressed CAT1 file had only orange and football pieces. Other loose props used [Shapes.swift](../ios/JerusalemCat/Rendering/Shapes.swift) fallback primitives. The new [pack](../ios/Data/Places/loose.things) contains 13 records. The plant has 32 folded blades, the crate has slats and fasteners, the jug and bucket have interior surfaces and handles, the chair has a slotted back, and the tank has retaining bands and a flat top. Hanging items and spill patches have dedicated geometry. The existing material is shared. The diagram projects actual packed triangles under neutral diagnostic lighting. It is not a RealityKit capture. Regenerate with `python3 ios/tools/loose.py` and `python3 ios/tools/prop-preview.py` using NumPy and Pillow. The full sculpt pipeline also requires scikit-image and fast-simplification.

This is still a first art pass. Inspect the sign for legibility, dangling cords for anchors, crate contents for intersections, water for wetness, plant silhouette in backlight, visible seams and contact shadows. Verify nearby people, walls, windows, pavement and foliage separately. Those baked assets are outside this pack. Do not infer authorship of every asset from the handoff.

## Interface concept | Jerusalem at dusk

A warm point of attention in a cool alley. Dark ink (#0E1429) carries limestone lettering (#FFF2DB). Amber (#FFC25C) marks the main action. Deep red marks a consequential action only when paired with a label or symbol. Preserve ceramic as a local detail in the journal. Use the same action hierarchy in Hebrew and English. Rounded system type for quick actions, a restrained serif for place stories. The map art and sky supply most of the color.

| Surface | Decision and behavior | Status |
|---|---|---|
| Launch | Retain the skyline and map attribution. Transition to the same hour as play once ready. Retry with a readable error. | Existing skyline and credit retained. Matching hour and retry proposed. |
| City entrance | Single paw pin, place title, short invitation, one amber entrance and linked map credit. Pan and zoom stay available. | First pass implemented. |
| Play | Clear center, empty counters hidden. Left stick, right jump, contextual meow above it. Dark secondary buttons and amber jump. Keep directions screen-relative. | First pass implemented. Consider hiding collected totals after a quiet interval. |
| Climb | A subtle change of paw silhouette only when a landing has been validated. No glowing trail. | Proposed. Test false positives before showing a cue. |
| Discovery | Direction appears on request. Combine spatial call, bearing and height for muted play. No permanent minimap. | Courtyard cue exists. Check VoiceOver order, including RTL. |
| Pause | Ink sheet, primary resume, secondary restart, clock and map. Keep the current neighborhood visible. | First pass implemented. Confirmation for lost visit progress proposed. |
| Journal | Only neighborhood discoveries. Keep ceramic as a memory object, a quiet hint for unknowns and one lived detail for discoveries. | Course grid and totals retired. Old records stay in the save. |
| Settings | Handedness, opacity, stick anchoring, sensitivity, reduced motion, subtitles and audio mix. Show effects immediately and provide reset. | Proposed, preserve current preferences. |
| Return | Recognize the follower. No results screen or next race. Keep the optional best in the journal. | Existing brief result text remains. Evaluate removing speed language. |

Check 44 pt minimum touch targets, thumb occlusion in small landscape, safe areas, device rotation, mirrored text order without reversing world directions, VoiceOver, Reduce Motion, mute, tilt and controller focus. Contrast tests check color pairs only. Inspect real overlays against a bright wall and a dark entrance.

## Courtyard ascent and evidence, 31 December 2026

The west wall of the kitten's house runs from (8.1, 6) to (6.4, -21.1) in the XZ plane of [Nahlaot.json](../ios/Data/Nahlaot.json). The flat roof is at world Y 7.821 m. Its 0.395 m rim reaches 8.216 m. The landing arc peaks at 8.39 m for this crossing. The second kitten in [Life.json](../ios/Data/Life.json) is at (12.09, 7.821, 1.166). These are game coordinates.

### What the sources justify

- The [National Library of Israel record for Mazkeret Moshe](https://www.nli.org.il/en/archives/nnl_archive_al997009628332005171/NLI) describes homes facing a shared interior courtyard. Use the courtyard as a place the player can recognize on the way back. The catalog does not establish the location of a particular sill, air conditioner or awning. The additions here are invented gameplay scenery. Do not import the archive's photographs as textures.
- A [local walking guide to Nahlaot](https://www.jerusalem-love.co.il/?page_id=2196) identifies cisterns and family imagery on buildings. Treat these as leads for future reference gathering. Verify the specific lane before adding them and respect image rights.
- [When cats need to see to step accurately?](https://pmc.ncbi.nlm.nih.gov/articles/PMC9241584/) studies visual input during precise horizontal ladder walking. Disruption depended on step phase. Our design inference is to keep the next support visible before takeoff and avoid camera cuts in flight. It gives no numeric jump range or justification for the game's animation timings.
- [Apple's RealityKit CPU guidance](https://developer.apple.com/documentation/realitykit/reducing-cpu-utilization-in-your-realitykit-app) motivates profiling actual frame work. The new geometry is constructed once per roaming entry and grouped into seven material batches. This count is neither a measured draw-call count nor an FPS result. Compare frame time, memory, loading time and thermal state with the same walk at 166b123.

### Design and controls

From spawn, head toward positive X at roughly Z 5.25. There is a low limestone bench around (7.63, 5.25). Approach its front from the open yard. Step onto it, then release the stick and tap jump once per rise. An aimed jump can choose a neighbor instead. From the roof, return to the west edge near (8.22, -3.61). Aim back at the tin canopy and jump, then aim down the facade for each lower jump. Walk off the bench into the yard. The roof is shared with the original scene. There is no new menu, timer, completion gate or save format.

The visual sequence is the stone bench, a ledge, a teal tin canopy, a condenser, another ledge, a shade, a ledge and a final shade. A drag overrides the alley view. Manual orbit keeps the chosen angle within 0.55 radians of facing the wall. Outside that arc the camera turns back after 1.6 seconds without a drag to clear the facade. Automatic orbit always returns to the alley view. A centered jump selects an upper neighbor where possible. The final roof point allows the reverse jump. The resolver checks direction, height, distance, floor and four pad samples. The player's press authorizes one transition. The existing general wall climb remains until the return journey has been demonstrated.

### Limits to examine

- The support planes and the collision slabs use the same source dimensions. Trim, straps and vents do not have independent collision. The legacy facade mesh may have details absent from the map's collision data.
- The numerical test follows the center path. It does not model every whisker, leg, player timing, moving NPC or GPU draw. The Swift harness moves a walker with simulated inputs. It does not establish visual quality, the kitten's full return trip or touch performance.
- This is one prototype on one facade. Never infer universal climbability. A second independent path and material-specific grip require separate validation. Keep verification status in [TASKS](../TASKS.md).

## Device acceptance protocol

1. Start with a legacy save. Check only one reachable activity from touch, keyboard and controller. Map credits must still open. Confirm no lost discoveries.
2. Walk across the two old gaps on every seat with light and full stick. Approach from each open side, stop on the surface, turn, jump away and return. Repeat at 30, 60 and 120 Hz where supported. Look for head penetration before the first paw arrives.
3. Test the chair from the front and back, the crate while still and after a shove, a tipping pot, a tank with a deliberate jump, a window sill, a tree fork and an obstructed landing. Check for support through empty space and camera snaps.
4. In the starting courtyard call the kitten, climb, return, pause, reopen the album and relaunch. Compare with sound off. Check if assistance stole a deliberate jump.
5. Profile the same walk before and after. Report device, build, p95/p99 frame time, peak memory, energy and temperature. The larger pack and additional floor queries have not been profiled. Record actual results in TASKS. No device recordings in this public repository.
