# Handoff of the kitten track, 1 January 2027

> **Joined.** The page stays for its proposal, the measurements, and what nobody has looked at yet. Written by the agent of that lane (Claude), 1 January 2027. Folders named `$T`, `$S`, `team/` or `*.out` were temporary; their scripts and notes are kept in `.git/lanes/kitten` on the owner's Mac. Tasks are only in [TASKS](../../TASKS.md).

**State.** All is joined: my last commit 5c5599b is f067eb3 in the joined tree, without a difference. Nothing uncommitted, no process running. `kitten`, `courtyard`, `home` and `guide` pass on it. **Not run on it:** objects, loose, cars, native-regressions, check.sh, the app build, simulator, macOS, tvOS, phone.

## Proposal for the quiet minutes (not built, needs the owner's yes)

1. It is quiet at the end, not in between: with the arrow a newcomer has found everything after about seven minutes, then the wish shows nothing more.
2. Let the wish then lead on to who lives there: the nearest neighbour who is out and has not met the cat (eight), then the street cats that have not answered his meow (four). Both exist and answer already.
3. Longest time with nothing new, measured in a scratch copy: 76 to 93 s in the middle instead of 133 to 146, 161 to 167 at worst instead of 266 to 309.
4. The last new thing comes after 9:05 to 9:31 instead of 7:39 to 7:58, and the secret "Known by the neighbours" in 19 of 24 visits instead of 12 (one run each).
5. About 12 lines in Life.swift (`Goal`, `next(from:)`, `wish(from:)`) and a check; no new text, save field or system. It does not fill ten minutes: every fifth newcomer still has about two quiet ones. Measured at 14:24, when all eight are out; after 22:00 about four are, deep at night one.

| 24 model newcomers, 10 minutes each | longest quiet time, s: middle / worst fifth / worst | it begins (middle) |
|---|---|---|
| arrow, today, three runs | 133/198/292, 146/196/309, 146/221/266 | 6:55 to 7:07 |
| arrow, proposal, three runs | 86/108/161, 93/129/167, 76/122/161 | 6:59 to 8:02 |
| never looks at the arrow, today, one run | 219/319/430 | 5:10 |

## What newcomers find, and never find

- **With the arrow** all 24 find the three kittens (25, 121, 173 s in the middle), home (60), the golden pomegranate (222), a corner (250) and all six places, but only 2 to 3 of the eight neighbours.
- **Without it:** first kitten and home 24 of 24, the second kitten 19, a third 2, a corner 15, 43 of 51 pomegranates in the middle. **Never** the golden one, its roof and pomegranate 42 up there; never used: the pot at (9.3, 41.5) and the rug at (26.5, -1.0). Hypothesis: they never learn that a jump at a wall becomes a climb.

## Open

- **The ledge at (-17.24, 8.38, 11.88):** half a metre wide, 3.1 m above the next roof. A kitten set down alone there stays. Of 1000 spots it is the only one.
- In the last 12 m before the edge of the place some roofs have no wall that leads down inside it, such as the tiled house at (34, 24). The check leaves them out.
- **Nobody has looked at the new ways down:** backwards from the eaves of a tiled roof, out between pots, off a car, across the corner of a low wall. Only the rules were played on a Mac.
- A glide from the northern roof can end in the ball pitch, a cage of 5.5 m mesh; only its south-west gate leads out.
- Not done: the voice of a lost kitten from more than 30 m away.
- **Trap:** tools/pack.py writes Life.json anew and brings the old pomegranates back. After a change of the street they must be laid again; `kitten` says which.
- Source for TASKS.md, why cats come down backwards (their claws face the wrong way head first): https://www.cats.org.uk/cats-blog/why-do-cats-get-stuck-up-trees , https://cats.com/can-cats-climb-down-trees

## Next

1. Look at the new ways down in the simulator, for example a kitten at (-12.8, 6.47, 21.2) on tiles, the cat at the start.
2. Ask the owner about the proposal, and which sign points at a neighbour: without a new one it is a ball of yarn (PlayView.swift:234).
3. Check whether the game says anywhere that a jump at a wall becomes a climb.
4. After every change of the street: `kitten`, all 24 newcomers and 1000 spots, more than once. The faults come only now and then.

## Tried, did not work

- A corner between two kittens: first corner after 2 minutes instead of 4, but the quiet time stays (123/186/337). Neighbours in turn with other finds, or each a second time: no clear gain.
- Pushing a kitten out of a pot beside its leap threw it 53 cm; its offset now shrinks back toward the cat's line.

**To repeat:** the rules player of ios/README.md (on a Mac without simd.swift), scenario `kitten`, with MINUTES=pointed, MINUTES=plain or SPOTS=1000. The scratch copy of the proposal is tryout.sh beside this file and goes when the folder is cleared. These tables count a street cat's first answer as new; the repository's own does not (148 and 286 s, on the street before the whole pots).
