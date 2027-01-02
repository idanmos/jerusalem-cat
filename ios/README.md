# The app

> **Start every session with [CONTINUE.md](../docs/CONTINUE.md)** for current scope, evidence, owners, history and the exact stopping point. [TASKS.md](../TASKS.md) is the only live queue.

Swift and RealityKit, no browser and no outside libraries. Exploration begins in a Nahlaot doorway and continues through Agrippas to Mahane Yehuda. The map also offers 12 offline races. Read [the current design](../docs/ROAMING.md). What is done and what is next: [TASKS.md](../TASKS.md).

## Run it

Use Xcode with Swift 6 and the Metal toolchain. Tested with Xcode 27.3. iOS 18 or later: the virtual camera, `LowLevelMesh` and per-entity shadows need it.

```sh
git clone -b claude/native-ios-game https://github.com/idanmos/jerusalem-cat.git jerusalem-cat-ios
open jerusalem-cat-ios/ios/JerusalemCat.xcodeproj
```

1. Write your team once in `ios/Team.xcconfig` (git leaves it alone): `DEVELOPMENT_TEAM = <your team ID>`. Don't pick it under Signing & Capabilities: that writes it into the project file, and the next pull stops on it. The bundle identifier is `com.idanmoshe.jerusalemcat`.
2. Pick the iPhone, My Mac or an Apple TV, and run. The scheme is already on Release: in Debug the numbers mean nothing. The simulator shows that everything opens, but its speed, heat and haptics say nothing about a phone.

The newest state is the owner's own folder: it is ahead of the server until they allow a push. From the command line:

| Platform | Build |
|---|---|
| iPhone, iPad | `xcodebuild -project ios/JerusalemCat.xcodeproj -scheme JerusalemCat -destination 'generic/platform=iOS Simulator' build` |
| Mac | `xcodebuild -project ios/JerusalemCat.xcodeproj -scheme JerusalemCat -destination 'platform=macOS' CODE_SIGNING_ALLOWED=NO build` |
| Apple TV | `xcodebuild -project ios/JerusalemCat.xcodeproj -scheme JerusalemCat -destination 'generic/platform=tvOS Simulator' build` |

## Play it

- **Stick:** the right thumb leads, the arrow on the left jumps. Near a wall in the free roaming, towards the wall, it is a climb.
- **Swipes:** the cat runs by itself. A stroke to a side, up to jump, down to slow or to dive.
- **Tilt:** leaning the phone leads and a touch jumps. The middle is how the phone is held when it starts.
- **Keyboard:** arrows or WASD lead, Space jumps, E or M is the button above the jump, Escape pauses. In menus and on the map: arrows, Space or Return, Escape.
- **Mac:** the keys above. Dragging with the mouse turns the view in the free roaming, and the wheel zooms the map. Control Command F is full screen.
- **Apple TV:** strokes on the remote to the sides, a press jumps, held in the air it glides, Back pauses, Play is the button that meows. On the map strokes go from place to place, a press goes in, and Back leaves the game.
- **Controller** (never tried with a real one): the left stick or the cross leads, the right stick turns the view, A or B jumps, X is the button above the jump, Menu pauses. In menus A chooses and B goes back.
- With either in hand, tilt gives way to the stick. A touch of the screen brings the touch controls back.
- **Holding the jump in the air** is a glide, and the cape opens.
- **Free roaming:** dragging elsewhere turns the view. The button above the jump is a meow, or, beside a rug, a pot or a cushion, a scratch, a push or a nap. Three lost kittens can be found by ear.

**Speed line** at the top: a touch copies the average, the slowest hundredth, stalls, loading, memory and heat. A long touch opens the strength of the light.

## Pictures of any spot, in the simulator

`SIM=<simulator id> zsh ios/tools/look.sh <out folder> x,y,z,yaw ...` builds the app, takes them and lays them side by side. By hand:

A simulator build reads these from the environment (`Machine.asked`), any other build ignores them. Put `SIMCTL_CHILD_` before each name with `xcrun simctl launch`.

| Name | What it does |
|---|---|
| `CATPOS=x,y,z,yaw;x,y,z,yaw` | Puts the cat there, three seconds a spot, and prints `TOUR n` at each. Yaw 0 looks along -z, -1.5708 along +x. Six numbers, `x,y,z,yaw,pitch,field`, are a camera without a cat |
| `CATDAY=180` | The day of the year: clothes, light and sky follow it |
| `CATSHARP=0.85` | How many of its dots a picture is drawn with, along each side |
| `CATHOUR=16.5` | The hour of the day |
| `CATSCREEN=opening` | Opens that screen: `opening`, `playing`, `paused`, `home`, `map`, `album`, `settings`, or `look` for every part of the menus on one page |
| `CATKEYS=down,down,jump` | Presses these on a controller, one after the other, three seconds after the screen is open: `left`, `right`, `up`, `down`, `jump`, `second`, `act`, `pause`, `view`. `up*12` holds it for twelve seconds |
| `NOHUD=1` | Hides the buttons |

## How it is laid out

The 12 courses ship offline. Retired.xcconfig excludes only the old Loading artwork. See [testing](../docs/TESTING.md).

| Folder | What | Files |
|---|---|---|
| `JerusalemCat/Core`, `Gameplay`, `World` | The rules and the maths. Plain Swift without anything of Apple's, so the tests play them without the app | The cat: `Walker`, `Place`, `CatPose`, `Cape`, `FollowCamera`, `Antics`. Who lives there: `Life`, `Person`, `Lanes`, `OtherCat`, `Birds`. What to do: `Courtyard`, `CourtyardLedges`, `Guide`. What moves when touched: `Loose`, `RoofFloor`. Hands: `Hands`, `Stick`, `Thumbs`, `Device`. Retired courses: `Course`, `Rail`, `Runner`, `Pilot`, `Score`, `CourseCamera`, `Troop` |
| `JerusalemCat/Rendering` | What is seen | `World` (opens a place, materials), `CatBody` and `CatFur`, `Things`, `LedgeModels`, `PeopleBodies`, `Shapes`, `Sky`, `Look` |
| `JerusalemCat/DesignSystem`, `Features` | The parts of the menus (`Street`: plates, breaker, shutter), and a folder for each screen | |
| `JerusalemCat/App`, `Services` | The app and the hands | `Game` ties it together, `Roaming` is the play, `GameView` the screen, `Machine` all that differs between an iPhone, an iPad, a Mac and an Apple TV. `Save`, `Feel` (sound and haptics), `Pace` (what it really did on a phone) |
| `Surfaces.metal`, `Fur.metal` | The materials; the skin that moves and the fur that grows on it | |
| `Data`, `Sound` | Made by `tools`, never by hand | |

- **Units.** Free roaming: metres, a cat as large as life, 0 in the courtyard. Courses: the browser's own numbers, with a cat 3.3 times as large. City map: one unit is 100 m, heights half as much again. x is east, z is south.
- **The sun's direction**: the baked afternoon's is written in `Look.swift`, `Surfaces.metal`, `tools/export.js` and `tools/sky.py`. In the free roaming the sun moves by the hour and the season (`Look.swift`); the shaders are told its bearing and height packed into the look's fourth number, and the previewer draws an hour with `HOUR=<solar time> DAYOFYEAR=<day>`.
- **One place in memory at a time.** `World.open` lets go of the last one first.
- **A pin opens by itself** once `Data/Places/<number>.mesh` exists (`World.Site.ready`).
- **Lanterns** of the roaming are `lamps` in Nahlaot.json. `bake.cpp` keeps their light beside the day's: in uv1.y of a point and in the blue of `ground_light.png`. The shader turns it up at dusk (`lanternLit`).
- **Slabs** in Nahlaot.json are garden beds and planters: one exact low box each (`Place.Slab`), not many round solids.
- **A point** is 44 bytes and goes to the GPU as it is in the file. `World.layout` and `Out` in `tools/bake.cpp` have to agree.
- **When something is missing**, a picture, a sound, the sky, the game goes on without it. It is listed in `problems`: a red strip, the console (`JerusalemCat:`) and the copied numbers. Only Metal, or the shapes and rules of the place itself, stop it.
- **Texts.** English in the code, Hebrew in `Localizable.xcstrings`. A new text goes into both; `tools/texts.py` finds what is missing. The layout follows the language, so what belongs under a thumb is placed by `layoutDirection`, never by leading and trailing alone.
- **Wide and upright.** Every camera takes `aspect` and eases to it. Screens ask `Room` (`low`, `wide`, `big`).

## Test it on a Mac

```sh
zsh ios/tools/scenarios.sh /tmp/rules                 # every scenario and sixteen random players, about six minutes
zsh ios/tools/scenarios.sh /tmp/rules kitten objects  # only these
python3 ios/tools/native-regressions.py               # the static checks
sh ios/tools/verify-native.sh                         # everything, with the old recordings and a build for the iPhone
```

What each scenario holds is written at its top in `tools/linux/`. What passes today: [CONTINUE](../docs/CONTINUE.md#what-passes-and-what-does-not).

## Test it without Xcode

On Linux with Swift, from the root of the repository. This tests rules, movement and cameras; the app itself is only type-checked, against stand-ins written by hand from Apple's documentation (`tools/linux/stubs`), so Xcode can still find errors.

```sh
sh ios/tools/linux/check.sh /tmp/check       # types, the whole app for each kind of device (or only: ios, mac, tv), and that every text is in both languages
sh ios/tools/linux/run.sh /tmp/play          # builds the test player
P=/tmp/play/play; R=ios/tools/linux/runs
$P ios/Data/Courses run $R/*.json            # rules, against recordings of the browser: "same" on every line. And the save
$P ios/Data/Courses view $R/1-stick.json /tmp/view 3 14 26 [lying]   # a run as it is drawn: leaps, nan, poses for the previewer. "lying": a wide picture
$P ios/Data/Courses thumb $R/1-stick.json    # how fast the body turns and the picture rises
$P ios/Data/City.json map /tmp/view [lying]  # fingers on the map
$P ios/Data/Nahlaot.json keys                # a finger, a keyboard and a controller together
$P ios/Data/Courses birds                    # the white dove
python3 ios/tools/pigeons.py                                          # the pigeons of the roofs
$P ios/Data/Courses lesson <recordings>     # the introduction, over whole runs
$P ios/Data/Nahlaot.json lean                # tilt steering while the phone is turned
$P ios/Data/Nahlaot.json 60 1                # free roaming: a random player, 60 seconds
$P ios/Data/Nahlaot.json roofs               # climbing every wall. Also: paws, life 60, shot, jump, meet
$P ios/Data/Nahlaot.json balconies           # under, onto, along and off every floor that hangs on a house. AT=x,z prints the jump over its rail
sh ios/tools/linux/preview.sh /tmp/pv 1      # builds the previewer for course 1 (or city, or nothing for the free roaming)
PLACE=1 /tmp/pv/preview /tmp/pv/data /tmp/pv/raw /tmp/view/run0.pose out.ppm 500 1080 4 66   # draws a pose: width, height, rays, field of view
node ios/tools/record.js                     # new recordings, after sim.js, pilot.js or trains.js changed on main
```

The previewer compiles the real shaders as C++ and draws with the same light. It shows shapes, colours and framing, not speed, and not how RealityKit itself behaves.

## Making the data

For any browser-dependent command below, create a disposable export copy first. See [the exporter guide](../legacy/web/README.md). Run the old commands there, then bring back only reviewed output assets.

```sh
work=$(sh ios/tools/prepare-export.sh) && cd "$work"
```

The street of Nahlaot needs none of that: `PY=<python> zsh ios/tools/street.sh <work folder>` makes it again from `tools/street/start.*`, every tool below in its right order.

Inside that copy:

```sh
npm install --no-save playwright && npx playwright install chromium   # once; or the bench without a browser: NODE_PATH=tools/bench:node_modules
python3 -m http.server 8123 &                                         # the browser game, for the exporters
node ios/tools/course.js ios/Data/Courses                             # the rules of every course
python3 ios/tools/loose.py                                          # what rolls, tips and hangs -> Data/Places/loose.things
python3 ios/tools/mend.py ios/Data                                  # repairs of roaming.mesh, --check only looks. The order on that mesh: mend, cut, then what is added
python3 ios/tools/cut.py ios/Data/Places/roaming.mesh ios/Data/Nahlaot.json   # takes out two old models of the web game
python3 ios/tools/dress.py <in.mesh> ios/Data <out.mesh>               # shutters, bars, pipes, cables, letter boxes, signs and numbers on the walls. --signs draws Places/roaming.jpg
                                                                      # the balconies are the rows of PLACES in balconies.py, which dress.py and green.py read (shapes.py: boxes, pipes). Nothing is written if one is in the way
python3 ios/tools/park.py ios/Data                                  # Sharizli Park
python3 ios/tools/court.py ios/Data/Places/roaming.mesh ios/Data/Nahlaot.json   # garden walls, gates, the tree in its ring. --check only looks
python3 ios/tools/cars.py ios/Data/Places/roaming.mesh ios/Data/Nahlaot.json    # parked cars, scooters, a bicycle. --check only looks
python3 ios/tools/green.py ios/Data/Places/roaming.mesh ios/Data/Nahlaot.json   # pots, climbers, trees of the courts. --check only looks
python3 ios/tools/roofs.py ios/Data/Places/roaming.mesh ios/Data/Nahlaot.json   # white sheets, pipes, vents, aerials, a shed and a table on the flat roofs, heaters on the houses further off. --check only looks
python3 ios/tools/solids.py --mesh ios/Data/Places/roaming.mesh ios/Data        # what stops a cat and what carries it, from the drawn street -> Nahlaot.json. 80 seconds
python3 ios/tools/panes.py                                          # one number for each window, last of all. --check only looks
python3 ios/tools/steps.py                                          # the steps of the climb -> Data/Places/steps.things. Again when CourtyardLedges.swift or roaming.mesh changes
python3 ios/tools/finishes.py                                       # what every house is made of: stone of four kinds, plaster or cement, one number in its walls. After steps.py, before lamps.py. --check only looks
python3 ios/tools/cells.py ios/Data/Places/roaming.mesh                 # the very last: cuts the street into pieces that the eye can leave out. With 0 it joins them again: do that before any tool above runs on a finished street
python3 ios/tools/lamps.py                                          # hangs the street lamps (Places/lamps.mesh) and works out what every lamp lights after dark (ground_lamps.png). After any change of the street. --check only looks
python3 ios/tools/mast.py                                           # the head and the mast of the Clal Center (Places/mast.mesh). --check only looks
sh ios/tools/pace.sh <device> <bundle id>                               # what a phone really did: ten seconds of play to a line, fetched over the cable. For this Mac only, never into the repository
python3 ios/tools/check-models.py                                   # holds both packs to what was measured and to the rules
python3 ios/tools/trees.py /tmp/trees.json                            # olive, carob, pine and cypress, and their leaves (Data/leaves.png). export.js makes them by itself; TREES=<file> uses ready ones
node ios/tools/export.js /tmp/raw5 5 && python3 ios/tools/pack.py /tmp/raw5 ios/Data 5   # what is seen of course 5: light, shapes, pictures
node ios/tools/walks.js ios/Data/Courses                              # the ways on foot beside every course, for the people on them
node ios/tools/export.js /tmp/raw && python3 ios/tools/pack.py /tmp/raw ios/Data         # free roaming. QUICK=1 rough light, ONLY=life
python3 ios/tools/city.py /tmp/city ios/Data                          # the city map
node ios/tools/cat.mjs                                                # the cat's body
node ios/tools/birds.mjs                                              # the white dove
python3 ios/tools/pigeons.py                                          # the pigeons of the roofs
python3 ios/tools/gazelles.py                                         # the mountain gazelle: male, female and young
python3 ios/tools/beasts.py                                           # elephant, giraffe, zebra, rhino and flamingo of the zoo
python3 ios/tools/waterbirds.py                                     # ferruginous ducks and coots of the lakes
HUMAN=<folder> python3 ios/tools/people.py                            # eight people of Nahlaot; tools/human.py says where the human base comes from
python3 ios/tools/check-people.py                                      # holds the eight, in summer and winter clothes, to the limbs, the lids and the ground (needs numpy)
python3 ios/tools/picture.py /tmp/pv7 out.jpg 1600 600                # the flying cat of the README, in any size, wide or upright
python3 ios/tools/sky.py ios/Data && python3 ios/tools/sounds.py ios/Sound
```

Needs numpy, Pillow, scipy, scikit-image, fast-simplification and a C++ compiler. None of them is in the app. A course takes a minute or two.

| Place | Length | Packed | Notes |
|---|---|---|---|
| 1 Nahlaot | 658 m | 20 MB | 62 MB open. Its line and order are the app's own: `tools/winding.js` |
| 7 Old City | 889 m | 33 MB | 105 MB open. Its own line, `tools/winding.js` |
| 5 Yemin Moshe | 764 m | 31 MB | 88 MB open. Its own line, `tools/winding.js` |
| 2 Ramparts Walk | 814 m | 35 MB | 102 MB open, a third of it trees |
| 3 Gazelle Valley | 905 m | 29 MB | 82 MB open |
| 9 Sacher Park | 817 m | 39 MB | 105 MB open; people on its paths |
| 6 Ein Karem | 804 m | 39 MB | 105 MB open |
| 8 Mount Scopus | 752 m | 50 MB | 133 MB open, over half of it trees: the heaviest, lighten it first; people on its paths |
| 4 Jaffa Street | 890 m | 21 MB | 67 MB open; seven trains of the light rail, people beside the rails |
| 0 Mahane Yehuda | 658 m | 19 MB | 63 MB open; one train |
| 10 Biblical Zoo | 916 m | 47 MB | 127 MB open; 43 animals in their yards, visitors on the paths |
| 11 Evening in Mahane Yehuda | 658 m | 20 MB | 64 MB open; its light comes from 140 lamps, not from the sun |
| Free roaming | 92 m across | 13 MB | 40 MB open |
| City map | the whole city | 8 MB | |

Map: © OpenStreetMap contributors (ODbL), Overture Maps Foundation. All credits: [credits.txt](../credits.txt).
Human bodies: MakeHuman's base mesh, shapes and rig (MakeHuman team, MPFB2 assets), CC0 1.0. Only the finished people are here, not the base.
