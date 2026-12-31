# Courses that wind: ways that part and meet again

Idan, Dec 30: a course from point to point, "לא קו ישר ובנאלי" (not a straight and banal line): up to a roof, over a gap, down a stair, through a courtyard, round a corner to a view; **ways that part and meet again**; a landmark seen early and reached at the end; one moment of its own in each. Nahlaot, the Old City and Yemin Moshe already wind (`ios/tools/winding.js`); the Ramparts Walk follows the real wall and Gazelle Valley its paths. What is left is the parting, and a landmark and a moment named for every course.

## What the rules allow today, measured in the code

- A course is **one middle line** (`way` in `Data/Courses/<n>.json`) with platforms (`plats`) along it. `Pilot` steers the cat to one of three lanes, 2.1 m apart, and `room` is half the width of what lies under a point of the way. There is no second line, and the recordings prove exactly this.
- A **small roof beside the way** already exists: `Pilot` aims at a platform to the side (`side` in `Play/Pilot.swift`), the cat waits on a hidden roof for the player's jump, and the secret items live there. That is a parting of a few metres that meets again, with the rules as they are.
- So a true fork - two lines for tens of metres, chosen by steering, joining again - is a **rules change**: a second `way` in the data, the pilot choosing a line at the fork and the other line's platforms staying solid, the camera and the score knowing both, and **new recordings for every changed course** (the old ones prove the old line). It touches `Play/Pilot.swift`, `Play/Runner.swift` and `ios/tools/export.js`/`course.js`, and it is not a night's small step. *Judgment:* do it for one course first, Nahlaot, where the lanes of the neighbourhood make a real fork, and only with Idan's word, since it changes what a run is.

## What can be done without touching the rules

1. **Part and meet inside one wide roof.** Where a roof is 9 m or more wide, a row of pots, a pergola or a low wall down its middle makes two ways of a lane each - one with pomegranates, one with a kitten or a view - that meet at the roof's end. The lanes already go there; the builder only has to dress the middle (`dress()` in `tools/export.js`, and the cat already goes around what stands on the ground in the free roaming; on a course the dressing must not block a lane, which the recordings then prove).
2. **A side roof that is a way, not only a secret.** Two or three hidden roofs in a row beside the way, each reached by a jump from the edge and the last rejoining ahead, with the secret at the far end. The pilot's side-roof aim already carries the cat there and back.
3. **A landmark seen early, reached at the end, and one moment of its own**, named per course below. Most are already in the places; what is missing is aiming the line's turns at them and checking, in six drawn moments of a recorded run, that the landmark is in the picture early and under the cat at the end.

| Course | Landmark seen early, reached at the end | Its own moment |
|---|---|---|
| 1 Nahlaot | the high roof with the whole neighbourhood in view (already the line's summit) | the long rope over the lanes |
| 7 Old City | the covered markets' roofs, seen from the Jewish Quarter courts | running straight over the souk, then round behind it |
| 5 Yemin Moshe | the windmill, over the rows the whole way | the long roof of Mishkenot Sha'ananim |
| 2 Ramparts Walk | the wall itself, and the gate at the end of it | the wall's turns, with the city on one side and the valley on the other |
| 3 Gazelle Valley | the main lake, seen from the first pond | a herd lifting its heads, then running, as the cat passes |
| 9 Sacher Park | the park's open lawn and its people on the paths | the dogs (still missing) |
| 6 Ein Karem | the village in its valley | the terraces and the spring |
| 8 Mount Scopus | the city below, the whole run | the view opening at the top |
| 4 Jaffa Street | the light rail, coming towards the cat | riding a car, then jumping off at the stop |
| 0 Mahane Yehuda | the market's covered lanes | the train through the market street |
| 10 Biblical Zoo | the elephants' yard | the giraffes' heads at the cat's height |
| 11 Evening in Mahane Yehuda | the lit market | the lamps and the people at the bars |

*Not checked:* that each landmark is in fact visible early in its course as built. That is the six-moments drawing of each recorded run, course by course, and it comes before any line is moved.

## Order, when it is taken up

1. Draw six moments of each recorded run and mark, per course, where the landmark first shows and where the moment falls. (Gazelle Valley: lane G, Dec 31.)
2. Dress the middle of the wide roofs of Nahlaot, the Old City and Yemin Moshe (part and meet inside one roof), new recordings for those three, six moments drawn again.
3. One side-roof way in Nahlaot with the secret at its end, proven by its recordings.
4. Only then, and with Idan's word, the true fork as a rules change on one course.
