# Store pictures: the preparation

Sizes and the six scenes are in [native-plan.md](native-plan.md), "The store".
This page is the working checklist, so taking them is one sitting, not a hunt.

> **State on 1 January 2027.** The street and all menus are new, and only Nahlaot is played, so scenes of other places below are out until they are back in the game. `ios/tools/look.sh` takes pictures of any spot or screen in the simulator.

## Before the sitting

- [ ] Read Apple's own screenshot specifications page again (the sizes in the
      plan came from guides, Dec 31).
- [ ] The cat's name is decided (TASKS, "Open before the App Store"): it is on
      the map and in the album, so it is in the pictures.
- [ ] A save that shows the game well: several places open, kittens found,
      lanterns lit, the album with pages kept. Not a fresh save.
- [ ] Both languages ready on the device, and the hour held where a scene
      wants it (pause menu in the roaming: Stay in this hour).

## The six scenes, in order

| File scene | Where | What must read at a glance |
|---|---|---|
| `leap` | Nahlaot, upright | the cat mid-leap between roofs, pomegranates ahead |
| `cape` | over the Old City | the cape open, the domes below, nothing copied |
| `gazelle` | Gazelle Valley, where the way passes a meadow | a gazelle lifting its head, close, not across the lake |
| `roaming` | free roaming | somebody bending down to the cat |
| `evening` | Mahane Yehuda evening (11) | lamps lit, the market full, the cat in lamp light |
| `map` | the city map | pins and the true ways, the credit visible |

Upright on the iPhone (the first picture a player sees), wide on Mac and TV.
Hebrew and English sets. Real screenshots only: previewer renders are a
composition check and never go to the store.

## Naming and checking

Name every file `<device>-<he|en>-<scene>.png`, device one of
`iphone`, `ipad`, `mac`, `tv`, then:

```bash
python3 ios/tools/store.py <folder>
```

It refuses a wrong size, an alpha channel, a repeated scene, and a set
outside 1-10 pictures. It cannot tell a render from a screenshot; the
naming is the promise.

## Idan's alone

Signing, the paid account, the store listing and the upload.
