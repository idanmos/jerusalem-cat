# Feline movement and behaviour in Nahlaot

Codex, 2 January 2027. Source review at `7640271`. The priority is reliable contact on the way up and down. Keep the current control response while testing a clearer visual sequence of takeoff, first contact and settling. This is a research note. The test designs below carry no claim of an app, simulator or device pass. The live work queue remains in TASKS.md.

## What the studies measured

### Takeoff and reach

A maximal vertical jump includes preparation and then a propulsive phase of roughly 150 ms. The large muscles nearer the hip activate before those farther down the limb. The study concerns maximal exertion. It gives no mandatory button delay for a step onto a bench. [Hindlimb muscle activity and joint mechanics](https://pubmed.ncbi.nlm.nih.gov/7241037/)

In 18 domestic cats, hindlimb length and fat mass relative to lean mass helped explain variation in maximum takeoff velocity. A high target touched with a paw, the airborne rise of a centre of mass and a landing with the whole body on a ledge are three different measurements. One experiment used a suspended target up to 1.6 m high. It cannot establish a universal shelf height. [Morphology and maximum takeoff velocity](https://pubmed.ncbi.nlm.nih.gov/12432010/) and [Maximum-height jumps toward a suspended target](https://pubmed.ncbi.nlm.nih.gov/3998801/)

### Landing and recovery

Five trained adult cats jumped down from platforms between 1 and 2 m. The front paws contacted first. The elbow absorbed much of the work in the forelimb, with the hip prominent behind. Hindlimb contribution grew with height. At 1 m, the mean interval from forepaw to hindpaw contact was 60 ms. [Joint mechanics and timing, especially Table 2](https://pmc.ncbi.nlm.nih.gov/articles/PMC6721424/)

A separate pressure mat study of a 1 m drop followed by walking observed an average of 120 ms between forepaw and hindpaw contact in the jump sample. Only 65% of jumps showed synchrony within both pairs. The different protocols and results support testing a range of timings. Neither paper establishes the timing for hopping **up** onto a chair. [Pressure mat study, experimental design and jump results](https://pmc.ncbi.nlm.nih.gov/articles/PMC10816797/)

### Gait, obstacles and balance

- On a 5 cm wide path at ground level, cats moved slightly slower and drew their legs closer beneath them. This does not establish that every elevated rail of that width supports a jump, turn or seated pose. [Narrow walking mechanics](https://pmc.ncbi.nlm.nih.gov/articles/PMC4644224/)
- Footfall patterns can differ between treadmill and overground locomotion. The study observed more same-side pairing under certain treadmill conditions. Use overground references for the street. [Gait comparison](https://pubmed.ncbi.nlm.nih.gov/8451315/)
- Cats paused astride an obstacle lifted their hindlegs over its former position even after its removal. The behaviour depended on the relation between the body and the obstacle. [Remembered obstacles and hindleg movement](https://pmc.ncbi.nlm.nih.gov/articles/PMC6674580/)
- In a four-cat study, when a narrow beam moved laterally the cats moved their tails in the opposite direction. A moving beam is a different stimulus from turning on a stable sill. [Tail movement during perturbation](https://pubmed.ncbi.nlm.nih.gov/9578438/)
- Thirty companion cats faced successively smaller openings. Low openings elicited more hesitation than narrow openings of comfortable height. This observation gives no fixed head-clearance threshold. [Aperture negotiation](https://pmc.ncbi.nlm.nih.gov/articles/PMC11519432/)

### Attention and social cues

Three cats walking a corridor across different surfaces looked nearer and changed their gaze more frequently as foot placement became more demanding. During visually guided walking they often shifted gaze forward and fixated about one to two strides ahead. Another ladder study found that interrupting vision for 200–400 ms affected stepping differently depending on the phase of the stride. These studies concern the cat's own view. A third-person camera needs separate playtesting. [Gaze shifts on different surfaces](https://pmc.ncbi.nlm.nih.gov/articles/PMC4169884/) and [Vision and the step cycle](https://pmc.ncbi.nlm.nih.gov/articles/PMC9241584/)

Cats orient their ears toward auditory and visual stimuli alongside eye movements. Observations of 254 encounters among 29 cats found that the ear positions of both animals helped predict whether they stayed near or moved apart. The much smaller set of ten human encounters suggests caution in generalizing the raised-tail greeting. [Ear orientation](https://pubmed.ncbi.nlm.nih.gov/9592101/) and [Ear and tail signals in social encounters](https://pmc.ncbi.nlm.nih.gov/articles/PMC8469685/)

## Source observations and design hypotheses

Paths below are relative to `ios/JerusalemCat`. The numbers describe the reviewed source. They are tuning choices for this game.

| Area | What the code does | Hypothesis to test |
|---|---|---|
| Free jump | `Gameplay/Walker.swift` sets 30–75 ms of crouch on a grounded free jump. Initial vertical speed ranges from 4.5 to 5.9 m/s, with upward deceleration of 13 m/s². | Retain immediate acknowledgement. Show the hips extending before the ankles. Test standing, moving and buffered jumps separately so a short hop never waits for a maximal launch animation. |
| Assisted ascent | `Walker.landing` can search up to 1.8 m on a deliberate attempt. `Hop.at` can raise the body before advancing across the lip. `flies` samples the path at intervals of 0.05 in normalized time. | Use a visible front-paw reach and a follow-through of the hindquarters for high assists. Check swept clearance between samples near rails and projections. Do not grant extra range when an animation reaches through a solid. |
| Contact | `Walker.advanceHop` rechecks compact support and emits a fixed `.land(0.8)` on a completed non-settling hop. Free falls can report vertical impact speed. `Gameplay/CatPose.swift` drives squash and dip from landing events. | Compare a single compression against front-then-rear flexion on downward jumps. Try 60 and 120 ms offsets as visual experiments for a 1 m drop. Trigger gameplay landing once. Keep the next input available throughout. |
| Four paws | `World/Place.swift` checks compact landings at ±12 cm along the body and ±5.5 cm across it, allowing 4.5 cm vertical error relative to local slope. `rest` uses a different footprint. `CatPose` plants each animated sole and can fall back to body height when floor and body differ by at least 30 cm. | Independently compare actual posed soles against the visible surface. A fallback height can mask a dangling paw. Require support for all four resting pads. During a stride, test the feet in stance and clearance of the swinging feet. |
| Gait and tail | `CatPose.update` blends stride phase, speed, gallop and leg planting. The six tail joints respond to turns, walls and resting space. | Try a narrower stance only on deliberately balanceable surfaces with corresponding physical support. Recheck tail clearance after the sitting blend and during a reversal. Any counter-swing should depend on the disturbance direction. |
| Attention | `World/Life.swift` selects nearby cats, kittens, a collectible or a voice for gaze. `CatPose` blends looking, listening, washing, stretching and breathing. `Gameplay/FollowCamera.swift` handles manual drag and obstruction. | Briefly prefer the intended next foothold over a nearby collectible during approach. Use an ear turn for a kitten call. Keep manual view control and an equivalent silent cue. Compare target visibility before takeoff and at touchdown. |
| Follower | `World/OtherCat.swift` records a grounded frame after air or climbing. Grounded samples within 8 cm of a previous grounded sample can be skipped. `Trail.far` separates difficult trips and `Trail.climbed` identifies ascents. | Keep the first grounded sample on an in-place landing. Exercise partial histories after old samples expire. A kitten should seek a valid alternative or wait on a stable support when replay is incomplete. |

For scale, the continuous free-flight estimate is `v² / (2 × 13)`, about 0.78 m and 1.34 m at the two launch speeds. The discrete simulation, player inputs and collisions can change the result. The 1.8 m assisted search is a separate reach allowance. No cited paper establishes a universal jump limit, safe fall, grip coefficient, kitten route, ideal camera angle or climbing speed. Keep direct wall climbing available while the authored route is verified in both directions.

## Reproducible evaluation

From the repository root, start with the existing harness. Name the balconies scenario explicitly. Use a new scratch directory per run.

```sh
out=$(mktemp -d)
zsh ios/tools/scenarios.sh "$out" bench objects solid loose tree roofs balconies courtyard kitten camera feel
```

The following are proposed additions or observations beyond the scenario exit codes. Retain existing thresholds. Record failures by source revision, generated street hash, input trace, random seed where available, frame schedule, support identifier, approach and pose.

1. **Separate reach from stability.** Approach a bench, rotated crate, wall-backed chair, narrow sill and parapet at 16 evenly spaced headings. Label geometrically blocked trials separately before running. Vary distance and speed. Hold the approach for two seconds, release immediately before and after contact, reverse, then jump away. Count missed valid and accepted invalid landings separately.
2. **Measure the visible cat.** Use the skinned body checks in `ios/tools/linux/objects.swift` as a starting point. Transform each pad into the support's coordinates. Record vertical gap, horizontal sliding in stance, worst nose, chest, rump and tail penetration and duration of each overlap. Inspect the final seated pose after the idle transition. Compare the rendered surface against the collision polygon on overlapping tile layers.
3. **Perturb the route.** Move, tip or remove the target during the hop. Repeat under a low ceiling, at a thin rail, and in reverse down the courtyard. Require valid support or a controlled fall with steering restored. Retain a lifted hindleg over a lip only as an animation cue. Never retain a vanished floor. Record time to regain control and any duplicate landing sound or haptic.
4. **Check the kitten independently.** Pause after each rooftop and tree transition, including an in-place jump. Verify the trail has a grounded endpoint and the follower ultimately occupies a clear surface. Cross the 4,000-sample retention boundary during a climb and during a delayed replay. Check that an expired takeoff or landing cannot lead to an invalid index or stuck pose. Complete the return with the hero and kitten grounded.
5. **Compare by elapsed time.** Repeat at 20, 30, 60, 90 and 120 Hz, alternating short and long frames and injecting a dropped frame around first contact. At 20 Hz each update spans 50 ms. Measure contact order in simulation time and flag missed events even when two phases appear in a single rendered frame. Track nonfinite values, maximum displacement, unintended falls, visibility of the next lip and longest obstruction.
6. **Review from the playing camera.** Compare day and night at actual cat height, with manual drag, reduced motion, muted sound and ordinary playback. Ask players to identify the next usable foothold before jumping and the direction of a calling kitten. Capture the reason for a miss separately from the success count. Keep recordings private.

A passing numerical sweep establishes only its sampled cases. Animation quality, perceived delay, accessibility, device frame pacing and the readability of a route still need observation.
