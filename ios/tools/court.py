"""Closes the courts of the free roaming as those of Nahlaot are closed, walls up the door behind the first steps of the
climb, and gives the tree in the yard its earth.

    python3 ios/tools/court.py <Places/roaming.mesh> <Nahlaot.json> [--check]       (needs what loose.py needs)

It runs after mend.py, cut.py, dress.py and park.py, and before cars.py and solids.py --mesh, which measures all of it: only
the mesh, the shade on the ground and the list of doors change here. A second run changes nothing, to the byte. It stops if a
wall does not end 3 cm deep in what holds it, if a pillar is no stair but a jump over its walls, or if there is too much of it.
--check changes nothing and fails if these walls are not in the files as this makes them; it holds after cars.py and solids.py
too. It cannot tell whether a wall looks right, nor whether a cat walks on it: for that there are pictures, and the scenario
`courts` of the rules.

Where a wall stands is chosen, not surveyed: along the edge of a real lane (OpenStreetMap), where our houses leave more
room than its 3 to 4 metres. How it is made, from photographs on Wikimedia Commons, sizes judged by eye:
  the arch filled with smaller stones    File:123389_jerusalem_nachlaot_neighborhood_PikiWiki_Israel.jpg
  the ring round a tree, a low wall with a railing    File:123413_jerusalem_nachlaot_neighborhood_PikiWiki_Israel.jpg
  rough courses under a flat coping      File:Jerusalem_Nahlaot_blue_door_P1060250.JPG
  a gate with sheet below, bars above    File:Jerusalem_Nahlaot_cats_P1060261.JPG
  gate leaves that stand wide open       File:PikiWiki_Israel_49119_Religion_in_Israel.jpg
"""
import json, os, sys
import numpy as np
from PIL import Image
from scipy import ndimage
import mend
from mend import POINT, Mesh, Place, far, joined
from workshop import HERE, UP, Part, Thing, block, grid, join, mix, noise, pipe, soft, turn, unit, worn

mend.TRACE = mend.TRACE.replace('thread::hardware_concurrency()', '4u')          # the machine has other work to do
LIMIT = 60000
THICK, CAP, OVER = .26, .07, .04                                                 # a wall between its joints; its coping, and how far that stands out
STONE, PALE, MORTAR = np.array([.80, .77, .70]), np.array([.93, .88, .76]), np.array([.30, .26, .19])
def paint(h): v = np.array([h >> 16, h >> 8 & 255, h & 255]) / 255; return np.where(v < .04045, v / 12.92, ((v + .055) / 1.055) ** 2.4)
SEA, GREEN, BLUE, BLACK, RUST = paint(0x4F9A98), paint(0x35523F), paint(0x3F6C96), paint(0x2B2C2B), np.array([.21, .085, .035])
# whole stones of Data/ashlar.jpg, clear of their joints: left, top, right, bottom
PICTURE = np.array([(.036, .028, .218, .150), (.242, .028, .398, .150), (.425, .028, .628, .150), (.652, .028, .835, .150), (.012, .178, .282, .305), (.308, .178, .750, .305), (.780, .178, .962, .305),
                    (.148, .335, .303, .458), (.328, .335, .483, .458), (.682, .335, .902, .458), (.140, .487, .336, .615), (.442, .487, .610, .615), (.635, .487, .885, .615),
                    (.131, .757, .330, .845), (.424, .757, .794, .845), (.182, .874, .485, .985), (.510, .874, .709, .985), (.733, .874, .882, .985)])


# ---- One stone, seen from the front: a convex outline (x, y) at the depth z of its joints, its edges worn round, its face uneven
def cushion(q, z, deep, margin, dice, back=0.):
    q = np.asarray(q, float); q = q if np.sum(q[:, 0] * np.roll(q[:, 1], -1) - np.roll(q[:, 0], -1) * q[:, 1]) > 0 else q[::-1]; n = len(q); on = np.roll(np.arange(n), -1)
    way = unit(q[on] - q); side = np.stack([way[:, 1], -way[:, 0]], 1); out = np.roll(side, 1, 0) + side; out /= np.maximum(1 + (np.roll(side, 1, 0) * side).sum(1), .35)[:, None]
    inner = q - out * np.minimum(margin, .3 * np.ptp(q, 0).min()); mid = inner.mean(0) + dice.uniform(-.15, .15, 2) * np.ptp(inner, 0); at = lambda p, d: np.append(p, z + d)
    a, b, c = [at(p, 0) for p in q], [at(p, deep * d) for p, d in zip(inner, dice.uniform(.55, 1., n))], at(mid, deep * dice.uniform(.9, 1.2))
    na, nb, nc = [np.append(o * .9, 1) for o in out], [np.append(o * .22 + dice.uniform(-.10, .10, 2), 1) for o in out], np.append(dice.uniform(-.12, .12, 2), 1); P, N, E = [], [], []
    for i, j in zip(range(n), on):
        P += [(a[i], a[j], b[j]), (a[i], b[j], b[i]), (c, b[i], b[j])]; N += [(na[i], na[j], nb[j]), (na[i], nb[j], nb[i]), (nc, nb[i], nb[j])]; E += [(1, 1, 0), (1, 0, 0), (0, 0, 0)]
        if back: s, h = np.append(side[i], 0), [0, 0, back]; P += [(a[i], a[j], a[j] - h), (a[i], a[j] - h, a[i] - h)]; N += [(s, s, s)] * 2; E += [(1, 1, 1)] * 2
    return Part(P, N, E)


def tint(color, dice, foot=None, dark=.5):
    """A stone's own shade; dirt in its joints, and mud from the street up to the knee."""
    c = np.asarray(color) * dice.uniform(.84, 1.12) * (1 + dice.uniform(-1, 1) * np.array([.05, .01, -.07]))
    def look(p, n, e, sky):
        r = c * (.86 + .28 * noise(p * 9, 3))[..., None]; r = mix(r, np.array([.50, .43, .33]) * c, .6 * soft(.58, .82, noise(p * [3, 1.2, 3], 5)))
        if foot is not None: r = r * mix(np.array([.66, .59, .50]), np.ones(3), soft(-.05, .42, p[..., 1] - foot + .25 * noise(p * 4, 7) - .12))
        return mix(r, r * dark, e)
    return look


class Yard:
    """What is made here, all of it in the place's own measures."""
    def __init__(s, place): s.t, s.place = Thing('court'), place
    def ground(s, x, z): return float(s.place.ground(np.array([x, z], float)))
    def stone(s, part, color, dice, at=(0, 0, 0), m=None):                       # each stone gets one of the picture's
        size = np.ptp(part.p.reshape(-1, 3), 0); room = PICTURE[:, 2:] - PICTURE[:, :2]; fits = np.flatnonzero((room >= np.array([max(size[0], size[2]), size[1]]) / 3).all(1)); k = dice.choice(fits if len(fits) else np.argsort(-room.prod(1))[:5])
        s.t.add('ashlar', part, color, about=PICTURE[k], at=at, m=m if m is not None else np.eye(3))
    def smooth(s, part, color, at=(0, 0, 0), m=None): s.t.add('plaster', part, color, scale=.5, at=at, m=m if m is not None else np.eye(3))
    def iron(s, part, color, seed, at=(0, 0, 0), m=None): s.t.add('plain', part, worn(color, grain=.14, size=9, edge=RUST, edges_=.7, seed=seed), at=at, m=m if m is not None else np.eye(3))


def frame(a, b):  # x from a to b on the map, y up, z to the right hand of who walks from a to b
    a, b = np.asarray(a, float), np.asarray(b, float); long = np.linalg.norm(b - a); e = (b - a) / long; return long, np.array([a[0], 0, a[1]]), np.stack([[e[0], 0, e[1]], UP, [-e[1], 0, e[0]]], 1)


def loft(rings, e=None):
    """One closed skin along some outlines of equally many points. e: for each outline, how worn it is."""
    rings = np.asarray(rings, float); S, R = rings.shape[:2]; ax = rings[-1].mean(0) - rings[0].mean(0); mid = rings[0].mean(0); e = np.zeros(S) if e is None else np.asarray(e, float); parts = []
    for j in range(R):
        a, b = rings[:, j], rings[:, (j + 1) % R]; n = unit(np.cross(ax, b[0] - a[0])); n = n if n @ (a[0] + b[0] - 2 * mid) > 0 else -n; parts.append(grid(np.stack([a, b]), n, np.stack([e, e])))
    for ring, n in ((rings[0], -ax), (rings[-1], ax)): parts.append(Part([(ring[0], ring[k], ring[k + 1]) for k in range(1, R - 1)], np.tile(unit(n), (R - 2, 3, 1))))
    return join(parts)


def coping(long, wide, dice, thick=CAP):
    """Slabs on a wall. One skin, its joints are grooves of half a centimetre, so that a cat has one top to walk on."""
    n = max(1, round(long / .60)); cut = np.linspace(0, long, n + 1); cut[1:-1] += dice.uniform(-.09, .09, n - 1); c, w = .009, wide / 2
    ring = np.array([(-w, -thick), (-w, -c), (-w + c, 0), (w - c, 0), (w, -c), (w, -thick)]); shut = ring * [1 - .012 / wide, 1] - [0, .006] * (ring[:, 1:] > -thick)
    x, r, e = [0], [ring], [0]
    for k in cut[1:-1]: x += [k - .005, k, k + .005]; r += [ring, shut, ring]; e += [0, 1, 0]
    x.append(long); r.append(ring); e.append(0); part = loft([np.stack([np.full(6, u), q[:, 1], q[:, 0]], 1) for u, q in zip(x, r)], e); tone = dice.uniform(.80, 1.06, n); stain = dice.integers(99)
    k = np.clip(np.searchsorted(cut, part.p.mean(1)[:, 0]) - 1, 0, n - 1); base = PALE * tone[k][:, None, None] * (.88 + .24 * noise(part.p * 5, stain))[..., None]
    base = mix(base, base * [.52, .48, .40], .75 * soft(.55, .78, noise(part.p * [4, 9, 9], stain + 1))); return part, mix(base, base * .30, part.e)


def coursed(long, y1, foot, dice):
    """The outlines of the stones of a wall, from the top down: no joint stands over a joint."""
    n = max(1, round((y1 - foot) / .275)); high = dice.uniform(.94, 1.06, n); high *= (y1 - foot) / high.sum(); last, y, out = np.array([-9.]), y1, []
    for h in high:
        x = [0.]
        while long - x[-1] > .62: far_ = x[-1] + dice.uniform(.22, .50, 7); x.append(far_[np.abs(far_[:, None] - last).min(1).argmax()])
        if long - x[-1] > .46: x.append((x[-1] + long) / 2 + dice.uniform(-.05, .05))
        x.append(long); last = np.array(x[1:-1] or [-9.])
        for a, b in zip(x, x[1:]):
            g, j = .0045, dice.uniform(-.003, .003, 8); q = [(a + g + j[0], y - h + g + j[1]), (b - g + j[2], y - h + g + j[3]), (b - g + j[4], y - g + j[5]), (a + g + j[6], y - g + j[7])]
            if b - a > .40: m = (a + b) / 2 + dice.uniform(-.06, .06); q = [q[0], (m, y - h + g + dice.uniform(-.004, .002)), q[1], q[2], (m, y - g + dice.uniform(-.002, .004)), q[3]]
            out.append(q)
        y -= h
    return out


def crest(s, a, b, high):
    """How high a stretch of wall is, level from end to end: `high` over the highest ground beside it. And its lowest foot."""
    long, at, m = frame(a, b); low = [s.ground(*(at + m @ [u, 0, w])[[0, 2]]) for u in np.linspace(0, long, 9) for w in (-.2, .2)]; return max(low) + high, min(low)


def wall(s, a, b, high, dice, color=STONE, iron=None):
    """From a to b, both ends in something else. iron: a railing on it, near the side that z looks to."""
    long, at, m = frame(a, b); top, foot = crest(s, a, b, high); y = top - CAP
    s.stone(loft([[(u, foot - .3, -THICK / 2), (u, y, -THICK / 2), (u, y, THICK / 2), (u, foot - .3, THICK / 2)] for u in (0, long)]), tint(MORTAR, dice, foot), dice, at, m)
    for turned in (0, 1):                                                        # both faces, course by course
        mm, aa = (m, at) if not turned else (m * [-1, 1, -1], at + m @ [long, 0, 0])
        for q in coursed(long, y, foot - .04, dice): s.stone(cushion(q, THICK / 2, .019, .016, dice), tint(color, dice, foot), dice, aa, mm)
    part, look = coping(long, THICK + 2 * OVER, dice); s.t.add('plaster', part, look, scale=.5, at=at + UP * top, m=m)     # one skin from end to end, so solids.py finds one top
    if iron is not None: railing(s, long, at + UP * top + m @ [0, 0, THICK / 2 - .005], m, iron, int(dice.integers(99)))


def pillar(s, p, way, top, dice, wide=.40, color=PALE):
    """Dressed stones, one on a side in every course, and a flat slab that is a stair higher than the wall."""
    _, at, m = frame(p, np.add(p, way)); foot = min(s.ground(p[0] + u, p[1] + w) for u in (-.2, .2) for w in (-.2, .2)); w = wide / 2 - .014; y = top - .065
    s.stone(loft([[(u, k, v) for u, v in ((-w, -w), (-w, w), (w, w), (w, -w))] for k in (foot - .3, y)]), tint(MORTAR, dice, foot), dice, at, m); n = max(2, round((y - foot) / .27)); h = (y - foot) / n
    for k in range(-1, n):
        for side in range(4):
            g, b = .004, w + .010; s.stone(cushion([(-b, foot + k * h + g), (b, foot + k * h + g), (b, foot + (k + 1) * h - g), (-b, foot + (k + 1) * h - g)], w, .013, .012, dice), tint(color, dice, foot, .6), dice, at, m @ turn(UP, side * np.pi / 2))
    k = wide / 2 + .035; s.smooth(block((0, top - .0325, 0), (2 * k, .065, 2 * k), .009, .25), tint(PALE, dice, None, .9), at, m); return top


def lattice(xs, ys, full, half):
    """Bars and rails cut out of one plate: full[row][column] tells where there is iron. All of it hangs together by common corners, so that solids.py finds one body."""
    P, N = [], []; full = np.pad(np.asarray(full, bool), 1)
    def put(q, n): P.extend([(q[0], q[1], q[2]), (q[0], q[2], q[3])]); N.extend([(n, n, n)] * 2)
    for j, (y0, y1) in enumerate(zip(ys, ys[1:])):
        for i, (x0, x1) in enumerate(zip(xs, xs[1:])):
            if not full[j + 1, i + 1]: continue
            for z in (half, -half): put([(x0, y0, z), (x1, y0, z), (x1, y1, z), (x0, y1, z)], (0, 0, np.sign(z)))
            for a, b, n, there in (((x0, y0), (x1, y0), (0, -1, 0), full[j, i + 1]), ((x0, y1), (x1, y1), (0, 1, 0), full[j + 2, i + 1]), ((x0, y0), (x0, y1), (-1, 0, 0), full[j + 1, i]), ((x1, y0), (x1, y1), (1, 0, 0), full[j + 1, i + 2])):
                if not there: put([(*a, -half), (*b, -half), (*b, half), (*a, half)], n)
    return Part(P, N)
def bars(long, heights, solid, gap=.105, wide=.014, post=.035, half=.015):
    """A panel of upright bars: heights of its rows from below, and which of them are a rail (1), a sheet (2) or open (0)."""
    n = max(1, round((long - 2 * post) / gap)); mid = post + (np.arange(n) + .5) * (long - 2 * post) / n; xs = [0, post, *np.stack([mid - wide / 2, mid + wide / 2], 1).ravel(), long - post, long]
    column = np.array([1] + [0, 1] * n + [0, 1]); return lattice(xs, np.cumsum([0, *heights]), [np.ones_like(column) if k else column for k in solid], half)


def railing(s, long, at, m, color, seed, high=.72):
    n = max(1, round((long - .2) / 1.35)); step = (long - .2) / n                 # set into the coping, a hand above it
    for k in range(n): s.iron(bars(step - .05, [.03, high - .13, .03, .07, .03], [1, 0, 1, 0, 1], post=.016), color, seed + k, at + m @ [.125 + k * step, .06, 0], m)
    for k in range(n + 1): x = .10 + k * step; s.iron(block((x, high / 2 + .02, 0), (.034, high + .08, .034), .003), color, seed + k, at, m); s.iron(block((x, .004, 0), (.09, .008, .07), .002), color, seed, at, m)


def leaf(s, hinge, way, swing, long, y, high, color, seed, sheet=.42):
    """One leaf of a gate. It hangs at `hinge`, shut it would reach along `way`; swing: how far it is turned, in degrees."""
    _, at, m = frame(hinge, np.add(hinge, way)); m = turn(UP, np.radians(swing)) @ m; at = at + UP * y; rest = high - sheet - .12
    s.iron(bars(long, [.04, sheet, .04, rest, .04], [1, 2, 1, 0, 1]), color, seed, at, m)
    for v in (.16, high - .2): s.iron(pipe([(-.012, v - .045, 0), (-.012, v + .045, 0)], .014, 7), color, seed + 1, at, m)                                                   # hinges, and the lock with its handle
    s.iron(block((long - .05, sheet + .16, 0), (.075, .13, .042), .004), BLACK, seed + 2, at, m); s.iron(pipe([(long - .06, sheet + .19, .016), (long - .06, sheet + .19, .058), (long - .15, sheet + .19, .058)], .007, 6), BLACK, seed, at, m)


# ---- Where the walls stand. A run goes from point to point. Between two of them: a height is a wall, a height with a paint a low wall with a railing, and
# (how wide, paint, how far the leaf is turned, two leaves or one) a gate. At every point there is a pillar, but for the ends in a house.
SEAM, STAIR, PILE = .03, .11, .035                                              # how deep a wall ends in what holds it; what a cat walks up without a jump (a shaft under its slab may be 5 cm over its paws: Place.push); how much higher than its walls a pillar is
L, M = .93, 1.13                                                                # three courses, or four
LANE = lambda z: (-.86 - .30 * (z + 20.85) / 18, z)                              # the edge of the lane, 2 to 3 m from its middle
def split(run, at, clear): a, b = map(np.array, run); e = unit(b - a); return [tuple((a + e * (at + k * (clear + .40) / 2)).round(4)) for k in (-1, 1)]
NORTH, SOUTH, CORNER, GARDEN, MOUTH = split((LANE(-20.85), LANE(-2.85)), 3.85, 1.0), split((LANE(-20.85), LANE(-2.85)), 12.85, 1.3), split(((-12.57, 13.36), (-7.24, 13.05)), 2.57, 1.3), split(((8.55, 5.92), (8.55, 10.8)), 2.62, 1.0), split(((24.62, -13.45), (24.62, -2.75)), 5.45, 1.5)
RAIL = [tuple(np.add((8.55, 10.8), np.multiply((10.9, -.85), k)).round(4)) for k in (.34, .66)]
RUNS = [([LANE(-20.85), *NORTH, LANE(-12.4), LANE(-9.9), *SOUTH, LANE(-2.85)], [M, (1.0, GREEN, 28, False), M, (.62, SEA), M, (1.3, SEA, 104, True), M]),      # the two courts west of the house of the climb
        ([LANE(-20.85), (2.80, -20.85), (6.50, -20.85)], [M, M]), ([LANE(-12.4), (3.00, -12.4), (7.02, -12.4)], [M, M]), ([LANE(-2.85), (3.20, -2.85), (7.62, -2.85)], [M, M]),
        ([(-12.57, 13.36), *CORNER, (-7.24, 13.05), (-7.24, 9.07)], [L, (1.3, BLUE, 100, True), L, L]),                                                          # the corner behind the start
        ([(8.55, 5.92), *GARDEN, (8.55, 10.8), *RAIL, (19.45, 9.95), (19.45, 5.27)], [L, (1.0, GREEN, 30, False), L, L, (.62, GREEN), L, L]),                    # the garden south of the house
        ([(24.62, -13.45), *MOUTH, (24.62, -2.75), (26.74, -2.75)], [M, (1.5, BLACK, 102, True), M, M])]                                                         # the mouth of the eastern court
BARE = {(2.80, -20.85), (3.00, -12.4), (3.20, -2.85)}                            # here the ground has fallen and the wall goes on a little lower: two stretches, one in the other


def courts(s, m):
    d = np.random.default_rng(41); highest, held, walls, gates = {}, {}, [], []
    def deep(p, e): return max((-mend.depth(h['p'], np.array([np.add(p, np.array([-e[1], e[0]]) * w) for w in (-.17, .17)]))).min() for h in s.place.houses)     # how deep both corners of a wall's end are in a house
    for way, spans in RUNS:
        for a, b, span in zip(way, way[1:], spans):
            if isinstance(span, tuple) and len(span) == 4: gates.append((a, b, *span)); continue
            high, iron = span if isinstance(span, tuple) else (span, None); e = unit(np.subtract(b, a)); ends = [np.add(p, e * k * (p in BARE)) for p, k in ((a, -.02), (b, .02))]; walls.append((*(ends[::-1] if iron is not None and a[0] > 2 else ends), high, iron))
            if iron is None:
                for p in (a, b): top = crest(s, *ends, high)[0]; held.setdefault(p, []).append(top); highest[p] = max(highest.get(p, -9), top)
    for a, b, *_ in gates: highest[a] = highest[b] = max(highest[a], highest[b])      # its two pillars are level
    for a, b, high, iron in walls: wall(s, a, b, high, d, iron=iron)
    for p, tops in held.items():
        way = next(unit(np.subtract(*(w[k + 1], w[k]) if k + 1 < len(w) else (w[k], w[k - 1]))) for w, _ in RUNS for k in range(len(w)) if w[k] == p)
        if p in BARE: assert abs(tops[0] - tops[1]) < STAIR, (p, tops)
        elif len(tops) == 1 and deep(p, way) > -.01: assert deep(p, way) >= SEAM, (p, deep(p, way))
        else: assert highest[p] + PILE - min(tops) < STAIR, (p, highest[p], tops); pillar(s, p, way, highest[p] + PILE, d)
    for a, b, clear, color, swing, both in gates:
        e = unit(np.subtract(b, a)); mid = np.add(a, b) / 2; k = clear / 2 - .02; y = max(s.ground(*(mid + e * u)) for u in (-.5, 0, .5)); high = highest[a] + PILE - y - .19; inner = np.array([e[1], -e[0]]) * .10   # it hangs on the inner half of the pillars
        if both: leaf(s, mid - e * k + inner, e, swing, k - .01, y + .07, high, color, 5); leaf(s, mid + e * k + inner, -e, -swing, k - .01, y + .07, high, color, 9)
        else: leaf(s, mid - e * k + inner, e, swing, 2 * k - .02, y + .07, high, color, 5)


# ---- The door behind the first steps: stones in front of a door make no sense, a doorway closed long ago does
DOOR = np.array([7.26, 4.54]); WALL = np.array([8.10, 6.0]), np.array([6.40, -21.1])                            # the step before it, and the wall it is in, from south to north
MID, HALF, SPRING, RISE = 1.509, .63, 1.765, .448                                                               # its middle along the wall; the hole: half its width, where the arch begins, and how high it goes
def doorway(s, m):
    d = np.random.default_rng(7); a, b = WALL; along = unit(b - a); out = np.array([along[1], -along[0]]); F = s.ground(*DOOR) - .02; turned = np.stack([[-along[0], 0, -along[1]], UP, [out[0], 0, out[1]]], 1); at = np.array([a[0], 0, a[1]]) + np.array([along[0], 0, along[1]]) * MID
    for name in list(m.parts):                                                                                  # the leaf, its frame, step, lamp and number: whatever lies wholly in this box
        if '.near.' not in name or name.split('.')[0] in ('wall', 'ground', 'leaf', 'prop', 'grass'): continue
        v, i = m.parts[name]; q = (v['p'][i].astype(float) - at) @ turned; inside = ((np.abs(q[..., 0]) < .92) & (q[..., 1] > -.70) & (q[..., 1] < 2.47) & (q[..., 2] > -.60) & (q[..., 2] < .36)).all(1); near = np.flatnonzero((np.abs(q) < 4).all((1, 2)))
        if not inside.any(): continue
        who = joined(v['p'][i[near]].astype(float)); whole = np.bincount(who, inside[near]) == np.bincount(who); gone = np.zeros(len(i), bool); gone[near] = whole[who]; m.drop(name, gone)
    put = lambda part, color, dark=.45, foot=F: s.stone(part, tint(color, d, foot, dark), d, at, turned); FILL, FRAME = np.array([.72, .69, .60]), np.array([.93, .88, .70])
    put(Part([[(-.70, F - .3, -.042), (.70, F - .3, -.042), (.70, 2.3, -.042)], [(-.70, F - .3, -.042), (.70, 2.3, -.042), (-.70, 2.3, -.042)]], np.tile([0, 0, 1.], (2, 3, 1))), np.array([.66, .63, .56]))
    y = F - .02
    while y < SPRING + RISE - .06:                                                                              # smaller stones, some of them from an older wall, in wide joints
        h, x = d.uniform(.15, .23), -.54 + d.uniform(-.12, 0)
        while x < .5:
            w = d.uniform(.15, .36); g = d.uniform(.007, .012, 4); c, k = x + w / 2, max(0, y - SPRING) / RISE; x += w
            if k < 1 and abs(c) - w / 2 < HALF * np.sqrt(1 - k * k): put(cushion([(c - w / 2 + g[0], y + g[1]), (c + w / 2 - g[2], y + g[0]), (c + w / 2 - g[3], y + h - g[1]), (c - w / 2 + g[1], y + h - g[2])], -.050, d.uniform(.018, .030), .020, d), FRAME * .92 if d.random() < .2 else FILL)
        y += h
    n = 7; high = (SPRING - F) / n                                                                              # what is left of the door: its jambs, one stone long, one short, and the arch
    for side in (-1, 1):
        for k in range(n): x = np.sort(np.array([.665, .455 if (k + (side > 0)) % 2 else .375]) * side); put(cushion([(x[0], F + k * high + .003), (x[1], F + k * high + .003), (x[1], F + (k + 1) * high - .003), (x[0], F + (k + 1) * high - .003)], .002, .017, .011, d, .062), FRAME, .55)
    n = 9; t = np.linspace(0, np.pi, n + 1); arc = lambda t, w, r=0.: (np.cos(t) * (HALF + w), SPRING + np.sin(t) * (RISE + w + r))
    for k, (t0, t1) in enumerate(zip(t, t[1:])): g, key = .006, .03 * (k == n // 2); put(cushion([arc(t0 + g * 1.6, -.19), arc(t0 + g, .035, key), arc((t0 + t1) / 2, .035, key), arc(t1 - g, .035, key), arc(t1 - g * 1.6, -.19)], .002 + key * .2, .018, .011, d, .062), FRAME, .55, None)
    s.smooth(block((-.02, F + .01, .025), (1.22, .10, .15), .016, .2), tint(PALE * .9, d, F, .8), at, turned)      # its threshold, worn, and the two hooks that the leaf hung on
    for v in (.38, 1.42): s.iron(pipe([(-.375, F + v, -.03), (-.375, F + v, .028), (-.375, F + v + .05, .032)], .008, 6), RUST * 1.3, 3, at, turned)


# ---- The tree in the yard stands in earth, inside a ring of cut stones, and has begun to lift the paving
def tree(s, m, foot=2.80, x=2.55, z=5.50, r=.85, n=10):
    """foot: where the trunk is. The ring reaches less far towards the climb: whoever comes down from there runs on past it."""
    d = np.random.default_rng(23); base = max(s.ground(x + r * u, z + r * v) for u in (-1, 0, 1) for v in (-1, 0, 1)); top = base + .27; a = (np.arange(n) + .5) / n * 2 * np.pi; long = 2 * (r - .10) * np.tan(np.pi / n) - .008
    for t in a: s.stone(block((0, 0, 0), (long, .45, .20 + d.uniform(-.008, .008)), .016, .22), tint(PALE * [1, .98, .94], d, base, .6), d, (x + (r - .10) * np.cos(t), top - .225 + d.uniform(-.003, .003), z + (r - .10) * np.sin(t)), turn(UP, np.pi / 2 - t))
    k, q = (np.arange(np.floor((c - r) * 10), np.ceil((c + r) * 10) + 1) / 10 for c in (x, z)); X, Z = np.meshgrid(k, q); P = np.stack([X, top - .045 + .012 * (noise(np.stack([X, X * 0, Z], -1) * 3.1, 4) - .5), Z], -1); soil = grid(P, UP)
    c = np.hypot(soil.p[..., 0] - x, soil.p[..., 2] - z).max(1); soil = Part(*(getattr(soil, w)[c < r - .005] for w in 'pne')); s.t.add('prop', soil, lambda p, n, e, sky: np.array([.95, .78, .60]) * (.75 + .5 * noise(p * 7, 8))[..., None])
    y = top - .045
    for t in (.55, 2.25, 3.45, 5.05):                                         # roots, half in the earth
        o = foot - x; u = np.linspace(.12, .01 - o * np.cos(t) + np.sqrt((r - .19) ** 2 - (o * np.sin(t)) ** 2), 15); w = t + .22 * np.sin(u * 7 + t); thick = np.linspace(.052, .014, 15) * (.75 + .5 * noise(np.stack([u * 9, u * 0 + t, u * 0], 1), 2)); line = np.stack([foot + u * np.cos(w), y - .012 - .02 * soft(.4, .8, u) + .03 * soft(.34, .12, u) + .012 * noise(np.stack([u * 11, u * 0 + t, u * 0], 1), 3), z + u * np.sin(w)], 1)
        s.t.add('bark', pipe(line, thick, 7, .75), lambda p, n, e, sky: np.array([.47, .44, .41]) * (.6 + .7 * noise(p * [30, 9, 30], 6))[..., None], scale=1.2)
    t = 2.45; way, side = np.array([np.cos(t), np.sin(t)]), np.array([-np.sin(t), np.cos(t)]); U, V = np.meshgrid(np.linspace(0, 1, 13), np.linspace(-1, 1, 9), indexing='ij'); lift = .031 * np.cos(U * np.pi / 2) ** 2 * np.cos(V * np.pi / 2) ** 2 * (.8 + .4 * noise(np.stack([U * 4, V * 3, U * 0], -1), 5)) - .004
    q = np.array([x, z]) + way * (r - .02 + U[..., None] * .95) + side * V[..., None] * (.34 - .12 * U[..., None]); p = np.stack([q[..., 0], s.place.ground(q.reshape(-1, 2)).reshape(U.shape) + lift, q[..., 1]], -1)
    g = np.cross(np.gradient(p, axis=0), np.gradient(p, axis=1)); s.t.add('ground', grid(p, unit(g * np.sign(g[..., 1:2]))), np.ones(3))
    litter(s, d, [(x + u * np.cos(w), z + u * np.sin(w)) for u, w in zip(np.sqrt(d.uniform(.02, .38, 30)), d.uniform(0, 7, 30))], y, .030, [(.36, .20, .10), (.27, .16, .08), (.42, .29, .13)])
    for u, w in zip(np.sqrt(d.uniform(.08, 1.7, 24)), d.uniform(0, 7, 24)):                                     # the cones of a cypress, 3 cm
        if r - .24 < u < r + .04: continue
        c = np.array([x + u * np.cos(w), 0, z + u * np.sin(w)]); r_ = d.uniform(.013, .018); c[1] = (y if u < r else s.ground(c[0], c[2])) + r_ * .8; f = np.array([(1, 0, 0), (0, 0, 1), (-1, 0, 0), (0, 0, -1)]); ball = [(f[i], f[(i + 1) % 4], v * UP) for i in range(4) for v in (-1, 1)]; ball = [[unit(np.array(q)) for q in w] for A, B, C in ball for w in ((A, A + B, A + C), (B, A + B, B + C), (C, A + C, B + C), (A + B, B + C, A + C))]
        s.t.add('plain', Part(np.array(ball) * r_ + c, ball), worn((.17, .10, .055), grain=.3, size=60, seed=int(d.integers(99))))


def litter(s, d, spots, y, size, colours):
    """Dry leaves, folded along the middle, none longer than 7 cm. y: the height they lie at, None for the street."""
    P, N, C = [], [], []
    for x, z in spots:
        l = size * d.uniform(.7, 1.3); w = l * d.uniform(.28, .42); m = turn(UP, d.uniform(0, 7)) @ turn((1, 0, 0), d.uniform(-.22, .22)); h = (s.ground(x, z) if y is None else y) + .006; a, b, l0, l1 = (0, 0, -l), (0, 0, l), (-w, w * .5, 0), (w, w * .5, 0)
        for t in ((a, l0, b), (a, b, l1)): P.append(np.array(t) @ m.T + (x, h, z)); N.append([m @ unit(np.cross(np.subtract(t[1], t[0]), np.subtract(t[2], t[0]))) * np.sign(np.cross(np.subtract(t[1], t[0]), np.subtract(t[2], t[0]))[1])] * 3); C.append(np.tile(np.array(colours[d.integers(len(colours))]) * d.uniform(.7, 1.2), (3, 1)))
    C = np.array(C); s.t.add('plain', Part(P, N), lambda p, n, e, sky: C)


def leaves(s, m):
    """What the wind left at the foot of the walls, most of it in the corners."""
    d = np.random.default_rng(61); spots = []                                      # along which wall, and how many on its right hand and on its left
    for a, b, *many in (((-.87, -20.5), (-.90, -17.8), 5, 12), ((-.95, -16.0), (-.99, -12.7), 5, 16), ((-1.0, -12.1), (-1.06, -9.1), 8, 14), ((-1.10, -6.9), (-1.15, -3.1), 14, 18), ((7.3, -2.85), (-.8, -2.85), 24, 10), ((6.7, -12.4), (-.7, -12.4), 16, 20), ((6.2, -20.85), (-.6, -20.85), 6, 18),
                        ((-7.15, 12.8), (-7.15, 9.4), 5, 14), ((-12.3, 13.4), (-11.1, 13.33), 4, 8), ((8.55, 10.5), (8.55, 9.6), 8, 3), ((19.2, 9.97), (8.8, 10.78), 30, 10), ((19.45, 5.6), (19.45, 9.6), 16, 5), ((24.62, -12.8), (24.62, -9.3), 4, 12), ((24.62, -6.6), (24.62, -3.0), 4, 12)):
        a, b = np.array(a), np.array(b); side = np.array([-(b - a)[1], (b - a)[0]]) / np.hypot(*(b - a))
        for n, hand in zip(many, (side, -side)): spots.append(a + (b - a) * d.beta(.45, .7, n)[:, None] + hand * (.165 + np.minimum(d.exponential(.07, n), .4))[:, None])
    litter(s, d, np.concatenate(spots), None, .027, [(.40, .23, .10), (.30, .17, .08), (.47, .34, .15), (.24, .14, .07), (.45, .12, .20)])


THINGS = [('the walls and gates of the courts', courts), ('the closed doorway', doorway), ('the tree in its ring', tree), ('dry leaves', leaves)]
MARK = 77                                                                       # in a byte of its points that nothing reads: this is how a second run finds what the first one made
ASK = [('p', '<f4', 3), ('n', '<f4', 3), ('rays', '<i4'), ('seed', '<i4')]
def tidy(m):                                                                     # points that no face uses go, so that the lights of a second run fall on the same numbers
    for name, (v, i) in list(m.parts.items()):
        used, ix = np.unique(i, return_inverse=True); m.parts[name] = [v[used], ix.reshape(-1, 3).astype('<u4')]
        if not len(i): del m.parts[name]

if __name__ == '__main__':
    path, rules = [a for a in sys.argv[1:] if a != '--check']; check = '--check' in sys.argv; place = Place(rules); m = Mesh(path); yard = Yard(place); shade = os.path.join(os.path.dirname(rules), 'ground_light.png'); was = [open(f, 'rb').read() for f in (path, shade, rules)]
    for name, (v, i) in m.parts.items(): m.parts[name][1] = i[v['b'][i[:, 0], 3] != MARK]
    for what, make in THINGS: before = sum(len(q.p) for _, q, *_ in yard.t.parts); make(yard, m); print(f'{what}: {sum(len(q.p) for _, q, *_ in yard.t.parts) - before} triangles')
    tidy(m); n = sum(len(q.p) for _, q, *_ in yard.t.parts); assert n <= LIMIT, n
    for name, v, f in yard.t.pieces(np.full((n, 3), .6)):
        kind = name.split('.')[0]; v['b'][:, 3] = MARK; mid = v['p'][f].mean(1); home = np.array([f"{kind}.{'far' if far(q) > 60 else 'near'}.{int(q[0] > 0) + 2 * int(q[2] > 0)}" for q in mid])
        if kind == 'prop': wave = lambda t: np.abs((t / .5) % 2 - 1); v['uv'] = np.stack([.004 + .242 * wave(v['p'][:, 0]), .508 + .484 * wave(v['p'][:, 2])], 1)   # the earth of the flower pots, to and fro
        for piece in np.unique(home):
            used, ix = np.unique(f[home == piece], return_inverse=True); old, faces = m.parts.get(piece, [np.zeros(0, POINT), np.zeros((0, 3), '<u4')]); w = np.zeros(len(used), POINT)
            for k in POINT.names: w[k] = v[k][used]
            m.fresh.setdefault(piece, len(old)); m.parts[piece] = [np.concatenate([old, w]), np.concatenate([faces, (ix.reshape(-1, 3) + len(old)).astype('<u4')])]; m.touched.append(w['p'].astype(float))
    m.parts = dict(sorted(m.parts.items())); new = np.concatenate(m.touched); own = np.concatenate([v['e'][v['b'][:, 3] == MARK, 1] for k, (v, i) in m.parts.items() if k.startswith('ashlar')]); m.path = os.environ.get('OUT', path) if not check else path + '.new'; m.finish()
    px = np.array(Image.open(shade)); n = len(px); at = (np.arange(n) + .5) / n * 124 - 62; cell = np.clip(((new[:, [2, 0]] + 62) / 124 * n).astype(int), 0, n - 1); there = np.zeros((n, n), bool); there[cell[:, 0], cell[:, 1]] = True     # the shade of all this on the ground, as in bake.cpp
    q = np.argwhere(ndimage.distance_transform_edt(~there) * 124 / n < 2.5); a = np.zeros(len(q), ASK); xz = np.stack([at[q[:, 1]], at[q[:, 0]]], 1); a['p'] = np.stack([xz[:, 0], place.ground(xz), xz[:, 1]], 1); a['n'] = UP; a['rays'] = 100; a['seed'] = q[:, 0] * n + q[:, 1]
    px[q[:, 0], q[:, 1], :2] = np.round(255 * np.sqrt(np.clip(m.trace('light', m.soup('leaf', 'hill', 'grass')[0], a, '<f4').reshape(-1, 2), 0, 1))); print(len(q), 'dots of shade on the ground')
    data = json.loads(was[2]); data['doors'] = [w for w in data['doors'] if np.hypot(*(np.array(w[:2]) - DOOR)) > .5]
    if not check: Image.fromarray(px).save(shade, optimize=True); json.dump(data, open(rules, 'w'), separators=(',', ':')); sys.exit()
    def mine(path): return {k: v[i[v['b'][i[:, 0], 3] == MARK]] for k, (v, i) in Mesh(path).parts.items() if (v['b'][i[:, 0], 3] == MARK).any()}
    a, b = mine(path), mine(m.path); os.remove(m.path); same = a.keys() == b.keys() and all(a[k].shape == b[k].shape for k in a); off = lambda f, k: max(np.abs(a[q][f][..., k].astype(float) - b[q][f][..., k]).max() for q in a) if same and a else 999   # what comes later may add to a piece, and throws a little other light
    good = {'the walls are what this tool makes, to the last point': same and len(a) > 0 and all(np.array_equal(a[k][f], b[k][f]) for k in a for f in ('p', 'n', 't', 'b', 'uv')) and off('c', slice(3)) == 0 and off('e', 1) == 0,
            'their light is their own, within a twentieth': off('e', 0) < .05 and off('c', 3) < .1 * 255, 'so is their shade on the ground': np.abs(px.astype(int) - np.array(Image.open(shade))).max() < .05 * 255,
            'every stone keeps its own place in the picture': bool((own < 0).all()), 'nobody comes out of the closed doorway': len(data['doors']) == len(json.loads(was[2])['doors'])}
    for what, ok in good.items(): print('PASS' if ok else 'FAIL', what)
    sys.exit(not all(good.values()))
