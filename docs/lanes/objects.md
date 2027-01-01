# objects: handoff, 1 January 2027

> **Finished, not joined.** Commits `f54f9f6`, `85e710e`, `ae7f84b`, `d602034` in `refs/lanes/objects`. Written by the agent of that lane (Claude), 1 January 2027. Folders named `$T`, `$S`, `team/` or `*.out` were temporary; their scripts and notes are kept in `.git/lanes/objects` on the owner's Mac. Tasks are only in [TASKS](../../TASKS.md).

Clone `$T/objects`, branch `claude/native-ios-game`, four commits on the joined head ccd7c8d. The tree is clean. Nothing is half done, so there is no UNFINISHED commit.

## The commits, oldest first
| commit | what | files |
|---|---|---|
| f54f9f6 | Scenario `objects` asks for the nose where it is drawn (over a stair the head is carried at 22 to 29 cm), starts no walk inside a thing, and presses again when stopped | linux/objects.swift |
| 85e710e | A climber comes out early enough for a deep thing and climbs past pots and gas bottles before a house. `roofs` climbs every wall every half metre and fails by itself | Walker.swift (1 line), Place.swift (`berth`, `wall(behind:)`), linux/main.swift |
| ae7f84b | No falling through the slit between two pots: what carries nobody reaches 2 cm farther under a paw | Place.swift (`Block.under`) |
| d602034 | The 3.2 m limit is gone: all that is 20 cm wide or more is measured at any height, except parts of windows. A slab on a house (60 cm deep, 1 m2, 1.8 m up) is a balcony, and what stands on it counts from its floor | tools/solids.py, Data/Nahlaot.json |

## Measured, before -> after
- Climbs, 1,097 places: end on the roof 1,087 -> 1,097 (house 51 wall 4 was two gas bottles: solved). Through something by more than 5 cm 42 -> 0. The last needs d602034 too.
- Nose at 32.564, -0.227, 11.133: 10.0 cm -> gone, 2.5 cm at most anywhere in `objects`. Blocks 1,938 -> 2,007, no top lies on nothing.
- `objects`: up on 271 of 271 things, from 1,660 of 1,784 places, along 371 of 371, down on 1,660 of 1,660 sides, 0 snaps, under 27 of 48.
- On this last state: 15 of the 17 scenarios pass, native-regressions 17 of 17, `solids.py --check` 0. `solid` and `camera` ran last on f067eb3, before the flat roofs were furnished; the type check for iOS and tvOS, without errors, too.
- **`camera` fails**: the cat is hidden 0.40 % of the time, the limit is 0.4 %. The joined head alone passes with 0.38 %, but that is the luck of one draw: played three times as long (`SEEDS=3`) it fails too, 0.45 % hidden and 2 cuts. With my commits 0.48 % and 5 cuts, over a second limit (3.9). 15 of the 16 fixed courses are equal to the last digit, `roofs` went from 0.57 to 0.56 % (the text of d602034 says all 16, that is wrong), the rest are cats driven by dice. Whether my rules make it a little worse or the dice do, I do not know. No limit was touched.
- `lid` holds both changes, `eye` and `within`, side by side.

## Still wrong
- 34 of 4,099 walks tremble between two things, the worst 66 mm at 28.0, -12.9. 18 cannot go straight on at once, none is stuck on every side.
- `solid` still asks for the nose at 16 cm over stairs too (linux/main.swift:753), so its deep noses are partly a wrong question: 20 cm at -29.2, -4.4, 15 cm at 8.95, 34.97.
- Cost of one picture of `Walker.move`, same busy Mac: middle 2.1 -> 2.3 us, worst 171 -> 236 and 267 us, over the agreed 200. Not measured on a quiet Mac.
- A sitting cat's tail is 19.9 cm inside the thing at -9.3, 11.0; 52 of 271 seats hide more than 2 cm of it, on 82 a paw is in the air.
- Nobody can pass under a bench or a parked car: they are solid down to the ground.
- Paws sink up to 24 cm where a tiled layer is drawn over a lower one: house 58 at -1.6, 25.6, also -38.3, -4.7 and 25.4, 23.0 (the mesh).
- Not run: the app build, the simulator, `jolts.sh`, the 36 recordings, `verify-native.sh`, a device.

## Next, and how
1. Balconies: mesh tools first, solids.py last (`--mesh ios/Data/Places/roaming.mesh ios/Data`, 90 s, then `--check`), then `roofs objects kitten balconies`. Only a made-up balcony was tried; it came out right.
2. The street's climb commit (2a654fb in `$T/street`) collides with 85e710e in one line of Walker.swift. Keep both: my line `if asked > 0, let w = wall, w.thing` first, then their condition with `place.clear(...)`. Not tried together.
3. Cost: while `flies` (Walker.swift:453) refuses a hop, ask it only every sixth picture.
4. Give `solid` the question of `Driver.nose` (objects.swift).
5. A new thing becomes a body with a top when it is one connected piece, over 2.8 cm wide, with a plane that is at least 10 cm narrow and 0.06 m2, no steeper than 40 degrees. A rail must share corners with its top and foot rail, separate bars get no body.

## Tried, did not work
- Measuring everything above 3.2 m (2,476 blocks): 4 of 200 kittens stay on upper sills for ever, and the file grows by 65 KB.
- No thickness for every leaning top, as the earth in a pot: an awning with a valance then counts as a pot. Now the largest top of the piece decides (f9ef557).

## Sources
Leap of 1.8 m: https://agriculture.vic.gov.au/livestock-and-animals/animal-welfare-victoria/cats/enclosures-and-fencing/cat-proof-fencing and https://icatcare.org/?p=415
