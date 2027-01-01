"""The green of the lanes: what people in Nahlaot grow, and what they grow it in.

    python3 ios/tools/green.py <Places/roaming.mesh> <Nahlaot.json> [--check]       (needs what loose.py needs)

It runs after cars.py and before solids.py, which finds by their shape what of it a cat meets or stands on. The one red pot of the exporter, everywhere the same,
goes with its twigs, and so do its flat climbers. Groups of tins, tubs, boxes and pots come instead, climbers for January, and trees in the courts. What it made
before goes first, so twice is the same as once, to the byte. The models are in greenery.py.
Every place is asked again at every run against what is drawn there by then: a pot moves a little aside, or is left out with a line that says so.
It writes the mesh, its pictures of leaves into Data/leaves.png and the shade into Data/ground_light.png.
--check changes nothing, and fails if something is missing, covered, in the air, in the way or over the limit. It cannot tell whether a plant looks right.

How they stand is from photographs on Wikimedia Commons, only looked at: File:Ohel_Moshe_P2080030.JPG, _P2080033.JPG and _P2080034.JPG (8 February 2008), and
File:Jerusalem_Nahlaot_pergola_P1060264.JPG. Which house grows what is not known and is chosen by dice; the climbers stand where the walls leave room.
"""
import json, os, re, sys
import numpy as np
from PIL import Image
from scipy import ndimage
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components
import balconies, mend
from mend import POINT, Mesh, Place, Side, depth, far, joined, stored
from greenery import *

mend.TRACE = mend.TRACE.replace('thread::hardware_concurrency()', '4u')          # the machine has other work to do
MARK = 71                                                                        # in a byte of its points that nothing reads; court.py has 77
LIMIT, OUT, OVER = 60000, .60, 2.40                                              # triangles; how far from its wall a thing may stand; how high over a lane it may hang

# where a group stands: the place of its first pot, how the people of the house are, and how many
GROUPS = [(-5.4, -7.6, 'mixed', 5), (-5.5, 15.7, 'tins', 4), (2.1, 15.0, 'clay', 4), (3.9, 14.9, 'mixed', 3), (-23.6, 17.4, 'clay', 3), (-26.1, 17.6, 'tins', 5), (-20.5, 12.9, 'mixed', 4), (-10.3, 8.9, 'tins', 3),
          (7.1, -5.9, 'clay', 4), (6.9, -8.5, 'mixed', 3), (18.9, -13.1, 'tins', 4), (18.7, -15.8, 'clay', 3), (18.5, -18.3, 'mixed', 4), (13.9, -21.9, 'clay', 3), (-28.7, -7.8, 'tins', 5),
          (-25.6, -7.0, 'mixed', 4), (-24.7, -15.4, 'tins', 3), (-28.9, -19.1, 'clay', 2), (-28.7, -21.0, 'mixed', 4), (-24.1, -21.9, 'clay', 3), (-30.1, 14.0, 'tins', 4), (-30.3, 16.7, 'clay', 2), (-33.9, 17.8, 'mixed', 4),
          (-32.6, -15.1, 'tins', 3), (-10.7, -30.5, 'mixed', 4), (-5.3, -35.3, 'clay', 3), (24.4, -25.5, 'tins', 4), (24.4, -23.4, 'mixed', 3), (29.2, -12.7, 'clay', 4), (34.0, -2.8, 'tins', 3), (32.2, -3.0, 'mixed', 4),
          (14.8, 16.2, 'clay', 3), (15.4, 21.4, 'tins', 3), (11.5, 27.0, 'mixed', 3), (-10.5, 37.1, 'clay', 3), (34.0, 10.9, 'mixed', 3)]
LARGE = {'tins': {'tin': 6, 'drum': 2, 'bucket': 2, 'pail': 1, 'tub': 2, 'foam': 1.5, 'clay': 1}, 'clay': {'clay': 7, 'glazed': 3, 'pebbled': 1, 'tin': 1}, 'mixed': {'clay': 3, 'tin': 3, 'glazed': 1.5, 'tub': 2, 'bucket': 1.5, 'wood': 2, 'foam': 1, 'pebbled': .7, 'drum': 1}}
SMALL = {'tins': {'clay': 3, 'cookpot': 2}, 'clay': {'clay': 5, 'glazed': 2}, 'mixed': {'clay': 4, 'glazed': 1, 'cookpot': 1}}
GROWS = {'geranium': 10, 'aloe': 3, 'jade': 3, 'snake': 3, 'strap': 3, 'herb': 3, 'pear': 1.5, 'trail': 1.5, 'sapling': 1, 'dead': .8}


def pick(d, weights): k = list(weights); w = np.array([weights[q] for q in k], float); return k[d.choice(len(k), p=w / w.sum())]
def vessel(d, name, small):
    any_ = lambda *q: q[d.integers(len(q))]
    if name in ('tin', 'drum'): return tin(d, pick(d, {'gold': 4, 'white': 2, 'red': 2, 'blue': 1.5, 'green': 2, 'bare': 3}), name == 'drum')
    if name == 'clay': return clay(d, d.uniform(.13, .20) if small else d.uniform(.33, .38))
    if name == 'glazed': return glazed(d, any_('cobalt', 'sea', 'ochre', 'cream', 'brown'), d.uniform(.16, .20) if small else d.uniform(.345, .39))
    if name == 'tub': return tub(d, any_('blue', 'pale', 'sea', 'red', 'pink', 'white'), d.uniform(.38, .50), d.uniform(.255, .30))
    if name == 'pail': return bucket(d, 'white', .305, .368)
    if name == 'bucket': return bucket(d, any_('black', 'black', 'blue', 'yellow', 'lime', 'green'))
    return {'foam': foam, 'wood': wood, 'pebbled': pebbled, 'cookpot': cookpot}[name](d)
PLANTS = {'geranium': geranium, 'aloe': aloe, 'jade': jade, 'snake': snake, 'strap': strap, 'herb': herb, 'pear': pear, 'trail': trail, 'sapling': sapling, 'dead': dead}
def fits(name, small, long): return not (small and name in ('pear', 'sapling', 'snake') or long and name in ('pear', 'sapling', 'jade', 'trail'))


# ---- What the exporter put there: one red pot, everywhere the same, with twigs of an olive in it, the same twigs in the boxes under the windows, and climbers of nine flat boards
BLOOM, BOXES = (np.array([stored(np.array(c)) for c in q]) for q in (((.52, .03, .20), (.60, .05, .04), (.62, .56, .50), (.48, .10, .42)), ((.40, .16, .08), (.10, .20, .16))))
def parts_of(p):                                                                 # the faces of each thing that hangs together
    if not len(p): return []
    of = joined(p); o = np.argsort(of, kind='stable'); return np.split(o, np.flatnonzero(np.diff(of[o])) + 1)
def old(m, place):
    """All of it by its shape: for each piece of the mesh the faces to go; the pots that go; the climbers that go; and the boxes, which stay."""
    gone = {name: np.zeros(len(i), bool) for name, (_, i) in m.parts.items()}; pots, climb, stems, boxes = [], [], [], []
    for name, p, _ in m.each('prop'):
        for g in parts_of(p):
            q = p[g].reshape(-1, 3); lo, hi = q.min(0), q.max(0); w = hi - lo
            if 120 < len(g) < 200 and .75 < w[1] / max(w[0], w[2]) < .95: gone[name][g] = True; pots.append((*(lo + hi)[[0, 2]] / 2, lo[1], max(w[0], w[2]) / 2))
    for name, p, c in m.each('plaster'):
        on = np.flatnonzero((c[:, :1] == BOXES).all(2).any(1))
        for g in parts_of(p[on]):
            q = p[on[g]].reshape(-1, 3); lo, hi = q.min(0), q.max(0)
            if len(g) == 10 and abs(hi[1] - lo[1] - .17) < .02: boxes.append((lo, hi, q))
    for name, p, _ in m.each('bark'):
        mid = p.mean(1)[:, [0, 2]]; on = np.zeros(len(p), bool)
        for h in place.houses:
            near = np.flatnonzero(np.abs(mid - h['p'].mean(0)).max(1) < 25)
            if len(near): d = depth(h['p'], p[near][:, :, [0, 2]]); on[near[((d > -.03) & (d < .07)).all(1)]] = True
        climb += [(name, k, p[k].mean(0)) for k in np.flatnonzero(on)]
    while climb:                                                                 # one that starts at the ground; a tree in the park may touch a wall with a branch
        q = np.array([c[2] for c in climb]); near = np.hypot(*(q - q[0])[:, [0, 2]].T) < 1.2; x, y, z = q[near, 0].mean(), q[near, 1].min(), q[near, 2].mean()
        if y < place.ground(np.array([x, z])) + 1: stems.append((x, z, y)); [gone[c[0]].__setitem__(c[1], True) for c, k in zip(climb, near) if k]
        climb = [c for c, k in zip(climb, near) if not k]
    for name, p, _ in m.each('leaf'):
        mid = p.mean(1); small = np.linalg.norm(p - np.roll(p, 1, 1), axis=2).max(1) < .72
        for x, z, y, r in pots: k = r / .25; gone[name] |= (np.hypot(mid[:, 0] - x, mid[:, 2] - z) < .42 * k) & (mid[:, 1] > y + .35 * k) & (mid[:, 1] < y + 1.6 * k)
        for x, z, y in stems: gone[name] |= small & (np.hypot(mid[:, 0] - x, mid[:, 2] - z) < 1.5) & (mid[:, 1] < y + 5.4)
        for lo, hi, _ in boxes: gone[name] |= ((mid > lo - [.22, .32, .22]) & (mid < hi + [.22, .42, .22])).all(1)
    for name, p, c in m.each('plain'): gone[name] |= (c[:, :1] == BLOOM).all(2).any(1) & (np.linalg.norm(p - np.roll(p, 1, 1), axis=2).max(1) < .05)   # petals, each a speck of its own; only these three had any
    return gone, pots, stems, boxes


CREAM = stored(np.array((1, .97, .84)))                                            # four trees of the exporter behind the lane by the park had trunks of cream plaster
def trunks(m):
    """They are of bark. Gives how many faces were not, and their maps are those of its other trunks already."""
    n = 0
    for name in [k for k in m.parts if k.startswith('plaster.far')]:
        v, i = m.parts[name]; on = (np.abs(v['c'][i][..., :3].astype(int) - CREAM) <= 1).all((1, 2))
        if on.any(): n += int(on.sum()); merge(m, 'bark', v.copy(), i[on], v['b'][0, 3]); m.drop(name, on, False)
    return n


class Lanes:
    """All that is drawn there without this tool, to be asked what is free."""
    def __init__(s, m, place, things):
        s.place = place; F, K = [], []; s.kinds = list(mend.KINDS) + ['car', 'lamp']
        for src in (m, things):
            for name, p, _ in src.each(*mend.KINDS):
                k = name.split('.')[0]; mid = p.mean(1); near = np.flatnonzero(far(mid) < 66); near = near[mid[near, 1] < place.ground(mid[near][:, [0, 2]]) + 7]
                if k in ('ground', 'leaf', 'hill', 'grass') or not len(near): continue
                v, i = src.parts[name]; car = '.cars' in name; glow = (v['e'][i[near], 1] > 0).any(1) & (k == 'plain') & (not car); F.append(p[near]); K.append(np.where(glow, len(s.kinds) - 1, s.kinds.index('car' if car else k)))
        s.F, s.K = np.concatenate(F), np.concatenate(K); s.mid = s.F.mean(1); s.doors = np.array(place.doors)[:, :2]; s.lo, s.hi = s.F.min(1), s.F.max(1)
    def free(s, lo, hi): return not ((s.lo < hi) & (s.hi > lo)).all(1).any()     # whether nothing is drawn in this box of the world
class Wall:
    """One side of a house, near a place, in its own measures: u along it, y up, d out of it; and the boxes of all that is drawn there."""
    def __init__(s, lanes, x, z, reach=6., far=.9):
        q = np.array([x, z], float); s.lanes, best = lanes, None
        for h in lanes.place.houses:
            for e in range(len(h['p'])):
                w = Side(None, h['p'][(e + 1) % len(h['p'])], h['p'][e]); u, d = w.u(q), (q - w.a) @ w.out
                if w.long > .4 and -.3 < u < w.long + .3 and -.1 < d < far and (best is None or d < best[0]): best = d, w, u
        assert best, f'no wall at {x}, {z}'; _, s.side, s.u = best; w = s.side; s.long = w.long; s.m = np.stack([[w.along[0], 0, w.along[1]], UP, [w.out[0], 0, w.out[1]]], 1); s.at = np.array([w.a[0], 0, w.a[1]])
        near = np.abs(lanes.mid[:, [0, 2]] - q).max(1) < reach; p = s.local(lanes.F[near]); s.lo, s.hi, s.kind = p.min(1), p.max(1), lanes.K[near]; s.see = np.isin(s.kind, [lanes.kinds.index(k) for k in ('glass', 'wood', 'sign', 'lamp')]) & (s.lo[:, 2] < .25) & (s.hi[:, 2] > -.6); s.litter = s.hi[:, 1] < lanes.place.ground(lanes.mid[near][:, [0, 2]]) + .05; s.body = (s.hi[:, 2] > .05) & ((s.hi - s.lo)[:, :2].min(1) > .10)   # cabinets and coolers on the wall, but not the wires
        d = lanes.doors - w.a; s.doors = [float(u) for u, o in zip(d @ w.along, d @ w.out) if abs(o - .75) < .12 and -1 < u < s.long + 1]
    def local(s, p): return (np.asarray(p, float) - s.at) @ s.m
    def world(s, p): return np.asarray(p, float) @ s.m.T + s.at
    def ground(s, u, d): return s.lanes.place.ground(s.side.a + s.side.along * np.asarray(u, float)[..., None] + s.side.out * np.asarray(d, float)[..., None])
    def met(s, lo, hi): return ((s.lo < hi) & (s.hi > lo)).all(1)                # which boxes reach into this one
    def shows(s, lo, hi): return s.see & ((s.lo < hi) & (s.hi > lo))[:, :2].all(1)   # which windows, doors, signs and lamps lie behind it


def kept(data, place):
    """Places the game needs, as the app has them: [x, z, how much room]: its doors, its loose things and the ends of its washing lines, its spots, pomegranates and kittens, the cat's first steps and the doorstep where it sits when the game opens."""
    code = open(os.path.join(os.path.dirname(os.path.abspath(__file__)), '../JerusalemCat/Gameplay/RoofFloor.swift')).read(); code = code[code.index('func roamingDressing'):]; code = code[:code.index('return (things')]; life = json.load(open(os.path.join(data, 'Life.json')))
    loose = [(float(x), float(z), .30) for x, z in re.findall(r'(?:ground\(\[|V2\()(-?[\d.]+), (-?[\d.]+)[\])]', code)]; assert len(loose) > 8, 'the loose things are not where they were'
    low = [(q[0], q[2], .35) for q in life['poms'] + life['kittens'] + [k['at'] for k in life['spots']] if abs(q[1] - float(place.ground(np.array([q[0], q[2]])))) < .9]; seat = re.search(r'doorstep = \(at: V3\((.+?), .+?, (.+?)\)', open(os.path.join(os.path.dirname(os.path.abspath(__file__)), '../JerusalemCat/World/Life.swift')).read()).groups()
    return np.array([(*q[:2], .34) for q in place.doors] + loose + low + [(life['start'][0], life['start'][2], 1.), (float(seat[0]), float(seat[1]), .30)])


class Garden:
    """All that grows here, and what it stands in."""
    def __init__(s, lanes, boxes, keep): s.keep = keep; s.lanes, s.place, s.boxes, s.pieces, s.leaves, s.bodies, s.count, s.said, s.shades = lanes, lanes.place, boxes, [], Leaves(), [], {}, [], []
    def add(s, what, parts, at, m):
        t = Thing('green'); [t.add(*q) for q in parts]; n = sum(len(q[1].p) for q in parts); s.count[what] = s.count.get(what, 0) + n; s.pieces += t.pieces(np.full((n, 3), .6), place=(m, at))
    def grow(s, what, at, m, room, plant, *a): L = s.leaves; L.at, L.m, L.room = at, m, room; n = len(L.p); r = plant(L, *a); s.count[what] = s.count.get(what, 0) + 2 * (len(L.p) - n); return r


# ---- Pots, as people put them: the first beside the door, the others after it, close and never evenly, the small ones raised on half a block
def free(s, W, pot, u, d, plant):
    """None if a pot can stand there, or what is in its way."""
    a, b = np.maximum(pot.half * (1.04 if pot.round else 1.08), .11 * (pot.lift > 0)); y = float(W.ground(u, d)); top = y + pot.lift + pot.high
    if np.any(np.hypot(*(s.keep[:, :2] - W.world([u, 0, d])[[0, 2]]).T) < s.keep[:, 2] + max(a, b)): return 'something the game needs'
    if d + b > OUT or u - a < .03 or u + a > W.long - .03: return 'the end of the wall'
    if any(abs(u - k) < .70 + a for k in W.doors): return 'a door'
    if (W.met((u - a, y + .012, d - b), (u + a, top, d + b)) & ~W.litter).any(): return 'something that stands there'
    if (W.met((u - a - .3, y, d - b - .3), (u + a + .3, top + plant, d + b + .3)) & (W.kind == W.lanes.kinds.index('car'))).any(): return 'a parked car'   # as much as cars.py leaves round them
    if W.shows((u - a, y + .1, 0), (u + a, top + plant, 0)).any(): return 'a window'
    q = W.world([[u + k * a, y + .4, d + b + 1.1] for k in (-1, 0, 1)])[:, [0, 2]]
    if any(depth(h['p'], q).min() < 0 for h in W.lanes.place.houses if h['far'] < 80) or (W.met((u - a, y + .3, d + b + .02), (u + a, y + .9, d + b + 1.)) & ~W.litter).any(): return 'a way too narrow'   # a wall, a car
def pots(s):
    for number, (x, z, home, n) in enumerate(GROUPS):
        d = np.random.default_rng(700 + number); W = Wall(s.lanes, x, z); door = min(W.doors, key=lambda k: abs(k - W.u), default=None); way = 1 if door is None and d.random() < .5 or door is not None and W.u > door else -1
        edge = W.u if door is None or abs(door - W.u) > 1.6 else door + way * d.uniform(.72, .80); bag = []
        for k in range(n):
            small = k > 0 and d.random() < .42; pot = vessel(d, pick(d, (SMALL if small else LARGE)[home]), small); pot.lift = HALF * small; long = pot.half[0] > 1.3 * pot.half[1]; a, b = np.maximum(pot.half, .11 * small); big = d.uniform(.95, 1.40) * (np.clip(pot.half[1] / .12, .5, 1.) if small else 1)
            name = pick(d, {q: w * .25 ** bag.count(q) for q, w in GROWS.items() if fits(q, small, long)}); bag.append(name); tall = {'pear': .60, 'snake': .50, 'sapling': .75}.get(name, .36) * big; gap = d.uniform(.005, .05) if d.random() < .65 else d.uniform(.09, .24); off = b * 1.08 + d.uniform(.012, .035)
            for step, more in ((q, w) for q in np.arange(0, 1.4, .04) for w in (0, .055, .09)):         # beside what stands there, and clear of the foot of the wall
                u, o = edge + way * (gap + step + a), off + more; why = free(s, W, pot, u, o, tall)
                if why is None: break
            else: s.said.append(f'left out: a pot at {x}, {z}, for {why}'); continue
            edge = u + way * a; y = float(W.ground(u, o))
            if small: s.add('pots', [half(d)], W.world([u, y, o]), W.m @ turn(UP, d.uniform(-.12, .12)))
            plant(s, W, pot, name, u, o, big, d, y + HALF + .004 if small else None)
def plant(s, W, pot, name, u, o, big, d, step=None):                             # step: the height of the block or the doorstep it stands on
    e = .10; lean = UP - W.m[:, 0] * float(W.ground(u + e, o) - W.ground(u - e, o)) / (2 * e) - W.m[:, 2] * float(W.ground(u, o + e) - W.ground(u, o - e)) / (2 * e); lean = unit(lean) if step is None else UP; at = W.world([u, (float(W.ground(u, o)) if step is None else step) - .004, o])
    x = unit(W.m[:, 0] - lean * (W.m[:, 0] @ lean)); m = np.stack([x, lean, np.cross(x, lean)], 1) @ turn(UP, d.uniform(-.09, .09) if not pot.round else d.uniform(0, 6.28)); s.add('pots', pot.parts, at, m)
    def room(q):                                                                 # a leaf stays out of the wall, of the doorway, of the way, and off the panes
        p = W.local(q); lo, hi = p.min(0), p.max(0); return lo[2] > .012 and hi[2] < OUT and not any(lo[0] < k + .52 and hi[0] > k - .52 for k in W.doors) and not W.shows(lo, hi).any() and not W.met(lo, hi).any()
    s.grow('plants', at, m, room, PLANTS[name], d, np.array([0, pot.earth, 0]), pot.inner, big); a, b = pot.half; n = len(s.bodies)
    if a > 1.3 * b: s.bodies += [[*(at + m @ [k * (a - b), 0, 0]), b * 1.04, pot.high - .004, n] for k in (-1, 1)]
    else: s.bodies.append([*at, a * (1.02 if pot.round else 1.10), pot.high - .004, n])


ASK = [('p', '<f4', 3), ('n', '<f4', 3), ('rays', '<i4'), ('seed', '<i4')]
def asked(p, n, rays, seed): a = np.zeros(len(p), ASK); a['p'], a['n'], a['rays'], a['seed'] = p, n, rays, seed; return a
def tidy(m):                                                                     # points that no face uses go, so that the lights of a second run fall on the same numbers
    for name, (v, i) in list(m.parts.items()):
        used, ix = np.unique(i, return_inverse=True); m.parts[name] = [v[used], ix.reshape(-1, 3).astype('<u4')]
        if not len(i): del m.parts[name]
def merge(m, kind, v, f, mark=MARK):                                                        # into the pieces of their kind and quarter, so that nothing more is drawn at once; the two faces of a leaf stay together
    v['b'][:, 3] = mark; mid = v['p'][f].mean(1); mid = np.repeat(mid.reshape(-1, 2, 3).mean(1), 2, 0) if kind == 'leaf' else mid; home = np.array([f"{kind}.{'far' if far(q) > 60 else 'near'}.{int(q[0] > 0) + 2 * int(q[2] > 0)}" for q in mid])
    for piece in np.unique(home):
        used, ix = np.unique(f[home == piece], return_inverse=True); was, faces = m.parts.get(piece, [np.zeros(0, POINT), np.zeros((0, 3), '<u4')]); w = np.zeros(len(used), POINT)
        for k in POINT.names: w[k] = v[k][used]
        m.fresh.setdefault(piece, len(was)); m.parts[piece] = [np.concatenate([was, w]), np.concatenate([faces, (ix.reshape(-1, 3) + len(was)).astype('<u4')])]
        if kind != 'leaf': m.touched.append(w['p'].astype(float))
def cards(L):
    P, N, U, C, E = (np.array(q, float) for q in (L.p, L.n, L.uv, L.c, L.e)); v = np.zeros(4 * len(P), POINT); r = lambda q: np.round(np.clip(q, -1, 1) * 127); n = N.reshape(-1, 3); x = unit(np.where(np.abs(n[:, 1:2]) < .9, np.cross(UP, n), [1., 0, 0]))
    v['p'] = P.reshape(-1, 3); v['n'][:, :3] = r(n); v['n'][:, 3] = 127; v['t'][:, :3] = r(x); v['b'][:, :3] = r(np.cross(n, x)); v['uv'] = U.reshape(-1, 2); v['c'][:, :3] = stored(C.reshape(-1, 3)); v['e'][:, 1] = E.reshape(-1); k = np.arange(len(P))[:, None] * 4; return v, np.concatenate([k + [0, 1, 2], k + [0, 2, 3]], 1).reshape(-1, 3).astype('<u4')

def doorsteps(s):                                                                # one or two small ones on the corners of a step, beside where a foot lands
    for x, z in sorted(map(tuple, s.lanes.doors)):
        d = np.random.default_rng(int(abs(x) * 1000) * 7 + int(abs(z) * 1000))
        if np.hypot(x, z) > 48 or d.random() > .36: continue
        W = Wall(s.lanes, x, z); door = min(W.doors, key=lambda k: abs(k - W.u))
        for side in d.permutation([-1, 1])[:1 + (d.random() < .35)]:
            pot = clay(d, d.uniform(.155, .175), 1.32) if d.random() < .7 else glazed(d, pick(d, {'cobalt': 1, 'sea': 1, 'ochre': 1}), .165, 1.36); r = pot.half[0]; u, o = door + side * (.69 - r), d.uniform(.17, .22); under = (W.hi[:, 1] - W.lo[:, 1] < .02) & (W.lo[:, 0] < u - r * .6) & (W.hi[:, 0] > u + r * .6) & (W.lo[:, 2] < o - r * .6) & (W.hi[:, 2] > o + r * .6) & (np.abs(W.hi[:, 1] - W.ground(u, o)) < .35)
            if not under.any(): s.said.append(f'no step under a pot at {x:.1f}, {z:.1f}'); continue
            y = float(W.hi[under, 1].max()); stuck = W.met((u - r, y + .01, o - r), (u + r, y + pot.high, o + r)).any() or any(np.hypot(b[0] - q[0], b[2] - q[2]) < b[3] + r for q in [W.world([u, y, o])] for b in s.bodies)
            if stuck or np.any(np.hypot(*(s.keep[:, :2] - W.world([u, y, o])[[0, 2]]).T) < s.keep[:, 2]): s.said.append(f'left out: a pot on the step at {x:.1f}, {z:.1f}'); continue
            plant(s, W, pot, pick(d, {'geranium': 3, 'aloe': 2, 'herb': 2, 'strap': 1, 'jade': 1}), u, o, d.uniform(.5, .62), d, y)
def windows(s):                                                                  # the boxes under the windows stay, with earth and geraniums in them
    for number, (lo, hi, q) in enumerate(sorted(s.boxes, key=lambda b: tuple(b[0]))):
        d = np.random.default_rng(900 + number); mid = (lo + hi) / 2; W = Wall(s.lanes, mid[0], mid[2], 3., 1.6); p = W.local(q); a, b = np.ptp(p[:, 0]) / 2 - .02, np.ptp(p[:, 2]) / 2 - .02; at = W.world([(p[:, 0].min() + p[:, 0].max()) / 2, hi[1] + .002, (p[:, 2].min() + p[:, 2].max()) / 2])
        soil = Part([[(-a, 0, -b), (a, 0, b), (a, 0, -b)], [(-a, 0, -b), (-a, 0, b), (a, 0, b)]], np.tile(UP, (2, 3, 1))); s.add('window boxes', [('plain', soil, EARTH)], at, W.m); wall = lambda q: W.local(q)[:, 2].min() > .01 and W.local(q)[:, 2].max() < max(OUT, p[:, 2].max() + .35)   # on a rail it may hang over the lane
        name = pick(d, {'geranium': 7, 'herb': 1.5, 'trail': 2, 'dead': .8}); s.grow('window boxes', at, W.m, wall, PLANTS[name], d, np.array([0, 0, .02]), np.array([a, b]), d.uniform(.62, .95), *([d.choice(['red', 'red', 'pink', 'salmon', 'white', 'magenta']), .6 if at[1] - float(W.ground(W.u, .3)) > 3 else 1.] if name == 'geranium' else []))

def floors(s):                                                                   # pots on the balconies, and on the low wall round one
    for number, (x, z, wide, y, deep, _, pots_) in enumerate(balconies.PLACES):
        W = Wall(s.lanes, x, z, 3.); k = np.linspace(-.5, .5, 6); s.shades.append(W.world([[W.u + a * wide, y, b * deep] for a in k for b in (.1, .5, .9)]))
        for n, (u, o, what, *up) in enumerate(pots_):
            d = np.random.default_rng(1100 + 10 * number + n); pot = clay(d, d.uniform(.22, .28)) if what == 'clay' else bucket(d, 'purple', .24, .23) if what == 'purple' else glazed(d, 'cobalt', .25) if what == 'glazed' else tin(d, pick(d, {'gold': 3, 'red': 2, 'green': 2, 'bare': 2}))
            much = len(s.bodies); plant(s, W, pot, pick(d, {'geranium': 4, 'aloe': 2, 'herb': 2, 'strap': 2, 'jade': 1}), W.u + u, o, d.uniform(.7, .95), d, y + sum(up) + .004); del s.bodies[much:]   # those on the ground beneath stand in nobody's way


# ---- Climbers. A wall: where the root stands, and the stretches it covers, as (from, to, low, high) along the wall from the root and over its foot
WALLS = [(-6.2, 4.6, 11, [(-2.3, 2.2, 2.1, 4.3), (-1.2, 1.0, 1.2, 2.2), (-2.9, -1.2, 2.7, 3.9)]), (26.3, 4.7, 13, [(-1.1, 1.1, 1.3, 4.5), (-2.2, 2.2, 2.9, 4.4)])]
def room(W, hang=False):                                                         # where a leaf of a climber may be: off every pane, door, sign and lamp, and high over the lane or close to the wall
    wide = lambda p: W.local(np.atleast_2d(p))
    def ok(p):
        q = wide(p); lo, hi = q.min(0), q.max(0); y = float(W.ground(*q.mean(0)[[0, 2]])); near = hi[2] < OUT - .1
        if lo[2] < .012 or lo[1] < y + .02 or not near and (not hang or lo[1] < y + OVER) or lo[0] < .04 or hi[0] > W.long - .04 and near: return False
        return not (near and (W.shows(lo - .05, hi + .05).any() or (W.body & W.met(lo - .02, hi + .02)).any() or any(abs(u - k) < 1.15 for k in W.doors for u in (lo[0], hi[0])) and lo[1] < y + 2.65))
    return ok
def petals(s, W, u, wide, n, d, colours=((.50, .05, .26), (.42, .06, .24), (.45, .20, .22), (.34, .20, .14))):   # bracts that fell, dry ones among them; they gather at the foot of the wall
    P, C = [], []
    for k in range(n):
        q = np.array([u + d.normal(0, wide), 0, .10 + min(d.exponential(.28), 1.3)]); q[1] = float(W.ground(q[0], q[2])) + .006; a = d.random() * 6.283; r = d.uniform(.012, .021)
        if W.met(q - [.03, 0, .03], q + [.03, .05, .03]).any() or not 0 < q[0] < W.long: continue
        t = [q + [r * np.cos(a + w), h, r * np.sin(a + w)] for w, h in ((0, .012), (1.9, 0), (3.14, .010), (4.4, 0))]; P += [(t[a], t[b], t[c]) for a, b, c in ((0, 1, 2), (0, 2, 3), (0, 2, 1), (0, 3, 2))]; C += [np.array(colours[d.choice(4, p=(.4, .3, .15, .15))]) * d.uniform(.7, 1.15)] * 4   # curled, so both sides show
    P = np.array(P); s.add('fallen petals', [('plain', Part(P, np.broadcast_to(UP, P.shape)), np.repeat(np.array(C)[:, None], 3, 1))], W.at, W.m)
def crown(d, boxes, n, out=(.05, .20)):                                          # free places before a wall, more of them high up, where it leans out
    size = np.array([(b - a) * (t - l) for a, b, l, t in boxes]); k = d.choice(len(boxes), n, p=size / size.sum()); b = np.array(boxes)[k]; h = d.random(n) ** .75; return np.stack([d.uniform(b[:, 0], b[:, 1]), b[:, 2] + (b[:, 3] - b[:, 2]) * h, d.uniform(*out, n) * (.7 + h)], 1)
def across(W, u): return next(q for q in np.arange(.5, 9, .02) if min(depth(h['p'], W.world([[u, 0, q]])[:, [0, 2]])[0] for h in W.lanes.place.houses) < 0)   # how far the house on the other side is
def wires(s, W, us, y, d):                                                       # from wall to wall, with the sag of four metres of wire
    out = []
    for u in us: far_ = across(W, u); t = np.linspace(0, 1, 6); g = float(W.ground(u, .3)); line = np.stack([np.full(6, u), g + y - .10 * t * (1 - t) * 4 + d.normal(0, .02), t * far_], 1); s.add('wires', [('metal', cane(line, .0022, 3), np.array([.34, .33, .31]))], W.at, W.m); out.append((line, far_))
    return out
def climbers(s):
    for x, z, seed, boxes in WALLS:                                              # two stems from one root
        d = np.random.default_rng(seed); W = Wall(s.lanes, x, z, 7.); g = float(W.ground(W.u, .1)); base = W.at + W.m @ [W.u, g, 0]; ok = room(W)
        for k, (n, thick, stem) in enumerate(((260, .034, ((.02, -.12, .06), (0, .25, .05), (-.03, .60, .055), (.01, .95, .05), (.03, 1.25, .06))), (190, .022, ((.07, -.12, .07), (.10, .30, .08), (.17, .70, .07), (.20, 1.15, .09), (.30, 1.6, .08))))):
            shoot = Shoot(seed + 50 * k, stem, crown(d, boxes, n), thick, .0045, 5 - k, .15, .17, 1.3, (0, .05, .02), .5, lambda p: ok(base + W.m @ p)); s.add('bougainvillea', [('bark', shoot.wood, np.ones(3), 0, 1.2)], base, W.m); s.grow('bougainvillea', base, W.m, ok, bougainvillea, shoot, 270 - 40 * k)
        petals(s, W, W.u, 1.0, 45, d)
    # over the lane of Rabbi Aryeh, on four wires
    d = np.random.default_rng(21); W = Wall(s.lanes, -15.1, 13.6, 7.); g = float(W.ground(W.u, .1)); base = W.at + W.m @ [W.u, g, 0]; ok = room(W, True); lines = wires(s, W, W.u + np.array([-1.05, -.35, .4, 1.1]), 3.0, d); P = []
    for line, far_ in lines: k = d.integers(0, 5, 85); P.append(line[k] + (line[k + 1] - line[k]) * d.random((85, 1)) + d.normal(0, [.16, .07, .05], (85, 3)) + [0, .05, 0])
    P = np.concatenate(P) - [W.u, g, 0]; up = crown(d, [(-.35, .35, 2.2, 3.0)], 24)
    shoot = Shoot(21, [(.02, -.12, .06), (0, .3, .05), (.03, .7, .055), (-.02, 1.15, .05), (.02, 1.6, .06), (0, 2.05, .055), (.02, 2.5, .07), (0, 2.9, .12)], np.concatenate([P, up]), .040, .0045, 5, .15, .18, 1.5, (0, .03, 0), .5, lambda p: ok(base + W.m @ p))
    s.add('bougainvillea', [('bark', shoot.wood, np.ones(3), 0, 1.2)], base, W.m); s.grow('bougainvillea', base, W.m, ok, bougainvillea, shoot, 560, 2.5, (0, .35, .25)); petals(s, W, W.u, 1.1, 60, d)
    # a vine over the western lane, bare, as vines are here in January
    d = np.random.default_rng(31); W = Wall(s.lanes, -30.0, 9.9, 7.); g = float(W.ground(W.u, .1)); base = W.at + W.m @ [W.u, g, 0]; ok = room(W, True); lines = wires(s, W, W.u + np.array([-1.5, -.75, 0, .8, 1.6]), 2.85, d); P = []
    for line, far_ in lines: k = d.integers(0, 5, 46); P.append(line[k] + (line[k + 1] - line[k]) * d.random((46, 1)) + d.normal(0, [.05, .025, .03], (46, 3)) + [0, .03, 0])
    along_ = np.stack([np.linspace(-1.6, 1.7, 26), np.full(26, 2.84), np.full(26, .10)], 1); P = np.concatenate([np.concatenate(P) - [W.u, g, 0], along_])
    shoot = Shoot(31, [(.03, -.12, .08), (0, .25, .07), (-.04, .6, .075), (.03, 1.0, .07), (.05, 1.45, .08), (0, 1.9, .07), (-.03, 2.35, .08), (0, 2.75, .10)], P, .038, .0042, 6, .13, .17, 1.4, (0, .0, 0), .44, lambda p: ok(base + W.m @ p))
    s.add('vine', [('bark', shoot.wood, np.ones(3), 0, 1.2)], base, W.m)
    def last(L):                                                                 # its last leaves, and the long canes of the summer, not cut yet
        for p, along in shoot.twigs(34, 2.5): L.card('dry', p, unit(-UP + d.normal(0, .35, 3)), unit(d.normal(0, 1, 3)), d.uniform(.65, 1.), d.uniform(.9, 1.5), moves=(.2, .9))
        for p, along in shoot.twigs(46, 2.5): L.card('stem', p, unit(along * .6 + UP * d.uniform(-.25, .5) + d.normal(0, .35, 3)), unit(d.normal(0, 1, 3)), (.74, .52, .40), .7, long=d.uniform(.25, .6), moves=(.05, .4))
    s.grow('vine', base, W.m, ok, last)
    # ivy on a wall that looks to the north
    d = np.random.default_rng(41); W = Wall(s.lanes, -7.6, 15.6, 7.); g = float(W.ground(W.u, .1)); base = W.at + W.m @ [W.u, g, 0]; ok = room(W); P = []
    edge = lambda u: 3.35 - .55 * (u / 1.6) ** 2 + .30 * np.sin(u * 3.1 + 1) + .16 * np.sin(u * 7.7)                       # how high it has come
    while len(P) < 430:
        u, y = d.uniform(-1.75, 1.75), 3.9 * d.random()
        if y < edge(u) and d.random() < .35 + .65 * (1 - abs(u) / 1.9): P.append((u, y, 0))
    P = np.array(P); tops = np.clip(1 - (edge(P[:, 0]) - P[:, 1]) / .5, 0, 1); shoot = Shoot(41, [(.0, -.12, .035), (.02, .2, .03), (-.02, .5, .03)], np.concatenate([P[:110] * [1, 1, 0] + [0, 0, .028]]), .020, .0045, 4, .2, .2, 1.4, (0, .05, 0), .5, lambda p: ok(base + W.m @ p))
    s.add('ivy', [('bark', shoot.wood, np.ones(3), 0, 1.2)], base, W.m); s.grow('ivy', base, W.m, ok, ivy, d, P, tops)

GATE = (-1.0, -17.0)                                                             # a gate in a garden wall that runs north, of court.py
def gate(s):
    """Over a gate of a court, on an iron frame (File:Ohel_Moshe_P2080034.JPG has one): two of its feet stand on the wall, two in the yard."""
    L = s.lanes; x, z = GATE; q = L.F.reshape(-1, 3); h = q[:, 1] - s.place.ground(q[:, [0, 2]]); on = (np.repeat(L.K, 3) == L.kinds.index('ashlar')) & (np.abs(q[:, 0] - x) < .45) & (np.abs(q[:, 2] - z) < 2.2) & (h > .3) & (h < .9); t = np.unique(q[on, 2])
    k = int(np.argmax(np.diff(t))) if len(t) > 1 else 0; a, b = (t[k], t[k + 1]) if len(t) > 1 else (0, 0)
    if not .8 < b - a < 1.6: s.said.append(f'no gate at {x}, {z}'); return
    d = np.random.default_rng(61); mid = x + float(q[on, 0].max() + q[on, 0].min() - 2 * x) / 2; y = float(s.place.ground(np.array([x, (a + b) / 2]))); on = np.abs(L.hi[:, [0, 2]] - [mid, a]).max(1) < .3; top = max(float(L.hi[on, 1].max()), y + .9); at = np.array([mid, y, (a + b) / 2]); w = (b - a) / 2 + .11; high, deep = 2.52, .78; iron = np.array([.10, .12, .10]); bars = []
    for e in (-w, w): bars += [((0, top - y - .02, e), (0, high, e)), ((deep, -.1, e), (deep, high, e)), ((-.16, high, e), (deep + .16, high, e))]
    bars += [((v, high + .03, -w - .22), (v, high + .03, w + .22)) for v in np.linspace(-.08, deep + .08, 5)]
    s.add('bougainvillea', [('metal', join([cane(np.array([a, a + (b - a) * .001, b - (b - a) * .001, b]), [0, .016, .016, 0], 4) for a, b in np.array(bars, float)]), iron)], at, np.eye(3))
    def ok(p): p = np.atleast_2d(p) - at; lo, hi = p.min(0), p.max(0); return lo[0] > -.42 and hi[0] < deep + .5 and max(-lo[2], hi[2]) < w + .62 and (lo[1] > 2.36 or lo[1] > top - y + .12 and (lo[2] > w - .05 or hi[2] < .05 - w) or lo[0] > deep - .08 and lo[2] > w - .05 and lo[1] > .1)
    P = np.concatenate([np.stack([d.uniform(-.2, deep + .2, 190), high + d.uniform(.02, .34, 190) * d.random(190), d.uniform(-w - .25, w + .25, 190)], 1), np.stack([d.uniform(-.28, deep + .2, 60), d.uniform(1.75, high, 60), d.choice([-1, 1], 60, p=(.35, .65)) * (w + d.uniform(.08, .34, 60))], 1)])
    shoot = Shoot(61, [(deep + .07, -.12, w + .06), (deep + .06, .35, w + .05), (deep + .09, .8, w + .07), (deep + .05, 1.25, w + .05), (deep + .08, 1.7, w + .06), (deep + .04, 2.15, w + .05), (deep - .02, 2.56, w - .02)], P, .034, .0045, 5, .14, .17, 1.4, (0, .03, 0), .5, lambda p: ok(at + p))
    s.add('bougainvillea', [('bark', shoot.wood, np.ones(3), 0, 1.2)], at, np.eye(3)); s.grow('bougainvillea', at, np.eye(3), ok, bougainvillea, shoot, 330, 2.5, (-.2, .55, 0))


# ---- After the first rains something green comes up at the foot of a wall, in the joint (File:Jerusalem_Nahlaot_pergola_P1060264.JPG)
def weeds(s):
    d = np.random.default_rng(71); walls = [(h, e) for h in s.place.houses if h['far'] < 44 for e in range(len(h['p']))]; n = 0
    for _ in range(400):
        h, e = walls[d.integers(len(walls))]; a, b = h['p'][(e + 1) % len(h['p'])], h['p'][e]; t = Side(None, a, b); q = t.a + t.along * d.uniform(.2, max(.3, t.long - .2)) + t.out * .1
        if t.long < 2 or np.hypot(*q) > 44 or min(depth(o['p'], q[None])[0] for o in s.place.houses) < .05 or np.any(np.hypot(*(s.keep[:, :2] - q).T) < s.keep[:, 2]): continue
        W = Wall(s.lanes, *q, 2.); u = W.u; y = float(W.ground(u, .1)); foot = max([0, *W.hi[(W.lo[:, 0] < u) & (W.hi[:, 0] > u) & (W.lo[:, 1] < y + .1) & (W.hi[:, 1] > y + .08) & (W.hi[:, 2] < .3), 2]]) + .012; big = d.uniform(.07, .16)
        if any(abs(u - k) < .8 for k in W.doors) or (W.met((u - .12, y + .02, foot), (u + .12, y + .2, foot + .25)) & ~W.litter).any(): continue
        def small(L):
            for k in range(4): way = unit([d.normal(0, .7), 1, d.uniform(.1, .9)]); L.card('herb', np.array([d.normal(0, .03), -.01, .01]), way, unit([d.normal(0, .5), .3, 1]), np.array([.78, .95, .55]) * d.uniform(.7, 1.05), big / .2, n=(0, .8, .5), dark=.6)
        s.grow('weeds', W.world([u, float(W.ground(u, foot)), foot]), W.m, lambda q: W.local(q)[:, 2].min() > .004, small); n += 1
        if n == 48: break


# ---- Trees in the courts of court.py, each in its ring of earth
TREES, BANANA = [(-9.3, 11.0, lemon), (2.5, -16.5, loquat), (14.5, 8.0, fig)], (5.75, -19.9)
def trees(s):
    for k, (x, z, kind) in enumerate(TREES):
        d = np.random.default_rng(50 + k); q = np.array([[x + a, z + b] for a in (-.6, 0, .6) for b in (-.6, 0, .6)]); y = float(s.place.ground(q).min()); at = np.array([x, y, z]); m = np.eye(3)
        if not s.lanes.free((x - .72, float(s.place.ground(q).max()) + .05, z - .72), (x + .72, y + 2.4, z + .72)): s.said.append(f'left out: the tree at {x}, {z}, something stands there'); continue
        s.add('rings', bed(d), at, m); s.grow('trees', at + UP * .13, m, None, lambda L: s.add('trees', kind(L), at + UP * .13, m))
    x, z = BANANA; pot = tub(np.random.default_rng(60), 'black', .52, .36); y = float(s.place.ground(np.array([x, z]))) - .004; at = np.array([x, y, z]); r = pot.half[0]
    if not s.lanes.free((x - r, y + .05, z - r), (x + r, y + 1.5, z + r)): s.said.append(f'left out: the banana at {x}, {z}, something stands there'); return
    s.add('trees', pot.parts, at, np.eye(3)); s.grow('trees', at + UP * pot.earth, np.eye(3), lambda q: s.lanes.free(q.min(0), q.max(0)), lambda L: s.add('trees', banana(L), at + UP * pot.earth, np.eye(3))); s.bodies.append([x, y, z, r, pot.high - .004, len(s.bodies)])

MAKE = [pots, doorsteps, windows, climbers, gate, trees, weeds, floors]

def read(path, rules):
    data = os.path.dirname(rules); place = Place(rules); js = json.load(open(rules)); place.doors = js['doors']; m = Mesh(path)
    for name, (v, i) in m.parts.items(): m.parts[name][1] = i[v['b'][i[:, 0], 3] != MARK]
    return data, place, js, m
def plant_all(m, place, data):
    """Out with the old, in with the new. Gives the garden, and how many faces of the old there were."""
    gone, red, stems, boxes = old(m, place); n = sum(g.sum() for g in gone.values())
    if n: print(f'{len(red)} red pots and {len(stems)} flat climbers go, and the twigs of {len(boxes)} boxes: {n} triangles')
    for name, g in gone.items():
        if g.any(): m.drop(name, g)
    cream = trunks(m)
    if cream: print(f'{cream} faces of cream trunks are bark')
    n += cream; tidy(m); s = Garden(Lanes(m, place, Mesh(os.path.join(data, 'Places/steps.things'))), boxes, kept(data, place))
    for make in MAKE: make(s)
    print('\n'.join(s.said)); print(', '.join(f'{k} {n}' for k, n in s.count.items()), '=', sum(s.count.values()), 'triangles,', len(s.bodies), 'pots'); assert sum(s.count.values()) <= LIMIT, 'too many triangles'
    for name, v, f in s.pieces: merge(m, name.split('.')[0], v, f)
    m.touched += s.shades                                                    # under a balcony the ground sees less of the sky
    merge(m, 'leaf', *cards(s.leaves)); m.parts = dict(sorted(m.parts.items())); return s, n
def shine(m, place, px):
    """The light of the leaves, one for each, and the shade on the ground round all that is new or gone, as in bake.cpp."""
    own = [(name, np.flatnonzero(v['b'][:, 3] == MARK)) for name, (v, _) in m.parts.items() if name.startswith('leaf')]; asks = [asked(m.parts[k][0]['p'][q[::4]], m.parts[k][0]['n'][q[::4], :3] / 127., 64, q[::4] * 7 + 1) for k, q in own]
    n = len(px); at = (np.arange(n) + .5) / n * 124 - 62; new = np.concatenate(m.touched); cell = ((new[:, [2, 0]] + 62) / 124 * n).astype(int); cell = cell[((cell >= 0) & (cell < n)).all(1)]; there = np.zeros((n, n), bool); there[cell[:, 0], cell[:, 1]] = True
    q = np.argwhere(ndimage.distance_transform_edt(~there) * 124 / n < 2.5); xz = np.stack([at[q[:, 1]], at[q[:, 0]]], 1); asks.append(asked(np.stack([xz[:, 0], place.ground(xz), xz[:, 1]], 1), UP, 100, q[:, 0] * n + q[:, 1]))
    lit = m.trace('light', m.soup('leaf', 'hill', 'grass')[0], np.concatenate(asks), '<f4').reshape(-1, 2); k = 0
    for name, w in own: c = np.repeat(lit[k:k + len(w) // 4], 4, 0); k += len(w) // 4; v = m.parts[name][0]; v['c'][w, 3] = np.round(255 * np.clip(np.maximum(c[:, 0], .35), 0, 1)); v['e'][w, 0] = c[:, 1]
    px[q[:, 0], q[:, 1], :2] = np.round(255 * np.sqrt(np.clip(lit[k:], 0, 1))); print(len(q), 'dots of shade on the ground'); return px


# ---- What is asked of the finished place, by looking at its triangles alone. None of it can tell whether a plant looks right, or how fast a phone draws it
def heaps(P, size=.05):                                                          # a leaf stands off its twig by a stalk that is not drawn
    """What hangs together: points all along the edges of the faces, in a net of 5 cm, where neighbours touch. Gives the points and the heap of each."""
    Q = []; P = np.insert(P, 3, P.mean(1), 1)
    for a, b in ((0, 1), (1, 2), (2, 0), (0, 3)):
        n = np.ceil(np.linalg.norm(P[:, a] - P[:, b], axis=1) / .03).astype(int) + 1
        for k in np.unique(n): t = np.linspace(0, 1, k)[:, None, None]; q = P[n == k]; Q.append((q[:, a] * (1 - t) + q[:, b] * t).reshape(-1, 3))
    Q = np.concatenate(Q); c = np.floor(Q / size).astype(np.int64) + 4096; code = c @ [1, 8192, 8192 ** 2]; key, one, back = np.unique(code, return_index=True, return_inverse=True); A, B = [], []
    for step in [x + 8192 * y + 8192 ** 2 * z for x in (-1, 0, 1) for y in (-1, 0, 1) for z in (-1, 0, 1)]:
        if step > 0: k = np.minimum(np.searchsorted(key, key + step), len(key) - 1); on = key[k] == key + step; A.append(np.flatnonzero(on)); B.append(k[on])
    A, B = np.concatenate(A), np.concatenate(B); n, of = connected_components(coo_matrix((np.ones(len(A)), (A, B)), (len(key),) * 2), False); return Q[one], of, n
def asks(m, place, s):
    P, K = [], []
    for name, (v, i) in m.parts.items(): on = v['b'][i[:, 0], 3] == MARK; P.append(v['p'][i[on]].astype(float)); K += [name.split('.')[0]] * int(on.sum())
    P = np.concatenate(P); mid = P.mean(1); q = P[..., [0, 2]].reshape(-1, 2); high = P[..., 1] - place.ground(q).reshape(-1, 3); wall = np.min([np.abs(depth(h['p'], q)) for h in place.houses if h['far'] < 75], 0).reshape(-1, 3); L = s.lanes; good = {}
    yard = np.min([np.hypot(mid[:, 0] - x, mid[:, 2] - z) for x, z in [t[:2] for t in TREES] + [BANANA, GATE]], 0) < 2.4; litter = high.max(1) < .05; low = ~yard & ~litter & (high.min(1) < 2.3)
    good[f'what hangs lower than 2.3 m stands within {OUT} m of a wall, but for the courts: the farthest {wall[low].max():.2f} m'] = wall[low].max() <= OUT + .005
    Q, of, n = heaps(P); held = np.bincount(of, Q[:, 1] - place.ground(Q[:, [0, 2]]) < .03, n) > 0; N = unit(np.cross(L.F[:, 1] - L.F[:, 0], L.F[:, 2] - L.F[:, 0]))
    for k in np.flatnonzero(~held):                                              # a box under a window, a wall or a wire holds it
        p = Q[of == k]; near = ((L.lo - .03 < p.max(0)) & (L.hi + .03 > p.min(0))).all(1); F, lo, hi, w = L.F[near], L.lo[near] - .03, L.hi[near] + .03, N[near]
        held[k] = any(((p > a - .04) & (p < b + .05)).all(1).any() for a, b, _ in s.boxes) or any(((p > lo[j]) & (p < hi[j]) & (np.abs((p - F[j, 0]) @ w[j]) < .03)[:, None]).all(1).any() for j in range(len(F)))
    good[f'nothing hangs in the air: {(~held).sum()} of {n} heaps without hold' + ''.join(f', at {Q[of == k].mean(0).round(1)}' for k in np.flatnonzero(~held)[:4])] = held.all()
    box = np.zeros(len(P), bool); bad = []
    for l, h, _ in s.boxes: box |= ((mid > l - [.5, .6, .5]) & (mid < h + [.5, .6, .5])).all(1)
    for h in place.houses:
        for a, b in zip(np.roll(h['p'], -1, 0), h['p']):
            w = Side(None, a, b); d, u = (mid[:, [0, 2]] - w.a) @ w.out, (mid[:, [0, 2]] - w.a) @ w.along; on = (d > 0) & (d < OUT) & (u > 0) & (u < w.long) & ~box & ~litter
            if h['far'] > 60 or w.long < .5 or not on.any(): continue
            W = Wall(L, *((a + b) / 2 + w.out * .1), w.long / 2 + 1.); p = W.local(P[on]); l, t = p.min(1), p.max(1); hit = ((l[:, None, :2] < W.hi[None, W.see, :2] - .01) & (t[:, None, :2] > W.lo[None, W.see, :2] + .01)).all(2).any(1); bad += list(mid[on][hit])
    good[f'no window, door, sign or lamp is covered: {len(bad)} triangles before one' + (f', at {np.mean(bad, 0).round(1)}' if bad else '')] = not bad
    B = np.array(s.bodies); gap = np.hypot(s.keep[:, None, 0] - B[:, 0], s.keep[:, None, 1] - B[:, 2]) - B[:, 3] - s.keep[:, None, 2]; good[f'doors, loose things, spots, pomegranates and the first steps stay free: {gap.min():.2f} m to spare'] = gap.min() >= 0
    apart = np.hypot(B[:, None, 0] - B[:, 0], B[:, None, 2] - B[:, 2]) - B[:, None, 3] - B[:, 3] + 9 * (B[:, None, 5] == B[:, 5]); good[f'no pot stands in another: the closest {apart.min() * 100:.1f} cm apart'] = apart.min() > -.03
    return good


if __name__ == '__main__':
    path, rules = [a for a in sys.argv[1:] if a != '--check']; check = '--check' in sys.argv; data, place, js, m = read(path, rules); shade, sheet_ = os.path.join(data, 'ground_light.png'), os.path.join(data, 'leaves.png')
    s, left = plant_all(m, place, data); good = asks(m, place, s) if check else {}; px = shine(m, place, np.array(Image.open(shade))); m.path = path + '.new' if check else path; m.finish(); leaves = np.array(Image.open(sheet_).convert('RGBA')); cell = sheet(paint()); painted = np.array_equal(leaves[FREE:, FREE:], cell)
    if not check:
        Image.fromarray(px).save(shade, optimize=True)
        if not painted: leaves[FREE:, FREE:] = cell; Image.fromarray(leaves, 'RGBA').save(sheet_, optimize=True)
        sys.exit()
    good |= {f'no red pot, flat climber, petal or cream trunk of the exporter is left: {left} faces': left == 0, 'the mesh is what this tool makes': open(m.path, 'rb').read() == open(path, 'rb').read(), 'the shade on the ground is that of these things': np.array_equal(px, np.array(Image.open(shade))), 'the leaves are on their sheet': painted}; os.remove(m.path)
    for what, ok in good.items(): print('PASS' if ok else 'FAIL', what)
    sys.exit(not all(good.values()))
