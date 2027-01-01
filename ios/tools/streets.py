#!/usr/bin/env python3
"""Paints ios/Data/ground_map.png, which says what the ground of the roaming is made of, from the first map in g/gr1.webp:
the lanes that are asphalt in the real Nahlaot, and the floor and the beds of Sharizli Park. Run it after pack.py, which writes the bare map.
    python3 ios/tools/streets.py            paint
    python3 ios/tools/streets.py --check    only look whether the map says what it should
Red is asphalt, and (255, 60, 0) a long patch in it, over a pipe. Blue is a lane or a pavement of slabs, (0, 90, 255) a lane of stones laid by hand.
Green is soil, green with blue the paving of the park, and (0, 40, 120) a court of small stones.
Lanes and park: OpenStreetMap contributors. Which lanes are asphalt: https://commons.wikimedia.org/wiki/File:Jerusalem_Nahlaot_pergola_P1060263.JPG
and https://commons.wikimedia.org/wiki/File:PikiWiki_Israel_13159_Mazkeret_Moshe_Jerusalem.jpg. There the iron cover, 60 cm, goes a little more
than five times into the width of the lane, so a lane is 3.4 m here. The beds follow the park as tools/park.py builds it."""
import os, sys
import numpy as np
from PIL import Image, ImageDraw

here = os.path.dirname(os.path.abspath(__file__))
source, target = here + '/../../g/gr1.webp', here + '/../Data/ground_map.png'
WEST, NORTH, WIDE = -240, -308, 561                         # metres: the same numbers as onMap in Surfaces.metal
LANE, FINE = 3.4, 8
ASPHALT, PATCH, FLAGS, SOIL, PAVERS = (255, 0, 0), (255, 60, 0), (0, 90, 255), (0, 230, 0), (0, 230, 255)
ARYEH = [[(54.0, 8.2), (22.7, 11.5), (12.7, 12.5), (-3.8, 14.7), (-26.4, 18.5)], [(-32.4, 19.3), (-52.3, 20.9)]]  # it stops at the roads with cars
LANES = {'Einayim LaMishpat': [(-1.65, -87.9), (-2.3, -71.7), (-3.77, 13.0)], 'Shirizli': [(19.46, -85.7), (22.65, 9.8)], 'the path to Tavor': [(12.78, 14.2), (13.9, 38.1)]}
# metres to the right of the middle of a lane, from and to. Where the long patches really are is not known: only that such lanes have them
PATCHES = [([(-2.51, -60), (-3.77, 13.0)], 0.6, 1.8), ([(19.46, -85.7), (21.65, -20)], -1.8, -0.7), ([(12.78, 14.2), (13.9, 38.1)], -1.8, -0.5),
           ([(57, 32.8), (26.2, 36.9), (2.4, 39.7), (-26, 41)], -1.3, -0.2), ([(-29.3, 17), (-26.9, -15.5), (-25.2, -28.1)], 0.3, 1.3)]
PARK = [(0.11, -25.4), (17.92, -25.2), (16.87, -66.5), (-0.97, -66.5)]   # the faces of its walls, as tools/park.py builds them
BEDS = [(0.4, -36.8, 9.3, -26.1), (15.5, -58.6, 17.2, -38.0), (-0.5, -58.6, 0.9, -38.2), (4.6, -60.1, 12.2, -59.0), (5.4, -64.4, 11.4, -61.4)]


def paint(im):
    dots = im.width / WIDE

    def lay(colour, *shapes):                                # drawn eight times finer, so that an edge falls between two dots, and all at once, so that no seam shows
        xs, zs = zip(*[q for shape in shapes for q in shape])
        x0, z0 = int((min(xs) - WEST) * dots) - 2, int((min(zs) - NORTH) * dots) - 2
        x1, z1 = int((max(xs) - WEST) * dots) + 3, int((max(zs) - NORTH) * dots) + 3
        big = Image.new('L', ((x1 - x0) * FINE, (z1 - z0) * FINE))
        for shape in shapes: ImageDraw.Draw(big).polygon([(((x - WEST) * dots - x0) * FINE, ((z - NORTH) * dots - z0) * FINE) for x, z in shape], fill=255)
        im.paste(colour, (x0, z0), big.resize((x1 - x0, z1 - z0), Image.BOX))
    box = lambda a, b, c, d: [(a, b), (c, b), (c, d), (a, d)]

    def along(way, left, right, colour):
        sides = []
        for k, (x, z) in enumerate(way):                     # across the way at every point, half way between the two pieces that meet there
            (ax, az), (bx, bz) = way[max(k - 1, 0)], way[min(k + 1, len(way) - 1)]
            long = np.hypot(bx - ax, bz - az); sx, sz = -(bz - az) / long, (bx - ax) / long
            sides.append([(x + sx * left, z + sz * left), (x + sx * right, z + sz * right)])
        lay(colour, *[[a[0], b[0], b[1], a[1]] for a, b in zip(sides, sides[1:])])
    lay(PAVERS, PARK)
    lay(SOIL, *[box(*bed) for bed in BEDS])
    lay(ASPHALT, [(-3.1, -25.4), PARK[0], PARK[3], (-2.4, -66.5)], [PARK[1], (21.4, -25.2), (20.1, -66.5), PARK[2]])   # both lanes go right up to the walls of the park: pictures 13159 and 13160
    for way in ARYEH: along(way, -LANE / 2, LANE / 2, FLAGS)
    for way in LANES.values(): along(way, -LANE / 2, LANE / 2, ASPHALT)
    for way, left, right in PATCHES: along(way, left, right, PATCH)
    return im


def check(im):
    """Reads the map as the shader does. It cannot prove that a real lane is asphalt, nor how wide it is: that rests on the photographs."""
    a, dots, wrong = np.asarray(im).astype(int), im.width / WIDE, []

    def kind(x, z):
        r, g, b = a[int((z - NORTH) * dots), int((x - WEST) * dots)]
        return 'asphalt' if r > 127 else 'pavers' if g > 153 and b > 183 else 'soil' if g > 153 else 'court' if b < 184 else 'flags' if g > 63 else 'slabs'

    def want(what, x, z, name):
        if kind(x, z) != what: wrong.append(f'{name}: {kind(x, z)} at {x:.1f}, {z:.1f}, not {what}')
    for name, way in LANES.items():
        for (ax, az), (bx, bz) in zip(way, way[1:]):
            for t in np.linspace(0.02, 0.98, 25): want('asphalt', ax + (bx - ax) * t, az + (bz - az) * t, name)
    for x, z in [(45, 9.1), (18, 12), (5, 13.5), (-15, 16.7), (-40, 19.9)]: want('flags', x, z, 'Rabbi Aryeh')
    for x, z in [(45, 34.4), (10, 38.6), (-15, 40.4), (-28, 5), (-26, -20), (58, 20)]: want('asphalt', x, z, 'a road with cars')
    for x, z in [(-15, 36.4), (8, -88)]: want('slabs', x, z, 'a pavement')
    for bed in BEDS: want('soil', (bed[0] + bed[2]) / 2, (bed[1] + bed[3]) / 2, 'a bed of the park')
    for x, z in [(12, -30), (3, -65), (13.5, -60.7)]: want('pavers', x, z, 'the park')
    for t in np.linspace(0.01, 0.99, 60):                    # right outside of its walls
        for (ax, az), (bx, bz), out in ((PARK[0], PARK[3], -0.3), (PARK[1], PARK[2], 0.3)): want('asphalt', ax + (bx - ax) * t + out, az + (bz - az) * t, 'the wall of the park')
    for x, z in [(-7.5, 6), (10, -20), (0.5, -10)]: want('court', x, z, 'a court')
    return wrong


if __name__ == '__main__':
    if '--check' not in sys.argv: paint(Image.open(source).convert('RGB')).save(target)
    wrong = check(Image.open(target).convert('RGB'))
    print('\n'.join(wrong) or 'the ground map says what it should')
    sys.exit(bool(wrong))
