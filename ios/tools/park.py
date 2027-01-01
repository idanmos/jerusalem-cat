# park.py <app data folder> : Sharizli Park where the free roaming had empty paving, in Places/roaming.mesh, Nahlaot.json and ground_light.png.
# It runs after mend.py, cut.py and dress.py and before solids.py. What stood there is found by its place, never by a number; a second run changes nothing, to the byte.
# Where things are: OpenStreetMap (the park's edge, the pitch, the playground, both lanes). How they look: photographs on Wikimedia Commons, named beside each part.
# "Not known" marks what no source shows: there stands what such a place usually has.
import json, sys
import numpy as np
from PIL import Image
import mend
from mend import KINDS, Mesh, Place, bar, joined, linear, unit
from trees import Tree, blob, leaf_out, make

data = sys.argv[1]
def far(p):  # the whole park counts as near: it throws shadows, and solids.py measures it
    d = np.hypot(p[..., 0], p[..., 2]); return np.where((np.abs(p[..., 0] - 8.5) < 17) & (np.abs(p[..., 2] + 44) < 24), np.minimum(d, 50), d)
mend.far = far
m, place, rules = Mesh(data + '/Places/roaming.mesh'), Place(data + '/Nahlaot.json'), json.load(open(data + '/Nahlaot.json'))
boxes, rounds, trees, lamps, dice = [], [], [], [], np.random.default_rng(26)   # what the rules get: flat tops with their outline, posts and discs, trees; and what glows at night
paint = lambda h, k=1.: linear(h) * k

STONE, COPING, SAND = np.array([.84, .81, .74]), np.array([.95, .90, .80]), np.array([1.05, .88, .62])   # tints of the pictures `ashlar` and `plaster`
STEEL, WHITE, DARK = paint(0x8B9294), paint(0xD9D9DB), paint(0x2E3231)          # the railing, the pergola, iron
TURF, SLATS = np.array([.14, .27, .11]), np.array([.42, .20, .12])            # red-brown slats: the town's bench in Mazkeret_Moshe_P2080022.JPG
LIGHT, DEEP, GREY = np.array([1.95, 2.15, .85]), np.array([.62, .74, .52]), np.array([1.15, 1.25, 1.15])   # leaves: a robinia, an evergreen shrub, rosemary
COURSE = 2.14                                                                   # metres a picture of stone is wide, so that a course is 20 cm high
UP, DOWN = np.array([0., 1, 0]), np.array([0., -1, 0])
SOUTH = -25.55
west = lambda z: .1 + .0263 * (z + 25.7)                                        # the lane face of the western wall; the eastern one stands 17.8 m further
W, E = lambda z: np.array([west(z), z]), lambda z: np.array([west(z) + 17.8, z])
LEVEL = .46                                                                     # the pitch lies level, while the ground falls 60 cm from its one corner to the other
PITCH = S, Q, N, O = np.array([(1.3, -38.2), (13.9, -38.5), (13.0, -59.0), (1.0, -58.6)])


def ground(x, z): return float(place.ground(np.array([x, max(z, -63.9)]))) + max(0, -63.9 - z) * .0155   # past the net of the rules the hill goes on as before
def P(x, y, z): return np.array([x, y, z], float)
def at3(q, y): return P(q[0], y, q[1])
def left(e): return np.array([e[1], -e[0]])                                     # of a way on the map
def way(a, b): d = np.subtract(b, a); l = np.linalg.norm(d); return d / l, l


def top(outline, y): boxes.append({'p': [[round(float(v), 3) for v in q] for q in outline], 'top': round(float(y), 3), 'rim': 0, 'tris': []})   # solid down to the ground
def post(x, y, z, r, *high): rounds.append([round(float(v), 3) for v in (x, y, z, r, *high)])
def spread(a, b, step): n = max(1, round(np.hypot(*np.subtract(b, a)) / step)); return [np.add(a, np.subtract(b, a) * (k + .5) / n) for k in range(n)]


# An upright box along a -> b on the map, from w0 to w1 to the left of that way, from y0 to y1, which may differ at both ends. tile: metres a picture is wide
def block(kind, a, b, w0, w1, y0, y1, color, tile=0., slip=0., bevel=0., bottom=False, ends=True):
    a = np.asarray(a, float); e, long = way(a, b); o = left(e); y0, y1 = np.broadcast_to(y0, 2).astype(float), np.broadcast_to(y1, 2).astype(float); hang = y1.max(); k = bevel
    at = lambda u, w, y: at3(a + e * u + o * w, y); along, out = at3(e, 0), at3(o, 0)
    def put(c, toward, q):
        q = np.asarray(q, float) / (tile or 1) + [slip, 0]; m.face(kind, [at(*v) for v in c], color, toward, (q[:, ::-1] if kind == 'wood' else q) if tile else None)
    put([(k, w0 + k, y1[0]), (long - k, w0 + k, y1[1]), (long - k, w1 - k, y1[1]), (k, w1 - k, y1[0])], UP, [(0, w0), (long, w0), (long, w1), (0, w1)])
    for w, s in ((w0, -1), (w1, 1)):
        put([(0, w, y0[0]), (long, w, y0[1]), (long, w, y1[1] - k), (0, w, y1[0] - k)], out * s, [(0, y0[0] - hang), (long, y0[1] - hang), (long, y1[1] - hang), (0, y1[0] - hang)])
        if k: put([(0, w, y1[0] - k), (long, w, y1[1] - k), (long - k, w - s * k, y1[1]), (k, w - s * k, y1[0])], out * s + UP, [(0, w), (long, w), (long, w - s * k), (0, w - s * k)])
    for u, j, s in ((0, 0, -1), (long, 1, 1)) if ends else ():
        put([(u, w0, y0[j]), (u, w1, y0[j]), (u, w1, y1[j] - k), (u, w0, y1[j] - k)], along * s, [(w0, y0[j] - hang), (w1, y0[j] - hang), (w1, y1[j] - hang), (w0, y1[j] - hang)])
        if k: put([(u, w0, y1[j] - k), (u, w1, y1[j] - k), (u - s * k, w1 - k, y1[j]), (u - s * k, w0 + k, y1[j])], along * s + UP, [(w0, 0), (w1, 0), (w1, k), (w0, k)])
    if bottom: put([(0, w0, y0[0]), (long, w0, y0[1]), (long, w1, y0[1]), (0, w1, y0[0])], DOWN, [(0, w0), (long, w0), (long, w1), (0, w1)])
    return [a + e * u + o * w for u, w in ((0, w0), (long, w0), (long, w1), (0, w1))]


# Upright bars between two rails, joined by common corners, so that solids.py finds one body. Bars of 12 by 30 mm, ten centimetres apart: too narrow for a cat
def panel(a, b, y0, y1, color=STEEL, gap=.105, rail=.04):
    a = np.asarray(a, float); e, long = way(a, b); o = left(e); d, half = .015, .006; at = lambda u, w, y: at3(a + e * u + o * w, y); along, out = at3(e, 0), at3(o, 0)
    n = max(1, round(long / gap)); mid = (np.arange(n) + .5) * long / n; edge = np.stack([mid - half, mid + half], 1).ravel()[::-1]; lo, hi = y0 + rail, y1 - rail
    for w in (-d, d):
        for flat, open_ in ((y1, hi), (y0, lo)): m.face('plain', [at(0, w, flat), at(long, w, flat), at(long, w, open_), *(at(u, w, open_) for u in edge), at(0, w, open_)], color, out * w)
        for u in mid: m.face('plain', [at(u - half, w, lo), at(u + half, w, lo), at(u + half, w, hi), at(u - half, w, hi)], color, out * w)
    for u in edge: m.face('plain', [at(u, -d, lo), at(u, d, lo), at(u, d, hi), at(u, -d, hi)], color, along * (1 if (mid < u).sum() > (mid < u - .02).sum() else -1))
    for y, t in ((y1, UP), (hi, DOWN), (lo, UP), (y0, DOWN)): m.face('plain', [at(0, -d, y), at(long, -d, y), at(long, d, y), at(0, d, y)], color, t)
    for q in spread(a, b, .24):
        for y in np.arange(y0 - .1, y1 - .3, 1.2): post(q[0], y, q[1], .05)                       # closer than a nose is wide


def upright(q, y0, y1, r=.03, color=STEEL, foot=.05):  # a square post. Its shoe is a piece of its own, so that solids.py sees the post on a wall and not a part of the wall
    (x, z), k = q, r + .004
    if foot: block('plain', (x - foot, z), (x + foot, z), -foot, foot, y0, y0 + .012, color)
    block('plain', (x - k, z), (x + k, z), -k, k, y0, y0 + .13, color); block('plain', (x - r, z), (x + r, z), -r, r, y0 + .13, y1, color)
def pole(x, y, z, r, h, color): turned(x, y, z, [(r + .004, 0), (r + .004, .13), (r, .13)], color, 8); turned(x, y, z, [(r - .0005, .13), (r - .0005, h), (0, h + r * .5)], color, 8)   # and a round one


def fence(a, b, y, tiers, every=1.3, **more):  # posts, and between them a panel in each tier
    n = max(1, round(way(a, b)[1] / every)); q = [np.add(a, np.subtract(b, a) * k / n) for k in range(n + 1)]; e = way(a, b)[0] * .03
    for p in q: upright(p, y, y + tiers[-1][1] + (.10 if len(tiers) > 1 else .02))
    for lo, hi, frame in tiers:
        for p, r in zip(q, q[1:]):
            panel(p + e * (1 + 3 * frame), r - e * (1 + 3 * frame), y + lo, y + hi, **more)
            if frame:                                    # below, a frame round the frame, on short arms; above everything a hand rail
                for h in (lo - .06, hi + .04): block('plain', p + e, r - e, -.013, .013, y + h, y + h + .022, STEEL, bottom=True, ends=False)
                for v in (p + e * 1.6, r - e * 1.6): block('plain', v - e * .3, v + e * .3, -.013, .013, y + lo - .038, y + hi + .04, STEEL, ends=True)
                for h in (lo + .2, hi - .2):
                    for v in (p + e, r - e * 4): block('plain', v, v + e * 3, -.009, .009, y + h, y + h + .018, STEEL, bottom=True, ends=False)
    if any(k[2] for k in tiers): block('plain', q[0] - e, q[-1] + e, -.02, .02, y + tiers[-1][1] + .10, y + tiers[-1][1] + .13, STEEL, bottom=True)


# ---- The low wall along a lane: rough stone in three courses, a smooth coping 48 cm wide, a step where the lane has climbed (Jerusalem_Nahlaot_pergola_P1060263.JPG and P1060264.JPG).
# The coping is a way to walk, with 30 cm of it free where the railing stands. The railing has one tier in PikiWiki_Israel_13160 (2011) and two since 2017
TIERS = [(.16, .88, 1), (.99, 1.70, 0)]
def low(a, b, inside, high=.62, wide=.48, tiers=None, y=None, step=3.2):
    n = max(1, round(way(a, b)[1] / step)); q = [np.add(a, np.subtract(b, a) * k / n) for k in range(n + 1)]; e, long = way(q[0], q[1]); o = left(e) * inside; w = sorted((0, inside * wide))
    for p, r in zip(q, q[1:]):
        h = y or ground(*((p + r) / 2)) + high; foot = min(ground(*(v + o * d)) for v in (p, r) for d in (0, wide)) - .12
        block('ashlar', p, r, w[0] + .015, w[1] - .015, foot, h - .07, STONE, COURSE, dice.random()); s = max(1, round(long / 1.05))
        for i in range(s): block('plaster', p + e * (long * i / s + .003), p + e * (long * (i + 1) / s - .003), *w, h - .07, h, COPING * dice.uniform(.90, 1.04), 1.5, dice.random(), .008)
        u, v = p + e * .03 * (p is q[0]), r - e * .03 * (r is q[-1]); top([u, v, v + o * wide, u + o * wide], h)
        if tiers: fence(p + o * .33 + e * .05, r + o * .33 - e * .05, h, tiers)


# ---- A gate in it: one stone step, two leaves of bars with a rail in the middle (P1060263; the western one in December 2025: Panoramax a89f9746)
def gate(a, b, inside, swing=0.):
    a, b = np.asarray(a, float), np.asarray(b, float); e, long = way(a, b); o = left(e) * inside; y = ground(*((a + b) / 2)) + .11
    top(block('plaster', a + e * .01, b - e * .01, *sorted((-inside * .06, inside * .50)), y - .4, y, COPING * .93, 1.5, .3, .008), y)
    for hinge, d in ((a + e * .12, e), (b - e * .12, -e)):
        upright(hinge - d * .06 + o * .33, y, y + 2.02, .04, foot=0); post(*at3(hinge - d * .06 + o * .33, y), .05); turn = np.cos(swing) * d + np.sin(swing) * o; p = hinge + o * .33; r = p + turn * (long / 2 - .13)
        for lo, hi in ((.06, .98), (1.04, 1.94)): panel(p, r, y + lo, y + hi)
        for v in (p, r): upright(v, y + .02, y + 1.96, .02, foot=0)


# ---- What a town puts into every small park. Which benches, bins and lamps stand in this one is not known
def bench(x, z, look):
    y = ground(x, z); o = -unit(np.array(look, float)); e = np.array([-o[1], o[0]]); c = np.array([x, z]); a, b = c - e * .75, c + e * .75
    block('wood', a, b, -.21, .21, y + .385, y + .42, SLATS, 1.9, dice.random(), .006, True)
    for lo in (.52, .66, .80): block('wood', a, b, .235 + (lo - .5) * .22, .267 + (lo - .5) * .22, y + lo, y + lo + .095, SLATS, 1.9, dice.random(), .004, True)
    for u in (-.55, .55):
        q = c + e * u; f = e * .022; bar(m, at3(q + o * .20, y + .36), at3(q + o * .325, y + .90), .017, DARK, 'plain', 5)
        for w0, w1, h0, h1 in ((-.19, -.15, 0, .385), (.17, .21, 0, .385), (-.15, .17, .345, .385)): block('plain', q - f, q + f, w0, w1, y + h0, y + h1, DARK, bottom=True)
    for u in (-.5, 0, .5): post(*at3(c + e * u, y), .2, .42)


def turned(x, y, z, line, color, n=12, kind='plain'):  # a body of revolution: (radius, height) from below upwards, seen from outside
    a = np.arange(n + 1) / n * 2 * np.pi; ring = [np.stack([x + np.cos(a) * r, np.full(n + 1, y + h), z + np.sin(a) * r], 1) for r, h in line]
    for p, q, (r0, h0), (r1, h1) in zip(ring, ring[1:], line, line[1:]):
        slope = unit(np.array([h1 - h0, r0 - r1])); nor = np.stack([np.cos(a) * slope[0], np.full(n + 1, slope[1]), np.sin(a) * slope[0]], 1)
        for k in range(n): m.face(kind, [p[k], p[k + 1], q[k + 1], q[k]], color, nor[k] + nor[k + 1], n=nor[[k, k + 1, k + 1, k]])


def bin_(x, z):
    y = ground(x, z); green = paint(0x2F4A3C); turned(x, y, z, [(.05, -.02), (.05, .06), (.17, .06), (.21, .74), (.225, .74), (.225, .80), (.18, .80)], green, 14); turned(x, y, z, [(.18, .80), (.15, .30), (.0, .30)], DARK, 14); post(x, y, z, .21)


def lamp(x, z):
    y = ground(x, z); h = 3.9; turned(x, y, z, [(.062, -.05), (.062, .75), (.038, .80), (.038, h), (.05, h), (.17, h + .04)], STEEL * .7, 10); turned(x, y, z, [(.15, h + .04), (.19, h + .30)], paint(0xF2EBD8), 10)
    turned(x, y, z, [(.19, h + .30), (.25, h + .30), (.05, h + .43), (0, h + .46)], STEEL * .7, 10); post(x, y, z, .07); lamps.append((P(x, y + h + .17, z), .26, paint(0xF2EBD8)))


# ---- The pergola behind each gate: round posts with rings, a beam on each row, arches across, slats along (P1060263, PikiWiki_Israel_13159 and 13160; the western one stands on square stones)
def pergola(x0, x1, z0, z1, stones):
    rows = np.linspace(z0, z1, 3); H = max(ground(x, z) for x in (x0, x1) for z in rows) + 2.42; c, half, e = (x0 + x1) / 2, (x1 - x0) / 2, np.linspace(x0 - .22, x1 + .22, 13); arch = lambda x: H + .13 + .72 * (1 - ((x - c) / (half + .25)) ** 2)
    for x in (x0, x1):
        for z in rows:
            g = ground(x, z); post(x, g, z, .10)
            if stones: g += .5; top(block('ashlar', (x - .22, z), (x + .22, z), -.22, .22, g - .7, g, STONE, 5.3, x + z, .01), g)
            turned(x, g, z, [(.11, 0), (.11, .05), (.075, .07), (.075, H - g - .30), (.10, H - g - .27), (.075, H - g - .24), (.10, H - g - .19), (.075, H - g - .15), (.12, H - g - .04), (.12, H - g)], WHITE * .82, 12)
        block('plain', (x, z0 - .30), (x, z1 + .30), -.05, .05, H, H + .13, WHITE, bottom=True)
        for z in rows: block('plain', (x - .30, z), (x + .30, z), -.035, .035, H + .02, H + .12, WHITE, bottom=True)
    for z in rows:
        for p, q in zip(e, e[1:]): block('plain', (p, z), (q, z), -.03, .03, (arch(p) - .07, arch(q) - .07), (arch(p) + .03, arch(q) + .03), WHITE, bottom=True, ends=False)
    for x in np.linspace(x0 - .16, x1 + .16, 24): block('plain', (x, z0 - .24), (x, z1 + .24), -.022, .022, arch(x) + .03, arch(x) + .07, WHITE, bottom=True)


# ---- Plants, from the twigs that trees.py drew
def stand(t, at, tint, turn=0., kind='bark', color=(.5, .5, .5)):  # a grown tree, turned, in its place
    T = np.array([[np.cos(turn), 0, -np.sin(turn)], [0, 1, 0], [np.sin(turn), 0, np.cos(turn)]])
    for q, light, n in t.cards:
        p = np.array([k for k, _ in q]) @ T + at; uv = np.array([k for _, k in q]); n = np.repeat((np.asarray(n) @ T)[None], 3, 0)
        for f in ([0, 1, 2], [0, 2, 3]): m.face('leaf', p[f], np.asarray(tint) * light, n[0], uv[f], n)
    for p, n, f in t.wood:
        uv = np.stack([np.arctan2(n[:, 2], n[:, 0]) / 6.2832, p[:, 1] * .6], 1); p = p @ T + at; n = n @ T
        for q in f:
            for k in ([0, 1, 2], [0, 2, 3]) if q[3] >= 0 else ([0, 1, 2],):
                k = q[k]; g = uv[k].copy(); g[:, 0] = g[0, 0] + (g[:, 0] - g[0, 0] + .5) % 1 - .5; m.face(kind, p[k], color, n[k].sum(0), g, n[k])


def shrub(x, z, r, h, kind='carob', tint=(.62, .74, .52), y=None, much=190):  # a dome of twigs, dense outside
    t = Tree(int(abs(x * 71 + z * 131)) + 3); g = t.r
    for _ in range(int(much * r * (r + h))):
        a, up = g.random() * 6.283, g.random() ** .8; ring = np.sqrt(max(0, 1 - up * up)); d = np.array([np.cos(a) * ring, up, np.sin(a) * ring]); p = d * [r, h, r] * (.45 + .4 * g.random())
        go = d * .8 + [0, .45, 0] + g.normal(0, .3, 3); face = unit(d + [0, .3, 0] + g.normal(0, .35, 3)); t.card(kind, p, go - face * (go @ face) * .8, face, (.30 + .16 * g.random()) * min(1.3, .55 + r), .34 + .62 * up); t.cards[-1] = (*t.cards[-1][:2], unit(d + [0, .35, 0]))
    stand(t, P(x, ground(x, z) if y is None else y, z), tint)


def robinia(seed, h):  # a slim trunk and an open, light crown high up
    t = Tree(seed); r = t.r; lean = r.normal(0, .03, 2) * h; fork = np.array([lean[0], h * .33, lean[1]]); R = h * .0155; t.tube([[0, -.12, 0], [0, .08 * h, 0], fork * [.6, .62, .6], fork], [R * 1.5, R * 1.1, R, R * .95], 8)
    crown = np.concatenate([blob(r, 60, (np.cos(a) * h * w + lean[0], h * y, np.sin(a) * h * w + lean[1]), np.array([.17, .12, .17]) * h) for a, w, y in ((r.random(), .16, .58), (2.2, .19, .66), (4.1, .17, .62), (1.2, .06, .80), (5.2, .10, .90))])
    g = t.grow([(fork * [1, .97, 1], None)], crown, h * .062, h * .040, h * .6); t.branches(*g, R * .95, .48, 6, h * .0032); leaf_out(t, 'carob', *g, np.array([lean[0], h * .70, lean[1]]), np.array([.36, .30, .36]) * h, 1250, .60, 6, .1); return t


def eucalyptus(seed, h):  # two huge pale trunks from one foot, the leaves hang (PikiWiki_Israel_17416, Mazkeret_Moshe_P2080023.JPG)
    t = Tree(seed); r = t.r
    for s in (-1, 1):
        fork = np.array([s * h * .085, h * .36, s * h * .03]); R = h * .023; t.tube([[s * R * .7, -.15, 0], [s * R * .9, h * .02, 0], [s * h * .030, h * .10, s * h * .004], [s * h * .050, h * .20, s * h * .016], fork * [.95, .80, .8], fork], [R * 1.9, R * 1.35, R * 1.08, R * .98, R * .85, R * .75], 11)
        crown = np.concatenate([blob(r, 46, (s * h * .10 + np.cos(a) * h * w, h * y, np.sin(a) * h * w), np.array([.12, .13, .12]) * h) for a, w, y in ((r.random(), .10, .56), (2.1, .13, .68), (4.0, .12, .62), (1.0, .05, .82), (5.0, .07, .92))])
        g = t.grow([(fork * [1, .97, 1], None)], crown, h * .062, h * .042, h * .6); t.branches(*g, R * .8, .5, 6, h * .0030); leaf_out(t, 'olive', *g, np.array([s * h * .10, h * .70, 0]), np.array([.30, .34, .30]) * h, 420, 1.9, 6, -1.1)
    return t


def palm(x, z, h=1.1):  # a young date palm: its leaves hang over the western gate (Panoramax a89f9746), its trunk is rough with the cut stems of old ones
    y = ground(x, z); r = np.random.default_rng(8); post(x, y, z, .2); bark, cut = np.array([.17, .125, .08]), np.array([.36, .28, .17]); green, straw = paint(0x6F8A55), np.array([.42, .33, .16]); rows, n = 8, 14
    def ring(q, R, out, high): a = (np.arange(n + 1) + q) * 2 * np.pi / n; w = np.where(np.arange(n + 1) % 2, R, R + out); return np.stack([x + np.cos(a) * w, np.full(n + 1, y + high), z + np.sin(a) * w], 1)
    low = ring(0, .145, 0, -.05)
    for k in range(rows):  # one row of stems over the other, half a stem aside
        up = ring(k % 2, .165, .05, h * (k + 1) / rows - .015); back = ring((k + 1) % 2, .145 if k < rows - 1 else .07, 0, h * (k + 1) / rows + .01 * (k == rows - 1))
        for e in range(n): out = up[e] + up[e + 1] - 2 * P(x, y + h, z); m.face('plain', [low[e], low[e + 1], up[e + 1], up[e]], bark * r.uniform(.75, 1.3), out * [1, 0, 1]); m.face('plain', [up[e], up[e + 1], back[e + 1], back[e]], cut * r.uniform(.7, 1.15), UP)
        low = back
    for k in range(36):  # the oldest leaves hang, the young ones stand
        t = k / 35; a = k * 2.39996 + r.normal(0, .12); d, side = P(np.cos(a), 0, np.sin(a)), P(-np.sin(a), 0, np.cos(a)); rise = -.10 + 1.45 * t ** .8; long = r.uniform(2.0, 2.4) * (1 - .25 * t ** 6); q = P(x, y + h - .06 + .10 * t, z) + d * .05; line, ways = [q], []
        for j in range(7): way = d * np.cos(rise) + UP * np.sin(rise); q = q + way * long / 7; line.append(q); ways.append(way); rise -= (1.35 - .6 * t) / 7 * (.5 + j / 6)
        for j in range(7): w0, w1 = (.021 * (1 - i / 7) + .003 for i in (j, j + 1)); m.face('grass', [line[j] - side * w0, line[j] + side * w0, line[j + 1] + side * w1, line[j + 1] - side * w1], green * 1.15, np.cross(side, ways[j]) * (1 if np.cross(side, ways[j])[1] > 0 else -1) + UP * .01)
        for u in np.linspace(.17, .995, 20):
            j = min(6, int(u * 7)); p = line[j] + (line[j + 1] - line[j]) * (u * 7 - j); f = ways[j]; nor = np.cross(f, side); nor = nor if nor @ (UP * np.cos(rise) + d * .2) > 0 else -nor; l = .42 * np.sin(np.pi * (.20 + .72 * (u - .17) / .83)); old = max(0, 1 - k / 2.5) * min(1, .4 + u)
            for s in (-1, 1): go = unit(f * (.5 + .5 * u) + side * s * .8 + nor * r.normal(.36, .15)); tip = p + go * l - UP * l * .10; m.face('grass', [p - f * .027, p + f * .027, tip], (green * (1 - old) + straw * old) * r.uniform(.74, 1.14), nor + side * s * .3)


def weeds(x0, z0, x1, z1, many):  # after the first rains every bed in the city is green
    r = np.random.default_rng(int(abs(x0 * 13 + z0 * 7)) + 1)
    for _ in range(many):
        x, z = r.uniform(x0, x1), r.uniform(z0, z1); y = ground(x, z); green = paint(0x5E7D3A) * r.uniform(.7, 1.25)
        if x < west(z) + .5: continue                    # under the wall
        for _ in range(4): a = r.random() * 6.283; d = P(np.cos(a), 0, np.sin(a)); s = P(-d[2], 0, d[0]) * .006; f = P(x, y - .01, z) + d * .03 * r.random(); m.face('grass', [f - s, f + s, f + d * .07 * r.random() + UP * r.uniform(.05, .15)], green, UP + d)


# ================ the pitch is level: where the slope is higher, the ground goes down with it, in the rules and in the picture. First of all, so that everything is built on the same heights
g, h = rules['ground'], place.h; x, z = np.meshgrid(np.arange(h.shape[1]) + g['x'], np.arange(h.shape[0]) + g['z']); q = (x >= 1) & (x <= 13) & (z >= -59) & (z <= -39); h[q] = np.minimum(h[q], LEVEL - .02); g['h'] = [round(float(v), 3) for v in h.ravel()]
for name, (v, i) in m.parts.items():
    if name.startswith('ground.'): p = v['p']; q = (p[:, 0] > -.5) & (p[:, 0] < 14.6) & (p[:, 2] > -60.5) & (p[:, 2] < -37.5); p[q, 1] = np.minimum(p[q, 1], place.ground(p[q][:, [0, 2]].astype(float)))

# ================ what stands there now goes: the old drum of a well with its seats, washing between two trees, four trees
def inside(q, grow=0.):  # between the two lanes, from the passage at the climb house to the house on the north
    x, z = q[..., 0], q[..., 1]; return (x > west(z) - .12 - grow) & (x < west(z) + 17.92 + grow) & (z < SOUTH + .3 + grow) & (z > -67.1 + (x + .5) * .0225 + .40)
stay = sorted(t for t in rules['trees'] if min(np.hypot(t[0] - x, t[2] - z) for x, z in ((3.64, -28.76), (11.93, -30.97))) < .6)   # the two trees that carry a cat remain
crown = lambda c, t: np.hypot(c[:, 0] - t[0], c[:, 2] - t[2]) < np.where(c[:, 1] - t[1] > 1.4, 3.05, 1.1)
for name, (v, i) in list(m.parts.items()):
    kind = name.split('.')[0]; p = v['p'][i].astype(float); c = p.mean(1); q = inside(c[:, [0, 2]])
    if kind in ('ground', 'hill', 'facade', 'sky', 'water') or not q.any(): continue
    if kind in ('leaf', 'bark'):
        for t in stay: q &= ~crown(c, t)
    else:                                                # whole things only: a cable that crosses the park stays
        near = np.flatnonzero(inside(c[:, [0, 2]], 6)); part = joined(p[near]); out = np.zeros(part.max() + 1, bool); np.logical_or.at(out, part, ~q[near]); q[near] &= ~out[part]
    if q.any(): m.drop(name, q)
rules['solids'] = [s for s in rules['solids'] if not inside(np.array([s[0], s[2]]))]
rules['houses'] = [h for h in rules['houses'] if h['rim'] or h['tris'] or not inside(np.mean(h['p'], 0))]
rules['trees'] = [t for t in rules['trees'] if t in stay or not inside(np.array([t[0], t[2]]))]
# the ground under the drum had been taken out, as nobody saw it there: whole metres are laid again
full = np.zeros((40, 20)); net = lambda p: np.floor(p.mean(1)[:, [0, 2]] - (-1, -66)).astype(int)
for name, (v, i) in m.parts.items():
    if name.startswith('ground.'): t = v['p'][i].astype(float); c = net(t); q = (c >= 0).all(1) & (c < (20, 40)).all(1); u, w = (t[q, k] - t[q, 0] for k in (1, 2)); np.add.at(full, (c[q, 1], c[q, 0]), abs(u[:, 0] * w[:, 2] - u[:, 2] * w[:, 0]) / 2)
z, x = np.mgrid[-66:-26, -1:19]; bare = (full < .99) & inside(np.stack([x, z], -1) + .5)
for name, (v, i) in list(m.parts.items()):
    if name.startswith('ground.'): c = net(v['p'][i].astype(float)); q = (c >= 0).all(1) & (c < (20, 40)).all(1); q[q] = bare[c[q, 1], c[q, 0]]; m.drop(name, q)
for z, x in np.argwhere(bare) + (-66, -1): m.face('ground', [P(u, ground(u, w), w) for u, w in ((x, z), (x + 1, z), (x + 1, z + 1), (x, z + 1))], np.ones(3), UP)

# ================ the edge. The gate to the playground is made after the two of the square: where the real one is, is not known
low(W(-25.7), W(-30), -1); gate(W(-30), W(-32.4), -1, 1.75); low(W(-32.4), W(-57.9), -1); low(W(-57.9), W(-64), -1, tiers=TIERS); gate(W(-64), W(-66.35), -1)
low(E(-37.05), E(-54.6), 1); low(E(-54.6), E(-64), 1, tiers=TIERS); gate(E(-64), E(-66.35), 1)
low((.62, SOUTH - .02), (4.5, SOUTH + .07), 1); low((7.1, SOUTH + .12), (9.5, SOUTH + .18), 1)

# ================ the yard in the south-east corner: a low pale wall to the park and a white sunshade (Esri aerial picture), bars with blue cloth to the lane (P1060263, at its far end). What else is in it is not known
low((9.5, -36.9), (9.5, -29.6), 1, .48, .36); low((9.5, -28.4), (9.5, SOUTH + .18), 1, .48, .36); low((9.86, -36.9), (16.95, -36.9), -1, .48, .36)
low((9.9, SOUTH + .19), (17.86, SOUTH + .33), 1, .48, .36)
for a, b in ((E(-36.95), E(-25.6)),):
    n = 5; q = [np.add(a, np.subtract(b, a) * k / n) for k in range(n + 1)]
    for p, r in zip(q, q[1:]):
        y = ground(*((p + r) / 2)); fence(p, r, y - .05, [(.12, 2.05, 0)], 1.2); e, _ = way(p, r)
        l = np.linalg.norm(r - p); o = left(e); u = np.linspace(.04, l - .04, 40); slack = np.abs(np.sin(u / l * np.pi * 5)) ** .7; deep = -.024 - .035 * slack * dice.uniform(.5, 1) - .006 * np.sin(u * 23 + p[1]); hem = y + .15 + .02 * slack; blue = paint(0x2F62B8) * dice.uniform(.9, 1.05)
        c = [np.stack([p + e * a + o * d for a, d in zip(u, deep * (1 - .5 * k))]) for k in range(2)]; nor = unit(np.stack([np.gradient(-deep, u), np.ones(40)], 1)); nor = nor[:, :1] * e + nor[:, 1:] * o; nor = np.stack([nor[:, 0], 0 * u, nor[:, 1]], 1)
        for i in range(39):
            for s in (1, -1): m.face('plain', [at3(c[0][i], hem[i]), at3(c[0][i + 1], hem[i + 1]), at3(c[1][i + 1], y + 1.94), at3(c[1][i], y + 1.94)], blue, at3(o, 0) * s, n=nor[[i, i + 1, i + 1, i]] * s)
        for q_ in np.linspace(.04, l - .04, 6): block('plain', p + e * (q_ - .008), p + e * (q_ + .008), -.03, .018, y + 1.90, y + 1.915, WHITE, bottom=True)
x, z = 14.9, -33.0; y = ground(x, z); c = [np.array([x + a, z + b]) for a, b in ((-1.35, -1.35), (1.35, -1.35), (1.35, 1.35), (-1.35, 1.35))]
for a, b in zip(c, c[1:] + c[:1]): top(block('wood', a, b, -.08, .08, y - .15, y + .22, SLATS * 1.5, 1.6, dice.random(), .01), y + .22)   # a sandpit in its shade
top(block('plaster', (x - 1.27, z), (x + 1.27, z), -1.27, 1.27, y - .1, y + .10, SAND, 1.1, .2, ends=False), y + .10)
pole(x, y + .10, z, .026, 2.53, WHITE); post(x, y, z, .04); a = np.arange(9) / 8 * 2 * np.pi + .2; ring = np.stack([x + np.cos(a) * 1.35, np.full(9, y + 2.16), z + np.sin(a) * 1.35], 1); linen = paint(0xE9E7E0)
for k in range(8):
    for s in (1, -1): m.face('plain', [P(x, y + 2.60, z), ring[k], ring[k + 1]], linen * (1 if s > 0 else .8), UP * s); m.face('plain', [ring[k], ring[k + 1], ring[k + 1] - [0, .16, 0], ring[k] - [0, .16, 0]], linen, P(np.cos(a[k] + .39), 0, np.sin(a[k] + .39)) * s)

# ================ the ball pitch: green turf and white lines, a low pale wall round it, bars below and a net above on tall posts, round lights (aerial picture, P1060264, OpenStreetMap)
spot = lambda u, v: (S * (1 - u) + Q * u) * (1 - v) + (O * (1 - u) + N * u) * v
for i in range(12):
    for j in range(20): c = [spot((i + a) / 12, (j + b) / 20) for a, b in ((0, 0), (1, 0), (1, 1), (0, 1))]; m.face('plaster', [at3(q, LEVEL) for q in c], TURF * dice.uniform(.88, 1.12), UP, np.array(c) / .9)
for j in range(5): top([spot(0, j / 5), spot(1, j / 5), spot(1, (j + 1) / 5), spot(0, (j + 1) / 5)], LEVEL)      # in strips, so that solids.py keeps those within reach
def line(a, b, w=.04): e, long = way(a, b); c = [a + e * u + left(e) * s for u, s in ((-w, -w), (long + w, -w), (long + w, w), (-w, w))]; m.face('plaster', [at3(q, LEVEL + .004) for q in c], np.array([1.3, 1.32, 1.28]), UP, np.array(c) / .9)
for a, b in (((.05, .06), (.95, .06)), ((.95, .06), (.95, .94)), ((.95, .94), (.05, .94)), ((.05, .94), (.05, .06)), ((.05, .5), (.95, .5)), *(k for v, d in ((.06, .15), (.94, -.15)) for k in (((.28, v), (.28, v + d)), ((.28, v + d), (.72, v + d)), ((.72, v + d), (.72, v))))): line(spot(*a), spot(*b))
a = np.linspace(0, 2 * np.pi, 25); c = spot(.5, .5) + 1.7 * np.stack([np.cos(a), np.sin(a)], 1)
for p, q in zip(c, c[1:]): line(p, q)


def net(a, b, r=.0032, color=paint(0xCFD3D0)):  # a string: a flat ribbon, seen from both sides
    e = unit(b - a); w = np.cross(e, UP); w = unit(w) * r if np.linalg.norm(w) > .05 else P(r, 0, 0); f = np.cross(e, w)
    for s in (1, -1): m.face('plain', [a - w, a + w, b + w, b - w], color, f * s)


def web(a, b, y0, y1, step, r, color):  # an upright net. The upright strings hang on two bands of 3 cm, so that solids.py finds one body where a cat meets it
    e, long = way(a, b); o = left(e); n = max(2, round(long / step)); at = lambda u, w, y: at3(np.asarray(a) + e * u + o * w, y); u = np.arange(n + 1) * (long - 2 * r) / n
    for y, t in ((y0, DOWN), (y1, UP)): m.face('plain', [at(0, .03, y), at(long, .03, y), at(long, 0, y), *(at(v, 0, y) for v in u[::-1])], color, t)
    for v in u:
        for s in (1, -1): m.face('plain', [at(v, 0, y0), at(v + 2 * r, 0, y0), at(v + 2 * r, 0, y1), at(v, 0, y1)], color, at3(o, 0) * s)
    for y in np.arange(y0 + step, y1 - step * .4, step): net(at(0, 0, y), at(long, 0, y), r, color)


def goal(v, back):  # three metres by two, blue pipes (P1060264); how its net hangs is not known
    e, _ = way(spot(0, v), spot(1, v)); o = left(e) * back; c = spot(.5, v); y = LEVEL; p = lambda u, w, h: at3(c + e * u + o * w, y + h); q = lambda u, w: c + e * u + o * w; pipe, cord, deep = paint(0x2C5DA8), paint(0xCFD3D0), .95
    for s in (-1.54, 1.54):
        upright(c + e * s, y, y + 2.08, .04, pipe, 0); post(*p(s, 0, 0), .05); web(q(s, .04), q(s, deep - .01), y + .11, y + 2.04, .13, .0032, cord)
        for a, b in (((.04, 2.04), (deep, 2.04)), ((deep, 2.056), (deep, 0)), ((.04, .03), (deep, .03))): bar(m, p(s, *a), p(s, *b), .016, pipe, 'plain', 5)
        for w in (.2, .4, .6, .8, .95): post(*p(s, w, 0), .05)
    block('plain', c - e * 1.5, c + e * 1.5, -.04, .04, y + 2.0, y + 2.08, pipe, bottom=True); web(q(-1.54, deep), q(1.54, deep), y + .11, y + 2.04, .13, .0032, cord)   # a hand over the turf: lower it would count as a part of the pitch
    for h in (2.04, .03): bar(m, p(-1.54, deep, h), p(1.54, deep, h), .016, pipe, 'plain', 5)
    for u in np.linspace(-1.4, 1.4, 21): net(p(u, .02, 2.06), p(u, deep, 2.05))
    for w in np.arange(.14, deep, .13): net(p(-1.54, w, 2.05), p(1.54, w, 2.05))
    for u in np.linspace(-1.4, 1.4, 15): post(*p(u, deep, 0), .05)


HIGH = LEVEL + 5.; door = spot(.09, 0), spot(.20, 0)      # where its real gate is, is not known: here the ground outside is as high as the turf
for a, b, corner, wide in ((S, door[0], .24, .42), (door[1], Q, 0, .42), (Q, N, .42, .42), (N, O, .42, .30), (O, S, .30, .30)):   # wide enough to walk along outside the bars
    n = max(1, round(way(a, b)[1] / 3.4)); q = [np.add(a, np.subtract(b, a) * k / n) for k in range(n + 1)]; e, long = way(a, b); o = left(e)
    for k, (p, r) in enumerate(zip(q, q[1:])):           # a kerb outside the turf, and the fence in its middle
        y = max(LEVEL + .12, *(ground(*(v - o * w)) + .08 for v in (p, r) for w in (0, wide))); foot = min(ground(*(v - o * w)) for v in (p, r) for w in (0, wide)) - .15; s = p - e * corner * (not k)
        block('ashlar', s, r, .01 - wide, -.01, min(foot, LEVEL - .1), y - .06, STONE, COURSE, dice.random()); top(block('plaster', s, r, -wide, 0, y - .06, y, COPING * dice.uniform(.92, 1.03), 1.5, dice.random(), .008), y); p, r = p - o * .07, r - o * .07
        panel(p + e * .012, r - e * .012, y + .105, y + 1.42, WHITE * .80, rail=.028); web(p, r, y + 1.5, HIGH, .30, .0035, STEEL * .75)
        for v in (p, r) if k == n - 1 else (p,): pole(v[0], y, v[1], .038, HIGH - y, STEEL * .8); post(*at3(v, y), .05)
        for h in (y + 1.5, HIGH - .02): bar(m, at3(p, h), at3(r, h), .018, STEEL * .8, 'plain', 5)
e, long = way(*door); o = left(e); d = np.cos(1.9) * e - np.sin(1.9) * o; p = door[0] - o * .48
panel(p + d * .06, p + d * 1.30, LEVEL + .10, LEVEL + 1.55, WHITE * .80); top(block('plaster', *door, -.42, 0, LEVEL - .3, LEVEL + .005, COPING * .9, 1.5, .4), LEVEL + .005)   # it stands open
goal(.06, -1); goal(.94, 1)
for q in PITCH:                                           # round floodlights on the corner posts
    c = at3(q, HIGH + .05); d = unit(at3(spot(.5, .5) - q, -5)); bar(m, c, c + d * .10, .19, STEEL * .7, 'plain', 14); bar(m, c + d * .10, c + d * .112, .17, paint(0xF4F1E6), 'plain', 14); lamps.append((c + d * .11, .175, paint(0xF4F1E6)))

# ================ the square behind the two gates, and its raised bed
x = E(-61)[0] - .63; pergola(x - 3.7, x, -63.7, -59.75, False); low((E(-63.8)[0] - .50, -63.52), (x - 3.95, -63.52), 1, wide=.36, y=ground(E(-61)[0], -61) + .62); x = W(-61)[0] + .72; pergola(x, x + 3.6, -63.7, -59.75, True)
c = [np.array(q) for q in ((5.4, -61.4), (11.4, -61.4), (11.4, -64.4), (5.4, -64.4))]; BED = ground(5.4, -64.4) + .36
for a, b in zip(c, c[1:] + c[:1]): low(a, b - way(a, b)[0] * .30, 1, wide=.30, y=BED + .04)
c = [(5.6, -61.6), (11.2, -61.6), (11.2, -64.2), (5.6, -64.2)]; m.face('ground', [at3(q, BED) for q in c], np.ones(3), UP); top([(5.7, -61.7), (11.1, -61.7), (11.1, -64.1), (5.7, -64.1)], BED)
bench(8.4, -61.0, (0, 1)); bin_(10.2, -60.8); lamp(4.7, -60.7)


# ================ the playground is on the map; what stands in it is not known. Everything here carries a cat
def slide(x, z):                                          # four rises of 22 cm, a deck, a slide of 26 degrees, a roof
    y = ground(x, z); deck = y + .90; red, yellow, blue, green, board = paint(0xB23A2B), paint(0xD9A62B), paint(0x2D5F9E), paint(0x3E6B4A), np.array([.74, .62, .46])
    for a in (-.6, .6):
        for b in (-.6, .6): block('plain', (x + a - .045, z + b), (x + a + .045, z + b), -.045, .045, y - .05, y + 2.32, green); post(x + a, y, z + b, .05); post(x + a, y + 1.2, z + b, .05)
    block('wood', (x - .555, z), (x + .555, z), -.555, .555, deck - .05, deck, board, 1.4, .1, .006, True)
    for a in np.linspace(-.405, .405, 4):
        for b in np.linspace(-.405, .405, 4): post(x + a, deck - .1, z + b, .13, .1)                     # a cat can also pass below
    for k in (1, 2, 3): a = x - .60 - .32 * (4 - k); h = y + .225 * k; top(block('wood', (a, z), (a + .32, z), -.42, .42, h - .045, h, board, 1.4, .3 + k * .2, .006, True), h)
    for s in (-.45, .45):
        q = [P(x - 1.56, y + .02, z + s), P(x - .60, y + .69, z + s), P(x - .60, y + .90, z + s), P(x - 1.56, y + .225, z + s)]
        for t in (-1, 1): m.face('plain', [v + [0, 0, t * .02] for v in q], blue, P(0, 0, t))
        for a, b, d in ((0, 1, P(1, -1, 0)), (2, 3, P(-1, 1, 0)), (3, 0, P(-1, 0, 0))): m.face('plain', [q[a] - [0, 0, .02], q[b] - [0, 0, .02], q[b] + [0, 0, .02], q[a] + [0, 0, .02]], blue, d)
    x0, x1, x2, y0, y1 = x + .55, x + 2.05, x + 2.39, deck, y + .20; w = .24
    for a, b, h0, h1 in ((x0, x1, y0, y1), (x1 + .002, x2, y1 - .001, y1 - .001)):
        block('plain', (a, z), (b, z), -w, w, (h0 - .014, h1 - .014), (h0, h1), yellow, bottom=True)                       # one closed sheet: solids.py measures its slope
        for s in (-w, w):
            for t in (-1, 1): m.face('plain', [P(u, h + d, z + s + t * .012) for u, h, d in ((a, h0, -.03), (b, h1, -.03), (b, h1, .13), (a, h0, .13))], yellow * .9, P(0, 0, t))
            m.face('plain', [P(u, h + .13, z + s + d) for u, h, d in ((a, h0, -.012), (b, h1, -.012), (b, h1, .012), (a, h0, .012))], yellow * .9, UP)
    for s in (-.2, .2): bar(m, P(x1 + .2, y - .05, z + s), P(x1 + .2, y1 - .02, z + s), .02, STEEL, 'plain', 6)
    for a in np.arange(x0 - .11, x2 - .04, .07): post(a, y, z, .13, min(.90, max(y1 - y, .90 - (y0 - y1) / (x1 - x0) * (a + .165 - x0))))
    for s, color in ((-.6, red), (.6, blue)):             # a low board on each open side and bars over it, so that one sees the cat on the deck from behind
        block('plain', (x - .55, z + s), (x + .55, z + s), -.016, .016, deck + .08, deck + .32, color, bottom=True); panel((x - .55, z + s), (x + .55, z + s), deck + .36, deck + .80, color)
    for s in (-1, 1):                                     # two boards for a roof
        block('plain', (x, z + s * .001), (x, z + s * .8), -.78, .78, (y + 2.70, y + 2.22), (y + 2.72, y + 2.24), red, bottom=True)


def stump(x, z, h, r):
    y = ground(x, z); n = 12; a = np.arange(n) / n * 2 * np.pi; p, q, t = (np.stack([x + np.cos(a) * r * k, np.full(n, y + up), z + np.sin(a) * r * k], 1) for up, k in ((-.1, 1), (h - .012, 1), (h, .93)))
    for k in range(n):
        j = (k + 1) % n; d = P(np.cos(a[k] + .26), 0, np.sin(a[k] + .26)); m.face('wood', [p[k], p[j], q[j], q[k]], np.array([.40, .30, .20]), d, [(k * .1, 0), (k * .1 + .1, 0), (k * .1 + .1, h * .6), (k * .1, h * .6)]); m.face('wood', [q[k], q[j], t[j], t[k]], np.array([.70, .55, .36]), d + UP, [(0, 0), (.1, 0), (.1, .02), (0, .02)])
    m.face('wood', t, np.array([.86, .70, .48]), UP, t[:, [0, 2]] * .8); post(x, y, z, r, h)


def rider(x, z, yaw):                                     # a little fish on a spring
    y = ground(x, z); e = np.array([np.cos(yaw), -np.sin(yaw)]); o = left(e); c = np.array([x, z]); at = lambda u, h, w: at3(c + e * u + o * w, y + h); a = np.linspace(0, 10 * np.pi, 41); blue = paint(0x2C7F9C)
    for p, q in zip(a, a[1:]): bar(m, *(at(np.cos(k) * .075, .05 + k / a[-1] * .26, np.sin(k) * .075) for k in (p, q)), .011, DARK, 'plain', 4)
    block('plain', c - e * .15, c + e * .15, -.15, .15, y - .02, y + .05, DARK); block('plain', c - e * .11, c + e * .11, -.10, .10, y + .31, y + .33, DARK, bottom=True)
    fish = [(-.52, .62), (-.36, .52), (-.20, .40), (.10, .36), (.34, .44), (.47, .57), (.36, .72), (.24, .80), (.17, .66), (-.16, .60), (-.36, .66), (-.50, .80)]
    for w in (-.115, .115):
        for t in (-1, 1):
            for k in ((0, 1, 10, 11), (1, 2, 9, 10), (2, 3, 8, 9), (3, 4, 5, 6), (3, 6, 7, 8)): m.face('plain', [at(*fish[i], w + t * .009) for i in k], blue, at3(o, 0) * t)
        for (u0, h0), (u1, h1) in zip(fish, fish[1:] + fish[:1]): m.face('plain', [at(u0, h0, w - .009), at(u1, h1, w - .009), at(u1, h1, w + .009), at(u0, h0, w + .009)], blue * .8, at3(e, 0) * (h1 - h0) - UP * (u1 - u0))
    top(block('plain', c - e * .19, c + e * .15, -.105, .105, y + .52, y + .55, paint(0xD9A62B), bevel=.006, bottom=True), y + .55); bar(m, at(.22, .72, -.24), at(.22, .72, .24), .014, STEEL, 'plain', 7)


slide(6.3, -32.4); rider(7.6, -30.0, .5)
for q in ((2.05, -33.05, .26, .21), (2.72, -32.55, .34, .22), (3.40, -32.85, .44, .21), (4.05, -32.40, .32, .23)): stump(*q)
a, b = np.array([5.35, -28.5]), np.array([7.75, -28.0]); y = max(ground(*a), ground(*b)) + .40; e, _ = way(a, b); top(block('wood', a, b, -.10, .10, y - .14, y, np.array([.66, .52, .36]), 1.2, .6, .012, True), y)   # a beam to balance on
for q in (a + e * .3, b - e * .3): block('wood', q - e * .07, q + e * .07, -.08, .08, ground(*q) - .1, y - .14, np.array([.45, .34, .24]), 1.2, .2)
bench(.96, -28.35, (1, .026)); bench(9.10, -31.6, (-1, 0)); bin_(.95, -33.4); lamp(.95, -34.6); lamp(13.6, -37.5)

# ================ what people of the lane put there: a flower pot on the coping, a stone trough at its foot (PikiWiki_Israel_13160), and a wooden pole for the wires (13159)
def geranium(x, y, z, r, much, seed):
    t = Tree(seed); g = t.r
    for k in range(much): a = g.random() * 6.283; d = P(np.cos(a), .9 + g.random(), np.sin(a)); t.card('carob', P(np.cos(a), 0, np.sin(a)) * r * .5, d * .6, unit(d + g.normal(0, .3, 3)), .15 + .05 * g.random(), .5 + .4 * g.random())
    stand(t, P(x, y, z), DEEP * 1.5); red = paint(0xC22B2E)
    for _ in range(much // 4): a = g.random() * 6.283; turned(x + np.cos(a) * r * g.random(), y + .11 + .07 * g.random(), z + np.sin(a) * r * g.random(), [(0, 0), (.024, .010), (.017, .026), (0, .03)], red * g.uniform(.8, 1.3), 5)
def pot(x, y, z, r, h, seed): clay = paint(0xA9603C); turned(x, y, z, [(r * .68, 0), (r * .93, h * .8), (r * 1.05, h * .8), (r * 1.05, h), (r * .86, h)], clay, 14); turned(x, y, z, [(r * .86, h), (r * .84, h - .03), (0, h - .03)], paint(0x3A2A1E), 14); geranium(x, y + h - .03, z, r, 46, seed); post(x, y, z, round(r, 2))
c = E(-37.42) + left(np.array([0., -1])) * .24; pot(c[0], ground(*E(-38.9)) + .62, c[1], .13, .22, 5)
c = E(-41.3) + [.20, 0]; y = ground(*c); block('ashlar', c + [0, .32], c - [0, .32], -.15, .15, y - .05, y + .30, STONE * 1.1, 5.3, .2, .012); block('plain', c + [0, .28], c - [0, .28], -.11, .11, y + .29, y + .302, paint(0x3A2A1E)); top([c + [-.15, .32], c + [-.15, -.32], c + [.15, -.32], c + [.15, .32]], y + .30)
for k in range(3): geranium(c[0], y + .30, c[1] - .18 + .18 * k, .10, 22, 60 + k)
x, z = W(-57.35)[0] + .66, -57.35; y = ground(x, z); turned(x, y, z, [(.115, -.1), (.105, 3), (.085, 7.6), (0, 7.62)], paint(0x6E6153), 10); post(x, y, z, .11)

# ================ a cistern head, in place of the drum: a square of two courses, a thick slab, a flat iron lid (130675_jerusalem-nahlaot_PikiWiki_Israel.jpg).
# This court had many cisterns (Hebrew Wikipedia, Mazkeret Moshe); the place of a head is not known. It stands by the corner of the great house, whose roof would have fed it
c, y = np.array([4.6, -23.6]), ground(4.6, -23.6); e = unit(np.array([1., -.06])); a, b = c - e * .5, c + e * .5
for lo, hi, grow in ((-.12, .30, 0), (.30, .60, -.008)): block('ashlar', a - e * grow, b + e * grow, -.5 - grow, .5 + grow, y + lo, y + hi, STONE, .30 / .0933, lo + .2, .016)
q = block('plaster', a - e * .05, b + e * .05, -.55, .55, y + .60, y + .78, COPING * .9, 1.5, .7, .014, True); top(q, y + .78)
rust, sheet = paint(0x6B4A36), paint(0x4A4B49); lid = .35                              # 70 cm of worn sheet metal in an iron frame, a hinge on two straps, a small handle that lies flat, a padlock
for w0, w1, u0, u1 in ((-lid - .03, -lid, -lid - .03, lid + .03), (lid, lid + .03, -lid - .03, lid + .03), (-lid, lid, -lid - .03, -lid), (-lid, lid, lid, lid + .03)): block('plain', c + e * u0, c + e * u1, w0, w1, y + .77, y + .792, rust * .8, bevel=.003)
for i in range(6):
    for j in range(6): t = dice.random(); p = [c + e * (-lid + (i + u) * lid / 3) + left(e) * (-lid + (j + v) * lid / 3) for u, v in ((0, 0), (1, 0), (1, 1), (0, 1))]; m.face('metal', [at3(v, y + .790 + .003 * np.cos((i + u - 3) * .5) * np.cos((j + w - 3) * .5)) for v, (u, w) in zip(p, ((0, 0), (1, 0), (1, 1), (0, 1)))], (sheet * (1 - t * .6) + rust * t * .6) * dice.uniform(.8, 1.1), UP)
for w in (-.20, .20): block('plain', c - e * (lid + .06), c - e * .12, w - .02, w + .02, y + .78, y + .797, rust * .7, bevel=.002); bar(m, at3(c - e * (lid + .035) + left(e) * (w - .045), y + .794), at3(c - e * (lid + .035) + left(e) * (w + .045), y + .794), .010, DARK, 'plain', 7)
grip = [c + e * u + left(e) * w for u, w in ((.20, -.06), (.27, -.06), (.27, .06), (.20, .06))]
for p, r in zip(grip, grip[1:]): bar(m, at3(p, y + .799), at3(r, y + .799), .006, DARK * 1.4, 'plain', 6)
block('plain', c + e * (lid - .01), c + e * (lid + .035), .12, .155, y + .79, y + .806, paint(0x8A7A46), bevel=.004)
top([c + e * u + left(e) * w for u, w in ((-lid - .03, -lid - .03), (lid + .03, -lid - .03), (lid + .03, lid + .03), (-lid - .03, lid + .03))], y + .792)

# ================ trees and beds. Two more of the kind that carries a cat stand where the aerial picture has the great crowns
def again(t, x, z, turn):
    T = np.array([[np.cos(turn), 0, -np.sin(turn)], [0, 1, 0], [np.sin(turn), 0, np.cos(turn)]]); y = ground(x, z); trees.append([round(v, 3) for v in (x, y, z, *t[3:])])
    for name, (v, i) in m.parts.items():
        kind = name.split('.')[0]
        if kind not in ('leaf', 'bark'): continue
        f = i[crown(v['p'][i].astype(float).mean(1), t)]
        p, n, uv, c = (v['p'][f].astype(float) - t[:3]) @ T + [x, y, z], v['n'][f][:, :, :3] / 127. @ T, v['uv'][f].astype(float), (v['c'][f][:, 0, :3] / 255.) ** 2; uv[:, :, 1] = 1 - uv[:, :, 1] if KINDS[kind][1] else uv[:, :, 1]
        for q, nor, g, k in zip(p, n, uv, c): m.face(kind, q, k, nor.sum(0), g, nor)
again(stay[1], 1.75, -35.7, 2.2); again(stay[0], 7.6, -35.7, 4.0)
grown = [robinia(5, 11.2), robinia(11, 9.4)]              # P1060263, PikiWiki_Israel_13160: in leaf, as photographed; in truth they stand bare from December to March
for k, (x, z, turn) in enumerate(((16.1, -43.6, .4), (.60, -41.6, 2.0), (15.9, -51.6, 3.7), (.36, -50.2, 5.1), (7.2, -63.0, 1.2))):
    y = BED if z < -61 else ground(x, z); stand(grown[k % 2], P(x, y, z), LIGHT * dice.uniform(.9, 1.08), turn); post(x, y, z, .15)
def drawn(d): t = Tree(0); w = np.array(d['wood']); t.wood = [(w[:, :3], w[:, 3:], np.array(d['faces']))]; t.cards = [([(np.array(p[:3]), (p[4] - 8, p[5])) for p in c[:4]], c[0][3], np.array(c[4])) for c in d['cards']]; return t
x, z = 15.9, -56.8; stand(drawn(make('cypress', 1, 8.4, True)), P(x, ground(x, z), z), (.8, .85, .75)); post(x, ground(x, z), z, .2)
for x, z, h, turn, seed in ((15.7, -83.2, 19, .7, 3), (-.4, -83.0, 17, 2.6, 8)): stand(eucalyptus(seed, h), P(x, ground(x, z), z), (1.0, 1.15, 1.02), turn, 'plaster', (1.05, .97, .84))   # behind the house on the north; the only two left of many (Hebrew Wikipedia)
for k, z in enumerate(np.arange(-38.7, -58, -1.5)):       # evergreen shrubs behind the eastern wall (P1060263, Jerusalem_Nahlaot_cat_P1060232.JPG)
    x = west(z) + 16.72 + .1 * np.sin(k * 2.3)
    if min(abs(z + 43.6), abs(z + 51.6), abs(z + 56.8)) > .7: shrub(x, z, .50 + .12 * np.sin(k * 1.7), 1.0 + .2 * np.sin(k * 2.9), tint=DEEP * dice.uniform(.85, 1.15))
for k, z in enumerate(np.arange(-34.2, -57.5, -1.9)):     # the strip behind the western one is narrow
    if min(abs(z + 41.6), abs(z + 50.2)) > .6: shrub(west(z) + .80, z, .30, .85 + .2 * np.sin(k * 2.1), *((('carob', DEEP), ('pine', GREY), ('olive', GREY))[k % 3]))
for z in np.arange(-26.6, -36.4, -1.9): shrub(west(z) + 17.1, z, .48, 1.2, tint=DEEP * dice.uniform(.85, 1.15))
for x in (1.5, 2.2, 2.95, 3.7, 7.9, 8.6): shrub(x, SOUTH - .85, .36, .55, 'pine', GREY, much=330)                                   # rosemary, as two houses further south (P2080022)
for x in (10.6, 11.4, 12.2, 13.0): shrub(x, -36.1, .36, .55, 'pine', GREY, much=330)
for x in (4.9, 5.9, 11.3, 12.1): shrub(x, -59.62, .42, .9, tint=DEEP)
for x, z, r, h, q in ((9.7, -62.9, .75, 1.1, 0), (8.6, -63.7, .5, .8, 0), (6.1, -62.2, .36, .5, 1), (7.0, -62.0, .36, .5, 1), (10.8, -62.1, .36, .5, 1), (6.0, -63.7, .5, .8, 0)): shrub(x, z, r, h, *((('carob', DEEP), ('pine', GREY))[q]), y=BED)
t = Tree(77); g = t.r                                     # a climber on the railing beside the western gate (Panoramax a89f9746)
for _ in range(520): u, h, n = g.random() ** 1.3, g.random() ** .8, P(-1 if g.random() < .6 else 1, .3, g.normal(0, .3)); t.card('carob', P(west(-58 - u * 3) + .33 + n[0] * .06, ground(-.9, -58 - u * 3) + .55 + h * 1.9, -63.9 + u * 3.2), P(n[0] * .3, -.5 + h * .3, g.normal(0, .8)), unit(n), .24, .45 + .5 * h)
stand(t, P(0, 0, 0), DEEP * 1.1); palm(1.5, -66.2)
for q in ((15.6, -58.2, 17.0, -38.4, 330), (-.3, -58.0, .7, -38.6, 110), (.6, -36.6, 1.4, -33.0, 40), (8.4, -36.6, 9.3, -31.2, 60), (3.1, -29.4, 4.3, -28.2, 40), (1.2, -36.3, 2.4, -35.1, 30), (.7, -26.7, 4.4, -26.0, 60), (7.3, -26.7, 9.3, -26.0, 40), (16.2, -36.4, 17.0, -26.0, 60), (10.0, -36.5, 13.8, -35.7, 50), (4.7, -60.0, 12.2, -59.3, 70)): weeds(*q)
for x0, z0, z1 in ((16.25, -58.2, -38.5), (16.0, -58.0, -38.6), (.64, -57.8, -38.7)):                                               # black drip pipes on the beds (PikiWiki_Israel_49131)
    q = [at3((x0 + (west(z) if x0 < 1 else 0) + .04 * np.sin(z * 1.9), z), ground(x0, z) + .012) for z in np.arange(z0, z1, .9)]
    for a, b in zip(q, q[1:]): bar(m, a, b, .008, paint(0x2A2320), 'plain', 4)


# ================ into the mesh. What this tool put there before goes, face by face, and unused points with it, so a second run ends in the same bytes
mark = lambda p: (np.ascontiguousarray(p).view('<u4').reshape(-1, 9).astype(np.uint64) * np.array([3, 7919, 104729, 1299709, 15485863, 179424673, 2038074743, 22801763489, 252097800623], np.uint64)).sum(1)
before = sum(len(i) for _, i in m.parts.values()); m.settle(); cost, F = {}, []
for name in list(m.parts):
    v, i = m.parts[name]; k = m.fresh.get(name, len(v)); new = i[:, 0] >= k; old = ~new & np.isin(mark(v['p'][i]), mark(v['p'][i[new]]))
    if old.any(): m.drop(name, old); before -= old.sum(); i = m.parts[name][1]
    used, j = np.unique(i, return_inverse=True); m.parts[name] = [v[used], j.reshape(-1, 3).astype('<u4')]; kind = name.split('.')[0]; cost[kind] = cost.get(kind, 0) + new.sum()
    if name in m.fresh: m.fresh[name] = int((used < k).sum())
    if kind not in ('leaf', 'grass'): F.append(v['p'][i[i[:, 0] >= k]].astype(float))
m.parts = {k: m.parts[k] for k in sorted(m.parts) if len(m.parts[k][1])}; F = np.concatenate(F); after = sum(len(i) for _, i in m.parts.values()); print(f'{before} triangles without the park, {after - before} more with it: ' + ', '.join(f'{k} {n}' for k, n in sorted(cost.items()) if n) + f'; {len(m.parts)} pieces')

# ================ the check: a cat stands on what is drawn, two centimetres up or down at the most, on every flat top and every disc
def drawn_at(q, y):  # by every point q: how far the nearest drawn face lies from the height y, and whether something flat lies up to 30 cm over it
    lo, hi = F.min(1), F.max(1); f = F[(hi[:, 0] > q[:, 0].min()) & (lo[:, 0] < q[:, 0].max()) & (hi[:, 2] > q[:, 1].min()) & (lo[:, 2] < q[:, 1].max()) & (hi[:, 1] > y.min() - .3) & (lo[:, 1] < y.max() + .3)]
    a, b, c = f[:, 0], f[:, 1], f[:, 2]; d = (b[:, 2] - c[:, 2]) * (a[:, 0] - c[:, 0]) + (c[:, 0] - b[:, 0]) * (a[:, 2] - c[:, 2]); k = np.abs(d) > 1e-9; a, b, c, d = a[k], b[k], c[k], d[k]; off, over = np.full(len(q), 9.), np.zeros(len(q), bool)
    for s in range(0, len(q), 400):
        x, z, h = q[s:s + 400, :1], q[s:s + 400, 1:], y[s:s + 400, None]; u = ((b[:, 2] - c[:, 2]) * (x - c[:, 0]) + (c[:, 0] - b[:, 0]) * (z - c[:, 2])) / d; v = ((c[:, 2] - a[:, 2]) * (x - c[:, 0]) + (a[:, 0] - c[:, 0]) * (z - c[:, 2])) / d
        g = np.where((u > -1e-6) & (v > -1e-6) & (u + v < 1 + 1e-6), u * a[:, 1] + v * b[:, 1] + (1 - u - v) * c[:, 1] - h, 9.)
        if len(d): off[s:s + 400] = np.abs(g).min(1); over[s:s + 400] = ((g > .02) & (g < .3)).any(1)
    return off, over
def carried(q, most):  # what the rules say there: the highest top that is not over `most`
    h = np.full(len(q), -9.)
    for b in boxes:
        if b['top'] <= most: h = np.where(mend.depth(np.array(b['p']), q) < 0, np.maximum(h, b['top']), h)
    for s in rounds:
        if len(s) > 4 and s[1] + s[4] <= most: h = np.where(np.hypot(q[:, 0] - s[0], q[:, 1] - s[2]) < s[3] + .07, np.maximum(h, s[1] + s[4]), h)
    return h
bad = 0
for b in boxes + [s for s in rounds if len(s) > 4]:
    if type(b) is dict: p, y, name = np.array(b['p']), b['top'], 'top'; e, g = p[1] - p[0], p[3] - p[0]; u, v = np.meshgrid(*(np.linspace(.031, .966, max(3, int(np.hypot(*k) / .045))) for k in (e, g))); q = p[0] + u.reshape(-1, 1) * e + v.reshape(-1, 1) * g
    else: y, name = b[1] + b[4], 'disc'; a = np.arange(9) * .7; q = np.stack([b[0] + np.cos(a) * a / 6 * b[3] * .6, b[2] + np.sin(a) * a / 6 * b[3] * .6], 1)
    h = carried(q, y + .3); q, h = q[h < y + .1], h[h < y + .1]
    if len(q): off, over = drawn_at(q, h); off = np.minimum(off, drawn_at(q + .013, h)[0]); miss, much = (off > .02).mean(), over.mean(); wrong = miss > .03 or much > .3; bad += wrong; wrong and print(f'  {name} at {np.round(q.mean(0), 2)}, {y:.2f} high: {miss:.0%} of it is not drawn there, over {much:.0%} lies something else')
print(f'{len(boxes)} flat tops, {sum(len(s) > 4 for s in rounds)} discs, {sum(len(s) == 4 for s in rounds)} posts, {len(trees)} trees; {bad} tops are not where they are drawn')

# ================ light, and into the files
for name, (v, i) in m.parts.items():
    if name.startswith('plain.'):
        for c, r, color in lamps: v['e'][(np.linalg.norm(v['p'] - c, axis=1) < r) & (np.abs(v['c'][:, :3] - mend.stored(color)).max(1) < 1.5), 1] = 1
SOUP = m.soup('leaf', 'hill', 'grass')[0]; ASK = [('p', '<f4', 3), ('n', '<f4', 3), ('rays', '<i4'), ('seed', '<i4')]
for name, (v, i) in m.parts.items():                     # leaves see at least a third of the sky, as in bake.cpp
    k = m.fresh.get(name, len(v))
    if name.startswith('leaf.') and k < len(v): a = np.zeros(len(v) - k, ASK); a['p'] = v['p'][k:]; a['n'] = v['n'][k:, :3] / 127.; a['rays'] = 48; a['seed'] = np.arange(len(a)) * 7 + 1; l = m.trace('light', SOUP, a, '<f4').reshape(-1, 2); v['c'][k:, 3] = np.round(255 * np.clip(l[:, 0], .35, 1)); v['e'][k:, 0] = l[:, 1]
m.finish()

light = Image.open(data + '/ground_light.png'); px = np.array(light); n = len(px); at = (np.arange(n) + .5) / n * 124 - 62; x, z = np.meshgrid(at, at); q = np.argwhere((x > -2) & (x < 20) & (z > -62) & (z < -21))   # the shade of all this on the ground, as in bake.cpp
a = np.zeros(len(q), ASK); a['p'] = np.stack([at[q[:, 1]], place.ground(np.stack([at[q[:, 1]], at[q[:, 0]]], 1)), at[q[:, 0]]], 1); a['n'] = UP; a['rays'] = 100; a['seed'] = q[:, 0] * n + q[:, 1]
a['p'][:, 1] = np.where((np.abs(a['p'][:, 0] - 8.4) < 2.8) & (np.abs(a['p'][:, 2] + 62.9) < 1.3), BED, a['p'][:, 1]); l = m.trace('light', SOUP, a, '<f4').reshape(-1, 2); px[q[:, 0], q[:, 1], :2] = np.round(255 * np.sqrt(np.clip(l, 0, 1))); Image.fromarray(px).save(data + '/ground_light.png', optimize=True)

rules['houses'] = [h for h in rules['houses'] if h not in boxes] + boxes; rules['solids'] = [s for s in rules['solids'] if s not in rounds] + rounds; rules['trees'] = [t for t in rules['trees'] if t not in trees] + trees
json.dump(rules, open(data + '/Nahlaot.json', 'w'), separators=(',', ':'))
