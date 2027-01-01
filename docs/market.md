# The Mahane Yehuda market, joined to Nahlaot

The plan and its order are in [free-roaming.md](free-roaming.md), "The Mahane Yehuda market". This is where the work on the branch `claude/market` stands (Jan 1), what was measured, and how the place is to be loaded in pieces. **Nothing of it is in the app.** The app's data on this branch is still Nahlaot alone.

## How it is made

`tools/export.js` without `ALONE` exports one rectangle of the real city, 208 by 338 m: the market, Agrippas Street and Nahlaot. Until now it gathered two places of the browser's game and joined them. That was wrong twice:

- the joining threw away Nahlaot's ground inside the market, and the market's own had been left out before: nothing was there, and what looked like a flat brown floor was the far hill below;
- the market of the browser's course is scenery for a run over roofs, with its streets on platforms: in the true height of the ground its awnings stood at a cat's knees.

Nahlaot's own map already holds every house of the market (44 of them, the same outlines), so there is **one export of one map** now. The lanes come by their real names from the course's map (`g/c0.json`). The painted ground map covers all of it: stone slabs in the lanes, asphalt on Agrippas. Its baked light is one picture of the whole rectangle (`FRAME` in `bake.cpp`, four points to a metre); `groundSurface` tells it from Nahlaot's square by its shape.

**Shops** (`shops` in `export.js`): each wall that looks on a lane of the market is a row of them, three metres each: a roller shutter in its box, a blank board, an awning, and then one of four: boards of fruit and vegetables with the crates under them (what a cat sees), open sacks of spice, a bar with a tiled counter and a table, or closed with empty crates before it. A bulb hangs in each open one and lights the street at night. No garden beds, weeds or trees in the lanes. No shop names and no shutter paintings: those belong to people.

Made by hand from what is known of the place, *not yet held against photographs side by side*: the share of each kind of shop, the widths, the colours.

## Sources

| What | From |
|---|---|
| More than 250 vendors; Etz Hayim Street covered, Mahane Yehuda Street open; lanes by the names of fruits; food shops 8:00 to 19:00, Friday 8:00 to about 15:00 with a bugle before Shabbat; over 20 bars; the shutters painted since January 2015 | [Wikipedia](https://en.wikipedia.org/wiki/Mahane_Yehuda_Market) |
| A glass roof was finished over the market | [Jerusalem Post](https://www.jpost.com/Breaking-News/Jerusalem-Municipality-finishes-glass-roof-for-Mahane-Yehuda-Market-328006) (headline only) |
| Agrippas Street is closed to cars on Thursday evenings and Fridays, with tables in the street | [Kipa, January 2025](https://www.kipa.co.il/%D7%9B%D7%93%D7%90%D7%99-%D7%9C%D7%93%D7%A2%D7%AA/1196967-0/) |

Not known: how the paving really looks (size and colour of the stones, drains). Drawn now with Nahlaot's slabs.

## Loading in pieces

Measured with `tools/pieces.py` on the exported place, in squares of 32 m. Nahlaot alone, as it is in the app, draws 405,000 triangles close by.

| Around the cat, at the heaviest point of the streets | Triangles | Open in memory | Meshes |
|---|---|---|---|
| everything, the whole place | 2,870,000 | 196 MB (60 MB packed) | |
| everything within 110 m | 2,095,000 | 138 MB | 791 |
| everything within 60 m | 1,591,000 | 98 MB | 340 |
| small things within 32 m, the rest within 110 m | 1,357,000 | 85 MB | 465 |
| small things within 24 m, the rest within 80 m | 1,212,000 | 75 MB | 307 |
| **small things within 16 m, the rest within 60 m** | **790,000** | **48 MB** | **220** |

The goods are what weighs: 956,000 of the triangles are fruit, crates and boxes. They are sorted here by material, so some walls of plain colour count as small.

**The plan** *(suggested)*:

1. Cut in `bake.cpp`: for a joined place the key of a mesh takes its square of 32 m and one of two layers, `big` (walls, ground, roofs, trees) or `small` (goods, crates, shelves, leaves of pots). The exporter says which by the function that made it, not by the material.
2. One packed file for each square and layer in `Data/Places/roaming/`, and a list with its box. Packed they are at most about 3 MB, read and unpacked off the main thread.
3. `World` keeps `big` within 60 m and `small` within 16 m of the cat, and lets go 15 m further out, so that nothing flickers at a border. Beyond that the town stands as the painted houses it already has.
4. One new mesh in a picture, never more: the main thread's part is `LowLevelMesh` and an entity. At a run of 6 m/s a square comes every 5 seconds, with about 15 meshes: there is time.
5. `Place` (heights, houses, solids, lamps) stays whole in memory: it is 1 to 2 MB.
6. At the start only what stands around the cat is waited for, so that opening is not slower than Nahlaot today.

*Done when* `seam` walks from Nahlaot to the market with the pieces on, no picture waits more than 4 ms for a piece, and the phone holds 60 at the heaviest corner. **First** the frame rate and memory of Nahlaot alone on Idan's phone: all limits above are guesses until then.

## Checked

- `seam` (`tools/linux/main.swift`): the cat walks from the middle of Nahlaot over Agrippas, along Etz Hayim, through Almond Lane and up Mahane Yehuda Street, 18 of 18 points in 79 seconds, never in a wall. The old way of the exporter went through a house; it follows the streets now.
- Nahlaot alone (`ALONE=1`) and course 2 come out of the exporter byte for byte as before, and the light of Nahlaot too. `solids.py` gives the same file for Nahlaot, in 4 seconds and not 14; the whole place takes about two minutes, where it did not finish before.
- Seen only in the Linux previewer, at a cat's height, by day and at 20:30. Not in Xcode, not on a phone.

## Missing, in order

1. [ ] The pieces, above.
2. [ ] The glass roof of Etz Hayim Street, with its steel.
3. [ ] Under the boards: they block the cat down to the ground now (`keep`), and a cat walks under a stall. They need a height from below.
4. [ ] Trades besides fruit and spice: fish on ice, bread, cheese, nuts, clothes.
5. [ ] The hours: shutters that go up at eight and down at seven, Friday at three, the bugle, tables of the bars in the evening. Shutter and goods have to be things of their own for it.
6. [ ] Sellers and buyers, on the lanes of `streets`.
7. [ ] Nearer to life: fruit has corners close up, the insides of the shops are bare boxes and too dark by day, and here and there a thin pale triangle hangs at an awning's arm.
8. [ ] Full light: the pictures were made with `QUICK=1` (24 rays instead of 128).
