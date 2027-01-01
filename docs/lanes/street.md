# Street: balconies. Handoff, 1 January 2027, 08:20

> **Half finished.** Commits `c3326d0` and `07ff281` are finished, `7afe29e` is UNFINISHED and waits for the lane `objects`. All in `refs/lanes/street`. Written by the agent of that lane (Claude), 1 January 2027. Folders named `$T`, `$S`, `team/` or `*.out` were temporary; their scripts and notes are kept in `.git/lanes/street` on the owner's Mac. Tasks are only in [TASKS](../../TASKS.md).

Clone `$T/street`, branch `round-two`, on top of `$T/main` `f067eb3`. Three commits, oldest first:

1. **No climb starts under something that the cat cannot get round** (`Place.clear`, one condition in `Walker`, scenario `balconies`). Beneath a floor more than .8 m deep the climb went up through it. The press is a plain jump there.
2. **Three balconies** (`balconies.py`, `shapes.py`, hooks in `dress.py`, planting in `green.py`, scenario prints the jump with `AT=x,z`).
3. **UNFINISHED: the others** (`balconies.py` only): 15 places and 14 looks. Leave it out until `solids.py` measures at any height.

## How it runs
`dress.py` imports `balconies.py`: no step of its own, the order of the tools stays. A row of `PLACES` = point on the wall, width, height of the floor, depth, look, pots. `plan()` clears the wall there, `dress.py` makes the window behind it a door and hangs cables, pipes and plates round it, `faults()` writes nothing if it is holy, lower than 2.5 m, in the middle of a wall (`roofs` climbs there), by the way up, on the house of the opening, or cuts a window. `green.py` plants the boxes on the rails.

## Which walls, and why
| Wall (house/side) | Place | Floor over the lane | Look, from |
|---|---|---|---|
| 51/3, the first that one sees | -6.4, 1.7 | 2.8 m | stone on corbels, rings in the rail: `130679 jerusalem-nahlaot` |
| 48/0 | -23.4, -25.6 | 2.8 m | concrete on corbels: `130675 jerusalem-nahlaot` |
| 12/5 | 24.7, -27.0 | 2.8 m | rusty, with a gas bottle: `PikiWiki Israel 13160` |

Only these three begin lower than 3.2 m, where `solids.py` of main stops to measure. Higher ones would be air under a cat.

Sources: Wikimedia Commons, only looked at, each named beside its look. Counted in 115 pictures of Nahlaot: 16 open balconies with iron rails, 10 closed porches, 14 awnings, 8 outside stairs, washing in 7.

## Still missing
- **Higher balconies and closed porches**: drawn (commit 3), wait for "any height" in `solids.py` (objects track, not committed when I looked at 08:02). With that copy and 16 places the cat got onto 10 of 12 open floors; most failures there were the rail of 1.06 m, now 1.02.
- **Outside stairs**: nothing built. Places: yard of 51/4 (landing over the door, 2.75 m), corner at 9/0. **Awnings**: three looks are drawn (`bent`, `slats`, `lean_to`), no place yet, never run.
- **Colours of doors and shutters** (white, grey, brown, bare iron): not begun. `IRON` in `dress.py`; a wider table deals all houses anew, so as a step of its own with the opening before and after.
- **Washing on balconies**: rows in `Loose.roamingDressing`, rope .36 m out of the rail. The three windows with washing are not among the faults yet: -6.09,-5.07; 15.45,17.27; -24.95,-8.78 (1.1 m to each side).
- Flower boxes on rails are no bodies (they hang over 3.2 m).
- Not seen in the app, nor on a device; frame time not measured.

## Next
1. Join `solids.py` at any height, take commit 3, run dress to cells, then `balconies`, `objects`, `roofs`, `solid`, `camera`.
2. Awnings, washing on the gallery, then the colours, the stairs last.

## What did not work
- A rail of 1.06 m: the shortest tap jumps 1.08 m, and the cat fell back. 1.02 m works, and more than 1.0 m is needed for the camera to see through (`sheer`).
- Pots before a balcony door: `green.py --check` fails. Put them beside it.
- `boarded` at 47/0: a cooler hangs there, and the middle of the wall is free for the climb.
- A balcony without its door: cornices and old things on the wall stop `clear()`. Now a fault.
