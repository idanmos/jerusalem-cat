"""Balconies on the houses of Nahlaot, over the heads of people.

dress.py reads it. It opens the windows over a floor down to that floor, hangs the rest of the wall round all of it, and writes nothing if
something is in the way. For solids.py a floor is one closed body; each side of a rail is one piece of iron with common corners, 1 m tall and
3.4 cm thick, so that it stops a cat and the camera sees through it; struts are thinner than 2.8 cm, so they are no ladder of blocks.
Today solids.py measures nothing that begins more than 3.2 m above the lane, so only floors lower than that may stand in PLACES: others would be
air under a cat.

From photographs of these lanes, only looked at (commons.wikimedia.org), named beside each look below. In 115 pictures of Nahlaot: about 16 open
balconies with iron rails, 10 closed porches, 14 awnings, 8 outside stairs, washing in 7.
"""
import math
import os
import numpy as np
from shapes import box, flat, inset, quads, rim, tube

MOST = 30000                                      # triangles, all of it together
CONCRETE, STONE, RUST, BLACK = (.40, .375, .32), (.60, .52, .39), (.16, .075, .040), (.030, .030, .032)
CLAY = (.40, .16, .08)                            # by this colour green.py knows a box for flowers

def along(T, a, b):                               # from (way, y, out of it) on the line from a to b, both (u, d), into (u, y, d)
    a, b = np.array(a, float), np.array(b, float); t = (b - a) / math.dist(a, b); return np.stack([a[0] + T[..., 0] * t[0] - T[..., 2] * t[1], T[..., 1], a[1] + T[..., 0] * t[1] + T[..., 2] * t[0]], -1)
def both(*q): return quads(*q, *[p[::-1] for p in q])                            # a sheet without thickness, seen from both sides


class Balcony:
    """One of them: from u0 to u1 along its wall, its floor at the height y, d out of the wall."""
    closed, count, side = False, 0, .05
    def __init__(b, w, u, wide, y, d, r): b.w, b.u0, b.u1, b.y, b.d, b.r, b.pots = w, u - wide / 2, u + wide / 2, y, d, r, []
    def put(b, kind, T, tint, *more, **how): b.w.put(kind, T, tint, *more, **how); b.count += len(T)
    def worn(b, c, much=.16): return np.asarray(c) * (1 - much / 2 + much * b.r())

    # ---- the floor and what carries it
    def slab(b, thick, tint, kind='plaster', over=0., under=0.): b.put(kind, box(b.u0 - over, b.u1 + over, b.y - under - thick, b.y - under, -.02, b.d + over), b.worn(tint), shift=(b.r(), b.r())); b.low = b.y - under - thick
    def edge(b, high, tint):                      # the iron in which the slab was cast
        y0, y1 = b.y - high, b.y - .004; b.put('metal', np.concatenate([box(b.u0 - .012, b.u1 + .012, y0, y1, b.d, b.d + .012, 'flrtb'), box(b.u0 - .012, b.u0, y0, y1, 0, b.d - .002, 'lrtb'), box(b.u1, b.u1 + .012, y0, y1, 0, b.d - .002, 'lrtb')]), tint)
    def struts(b, n, tint, drop=1.05, wide=.05):  # angle irons from the wall to the far edge, as sheets
        for u in np.linspace(b.u0 + .12, b.u1 - .12, n) - .02:
            p, q = np.array([b.low - drop, .004]), np.array([b.low + .004, b.d - .07]); e = (q - p) / math.dist(p, q); side = np.array([e[1], -e[0]]) * wide / 2; at = lambda v, x: (x, *v)
            b.put('metal', both((at(p - side, u), at(q - side, u), at(q + side, u), at(p + side, u)), (at(p + side, u + .001), at(p + side, u + wide - .004), at(q + side, u + wide - .004), at(q + side, u + .001))), tint)
            b.put('metal', box(u - .03, u + .07, b.low - drop - .07, b.low - drop + .05, 0, .010, 'flrt'), tint)
    def corbels(b, n, tint, wide=.26, high=.30, out=.46):   # stones that were built into the wall
        for u in np.linspace(b.u0 + .32, b.u1 - .32, n):
            p = [(b.low, 0), (b.low - high, 0), (b.low - high, out * .22), (b.low - high * .84, out * .55), (b.low - high * .5, out * .84), (b.low - high * .16, out), (b.low, out)]; l, r = [(u - wide / 2, *q) for q in p], [(u + wide / 2, *q) for q in p]
            b.put('plaster', np.concatenate([[(l[0], l[i], l[i + 1]) for i in range(1, 6)], [(r[0], r[i + 1], r[i]) for i in range(1, 6)], quads(*[(l[i], r[i], r[i + 1], l[i + 1]) for i in range(1, 6)])]), b.worn(tint), scale=.8, shift=(b.r(), b.r()))
    def sides(b, out=0.): i = .025 - 2 * out * .025; return ((b.u0 + i, .004), (b.u0 + i, b.d - i - .019)), ((b.u0 + i - .017, b.d - i), (b.u1 - i + .017, b.d - i)), ((b.u1 - i, b.d - i - .019), (b.u1 - i, .004))
    def panel(b, p, q, tint, gap=.10, bar=.014, y0=.015, y1=1.02, h=.017, post=.034):   # two posts, two rails and the bars between them: one piece of iron, more than 1 m high for the camera to pass, and low enough for the shortest jump, 1.08 m
        long = math.dist(p, q); lo, hi = b.y + y0 + .02, b.y + y1 - .03; n = round((long - 2 * post) / gap); s = post + (long - 2 * post) * (np.arange(1, n) / n)
        T = [box(0, long, b.y + y0, lo, -h, h, 'flrtbk'), box(0, long, hi, b.y + y1, -h, h, 'flrtk'), box(0, post, lo, hi, -h, h, 'flrk'), box(long - post, long, lo, hi, -h, h, 'flrk')]
        under = [(x, hi, h) for x in (0, *(s - bar / 2), long)]; k = len(under) // 2; a, c = (0, hi, -h), (long, hi, -h); T.append([(a, under[i + 1], under[i]) if i < k else (c, under[i + 1], under[i]) for i in range(len(under) - 1)] + [(a, c, under[k])])
        for x in s: l, r, m = ((x - bar / 2, h), (x + bar / 2, h), (x, h - bar * .9)); T.append(quads(*[((i[0], lo, i[1]), (j[0], lo, j[1]), (j[0], hi, j[1]), (i[0], hi, i[1])) for i, j in ((l, r), (r, m), (m, l))]))
        b.put('metal', along(np.concatenate(T), p, q), tint)
    def rail(b, tint, out=0., longest=2.9, **how):
        for p, q in b.sides(out):
            n = math.ceil(math.dist(p, q) / longest); v = [np.array(p) + (np.array(q) - p) * k / n for k in range(n + 1)]; e = (np.array(q) - p) / math.dist(p, q) * .0008
            for i in range(n): b.panel(v[i] + e * (i > 0), v[i + 1] - e * (i < n - 1), tint, **how)
        if out:                                   # round feet on the side of the slab
            for (p, q) in b.sides(out):
                for s in np.linspace(.10, math.dist(p, q) - .10, 2 + (math.dist(p, q) > 1.5)): a = np.linspace(0, 2 * math.pi, 7)[:-1]; o = [(s + .030 * math.cos(x), b.y - .09 + .030 * math.sin(x)) for x in a]; b.put('metal', along(np.concatenate([box(s - .011, s + .011, b.y - .10, b.y + .015, -.011, .011, 'flrk'), rim(o, -.022, o, -.006), flat(o, -.006)]), p, q), tint)
    def rings(b, tint, y=.82, r=.045):            # rings between the two upper rails of the front
        p, q = b.sides()[1]; long = math.dist(p, q); n = round((long - .07) / .10); b.put('metal', along(box(.034, long - .034, b.y + y - .008, b.y + y + .008, .004, .012, 'ftbk'), p, q), tint); a = np.linspace(0, 2 * math.pi, 7)
        for k in range(1, n, 2): s, v = .034 + (long - .068) * (k + .5) / n, b.y + y + .008 + (.982 - y) / 2; o = [[(s + m * math.cos(x), v + m * 1.5 * math.sin(x), .008) for x in a] for m in (r, r - .011)]; b.put('metal', along(both(*[(o[1][i], o[0][i], o[0][i + 1], o[1][i + 1]) for i in range(6)]), p, q), tint)
    def boxes(b, n, tint=CLAY, out=.045, y=.84, u0=None, u1=None):   # long boxes for flowers, hung on the outside of the rail; green.py plants them. Their irons go over the rail
        u0, u1 = u0 or b.u0 + .06, u1 or b.u1 - .06; wide = (u1 - u0 - .05 * (n - 1)) / n
        for k in range(n):
            l = u0 + k * (wide + .05); b.put('plaster', box(l, l + wide, b.y + y, b.y + y + .17, b.d + out, b.d + out + .19), tint)
            b.put('metal', np.concatenate([box(x - .008, x + .008, b.y + y - .008, b.y + y - .002, b.d - .01, b.d + out + .19, 'flrtb') for x in (l + .12, l + wide - .12)]), BLACK)
    def chair(b, u, d, turn, tint, slats=None):   # of tube and thin boards, 45 cm high
        c, s = math.cos(turn), math.sin(turn); at = lambda T: np.stack([u + T[..., 0] * c + T[..., 2] * s, b.y + T[..., 1], d - T[..., 0] * s + T[..., 2] * c], -1); h, t = .19, .012
        legs = [box(x - t, x + t, 0, .435, z - t, z + t, 'flrk') for x in (-h, h) for z in (-h, h)] + [quads(*[((x + i * t, .435, -h + j * t), (x + k * t, .435, -h + l * t), (x + k * t, .86, -h - .07 + l * t), (x + i * t, .86, -h - .07 + j * t)) for i, j, k, l in ((-1, 1, 1, 1), (1, 1, 1, -1), (1, -1, -1, -1), (-1, -1, -1, 1))]) for x in (-h, h)]
        b.put('metal', at(np.concatenate(legs)), tint); b.put('plain', at(np.concatenate([box(-.215, .215, .435, .468, -.20, .215, 'flrtbk')] + [box(-.20, .20, y, y + .09, -.205 - (y - .435) * .165, -.19 - (y - .435) * .165, 'flrtbk') for y in (.60, .74)])), slats if slats is not None else tint)
    def bottle(b, u, d, tint=(.34, .35, .35)):    # gas for the kitchen, 12 kg
        a = np.linspace(0, 2 * math.pi, 11)[:-1]; ring = lambda m, y: [(u + m * math.cos(x), b.y + y, d + m * math.sin(x)) for x in a]; P = [ring(.125, .01), ring(.148, .05), ring(.148, .44), ring(.12, .52), ring(.05, .55)]
        b.put('metal', np.concatenate([quads(*[(p[(i + 1) % 10], p[i], q[i], q[(i + 1) % 10]) for i in range(10)]) for p, q in zip(P, P[1:])] + [[(P[4][0], P[4][i + 1], P[4][i]) for i in range(1, 9)]]), tint)
        b.put('metal', np.concatenate([both(*[(p[i], p[i + 1], q[i + 1], q[i]) for p, q in ((ring(.085, .53), ring(.085, .61)),) for i in (0, 1, 2, 4, 5, 6, 7)]), box(u - .015, u + .015, b.y + .55, b.y + .60, d - .015, d + .015, 'flrtk')]), np.asarray(tint) * .8)


# ---- how they look, each by its photograph
def corbelled(b):                                 # 130679 jerusalem-nahlaot, on the left: a slab on stones of the wall, and an old rail
    b.slab(.055, STONE, over=.03); b.slab(.13, STONE, under=.055); b.corbels(3, STONE); b.rail(BLACK); b.rings(BLACK); b.boxes(2, CLAY, u0=b.u0 + .10, u1=b.u0 + 1.55); b.chair(b.u1 - .34, .52, -1.2, BLACK, (.42, .25, .12))
def rusty(b):                                     # PikiWiki Israel 13160, the second one: rust all over, one box of flowers, gas
    b.slab(.09, CONCRETE); b.edge(.10, RUST); b.struts(3, RUST, .45, .045); b.rail(RUST); b.boxes(1, CLAY, u0=b.u0 + .2, u1=b.u0 + 1.15); b.bottle(b.u1 - .26, .24)
def plain(b):                                     # 130675 jerusalem-nahlaot, its upper floor
    b.slab(.14, CONCRETE); b.corbels(3, CONCRETE, .16, .22, .62); b.rail((.06, .09, .12)); b.chair(b.u0 + .30, .26, 0, (.30, .05, .04)); b.boxes(1, CLAY, u0=b.u1 - 1.1, u1=b.u1 - .15)


PROTOTYPES = [                                        # a point on the wall below its middle (x, z), how wide, how high its floor (y of the game), how far out, its look, and the pots on it: (to the right of the middle, out of the wall, what)
    (-6.43, 1.68, 2.40, 2.72, .95, corbelled, ()),   # the first that one sees
    (-23.42, -25.6, 1.90, 3.35, .95, plain, ()),
]

# This facade needs a route around the rail from the lower cabinet before shipping.
PENDING = [
    (24.70, -26.95, 1.85, 2.62, .95, rusty, ()),
]


# The prototype is opt-in until stranded kittens can descend all railings.
PLACES = PROTOTYPES if os.environ.get("CAT_BALCONIES") == "1" else []

def plan(walls, dice):
    """Each of them on its wall, before the windows are cut: w.over. What was drawn in its place goes."""
    for w in walls: w.over = []
    for x, z, wide, y, deep, look, _ in PLACES:
        at = np.array([x, z]); w = min((w for w in walls if 0 < (at - w.a) @ w.t < w.len), key=lambda w: abs((at - w.a) @ w.n)); assert abs((at - w.a) @ w.n) < .15, f'no wall at {x}, {z}'
        b = Balcony(w, float((at - w.a) @ w.t), wide, y, deep, dice((x, z), 11)); b.look = look; b.hold = (b.u0 - .06, b.u1 + .06, y - .42, y + 2.35); w.over.append(b)
        w.take(('plaster', 'wood', 'glass', 'metal', 'plain', 'leaf', 'bark', 'prop'), b.u0 - .06, b.u1 + .06, b.hold[2], b.hold[3], .004, 1.3)
def near(w, u, y): return any(b.u0 - .8 < u < b.u1 + .8 and b.y - .8 < y < b.y + 2.8 for b in w.over)   # a wire over the lane would go through it
def over(w, o): return next((b for b in w.over if b.u0 < o.mid < b.u1 and b.y + .2 < o.b < b.y + 1.7), None)   # the balcony that an opening leads to
def faults(walls, climb, opening):
    """What must hold, or nothing is written."""
    said = []
    for w in walls:
        for b in w.over:
            name = f'the balcony at {np.round(w.at((b.u0 + b.u1) / 2, 0), 1)}'; g = [w.land(u) for u in (b.u0, (b.u0 + b.u1) / 2, b.u1)]; no = lambda what: said.append(f'{name}: {what}')
            if w.holy: no('on a place of worship')
            if min(b.y - q for q in g) < 2.65 or b.low - max(g) < 2.5: no(f'only {b.low - max(g):.2f} m over the lane')
            if b.u0 < .05 or b.u1 > w.len - .05: no('round the corner')
            if abs((b.u0 + b.u1) / 2 - w.len / 2) < (b.u1 - b.u0) / 2 + .35: no('in the middle of its wall, where the way to the roof is tried')
            if w.climb and w.climb[0] - .5 < b.u1 and b.u0 < w.climb[1] + .5: no('by the way up to the roof')
            if math.dist(w.at(0, 0) + w.t * min(max((np.array(opening) - w.a) @ w.t, 0), w.len), opening) < .3: no('on the house of the opening')
            if any(w.covered(u, b.y + .5) for u in (b.u0, b.u1)): no('another house stands there')
            for o in w.open:
                mine = getattr(o, 'out', None) is b
                if not mine and o.l - .2 < b.u1 and o.r + .2 > b.u0 and o.b - .05 < b.y + .02 and o.t + .2 > b.low: no(f'it cuts a window or a door in half, u {o.l:.2f} to {o.r:.2f}')
                if mine and (o.l < b.u0 + .08 or o.r > b.u1 - .08): no('its door is wider than the floor')
                if mine and (o.turn[1] > 90 and o.l - o.half - .03 < b.u0 + b.side or o.turn[-1] > 90 and o.r + o.half + .03 > b.u1 - b.side): no(f'a shutter goes through its side, u {o.l - o.half:.2f} to {o.r + o.half:.2f} on {b.u0:.2f} to {b.u1:.2f}')
            if not b.closed and not any(getattr(o, 'out', None) is b and o.b < b.y + .1 for o in w.open): no('no door leads to it')
    n = sum(b.count for w in walls for b in w.over)
    if n > MOST: said.append(f'{n} triangles of balconies')
    return said
