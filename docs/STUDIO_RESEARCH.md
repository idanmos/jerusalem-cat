# Jerusalem Cat | Camera, feedback and optional racing

Codex research, 2 January 2027. The owner wants a steady view, less vibration and a separate, optional Races tab. Exploration in Nahlaot remains the default. This is a design record. TASKS.md owns scheduling and the integration report records what shipped. Code observations below describe the recovered snapshot at `7640271`. The proposed tests do not imply a playtest or device result.

## What the studios actually described

| Published evidence | Design inference for Nahlaot |
|---|---|
| BlueTwelve filmed a studio cat's runs and jumps. Animator and programmer jointly refined movement transitions. The team used vertical spaces to open routes at different heights. [Stray character development](https://blog.playstation.com/?p=367025) and [level design](https://blog.playstation.com/?p=365422). | Review takeoff, contact and departure together. Compare a side view of the paws with what the player sees at cat height. An appealing landing that leaves the cat stuck or slides its rear paws still fails. |
| Double Dagger describes a cat finding ways through small spaces, climbing ivy and moving over ordinary urban fixtures. Returning home can wait while the player explores. [Little Kitty, Big City navigation guide](https://news.xbox.com/en-us/2024/05/09/cats-eye-how-to-navigate-the-world-of-little-kitty-big-city/). | Give the player visual evidence of a route. A low wall can lead the eye to a sill, a projecting cooler and the next roof. If a bench is solid to the ground, inspect the space beneath it from the player's height before suggesting a crawl route. |
| Nintendo's developers describe how a continuous descent can help a player recognize what lies below and pick a destination. [Tears of the Kingdom developer interview, part 1](https://www.nintendo.com/au/news-and-articles/ask-the-developer-vol-9-the-legend-of-zelda-tears-of-the-kingdom-chapter-1/). | Make the courtyard visible from above. Keep the same doorway, light and street junction recognizable on the way back. Give the player time to look down and plan a descent before the kitten follows. |
| Ubisoft documented a camera follow option, separate camera axis controls and configurable haptics. The Valhalla team also adjusted sustained or intense vibration after release. [Black Flag Resynced accessibility](https://news.ubisoft.com/en-gb/article/759plQmVmAvQySTmxx0r09/assassins-creed-black-flag-resynced-accessibility-spotlight) and [Valhalla accessibility](https://news.ubisoft.com/en-us/article/5Rys9UeXZh9bAjnHBZN4pC/assassins-creed-valhalla-bringing-accessibility-to-a-viking-epic). | Separate camera assistance, viewing distance, haptic strength and sound. Someone who needs help aiming may also want a quiet controller. Check this across a complete visit. |
| Rockstar documented special camera modes for directing and editing a recorded scene. [Rockstar Editor introduction](https://www.rockstargames.com/newswire/article/4k41288381a711/introducing-the-rockstar-editor). | Keep composed shots in their own explicit states. A slow orbit suitable for a title sequence can interfere with steering during play. Check the transition back to the player's view. |
| Nintendo documents a solo time trial with a saved best run in the [Mario Kart 8 manual, Time Trials](https://csassets.nintendo.com/noaext/image/private/t_KA_PDF/manual-WiiU-Mario_Kart_8?_a=DATC1RAAZAA0#page=26). | An offline race can stand on the challenge of beating one's own time. The player can ignore it entirely and still rescue every kitten. No account, upload, ghost or multiplayer feature is needed for this test. |

These sources describe published designs and developer observations. They establish no proprietary camera algorithm, speed limit or biological measurement. All geometry, animations, layouts and routes for this project should be original or have documented reuse rights.

## Why a held stick can turn the view

Mark Haigh-Hutchinson explains how moving the camera can change the reference frame for movement in a third-person game. [Fundamentals of Real-Time Camera Design, section 7](https://media.gdcvault.com/gdc05/slides/GD_Haigh-Hutchinson_FundamentalsReal-TimeCameraDesign2.pdf#page=16).

In the recovered `App/Roaming.swift`, each update converts the screen stick to world motion using `camera.yaw`. The game advances the cat, applies drag, then updates the camera. In `Gameplay/FollowCamera.swift`, the difference between the cat's heading and camera yaw drives a turn. The new camera heading then changes the world direction of the next identical stick sample. A sideways thumb can keep requesting a sideways movement relative to a continuously turning view. The camera and steering form a feedback loop. A test that always supplies a constant world-space wish misses it.

Three other mechanisms matter in that snapshot.

- The term proportional to `side * tight` can request yaw even at rest. A view may keep searching near a wall or a post.
- Drag sets a 1.6-second hold. Existing angular velocity decays during that hold. On the courtyard ledges the camera resumes aligning toward the facade when the hold expires.
- A collision correction updates yaw from the displaced eye. Persistent obstruction can rebuild the camera from a different angle. Keeping yaw constant in the first part of the update alone cannot guarantee a steady final view.

**Working hypothesis.** Let the player own the heading. Follow the cat's translation and adjust height and distance for visibility. A manual drag should cancel remaining automatic rotation immediately. Use local corrections to clear a post or ceiling, then stop once the view is clear. Preserve the difference between a requested heading and the displacement needed for collision safety. Prefer revealing the next ledge through framing and the existing visual cue. If an explicit follow mode is offered, a held lateral or reverse input must still produce a predictable path. An emergency camera recovery should be counted separately.

The [Xbox accessibility guidance on visual motion](https://learn.microsoft.com/en-us/gaming/accessibility/xbox-accessibility-guidelines/117) discusses motion and sensitivity customization. [Apple's Reduced Motion evaluation](https://developer.apple.com/help/app-store-connect/manage-app-accessibility/reduced-motion-evaluation-criteria) covers common tasks, decorative motion, depth effects and spinning. Apply these checks to the opening, pause, map, homecoming and race transitions as well as the roaming camera. Check Reduce Motion on the device before describing support publicly.

## Where vibration accumulates

In the recovered `Services/Feel.swift`, a fast footstep requests a tap above 2.5 units of effective speed. A small mount can trigger both a jump tap and a landing tap. `beatTwice` schedules another tap 140 ms later. `startPurr` generates 75 events in a three-second loop using the device engine directly. Ordinary taps prefer the controller engine when available. `App/Roaming.swift` requests purring for sitting or a nap. Those are separate paths, so lowering one intensity value can leave the most persistent vibration unchanged.

[Apple's haptic design guidance](https://developer.apple.com/design/human-interface-guidelines/playing-haptics) recommends checking frequent repetition and coordinating tactile feedback with the visible event and sound. [Xbox guideline 110](https://learn.microsoft.com/gaming/accessibility/xbox-accessibility-guidelines/110) addresses strength and disabling vibration. [Guideline 103](https://learn.microsoft.com/en-us/gaming/accessibility/xbox-accessibility-guidelines/103) addresses information conveyed through more than one sense.

**Working hypothesis.** Ordinary steps, resting and tiny assisted hops need no vibration by default. Let short, distinct feedback mark meaningful impacts or a rescue. Keep breathing, purring and footsteps audible according to sound preferences. A vibration preference must govern the phone, controller, active loops and delayed events. A player who disables vibration must still be able to recognize contact, a discovery and the way home with the available visual and audio cues. Check the game with sound muted and vibration off together.

## What belongs in Races

Keep the first playable moment untimed. Opening a separate Races tab is an expression of interest. Only an explicit start should begin a timed attempt. Give the route a recognizable local start and finish. Let players leave without losing their exploration progress. Reuse a verified route in Nahlaot before committing to another district. Treat broken or unavailable courses as development data. Existing recordings demonstrate simulation compatibility only.

The recovered `Services/Save.swift` separates numbered place records from the roaming album and controls. Protect old records during migration. A substantially different route needs its own stable identifier or version so a shorter path cannot silently beat an incompatible record. Distinguish elapsed race time, personal best and the courtyard rescue time. Explain pause and restart rules before comparing two attempts.

**Working hypothesis.** A familiar street traversed with precision offers a second way to enjoy the neighborhood. Test whether people can choose to race, discover shortcuts and resume an unfinished rescue. Do not require a medal, timer or route checkpoint to unlock any part of ordinary exploration.

## Reproducible checks

The Mac harness exercises game rules independently of RealityKit. Run from the repository root with Xcode selected. Keep output outside the checkout.

```sh
out="$(mktemp -d)"
zsh ios/tools/scenarios.sh "$out" camera courtyard kitten bench objects feel keys
SEEDS=3 TRACE="$out/camera-trace.txt" "$out/play" ios/Data/Nahlaot.json camera "$out"
"$out/play" ios/Data/Courses run ios/tools/linux/runs/*.json
```

Read the exit code and log for each command. The recovered camera harness checks obstruction, hidden time, distance, sudden movement, cuts, manual drag response and stair visibility. Retain the existing limits, including hidden time below 0.4 percent, and report the worst uninterrupted interval separately. The `feel` scenario checks roof falls and bench access. It cannot test tactile output. A seed for the route does not make randomly chosen bystander behavior repeatable.

### Input and camera protocol

1. On a flat, clear fixture, start facing along a world axis. Feed a **screen-space** stick through the same yaw conversion as `Roaming.update`. Hold left, right, diagonal, forward and reverse separately for five seconds. Leave the camera untouched. Repeat at half and full deflection. Compare actual displacement against the direction requested on the first frame. A steady view should preserve the heading in open space. Report accumulated absolute yaw and net yaw separately so a full orbit cannot appear as zero change.
2. Drag horizontally and vertically while moving and release. Hold the cat still for ten seconds, then strafe. Inspect the first update, the old 1.6-second boundary and the final heading. Repeat at a wall, on each courtyard support and on the roof. Treat a safety correction as a separate event with a visible obstacle and a measured end time. Record reversal of movement, drift and any automatic return after release.
3. Walk from the courtyard through a narrow alley, pass a post, go beneath an overhang, climb both ways across the parapet and bring the kitten down. Repeat close, middle and far. Capture a cat-height frame before takeoff, at the crest and after all four paws settle. Record eye penetration, hidden time, target visibility, cuts, stalls and the kitten's actual ground contact. Check that a new manual input takes effect during obstruction recovery.
4. Run at 20, 30, 60, 90 and 120 Hz, then alternate 1/30 and 1/120 second updates. Inject a 100 ms stall once per second. In the recovered app, movement receives at most 50 ms per update while the rescue clock receives elapsed time. Log both. Compare fixed-duration inputs in simulation time and report wall-clock delay alongside them. Repeat with touch, one-handed controls, tilt and a real controller. Check portrait and landscape.

### Device feedback and accessibility protocol

- On the physical phone, compare a clean install and a saved visit. Spend 30 seconds walking, 30 running, 30 sitting and 30 napping. Follow with ten small mounts, three roof landings, a rescue and a pause. Repeat with a paired controller and after disconnecting it. Record requested and delivered pulse counts separately where measurable, the longest continuous vibration, unexpected output from the inactive device and the player's comfort rating. Never infer motor output from a simulator trace.
- Disable vibration during a purr and between the two scheduled pulses. Pause, background, resume and relaunch. Verify silence from both motors and preservation of the sound preference. Confirm the same landing and rescue remain recognizable through other cues. Test unsupported hardware without a haptic engine.
- With Reduce Motion and VoiceOver separately and together, locate camera, vibration and race controls in English and Hebrew. Check spoken names, selected values, focus order, right-to-left layout, safe areas, large text and keyboard/controller navigation. Confirm timer changes do not interrupt essential announcements. A correct accessibility label alone does not establish a usable spoken flow.

### Optional race and discovery protocol

- Start offline with a fresh save. Explore and rescue a kitten without opening Races. Open and dismiss Races halfway through another rescue. Compare world position, camera heading, follower state, collectibles, clock and album before and after. Check cancel, restart, pause, interruption, finish and relaunch independently.
- Use a save with historical course records. Complete a route twice, slower and faster, then abandon an attempt before the finish. Only a valid improvement should replace that route's time. Cross a checkpoint in reverse, skip one, cross two during a dropped frame and cross the finish twice. Verify exactly one result for a valid attempt. Repeat without a network connection.
- In a five-player discovery session, give no route hints. Ask each person to find a rooftop kitten, point out the route home, return with it, then locate a race if desired. Record time to first voluntary climb, manual camera corrections, unexpected falls, unwanted vibration and success returning to exploration. Keep the existing goal of four independent rescues out of five. This small session can expose design failures and cannot establish a population-wide success rate.
