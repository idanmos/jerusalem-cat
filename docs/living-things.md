# Everything that moves is alive

**Decided by Idan, Dec 30:** "כל דמות חיה או אדם או רכבת או רכב [...] חייב להיות NPC" (every living figure, person, train or vehicle has to be an NPC). How we read it: nothing that moves is a set piece or a loop. Each has somewhere to go, a pace and stops, notices the cat and the others, and answers as the real one would.

How to read these plans: **decided** is Idan's word, *suggested* is ours and may change, *(measured)* was measured here, *not known* must be found out before it is built. A link is a source. The list of tasks is only in [TASKS.md](../TASKS.md).

## The shared base

`ios/JerusalemCat/Play/Npc.swift`. Plain Swift, so that it is tested on Linux and can be written again in Kotlin.

| Part | What it is |
|---|---|
| `Senses` | what it can know in one step: time, where the cat is, whether the cat runs. *To add:* other figures close by, the hour, a loud noise and its place |
| `Mind<State>` | what it is busy with, and since when. Each kind has four or five states, not more |
| `Legs` | place, direction and speed, with real speeding up and slowing down; `walk(to:)`, `halt`, `turn`, `aside` |
| `Attention` | how often it thinks: in every picture up to 140 m, every eighth up to 300 m, beyond that not at all |

Rules for every kind:

1. The behaviour is in `Play/`, the look in `Scene/`. The look asks for a place and a few numbers and decides nothing.
2. Chance comes from `Dice` with a fixed seed, so that a test sees the same every time.
3. It never changes a rule of a course. Whatever the cat rides or must pass keeps its exact time (see "Trains").
4. A kind is done when it has a test in `ios/tools/linux/main.swift` that prints PASS, was drawn and looked at, its facts have sources in this file, and its cost was written down.

**Budget** *(suggested, not measured on a device)*: all thinking together under 1 ms a picture on an iPhone 16, at most 40 moving figures drawn at once, one draw call for each part of a figure. The first measuring belongs to the first build in Xcode.

## Each kind: what is there, what it lacks

| Kind | Files | Today | Still lacks |
|---|---|---|---|
| Mountain gazelle | `Herds.swift`, `WildBodies.swift`, `tools/gazelles.py` (on `tools/sculpt.py`), `gazelleLimbs` and `gazelleSurface` in `Surfaces.metal` | grazes, watches, wanders, flees with its herd; five herds: mothers with young, males alone, a lone male; runs in the evening by itself; leaps fall as things fall. Test: `herds 3` | males that chase each other, a mother that calls her young, drinking at the brook, lying down |
| Ferruginous duck, coot | `WaterBirds.swift`, `tools/waterbirds.py` | swims, rests, dives, runs over the water from the cat. Test: `lakes 3` | rings and splashes on the water, preening, ducks that keep together as a pair |
| Pigeon | `Birds.swift`, `tools/pigeons.py` | pecks, takes off with its flock, comes home when it is quiet. Not on `Npc.swift` yet. Test: `birds` | sees people and other cats too, flies between roofs and squares, drinks, sits on cables |
| White dove | `Birds.swift` | leads the way, shows a kitten, carries the cat back. It belongs to the game | nothing planned |
| Street cat, kitten | `OtherCat.swift`, `Troop.swift` | wander, sit, answer a meow, follow | a day of its own, a territory, a favourite place in the sun; bristles, gives way or makes friends; washes, sleeps |
| Person | `Person.swift`, `tools/people.py`, `personLimbs` and `personSurface` in `Surfaces.metal` (free roaming only, eight people) | goes from door to door (`Lanes.swift`), in and out of houses, steps aside, talks with a neighbour, turns to the cat and waves, knows a cat it has met | a home of its own, a day by the hour, errands, bends down to pet, memory kept in the save; on the courses there are none |
| Light rail | `Rail.swift` (rules), not drawn yet | keeps to its track and time | doors, bell, passengers, slowing down with weight |
| Vehicle | parked only | | drives on the streets that have cars, brakes, waits, gives a short honk; none in Nahlaot's lanes |
| Baskets, awnings, cloths | `CourseThings.swift` | move by the rules or by the wind | they are things, not figures: see [realism.md](realism.md) |

## How the animals look

**Decided by Idan, Dec 30:** every animal, in every place, more realistic. One after the other, each a push of its own with a close picture to Idan: 1. gazelle, 2. ducks and coots, 3. pigeons, 4. street cats.

**The way it is made:** `tools/sculpt.py` melts a handful of bones and muscles into one skin and gives each point the two bones that carry it. An animal is then one page of numbers (`tools/gazelles.py`), and the next ones use the same tool.

1. [x] **Gazelle** (Dec 31): one skin over 22 bones, 18,000 to 21,000 faces, 1 MB for the three of them. A back that bends and stretches along its whole length in a gallop while the head stays steady, eyes set in their lids, two-toed hooves, elbow and hock and fetlock of their own, a coat painted by its place on the body: flank band, white rump, the two stripes of the face. Drawn from the side, front, back and close to the face. *Not done:* held beside photographs, since no picture source could be opened from here; the proportions are from written descriptions. Cost on a device not known: before it was 5,000 faces each.
2. [x] **Ferruginous duck and coot** (Dec 31): a sculpted body, head and bill, folded open wings made feather by feather, white under the tail, the coot's white shield and red eye. Drawn from the side and from above; `lakes 3` passes. Softer the same day (lane G): a peaked crown and steep forehead, a slimmer neck, a rounder breast, the folded wing's lower edge drawn over the flank, mottled chestnut and clearer, smaller feather rows on body and head; the coot's shield rounder and wider. Drawn from the side before and after in the previewer. Still a smooth skin at arm's length: no separate folded feathers, and the bill has no nail or nostril line that reads from the side.

3. [x] **Pigeon** (Dec 31, `tools/pigeons.py`): blue-bar, dark and red-bar, one skin with folded wings that cross over the tail, two bars, a neck that shines green and purple, the white swelling over the bill, orange eyes, red feet; ten stages of a beat that bends at the wrist. 10,700 faces standing, 15,000 in the air. `birds` passes.

**People** (Dec 31, second round, `tools/human.py` and `tools/people.py`): eight people of Nahlaot on a real human base, MakeHuman's (CC0 1.0, its licence text was read in the package). Age, build and face are mixed from its shapes, and the arms are lowered with its rig. The clothes are cut from the body's own skin, let loose, folded and hemmed: shirts with collars, buttons and pockets, jackets, skirts, shoes; hair, scarf, beard, kippa, cap and hat follow the head. The same ten bones, shader and behaviour as before. 31,000 to 41,000 faces each (25,000 to 31,000 before), 5.0 MB for all (3.7). *Open:* Idan has not seen them on the iPhone; hair is still one shape and not strands; faces do not talk; shoulders do not move with the arms. They blink since Dec 31 (lane G): two lids of each body's own skin tone, placed on the measured eyes and following the head's turn, the shoulders' sway and the bob exactly as `personLimbs` moves the head, shut for about 0.22 s every 2.6 to 5.2 s, each person on a rhythm of their own, only on the near body. Not seen on a device; the lid is a smooth cap, so from very close it will read plainer than the skin around it.

Wanted, for each:

- [ ] one continuous body with real proportions and muscles; joints that bend the skin (weights between two bones for each point) instead of parts that turn beside each other
- [ ] thin legs with their real joints, hooves or feet that stand on the ground
- [ ] short soft fur or true feathers, without streaks; shiny eyes; ears, horns and bill in their exact shape
- [ ] gaits compared with films: walk, trot, gallop, leap

*Done when* it was drawn from the side, the front and close to the face, held beside photographs, its test still passes, and points and cost are written here. Photographs are only looked at and never put into the repository.

One model of each animal, in variants, serves every place, the free roaming and Android.

## What each one wants, and how it answers the cat

*Suggested* wherever no source is given.

- **Gazelle.** Wants grass and quiet. Lifts its head at about 24 m, runs when a running cat comes within 11 m, and the whole herd with it, one after the other within 0.7 s. Facts: herds of 3 to 8, mothers with young, males by themselves or alone; both sexes have horns, a male's 22 to 29 cm and ringed, a female's 8 to 15 cm and smooth; 16 to 29 kg; up to 80 km/h ([Animal Diversity Web](https://animaldiversity.org/accounts/Gazella_gazella/), [Jerusalem's zoo](https://jerusalemzoo.org.il/animals-en/mountain-gazelle)). Born mostly in April and May ([animalia](https://www.animalia.bio/mountain-gazelle)). In the valley the herd of about 80 runs in the evening, to get warm before winter ([Arutz Sheva](https://www.inn.co.il/news/583682)). *Not known:* the shoulder's height, set to about 60 cm by the weight; how near they let a cat come.
- **Water birds.** Ferruginous ducks breed in the ponds; coots, little grebes and lapwings live on the main lake; moorhens and white-throated kingfishers on the small ponds; teal and shovelers come in winter ([Gazelle Valley's own page](https://www.gazelle-valley.com/?p=2349)). The drake is dark chestnut with white under the tail ([Wikipedia](https://en.wikipedia.org/wiki/Ferruginous_duck)). A coot is 36 to 38 cm, dives after a small jump, and runs over the water before it flies ([Wikipedia](https://en.wikipedia.org/wiki/Eurasian_coot)). *Not known:* how long they stay under; 4 to 9 s is a guess.
- **Pigeon.** Wants crumbs, a roof and its flock. Walks away from a slow cat, flies from a fast one.
- **Street cat.** Wants food, sun and its own corner. A cat it knows: tail up, touches noses. A strange one: stops, stares, one of the two gives way. Sleeps most of the day; busiest around sunrise and sunset. Uses the same poses as the hero ([free-roaming.md](free-roaming.md), "Being a cat").
- **Person.** Wants to get somewhere: home, synagogue, shop, bench, bus. Walks 1.2 to 1.4 m/s, older people slower. Steps aside for others, not through them. To the cat: most walk on, some look, some stop and talk, a child bends down, a few shoo it from a doorway. Remembers it (kept in the save): the second time it is greeted sooner, by the third somebody has food for it.
- **Vehicle.** Wants to reach its street's end. Keeps right, slows before bends and people, stops for a cat on the road, never hits it.
- **Light rail.** Comes slowly along Jaffa Street, rings before a stop, opens its doors, waits, and goes. *Not known:* times of the stops, the sound of its bell, whether to draw today's cars or the newer ones.

## Trains the cat rides

Their track and time are rules, proven by the recordings of courses 0, 4 and 11, so they do not change by a hair. Their life is around that: doors that open where they already stand, a bell, passengers that get on and look out at the cat. *Undecided:* what the train does when somebody stands on the rails, since its time is fixed. *Suggested:* people step off in time, so that the question never comes up.

## Steps

Each is a commit and a push of its own.

1. [ ] **Pigeons onto the base.** *Done when* `birds` passes on all courses as before.
2. [ ] **Senses of others and of the hour**, with a grid of 4 m squares so that a figure asks only its neighbours. *Done when* a test with 100 figures takes under 0.3 ms a step on Linux.
3. [ ] **Street cats** with a day and a territory, in the free roaming.
4. [ ] **People** with a home, a destination and a memory, in the free roaming, then on the courses that have streets.
5. [ ] **Vehicles** where the real streets have them.
6. [ ] **The light rail**, drawn and alive, with the courses 4 and 0.

## People in the parks (Dec 31)

`Play/Passers.swift`: up to 32 people on the real footpaths beside courses 3, 8 and 9 (`Data/Courses/<n>walks.json`, made by `tools/walks.js` from the map). They go on from path to path, keep to the right and at arm's length, and stop to look and wave when the cat runs by. The bodies are the eight of Nahlaot (`Scene/PeopleBodies.swift`, shared with the free roaming). Check: `play Courses walks 9`. In the old quarters (courses 1, 2, 5, 6 and 7), which have no paths on the map, the same tool finds the ways that are open between the houses; in 0 and 4 people walk beside the rails. Whether each of these ways is one that people really take was not checked.

## The zoo (Dec 31)

`tools/beasts.py` sculpts the Asian elephant, giraffe, plains zebra, white rhino and greater flamingo in their real sizes; `beastLimbs` and `beastSurface` move and paint them. `Play/Beasts.swift`: each kind lives in its yard (`Data/Courses/10yards.json`, from the web game), eats, walks over to somewhere else, looks at the cat that runs by, keeps a body's length from the others; flamingos wade by the shore. Check: `play Courses zoo 10`. Which species the real zoo keeps today, and which yard is whose, was not checked against the zoo's own map yet. Missing: what they do through the day, their voices, a lion and the other kinds.

## Gazelle Valley, looked at (Dec 31, lane G)

Drawn in the previewer from the way and from the side: a herd at its meadow, the raised pond with its reeds, and the main lake. What the pictures show:

- The gazelles read well from the way - grazing with heads down, one head up watching, legs on the ground, shadows under them. From the side the white face stripes are too bright on the muzzle, like a pale plate; softening that stripe is a paint change in `gazelleSurface` in Surfaces.metal (lane E this night), not yet done.
- The birds are real-sized (a 40 cm duck) and from the way, 20 m and more off, they are two dark specks on the water. That is true to life and nearly invisible; where the way passes a pond close by they read. *Judgment:* leave the size, and let the course's own moment be the herd, not the birds.
- The raised pond sits in a dark, steep bank on its far side; the low dam that holds it does not read as a dam, and the reeds stand on the near bank only. The fix is in `tools/export.js` (the bank's slope and colour, reeds along the dam), which is lane F's file this night.
- The thin grass: 163,175 triangles in all in `3.mesh` (138,890 in the near pieces, 24,285 in the far ones, counted piece by piece). In the picture the blades are sparse dark-green spikes on a mostly bare yellow-green ground, and the far pieces' blades cannot be seen at all. Thinning that keeps the look: drop or halve the far grass (about 12,000 to 24,000 triangles), and near the way make fewer, wider blades in the ground's own colours instead of many thin dark ones. Also `tools/export.js`, lane F. What it costs in frames is still a device question; the count alone is not the cost, since only the near pieces around the cat are drawn with the far ones.

Tests Dec 31 (lane G, Swift 6.0.3 on Linux): all 36 recordings "same" and the save comes back the same; `lakes 3` passes (20 birds on 4 lakes, 15 dived, 7 frights, none on dry land). `herds 3` **fails as it stands on the base**: 23 gazelles, herds start at 24.1, 62.0 and 113.0 s and the highest leap is 0.86 m, but the fastest run and the largest step up or down both print 0.0, so the check `fast > 9` fails. Lane G touched no `Play/` file, so this is not lane G's change; whether the gazelles truly do not run or the test measures a copy that never moves is the next thing to find, in `Play/Herds.swift` and the `herds` test in `ios/tools/linux/main.swift`.

<<<<<<< HEAD
Six moments of the stick recording of course 3 (8, 24, 40, 56, 72 and 88 s) were drawn in the previewer and looked at Dec 31: the way over the decks, the brook, the lake crossing and the last decks all read clearly, the cat is in the picture, and no gazelle or bird is close enough in those six frames to judge - they are judged from the side and from the way in the pictures above. The swipe and tilt sixes were still drawing under load. Regenerating the water birds after `tools/waterbirds.py` changes: `cd ios/tools && python3 waterbirds.py` (needs numpy, Pillow, scikit-image and fast-simplification), which rewrites `ios/Data/Places/waterbirds.things` - a binary, so it does not travel with the text pushes and has to be carried separately.
=======
Six moments of the stick recording of course 3 (8, 24, 40, 56, 72 and 88 s) were drawn in the previewer and looked at Dec 31: the way over the decks, the brook, the lake crossing and the last decks all read clearly, the cat is in the picture, and no gazelle or bird is close enough in those six frames to judge - they are judged from the side and from the way in the pictures above. The swipe and tilt sixes were drawn and looked at too: the same way, brook and lake, the cat in the picture in all eighteen, people and a kitten visible in the last frames, and still no gazelle or water bird close enough to judge in any of them. Regenerating the water birds after `tools/waterbirds.py` changes: `cd ios/tools && python3 waterbirds.py` (needs numpy, Pillow, scikit-image and fast-simplification), which rewrites `ios/Data/Places/waterbirds.things` - a binary, so it does not travel with the text pushes and has to be carried separately.

Lane G, Dec 31, in one place: people blink (`Scene/PeopleBodies.swift`), a softer duck and coot (`tools/waterbirds.py`, binary to regenerate as above), Gazelle Valley drawn and measured (eighteen moments, the herd, the pond, the lake, the grass counted), courses that part and meet (`docs/winding-courses.md`), and the store sizes (`docs/native-plan.md`). Not tested: the type check of the whole app and the rerun of `herds 3` after its measurement fix were still building under load when the lane was joined; nothing was seen on a device, and the blink lids and the softer birds have only been drawn in the previewer, the lids not at all (they are Swift, not a shape the previewer draws).
>>>>>>> 1228a04 (Lane G in one place, and what was not tested (lane G))
