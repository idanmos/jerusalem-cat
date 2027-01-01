# Nahlaot at cat height

Codex, 2 January 2027. Reference research and source review for the native game. Keep the active queue in [TASKS](../TASKS.md). No photographs, map extracts or new third-party assets entered the project in this review.

## Evidence and limits

* The [National Library of Israel catalogue for Tim Gidal’s Mazkeret Moshe photographs](https://www.nli.org.il/en/archives/nnl_archive_al997009628332005171/NLI) dates the neighborhood to 1883 and describes a ring of homes facing a shared court south of Agrippas. This supports inward-facing entrances and the transition from a tight passage to a shared space. The catalogue cannot establish which gates stand open today. The [Ben-Zvi collection’s courtyard cistern record](https://www.nli.org.il/he/archives/NNL_ARCHIVE_AL997009639578305171/NLI) documents a Jerusalem practice without locating the game’s well. Both records are historical references only.
* [Eden’s public space plans, “The Nachlaot Neighborhood”](https://jeden.co.il/en/projects_category/central-business-districts/page/2/) emphasize pedestrians, historic character and enclosed courts. Treat these as planning intentions. The Jerusalem Foundation describes [a small garden with benches in Mazkeret Moshe](https://jerusalemfoundation.org/old-project/dorothy-joseph-levine-garden-nachlaot/) and [a landscaped link with stone steps, walls, shade and seating](https://jerusalemfoundation.org/old-project/richard-walter-goldman-garden/). These examples support groups of seats near shade. They do not establish the identity or furnishings of Sharizli Park.
* In [Adiel lo’s Ohel Moshe Street photograph](https://commons.wikimedia.org/wiki/File:Alley_in_Nachlaot.JPG) (2008, CC BY-SA 3.0 option), the alley opens between two small trees. Pots and low masonry cluster at their feet. A grille encloses an upper floor, a projecting balcony casts shade, wires cross overhead, and a circular utility cover sits flush in the paving. Dark vent grilles break the low cream wall. This is a direct visual observation in a nearby lane. Its camera position, season and age limit any inference about today’s exact dimensions, colors or species. Use the photograph for comparison only.
* The streetlight reference in `ios/tools/lamps.py` includes [PikiWiki 123394](https://commons.wikimedia.org/wiki/File:123394_jerusalem_nachlaot_neighborhood_PikiWiki_Israel.jpg). The prior author inferred wall-mounted lamps. This review could not independently inspect that image. The generator supplies 21 candidate locations, a nominal height of 4.2 m and an arm reach of 1.02 m. These are design parameters. Lamp positions, spacing, spectrum and brightness remain unmeasured.

## What to inspect in the game

| Scene | Check at the normal follow camera |
|---|---|
| Einayim LaMishpat near the start, looking toward the rescue route | Keep the doorway, first paw tile and next landing readable through the canopy. Rotate under the balcony, check that each bracket joins the wall, then test the rail from both sides. The eye should see through open ironwork while the body respects the rail. Compare `court.py`, `balconies.py`, `steps.py` and the supports in `Nahlaot.json`. |
| Sharizli Park near (4, −35) and the benches | Check roots and pots against the sloped ground, dappled light through leaves and contact beneath bench feet. Walk lengthwise and across the seat. Look for a floating rim, paws intersecting wood or a head clipping the backrest. Keep a clear pedestrian passage beside each group of plants. Review `park.py`, `green.py` and `solids.py` together. |
| Approaching a doorway along a stone wall | Follow the mortar across a corner, inspect window reveals and the seam between floors. Preserve finish codes in the second UV channel. A second light bake there would corrupt material choices in `Surfaces.metal`. The assignments for houses 47, 48, 50, 51, 54 and 57 still need local confirmation. |
| Dusk and 21:30 near the lamp candidate at (−6.6, 7.5) | Track a passerby from light into shade. Ground and wall pools must stay attached to the street while the camera moves. Look for a bright band above the fixture, daylight on skin, blocked light passing through a wall or an abrupt change as the nearest lamp changes. Compare `Places/lamps.mesh` and `ground_lamps.png` with the same street generation. |
| Rooftop looking back down | Distinguish distant painted openings from reachable balconies. The first step down should be visible with manual aim and the kitten should finish the descent on a physical surface. Keep holy buildings outside the traversal route. |

A flush drain cover is one candidate for later dressing. A thin surface detail should share the pavement support and stay stable at grazing angles. A new elevated collider could make the cat hop on level ground. The photograph establishes the feature, while placement and dimensions need a local reference.

## Reproducing the review

Use a single simulator and a fresh scratch directory per hour. Set `SIM` to a test simulator identifier and `W` to a scratch directory outside the repository. These examples use the four-value cat poses from the project handoff. Review moving gameplay separately. The commands below specify checks and make no claim of a completed playtest.

```sh
python3 ios/tools/finishes.py --check
python3 ios/tools/lamps.py --check
for hour in 10.5 17.5 21.5
do
    SIM="$SIM" HOUR="$hour" NOHUD=1 zsh ios/tools/look.sh "$W/view-$hour" -4,-0.094,6,0 11.5,7.83,1.6,-0.6
done
```

Log the season, in-game time, pose, camera mode and asset revision with each observation. Sunset shifts with season. Adjust the middle sample to the observed twilight. Compare the same locations with and without the HUD before making a visibility judgment.

## Material provenance

The reviewed `finishes.py` builds the wall color and normal atlases from Poly Haven’s [Medieval Blocks 05](https://polyhaven.com/a/medieval_blocks_05), [White Sandstone Blocks 02](https://polyhaven.com/a/white_sandstone_blocks_02) and [Medieval Blocks 03](https://polyhaven.com/a/medieval_blocks_03). The publisher [licenses these texture assets under CC0](https://polyhaven.com/license). Their surface patterns serve as visual approximations. The sandstone product name gives no evidence about the geology of a specific house. Keep the atlas source names and generator together. The previous photo sample described in `finishes.py` is a visual estimate subject to photographer selection and location uncertainty.
