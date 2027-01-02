# Free roaming: Nahlaot, then the market

## Playable route, January 2

Walk north from the courtyard past the park, turn west along Agrippas, then follow the lanes into Mahane Yehuda. Turn back through the same street to reach the courtyard. The entire rectangle loads together. Shop detail fades with distance. See [geometry and sources](ROAMING.md#continuous-exploration-january-2) and [verification](TESTING.md). The historical plan below includes unbuilt ideas.

## Original plan

**Decided by Idan, Dec 30:** free roaming becomes a part of the game in its own right. It comes right after Gazelle Valley, in Nahlaot first, and then the Mahane Yehuda market joins it as one continuous world ("כן, מיד אחרי העמק"; "כן" to the market). The cat sits now and then and climbs on things such as a bench (Idan's idea). It is calm: no timer, and no way to fail.

The feeling Idan loves is that of *Stray*. Only the feeling: nothing of that game is copied.

*Suggested* and *not known* mean what they mean in [living-things.md](living-things.md), where the figures are planned. How things fall, roll and swing, and the rule of realism, are in [realism.md](realism.md).

> **State on 1 January 2027.** The table and the steps below are of 30 and 31 December. Since then the street was made anew (park, courts, dressed walls, cars, plants, lamps), people wear winter clothes, every drawn thing carries the cat or stops it, and there is one guide to the next thing to do. Files moved from `Play/` and `Scene/` to `Gameplay/`, `World/` and `Rendering/`. Still to come from this page: the day of a street cat, the small secrets beyond the six places, and the market.

## What there is today

| Part | Where | State |
|---|---|---|
| The place | `Data/Places/roaming.mesh`, `Nahlaot.json` (heights each metre, 102 houses, 64 solid things, 137 points of streets) | 128 m wide, the cat goes 46 m from the middle; built and run by Idan on Dec 29 |
| Weight | | 13 MB on the disk, 40 MB open |
| The cat | `Walker.swift`, `Place.swift`, `CatPose.swift`, `FollowCamera.swift` | walks, runs, jumps, glides, climbs walls to the roofs and the two olive trees to their forks, stands on benches, crates, steps, sills and flower boxes. Sits after 3.5 s, lies down after 8.9 s, only where there is room |
| What it can do | `Antics.swift`: 4 spots (two rugs, a pot, a cushion) | scratches, pushes, naps |
| What it finds | `Life.swift`: 51 pomegranates, 3 lost kittens, a golden one | kept in the save |
| Who is there | 8 people, 4 street cats | people go from door to door and talk; cats wander |
| Light | the baked winter afternoon, scaled by the hour (`Look.swift`) | a day of 24 minutes, Jerusalem's sun by hour and season, lamps in the evening; see step 2 |

## Written elsewhere

Gemini wrote the logic of a living Nahlaot (Dec 30, in Idan's Drive): `Hours`, `Ways`, `Neighbours`, `Residents`, `AlleyCats`, `Leisure`, `Loose`, `Neighbourhood`, `RoamingChecks`. On Dec 31 it was compiled on Linux. The documents had lost pieces of lines, which were filled in. Parts 2 to 6 came twice: the later ones fit together, with `Loose` from the earlier ones. Its own checks on the real place:

| Passes | Fails |
|---|---|
| a day of 24 residents without anybody in a wall, the same result from the same seed, at 30, 60 and 120 steps a second, things that fall and tip, memory that comes back, 94 µs a step (worst 4.2 ms) | two residents in one point, 21 of 24 still outside at 23:00, cats that move 46% of the time, one of five ways to interrupt a posture, only 11 doors on 29 points of street |

**Joined so far:** only the idea of ways between doors, written anew and smaller (`Lanes.swift`): a net of one-metre squares, and the 52 doors that are really in the walls. `Person.swift` walks between them, at 1.0 to 1.35 m/s, goes in and comes out when the cat is not beside the door, steps aside, stops for a word with a neighbour, and knows a cat it has met twice from further away. Test: `Nahlaot.json life 300`: 1,530 m walked, 35 doors reached, nobody in a wall or nearer than 0.7 m to another. What they remember is kept in the save (`Save.known`). `Leisure.swift` gives the hero and the street cats their rest: sit, wash a paw and the face, lie with the paws ahead, stretch on getting up; the first step ends it. Pictures: `play Nahlaot.json rest <folder>`. The cat jumps onto the stone benches and lies there (`play Nahlaot.json bench <folder>`): a fifth number in `solids` is the height that it can stand on, so other furniture needs only that number. `Loose.swift` (written anew; the first one only pretended to roll) has a football and five oranges beside the crate: weight, bounce, friction that sets them rolling, slopes, walls, the cat's body and people's feet. Test: `play Nahlaot.json loose <folder>`, 1.8 µs a picture. Shapes: `tools/loose.py`. *Not yet:* the hour of the day, sleep and scratching, cats with territories, things that are not round (pots, chairs, crates that tip). `Hours` is the next to take.

## One world, in pieces

This is settled before the first figure is added, so that nothing is done twice.

- **One frame of numbers.** Both places already stand in the city's own metres in the browser's map (x east, z south): Nahlaot's middle is (100, 232), the market's is about (0, 0), and Agrippas Street runs between them at z of about 100. Joining them needs no translation, and Nahlaot's middle stays the middle of the numbers, so the painted map, the baked ground light, the save and everybody who lives there keep their numbers.
- **One rectangle, for now.** `Nahlaot.json` may carry `bounds` (west, east, north, south, from the middle): the market, the streets between, and Nahlaot. Inside it the cat walks anywhere; at its edge the same gentle slowing as at Nahlaot's old rim. The export gathers Nahlaot with the seam as its way (north out of the courtyards, over Agrippas Street, in by Etz Hayim Street), then gathers the market from its own place and joins the two: inside the market's rectangle its own shapes stand (stalls, halls, cloths, signs), outside it Nahlaot's, and one rectangle of ground heights covers both. The seam is walked in the test player: `play Nahlaot.json seam`.
- **Tiles of 64 m** *(suggested, later)*. Each is a file of its own: shapes, heights, houses, solid things, and who lives there. Around the cat 3 × 3 tiles are open in full, further ones only as a light shape without small things. A tile is read away from the main thread, a few milliseconds of it in each picture, as `World.open` already does. The rectangle above is the step before tiles: it proves the seam, and its weight says whether tiles are needed yet.
- **No loading screen** between Nahlaot and the market.
- **Memory:** at most 250 MB of shapes open at once *(suggested; a course is 46 to 72 MB open, measured)*.
- **Light by the hour:** see step 2.

## Steps in Nahlaot

Each can be played by itself.

### 1. The world in tiles, packed
Cut today's place into tiles in `tools/export.js` and `pack.py`, pack them as the courses are, open and close them around the cat. *Done when* the random player (`Nahlaot.json 60 1`) walks for ten minutes without a gap or a fall, the place looks the same as before from ten drawn points, and it weighs under 15 MB.

### 2. The hour
From before sunrise to night. **A day lasts 24 minutes** (decided by Idan, Dec 30). *Suggested:* the player can also stay in the hour they like. The direct sun, its shadows and the sky are live already and can turn. What is worked out ahead is the shade of the sky and the light that walls give back, and only the second depends on the sun. *Suggested:* bake it for three suns (morning, noon, afternoon) into spare numbers of each point and mix them; lamps and windows for the night are baked once. *Done when* eight hours of one lane were drawn and look right, and the place grew by less than a third. *Not known:* whether 44 bytes a point have room, or the points grow.

*Done another way (Dec 31, lane E):* no new bake and no growth. `Look.swift` stands the sun where it really stands over Jerusalem (31.7767 north) at the hour and on the day of the year, so day length, noon height and the lamps' hour follow the season; the clock is solar time and starts at 14:24, near the baked afternoon. The baked sky-shade and walls' light are only scaled by the hour, which is exact at the baked hour; the lamps have no bake of their own yet, so at night the walls' number, scaled and warmed, stands in for their light in the alleys, and the door lamps and lit windows fade in as the sun sets. A moon rises opposite the sun. Still open: a true lamp bake for the roaming (three suns were the other suggestion), the sky's own light swapped by the hour (`Sky.light(for:)` is ready; Game does not swap it yet, the shaders dim the day sky instead), staying in one hour from the screens (`World.stay(atHour:)` is ready), and things made through `Shapes` keeping the hour they were made at.

### 3. The living neighbourhood
People, cats and birds on the shared base, each with a day. *Done when* a test runs a whole day and every figure reached what it wanted, nobody stands in a wall or inside another, and a drawn morning, noon, evening and night differ by who is there.

### 4. Being a cat
Below. *Done when* each posture was drawn from two sides and compared with a photograph, and any touch of the stick ends it within 0.15 s, tested.

### 5. Things that answer
Pots, crates, laundry, fruit, by [realism.md](realism.md). They come here before they come to the courses, because here there are no recordings to keep.

### 6. Small secrets
Below. *Done when* each has a source, is found by walking and not by a sign, and stays in the album.

## Being a cat

**Where it may go** *(suggested, after Idan's idea)*: benches, low walls, steps, window sills, bins, parked cars and their warm bonnets, crates, awnings, stairs into courtyards. Climbing a wall is there already; these need a flat top in `Place` and a name, so that the cat knows how to lie on each.

**Dec 31, second round of the solids and up a tree.** Houses, street things and trunks are settled together, round after round, and the body bends, so the nose, the middle, the hind legs, the tail and the kerchief stay out of things even in gaps narrower than the cat; pressed to a wall it slips along it to the open side. People and other cats are solid (`Walker.keepOut(of:)`, to be called from `Life`). The camera is pulled out of anything solid. `tools/solids.py` finds the flat tops that are really drawn (113 discs over crates, door steps, sills, flower boxes and air-conditioner tops, beside the exporter's benches) and the trees that would carry a cat: in reach of the roaming there are two old olives, fork about 1.5 m up, and one cypress with no seat, which stays unclimbable, as do the climbers on the walls. A press facing a trunk climbs it with claws, sideways on the stick walks round it, in the fork it sits and looks about and may wash or lie there; a press facing the trunk comes down backwards, a press facing away jumps. *Not yet:* bins, parked cars and awnings (none are drawn in Nahlaot), a name for each kind of top, and the same test on the courses, whose rules do not change.

**When the player leaves it alone**, by the seconds without a touch:

| After | It |
|---|---|
| 3 s | stands and looks about, ears first, then the head |
| 6 s | sits, tail around its paws |
| 12 s | licks a paw and washes its face, or scratches its neck |
| 25 s | lies down: paws under it, or on its side in the sun |
| 60 s | sleeps. On waking: a yawn, front legs stretched out, then the hind ones |

If a bird is within 8 m it crouches and its tail tip moves. If somebody it knows comes, it gets up and rubs along their leg. Chance chooses among what fits, so that it is never the same row twice.

**The rule that comes before all of these:** any touch of the stick ends it at once. The control never feels slow.

**Facts so far:** house cats lie about 37% of the day, sit about 37%, stand 13%, are active 3%, and groom and scratch about 17 minutes ([Smit and others, 2024](https://avsab.org/can-computers-tell-us-what-cats-do-all-day/)). *Not known:* the same for street cats of a hot city; the order of movements in washing and in stretching, to be taken from film or a study before it is drawn.

The same poses serve the street cats.

## Small secrets

Real corners of Nahlaot that only somebody who wanders finds. Each gets a picture and two lines in the album, in Hebrew and English. **Only what can be checked against a source is built.** What cannot is left out, and the list says so.

*Not known yet:* the list itself. The first task of step 6 is to collect ten candidates with a source and a place on the map for each, and bring them to Idan. Nobody's private home is one, and no living person is named.

## The Mahane Yehuda market

*After Nahlaot.* It lies between Agrippas Street in the south and Jaffa Street in the north. **Mahane Yehuda Street** is open to the sky, **Etz Hayim Street** runs beside it under a see-through roof, and lanes named after fruit join the two: Apple, Peach, Plum, Almond, Strawberry (HaTut), and Banai, once called Pear. There are also Walnut Street and the Iraqi Market of the 1930s, about 60 shops. Tuesday and Thursday are crowded, and Friday is short and full ([Tiuli](https://www.tiuli.com/tracks/96/%D7%A9%D7%95%D7%A7-%D7%9E%D7%97%D7%A0%D7%94-%D7%99%D7%94%D7%95%D7%93%D7%94-%D7%91%D7%99%D7%A8%D7%95%D7%A9%D7%9C%D7%99%D7%9D)).

1. [ ] **Agrippas Street** and the way over it from Nahlaot, with cars that stop for the cat.
2. [ ] **The streets and lanes** with their real names, widths and roofs, from the map and photographs.
3. [ ] **Stalls and goods** as things with weight: fruit, fish on ice, bread, spices, crates.
4. [ ] **The hours:** goods arrive before sunrise, stalls by day, the crowd of Thursday and Friday, the horn that closes the market on Friday, a quiet Shabbat, bars and lamps in the evening. *Not known, to be checked:* the exact hours, the horn's sound and time, how the shutters close.
5. [ ] **Jaffa Street** with the light rail and its stop.
6. [ ] **The evening course** (11) takes its models from here.

**Not copied** (decided): the paintings on the shutters, which belong to their artist, and names and signs of shops. We draw shutters and signs of our own. Names of streets are real.

The Old City may join later. Idan was told of it as a possible extension, and has not decided.

## Open questions for Idan

1. Do the pomegranates stay in the free roaming, or only people, secrets and kittens?
2. Shabbat in the game: does the market close and the neighbourhood grow quiet once a week?
