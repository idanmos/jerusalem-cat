# True to reality

**Decided by Idan, Dec 30:** real physics, real streets, realism above all, down to the small details; everything true to reality in every respect. The rule itself is the first principle in [AGENTS.md](../AGENTS.md). Here is how it is done, what is known to be untrue today, and how things behave when the cat touches them. *Suggested* and *not known* mean what they mean in [living-things.md](living-things.md).

## What stays although it is not real

The cape, the glide, the pomegranates and the white dove are the game itself (our reading, told to Idan).

*Not decided:* on the courses the hero is **3.3 times as large as a real cat** (`CourseCat.size`), so that it is seen well and its leaps fit the roofs. Next to a gazelle of true size it is taller than the gazelle. In the free roaming it has its real size. Changing it on the courses would change the camera and the look of every course, so it waits for Idan's word.

## Known to be untrue today

What the eye meets first is on top. Each line is taken off when it is mended, with the source that shows it.

| Where | What | What to do |
|---|---|---|
| All courses | pomegranates 4.7 times, golden ones 6 times their real size | belongs to the size of the cat above |
| All places | the same winter afternoon, the same sun | the hour, first in the free roaming |
| All places | houses beyond about 11 m from the way have painted windows, and their shapes are plain blocks from the map | real openings further out where the camera looks; roofs with their real clutter |
| Courses | no people, though the browser has them | [living-things.md](living-things.md), step 4 |
| 3 Gazelle Valley | the terraces, logs and huts of the way are the game's, not the valley's own paths | compare with the valley's map; add its boardwalk, wooden hides, dams and the visitor centre with its green roof |
| 3 Gazelle Valley | the trees are the general ones | fig trees at the north end, pines ([a visit, 2020](https://israelsgoodname.blog/2020/11/29/jerusalems-gazelle-valley)) |
| 3 Gazelle Valley | the plants of the bank are drawn as cattail; the kind that grows there is *not known* | a photograph or the valley's own list |
| 3 Gazelle Valley | about 80 gazelles live there, the game has 23; no tortoises, herons or kingfishers | more herds if the frames allow; a tortoise shelter |
| 3 Gazelle Valley | water does not answer: no rings around a bird, no splash | rings in `waterSurface` around the birds and the cat |
| 1, 5, 7 | some laundry runs from blue to red across one cloth | a fault of merging points of different colours, `bake.cpp` |
| All places | signs and names of streets were never checked against the real ones | the first step of the round below |

## Things with weight

**The rule:** what the cat touches behaves as the real thing would, by weight, friction and bounce of its material. On a course things **answer the cat and never block it**, so the rules and the 36 recordings stay exactly as they are. In the free roaming they may also block, and be climbed.

*Suggested:* a small solver of our own in `Play/`, plain Swift, for the few things near the cat, and not RealityKit's physics, because it has to run on Linux in the tests and look the same in every run. Steps of 1/120 s; a thing that rests sleeps and costs nothing; at most 24 awake.

| Thing | On the courses today | Behaves |
|---|---|---|
| Fruit: pomegranate, orange, apple | since Dec 31 a few oranges and footballs on every third roof roll (`Loose.swift`, `RoofFloor.swift`), kept in by the low walls; what is in crates is still | rolls by the slope of the roof, falls off the edge, bounces a little (0.3 to 0.5), stops in a gutter |
| Clay jug, flower pot | since Jan 1 a pot or jug beside the way on some roofs, and in the roaming (`Loose.Thing`); the `jar` zones of the rules are unchanged | rocks on its foot, tips when its middle passes the edge, breaks if it falls more than about 1.5 m; spilt earth is known but not drawn yet |
| Hanging jug, lamp, sign | since Jan 1 beside the lane on some roofs, and in the roaming (`Loose.Hanging`) | a pendulum, period `2 pi sqrt(L/g)`, quiet again within about 5 to 8 s |
| Awning, cloth | 3 to 6 on a course (`tramp`); since Jan 1 drawn as cloth on its frame, the throw stays by the rules | the cloth dips under the paws and swings after |
| Laundry | since Jan 1 a line across the way on some roofs, and in the roaming (`Loose.Cloth`); the baked washing still moves in the wind | parts when the cat runs through, one end can slip off its peg on a hard tear |
| Wooden crate, box | 52 to 92 on a course (`crate`), part of the way; since Jan 1 a loose crate beside the way on some roofs, and in the roaming | those of the way stay fast, because the rules stand on them; loose ones beside it slide and tip by their friction |
| Plastic chair, bucket | still | light: slides, falls over, makes noise |
| Metal tank, gas bottle | still | does not move; it rings |

Friction on dry stone is from the usual tables ([Engineering ToolBox](https://www.engineeringtoolbox.com/amp/friction-coefficients-d_778.html): wood on stone 0.2-0.4, wood on concrete 0.62, wood on brick 0.6): a crate is 0.45 still, 0.32 sliding. Clay (0.55/0.42) and plastic (0.35/0.25) have no table entry and are judged between those; bounce is judged by eye. *Not known:* the true bounce and friction of clay and plastic on Jerusalem stone.

Steps:

1. [ ] The solver with balls and boxes. *Done when* a ball on a slope arrives when the formula says, within 2%, a box tips at the right angle, and energy never grows.
2. [ ] Pots, fruit and chairs in the free roaming. Pots, a crate, a bucket, hanging jugs and laundry are made and placed (`Loose.roamingDressing`); Life and Things still have to take and draw them, and chairs are not made.
3. [x] Cloth: laundry and awnings, points on threads as in `Cape.swift` (`Loose.Cloth`, drawn in `CourseThings`).
4. [ ] The same on Nahlaot's course, then on the others. Placed on every course beside the way (`RoofFloor.dressing`). *Done when* all 36 recordings say "same", and a run costs less than 0.5 ms a picture more on Linux.
5. [ ] A sound for each material, louder with the speed of the hit.

## The round of details

After the physics. For each place that exists, one after the other, in the order the map has them:

1. [ ] Walk along its way in pictures, one every 40 m, beside photographs of the real street.
2. [ ] Write into the table above what is untrue and what is missing, with a source.
3. [ ] Mend the first ten lines, then go on to the next place.

To look for: names of streets and their tiles, wear and stains where rain runs down, cables, pipes, boilers and antennas, laundry, dust, posters, bins, plants that grow there and flower in that month, sounds of the hour. Photographs are only looked at. They do not go into the public repository, and are not traced.

## Weight

| | |
|---|---|
| Today | 177 MB: 173 of data, 3.5 of sound *(measured)* |
| A place | 14 to 26 MB packed *(measured)* |
| At the end | an estimate of 500 to 700 MB with all places and the market *(told to Idan, not measured)*. The earlier aim of 300 MB is given up |

- Pack the free roaming as the courses are: 35 MB become about 15 *(judgment)*.
- Points close by need 44 bytes, far ones could do with 24. To try before the fifth place more.
- *Suggested:* the app comes with Nahlaot, the free roaming and the map; every other place is downloaded when its pin is first touched, by Apple's own means for that. *Not known:* which of them fits iOS 18, macOS 15 and tvOS 26 alike. Read Apple's documentation first.

## What grows in January

| What | How it is drawn | Source |
|---|---|---|
| Geranium (Pelargonium) | green, leggy, a flower head here and there; leaves 5 to 8 cm | File:Ohel_Moshe_P2080033.JPG (8 February 2008), en.wikipedia Pelargonium |
| Bougainvillea | in flower, thinner than in summer, some canes bare | File:Jerusalem_-_Fleurs_%26_barbel%C3%A9s_-_Flowers_and_barbed_wire_-_Photo_image_picture_(12858900065).jpg (Jerusalem, 24 February 2014, full); File:Flowers_-_Israel_(9).jpg and _(10).jpg (25 February 2016, nearly bare); File:Boungainvillea_bush_in_Israel.jpg (14 December 2020). None is dated January |
| A climber over a gate of a court | iron frame, two feet on the wall and two in the yard; how the frame is built is a guess | File:Ohel_Moshe_P2080034.JPG (8 February 2008): a green climber on a pergola over a gate |
| Vine | bare canes, a few dry leaves | months of the community garden, Ministry of Agriculture: in January "רוב העצים הנשירים מסיימים החודש את נשירתם" https://www.gov.il/BlobFolder/reports/recommendationstakingcarecommunitygarden_monthsoftheyear/he/recommendationstakingcarecommunitygarden_monthsoftheyear.pdf ; File:PikiWiki_Israel_17078_Cities_in_Israel.jpg (2 December 2011) a dry climber over a gate |
| Lemon | green, with fruit | the same guide, January: "זוהי שעתם היפה של ההדרים" |
| Fig | bare | the same guide: fig, vine and pomegranate are pruned from December to February |
| Loquat | green, its last flowers | he.wikipedia, שסק: flowers from autumn on, for 80 to 100 days |
| Ivy | green, on a wall in the shade | File:Ohel_Moshe_P2080034.JPG; en.wikipedia Hedera helix |
| Prickly pear, pots of washed pebbles, a lime green bucket with strap leaves | as in the photographs | File:Ohel_Moshe_P2080030.JPG, _P2080034.JPG |
| Banana plant, geranium in a tub, weeds at the foot of a wall | as in the photograph | File:Jerusalem_Nahlaot_pergola_P1060264.JPG and the one beside it (summer) |

Sizes of the vessels: 18 litre tin 23.8 x 23.8 x 34.9 cm (ja.wikipedia 一斗缶, the Israeli one is not known); round tin and pail of 18 litres (pachmas.com/info/products/tin_plate/18.htm and 18plastic.htm); foam boxes 60 x 40 x 25 cm (tingstad.com); clay pots from 11 x 10 to 32 x 28 cm (rhsplants.co.uk). Chosen by us and not from a source: clay pots up to 39 cm wide, pots on doorsteps 1.32 to 1.36 times as high as wide, large basins 26 to 30 cm high, and the half blocks of 19 cm under small pots, all so that each is high enough to be a body. Not known: saucers, and which house grows what: that was chosen by dice.

Young date palm of the park: that one stands there is from Panoramax a89f9746; its size, its 36 leaves and its trunk are as palms are, not measured.
