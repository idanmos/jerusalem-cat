# Street: balconies. Handoff, 1 January 2027, 08:20

> **Half finished.** Commits `c3326d0` and `07ff281` are finished, `7afe29e` is UNFINISHED and waits for the lane `objects`. All in `refs/lanes/street`. Written by the agent of that lane (Claude), 1 January 2027. Folders named `$T`, `$S`, `team/` or `*.out` were temporary; their scripts and notes are kept in `.git/lanes/street` on the owner's Mac. Tasks are only in [TASKS](../../TASKS.md).

Clone `$T/street`, branch `round-two`, on top of `$T/main` `ccd7c8d`. Three commits, oldest first:

1. `c3326d0` **No climb starts under something that the cat cannot get round** (`Place.clear`, one condition in `Walker`, scenario `balconies`). Beneath a floor more than .8 m deep the climb went up through it. The press is a plain jump there.
2. `07ff281` **Three balconies** (`balconies.py`, `shapes.py`, hooks in `dress.py`, planting in `green.py`; `AT=x,z` prints the jump over a rail).
3. `7afe29e` **UNFINISHED: the others** (`balconies.py` only): 15 places with their looks. Leave it out until `solids.py` measures at any height.

**Joining 1 with the objects track** (`ae7f84b`): one conflict in `Walker.swift`, two lines side by side: keep both, theirs first. Its new `roofs` climbs every half metre and then fails at the 12 places beneath the balconies: `$T/street.out/join-roofs.diff` counts them apart (a plain `diff` against `main.swift` of `ae7f84b`; it also holds the line that registers the scenario `balconies`).

## How it runs
`dress.py` imports `balconies.py`: no step of its own, the order of the tools stays. A row of `PLACES` = point on the wall, width, height of the floor, depth, look, pots. `plan()` clears the wall there, `dress.py` makes the window behind it a door and hangs cables, pipes and plates round it, `faults()` writes nothing if it is holy, lower than 2.5 m, in the middle of a wall (`roofs` climbs there), by the way up, on the house of the opening, or cuts a window. `green.py` plants the boxes on the rails.

## Which walls, and why
| Wall (house/side) | Place | Floor over the lane | Look, from |
|---|---|---|---|
| 51/3, the first that one sees | -6.4, 1.7 | 2.8 m | stone on corbels, rings in the rail: `130679 jerusalem-nahlaot` |
| 48/0 | -23.4, -25.6 | 2.8 m | concrete on corbels: `130675 jerusalem-nahlaot` |
| 12/5 | 24.7, -27.0 | 2.8 m | rusty, with a gas bottle: `PikiWiki Israel 13160` |

**One open fault:** `objects` fails at 12/5. From the top of a thin cabinet beside it (24.6, -28.2, 1.43 m lower) the cat should hop onto the floor, but the side rail stands between, 2.45 m over the cabinet. So it is not this row: any railed floor with something up to 1.8 m lower beside it will fail, as most of the higher ones may. The scenario has to leave out places with a rail between, or the cabinet moves.

Only these three begin lower than 3.2 m, where `solids.py` of main stops to measure. Higher ones would be air under a cat.

Sources: Wikimedia Commons, only looked at, each named beside its look. Counted in 115 pictures of Nahlaot: 16 open balconies with iron rails, 10 closed porches, 14 awnings, 8 outside stairs, washing in 7.

## Still missing
- **Higher balconies and closed porches**: drawn (commit 3), wait for "any height" in `solids.py` (committed in the objects track, not in main). With an early copy of it and 16 places a cat rested on all it was put on; no way led onto the floor of `shelter` and the flat roof of the gallery, and it got off over few of the rails, which were 1.06 m then. Not repeated since.
- **Outside stairs**: nothing built. Places: yard of 51/4 (landing over the door, 2.75 m), corner at 9/0. **Awnings**: three looks are drawn (`bent`, `slats`, `lean_to`), no place yet, never run.
- **Colours of doors and shutters** (white, grey, brown, bare iron): not begun. `IRON` in `dress.py`; a wider table deals all houses anew, so as a step of its own with the opening before and after.
- **Washing on balconies**: rows in `Loose.roamingDressing`, rope .36 m out of the rail. The three windows with washing are not among the faults yet: -6.09,-5.07; 15.45,17.27; -24.95,-8.78 (1.1 m to each side).
- The flower boxes on the rails of the three have no body (they hang over 3.2 m): a cat that jumps off goes through them.
- Not seen in the app, nor on a device; frame time not measured. `camera` not run on this street. The chain was run without `roofs.py`, which came to main later; its last mesh is `$T/street.out/chain/steps/b3.mesh`.

## Next
1. Join `solids.py` at any height, take commit 3, run dress to cells, then `balconies`, `objects` (with `Life.json`, `cat.body` and `Places/roaming.mesh` beside the rules, or it stops half way), `roofs`, `solid`, `camera`.
2. Awnings, washing on the gallery, then the colours, the stairs last.

## What did not work
- A rail of 1.06 m: the shortest tap jumps 1.08 m, and the cat fell back. 1.02 m works, and more than 1.0 m is needed for the camera to see through (`sheer`).
- Two pots on the floor at 51/3: one of the first three lines of `green.py --check` failed (I did not see which). Without them, and with the lower rail, all nine pass. My guess: they covered the door. The message of commit 3 says so as a fact; it is a guess.
- `boarded` at 47/0: a cooler hangs there, and the middle of the wall is free for the climb.
- A balcony without its door: cornices and old things on the wall stop `clear()`. Now a fault.

## The change for `roofs` when it is joined with `objects`

For `ios/tools/linux/main.swift` (old lines `<`, new lines `>`):

```diff
450c450
< let scenarios: [String: (Place, String) throws -> Bool] = ["objects": objects, "kitten": kitten, "camera": camera, "guide": guide, "models": models, "layout": layout, "home": home, "courts": courts, "cars": cars]
---
> let scenarios: [String: (Place, String) throws -> Bool] = ["objects": objects, "kitten": kitten, "camera": camera, "guide": guide, "models": models, "layout": layout, "home": home, "courts": courts, "cars": cars, "balconies": balconies]
953c953
<     var up = 0, high = 0, lost = [String](), reached = Set<Int>(), tried = Set<Int>(), long: Float = 0, deep: (much: Float, at: V3) = (0, .zero)
---
>     var up = 0, high = 0, beneath = 0, lost = [String](), reached = Set<Int>(), tried = Set<Int>(), long: Float = 0, deep: (much: Float, at: V3) = (0, .zero)
969a970
>             let under = V2(cat.position.x, cat.position.z); if !climbed, !place.clear([under.x, place.ground(under), under.y], n, radius: Walker.radius, tall: 0.8, to: h.full - 0.4) { beneath += 1; continue } // a balcony: nobody climbs through it
975c976
<     print("climbs to the roof \(up), not \(lost.count), too high \(high) | houses reached \(reached.count) of \(tried.count) | longest \(long) s | at most \(deep.much) m inside something, at \(deep.at)", passed ? "PASS" : "FAIL")
---
>     print("climbs to the roof \(up), not \(lost.count), too high \(high), beneath a balcony \(beneath) | houses reached \(reached.count) of \(tried.count) | longest \(long) s | at most \(deep.much) m inside something, at \(deep.at)", passed ? "PASS" : "FAIL")
```
