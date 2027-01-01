"""Gives a solid shape to everything in the free roaming that a cat could walk into, stand on or pass beneath,
and finds the trees that would carry it.

    python3 tools/solids.py <folder of export.js> <app data folder>        (after pack.py)
    python3 tools/solids.py --mesh <Places/roaming.mesh> <app data folder> (the same, from the packed place)
    ... --check                                                            (writes nothing; fails if the file is not what the place measures)

Every piece that is drawn is measured by itself: its flat, sloping or round tops, and its body level by level.
They go to Nahlaot.json as `blocks`: [height in the middle of the top, thickness, slope to the east, slope to the south,
1 if a cat can stand on it, corners x, z ...]. Thickness 0 is a floor that lies on another body. The recess of a window
or a door is a notch in the wall of its house, `niches`: [house, from, to, four corners x, z]. What is left at the height
of a cat and is none of these gets a round post. A tree with a thick trunk and a fork becomes a tree:
[x, ground, z, trunk radius, fork height, seat radius]. A cypress has no fork to sit in and a climber on a wall is not
a tree: neither is one. The four stone benches keep the three rounds of the exporter as well, their seat is told by them.
A run depends on the drawn place alone: the same mesh gives the same bytes, and one changed thing changes only its own numbers.
"""
import json, struct, sys, zlib
import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components
from scipy.spatial import ConvexHull

check = '--check' in sys.argv
if check: sys.argv.remove('--check')
mesh_mode = sys.argv[1] == '--mesh'
raw, out = sys.argv[2:4] if mesh_mode else sys.argv[1:3]
file = out + '/Nahlaot.json'
place = json.load(open(file))
g = place['ground']
H = np.array(g['h']).reshape(g.get('m', g['n']), g['n'])   # a rectangle when the place is two places joined
STEP = g.get('step', 1)
def ground(x, z):
    u, v = np.clip((x - g['x']) / STEP, 0, g['n'] - 1.001), np.clip((z - g['z']) / STEP, 0, g.get('m', g['n']) - 1.001)
    i, j = u.astype(int), v.astype(int)
    a, b = u - i, v - j
    return (H[j, i] * (1 - a) + H[j, i + 1] * a) * (1 - b) + (H[j + 1, i] * (1 - a) + H[j + 1, i + 1] * a) * b

# every drawn triangle near the middle, as (material, points): from the export, or from the packed mesh
def triangles():
    if mesh_mode:
        data = zlib.decompress(open(raw, 'rb').read(), -15)
        n = struct.unpack('<I', data[4:8])[0]; heads = []; off = 8
        for _ in range(n):
            name = data[off:off + 24].split(b'\0')[0].decode()
            heads.append((name, *struct.unpack('<4I', data[off + 24:off + 40]))); off += 64
        total = max(v0 + vc for _, v0, vc, _, _ in heads); itotal = max(i0 + ic for _, _, _, i0, ic in heads)
        point = np.dtype([('p', '<f4', 3), ('n', 'i1', 4), ('rest', 'V28')])
        pts = np.frombuffer(data[off:off + total * 44], point)
        idx = np.frombuffer(data[off + total * 44:off + total * 44 + itotal * 4], '<u4')
        for name, v0, vc, i0, ic in heads:
            if '.near.' not in name or '.cars' in name: continue   # cars.py knows their form: it writes `cars`, in the form of `blocks`
            tris = idx[i0:i0 + ic].reshape(-1, 3) + v0
            yield name.split('.')[0], pts['p'][tris].astype(np.float64), pts['n'][tris][:, 0, :3] / 127
    else:
        d = json.load(open(raw + '/raw.json'))
        corner = np.array(list(map(float, open(raw + '/raw.parts').readline().split())))
        points = np.fromfile(raw + '/raw.bin', '<f4')
        for name, first, count in d['parts']:
            t = points[first // 4:first // 4 + count * 14].reshape(-1, 14)
            yield name, (t[:, :3] - corner).reshape(-1, 3, 3).astype(np.float64), t.reshape(-1, 3, 14)[:, 0, 3:6]

CELL = .1                                        # a net of 10 cm
bounded = place.get('bounds')                    # where the cat may go: the disc, or the joined rectangle
BOUNDS = bounded or [-46, 46, -46, 46]
assert len(BOUNDS) == 4 and BOUNDS[1] > BOUNDS[0] and BOUNDS[3] > BOUNDS[2] and STEP > 0
assert len(g['h']) == g['n'] * g.get('m', g['n'])
def in_place(x, z, grow=0):                      # no bounds said: still the disc of 46 m, corners excluded
    if bounded: return (BOUNDS[0] - grow < x) & (x < BOUNDS[1] + grow) & (BOUNDS[2] - grow < z) & (z < BOUNDS[3] + grow)
    return np.hypot(x, z) < 46 + grow
OX, OZ = BOUNDS[0] - 2, BOUNDS[2] - 2            # the net's corner, with a margin
WIDE, DEEP = BOUNDS[1] - BOUNDS[0] + 4, BOUNDS[3] - BOUNDS[2] + 4
N = (int(np.ceil(DEEP / CELL - 1e-9)), int(np.ceil(WIDE / CELL - 1e-9)))   # rows of z, columns of x
SOFT = ('leaf', 'ground', 'grass', 'feather')     # what gives way, or is walked on
drawn = list(triangles())

# ---- trees that carry: a thick trunk with a fork. The bark low down says where, a flat bark top says the fork
bark = np.concatenate([p.reshape(-1, 3) for name, p, _ in drawn if name == 'bark']) if any(n == 'bark' for n, _, _ in drawn) else np.zeros((0, 3))
bark = bark[in_place(bark[:, 0], bark[:, 2], 1)] if len(bark) else bark
trees = []
if len(bark):
    low = bark[bark[:, 1] - ground(bark[:, 0], bark[:, 2]) < .6]
    grid = np.zeros((int(DEEP / .3) + 1, int(WIDE / .3) + 1), bool); ij = ((low[:, [0, 2]] - [OX, OZ]) / .3).astype(int); grid[ij[:, 1], ij[:, 0]] = True
    lab, count = ndimage.label(grid, np.ones((3, 3)))
    for c in range(1, count + 1):
        sel = low[lab[ij[:, 1], ij[:, 0]] == c]
        if len(sel) < 40 or sel[:, 0].max() - sel[:, 0].min() < .5 or sel[:, 2].max() - sel[:, 2].min() < .5: continue  # a climber, or too thin
        cx, cz = float(sel[:, 0].mean()), float(sel[:, 2].mean())
        gy = float(ground(cx, cz))
        waist = bark[(np.hypot(bark[:, 0] - cx, bark[:, 2] - cz) < 1.2) & (bark[:, 1] - gy > .4) & (bark[:, 1] - gy < 1.0)]
        trunk = float(np.percentile(np.hypot(waist[:, 0] - cx, waist[:, 2] - cz), 90) * .85) if len(waist) else .3
        # the fork: where the up-facing bark near the trunk gathers at one height
        up = []
        for name, p, nor in drawn:
            if name != 'bark' or not len(p): continue
            c = p.mean(1); keep = (nor[:, 1] > .85) & (np.hypot(c[:, 0] - cx, c[:, 2] - cz) < .7) & (c[:, 1] - gy > .8) & (c[:, 1] - gy < 2.4)
            if keep.any():
                a, b, cc = p[keep, 0], p[keep, 1], p[keep, 2]
                up.append(np.stack([c[keep, 1], np.abs((b[:, 0] - a[:, 0]) * (cc[:, 2] - a[:, 2]) - (cc[:, 0] - a[:, 0]) * (b[:, 2] - a[:, 2])) / 2], 1))
        if not up: continue
        up = np.concatenate(up)
        bins = {}
        for y, area in up: bins.setdefault(round(y / .07), []).append((y, area))
        y, area = max(((np.average([q[0] for q in v], weights=[q[1] for q in v]), sum(q[1] for q in v)) for v in bins.values()), key=lambda q: q[1])
        if area < .03: continue  # no seat: it does not carry a sitting cat
        trees.append([round(cx, 3), round(gy, 3), round(cz, 3), round(trunk, 3),
                      round(float(y - gy), 3), round(float(np.clip(np.sqrt(area / np.pi) + .18, .3, .5)), 3)])
        print(f"tree at {cx:.1f},{cz:.1f}: trunk {trunk:.2f} m, fork {y - gy:.2f} m up, seat {area:.2f} m2")
place['trees'] = trees

# ---- everything else that is drawn, piece by piece. Walls, roofs and hills are the houses and the ground, and leaves give way
MADE = [k for k in dict.fromkeys(name for name, _, _ in drawn) if k not in SOFT + ('wall', 'facade', 'roof', 'tiles', 'hill', 'sky', 'water')]
houses = [{'p': np.array(h['p']), 'top': h['top'], 'full': h['top'] + h['rim'], 'tris': np.array(h['tris']), 'box': not h['rim'] and not h['tris']} for h in place['houses']]

def outline(q):                                   # the convex outline of points; a corner closer than 1.5 cm to a straight line is left out
    q = np.unique(np.round(q, 3), axis=0)
    if len(q) < 3 or np.linalg.matrix_rank(q - q[0], tol=1e-3) < 2: return None
    p = list(q[ConvexHull(q).vertices])
    while len(p) > 4:
        a = np.array(p); b, c = np.roll(a, 1, 0), np.roll(a, -1, 0); d = c - b
        far = np.abs(d[:, 0] * (a - b)[:, 1] - d[:, 1] * (a - b)[:, 0]) / np.maximum(np.hypot(*d.T), 1e-9)
        if far.min() > .015: break
        p.pop(int(far.argmin()))
    return np.array(p)
def area(p): return abs(np.dot(p[:, 0], np.roll(p[:, 1], -1)) - np.dot(p[:, 1], np.roll(p[:, 0], -1))) / 2
def sides(p):                                     # a point on every side of an outline and the way out of it
    e = np.roll(p, -1, 0) - p; l = np.hypot(*e.T); p, e, l = p[l > 1e-4], e[l > 1e-4], l[l > 1e-4]; n = np.stack([e[:, 1], -e[:, 0]], 1) / l[:, None]
    return p, n * (1 if ((p - p.mean(0)) * n).sum() > 0 else -1)
def narrow(p): return np.ptp(p @ sides(p)[1].T, axis=0).min()                  # how wide it is at its narrowest
def beyond(q, p): a, n = sides(p); return ((q[:, None] - a) * n).sum(2).max(1)  # how far points are outside a convex outline; inside it is less than nothing
def cut(p, q):                                    # what two convex outlines share
    for a, n in zip(*sides(q)):
        d, r = (a - p) @ n, []
        for i in range(len(p)):
            j = (i + 1) % len(p)
            if d[i] >= 0: r.append(p[i])
            if d[i] * d[j] < 0: r.append(p[i] + (p[j] - p[i]) * d[i] / (d[i] - d[j]))
        if len(r) < 3: return None
        p = np.array(r)
    return p
def inside(p, q):                                 # points in a polygon of any form
    a, b = p, np.roll(p, 1, 0); x, z = q[:, :1], q[:, 1:]
    return (((a[:, 1] > z) != (b[:, 1] > z)) & (x < (b[:, 0] - a[:, 0]) * (z - a[:, 1]) / np.where(b[:, 1] == a[:, 1], 1e-9, b[:, 1] - a[:, 1]) + a[:, 0])).sum(1) % 2 == 1
balconies = []                                    # the floors that hang on a house: outline, height
def stand(x, z, y):                               # the ground, the roof or the balcony under a point
    at, best = np.array([[x, z]]), float(ground(np.array([x]), np.array([z]))[0])
    for h in houses:
        if best < h['top'] < y + .3 and (np.abs(h['p'] - at).max(1) < 40).any() and inside(h['p'], at)[0]: best = h['top']
    for p, top in balconies:
        if best < top < y + .03 and beyond(at, p)[0] < .1: best = top
    return best
def wall(at, y):                                  # the nearest house wall that goes on above y: house, side, the point on it, the way out, how far outside it
    best = None
    for i, h in enumerate(houses):
        if h['box'] or h['full'] < y + .1 or (h['p'].min(0) > at + .5).any() or (h['p'].max(0) < at - .5).any(): continue
        a = h['p']; d = np.roll(a, -1, 0) - a; t = np.clip(((at - a) * d).sum(1) / np.maximum((d * d).sum(1), 1e-9), 0, 1); q = a + d * t[:, None]; l = np.hypot(*(at - q).T); k = int(l.argmin())
        if best is None or l[k] < abs(best[4]):
            n = np.array([d[k][1], -d[k][0]]) / np.hypot(*d[k]); n = -n if inside(a, (a[k] + d[k] / 2 + n * .01)[None])[0] else n
            best = (i, k, q[k], n, l[k] * (-1 if inside(a, at[None])[0] else 1))
    return best if best and abs(best[4]) < .5 else None

def rim(p, q):                                     # how far points are from the line of an outline
    a, d = p, np.roll(p, -1, 0) - p; t = np.clip(((q[:, None] - a) * d).sum(2) / np.maximum((d * d).sum(1), 1e-9), 0, 1)
    return np.hypot(*(q[:, None] - a - d * t[:, :, None]).transpose(2, 0, 1)).min(1)

def straight(t, q, least=.25):                               # a pipe, a gutter, a cable that goes round a corner, stretch by stretch: as one it would be as wide as its bend
    e = t[q][:, :, [0, 2]]; p = outline(e.reshape(-1, 2)); a, b = e[:, 1] - e[:, 0], e[:, 2] - e[:, 0]
    if p is None or len(q) < 4 or area(p) < .15 or np.abs(a[:, 0] * b[:, 1] - a[:, 1] * b[:, 0]).sum() / 4 > least * area(p): return [q]
    f = np.linspace(0, 1, 12)[:, None]; line = np.concatenate([a + (b - a) * f for a, b in zip(p, np.roll(p, -1, 0))]); ink = np.concatenate([e[:, i] + (e[:, (i + 1) % 3] - e[:, i]) * g for i in range(3) for g in f])
    if area(p) < 4 and (np.array([np.hypot(*(ink - s).T).min() for s in line]) < .05).mean() > .75: return [q]      # it closes a ring: a frame, the slats of a crate
    c, best = e.mean(1), None
    for way in np.concatenate([sides(p)[1], sides(p)[1][:, ::-1] * [1, -1]]):
        d = c @ way
        for at in np.unique(np.quantile(d, np.linspace(.04, .96, 13)).round(4)):
            left = d < at
            if not 0 < left.sum() < len(q): continue
            s = [outline(e[k].reshape(-1, 2)) for k in (left, ~left)]; much = sum(area(s) for s in s if s is not None) + .02 * area(p) * abs(left.mean() - .5)
            if best is None or much < best[0]: best = much, left
    return straight(t, q[best[1]], .6) + straight(t, q[~best[1]], .6) if best else [q]

def pieces():                                     # what hangs together in one material
    for name in MADE:
        t = np.concatenate([p for k, p, _ in drawn if k == name]); n = np.concatenate([q for k, _, q in drawn if k == name])
        c = t.mean(1); keep = in_place(c[:, 0], c[:, 2], .5); t, n = t[keep], n[keep]
        if not len(t): continue
        k = np.unique(np.round(t.reshape(-1, 3) / .0005).astype(np.int64), axis=0, return_inverse=True)[1].reshape(-1, 3)
        lab = connected_components(coo_matrix((np.ones(len(k) * 2), (k[:, :2].ravel(), k[:, 1:].ravel())), (k.max() + 1,) * 2), directed=False)[1][k[:, 0]]
        order = np.argsort(lab, kind='stable')
        for q in np.split(order, np.flatnonzero(np.diff(lab[order])) + 1):
            for s in straight(t, q): yield name, t[s], n[s]

def tops(t, up, size):                            # the planes of a piece that would carry a cat: outline, height in its middle, slope, is it a heap
    found, left = [], up[:, 1] > .77              # not steeper than a tiled roof
    c, plan = t.mean(1), size * np.abs(up[:, 1])
    kind = np.unique(np.round(np.c_[up / .04, (up * c).sum(1) / .012]).astype(int), axis=0, return_inverse=True)[1].ravel()
    for _ in range(8):
        q = np.flatnonzero(left)
        if not len(q) or plan[q].sum() < .05: break
        much = np.bincount(kind[q], plan[q]); seeds = [q[kind[q] == s][0] for s in np.argsort(-much, kind='stable')[:8] if much[s] > 0]
        a, k, mine = max(((plan[q[off]].sum(), k, q[off]) for k, off in ((k, np.abs((t[q] - c[k]) @ up[k]).max(1) < .012) for k in seeds)), key=lambda b: b[0])
        if a < .05: break
        left[mine] = False; n, p = up[k], outline(t[mine].reshape(-1, 3)[:, [0, 2]])
        if p is None or narrow(p) < .1 or area(p) < .06 or a < .8 * area(p): continue
        slope = -n[[0, 2]] / n[1]
        if np.hypot(*slope) > .1 and narrow(p) < .2: continue           # one side of something round
        found.append((p, float(np.average(c[mine] @ n, weights=plan[mine]) / n[1] + slope @ p.mean(0)), slope, False))
    # what is round or bumpy: a boiler, the shoulder of a tank, oranges in a crate, a hose rolled up. A paw rests on what sticks out
    w = np.flatnonzero(up[:, 1] > .2)
    if len(w) and plan[w].sum() > .04:
        r = np.random.default_rng(7); k = np.repeat(w, np.clip((plan[w] / .00002).astype(int), 4, 4000)); u, v = np.sqrt(r.random(len(k))), r.random(len(k))   # dice of its own for every piece
        q = t[k, 0] * (1 - u)[:, None] + t[k, 1] * (u * (1 - v))[:, None] + t[k, 2] * (u * v)[:, None]
        lo = q.min(0)[[0, 2]] - .1; ij = ((q[:, [0, 2]] - lo) / .0125).astype(int); net = np.full(ij.max(0) + 10, -99.); np.maximum.at(net, (ij[:, 0], ij[:, 1]), q[:, 1])
        full = ndimage.grey_closing(net, size=(7, 7)); sure = net > -99; spots = np.argwhere(full > -99); at = spots * .0125 + lo + .00625
        for p, *_ in found: m = spots[beyond(at, p) < 0]; full[m[:, 0], m[:, 1]] = -99       # has its plane already
        for _ in range(60):
            if full.max() < -90: break
            on = full > full.max() - (.06 if (~sure & (full > -99)).sum() > .12 * (full > -99).sum() else .04); lab, many = ndimage.label(on)
            if many > 1: on = lab == lab[np.unravel_index(full.argmax(), full.shape)]
            p, a = outline(np.argwhere(on) * .0125 + lo + .00625) if on.sum() > 9 else None, on.sum() * .0125 ** 2
            if p is not None and narrow(p) > .1 and area(p) > .06 and (a > .6 * area(p) or any(beyond(f[0], p).max() < .02 for f in found)):
                found.append((p, float(np.percentile(full[on], 50)), np.zeros(2), (on & ~sure).sum() > .12 * on.sum()))
            full[on] = -99
    return found

def level(t, y):                                  # what a level cuts out of a piece: the outline of each part, or of the whole where it closes a ring
    a = t[:, :, 1] - y; m = (a.min(1) < 0) & (a.max(1) > 0); t, a = t[m], a[m]
    if not len(t): return []
    e = []
    for q, h in zip(t[:, :, [0, 2]], a):
        r = [q[i] + (q[j] - q[i]) * h[i] / (h[i] - h[j]) for i, j in ((0, 1), (1, 2), (2, 0)) if h[i] * h[j] < 0]
        if len(r) == 2: e.append(r)
    if not e: return []
    e = np.array(e); p = outline(e.reshape(-1, 2)); k = np.unique(np.round(e.reshape(-1, 2) / .002).astype(int), axis=0, return_inverse=True)[1].reshape(-1, 2)
    lab = connected_components(coo_matrix((np.ones(len(k)), (k[:, 0], k[:, 1])), (k.max() + 1,) * 2), directed=False)[1][k[:, 0]]
    if lab.max() and p is not None:
        f = np.linspace(0, 1, 12)[:, None]; rim = np.concatenate([a + (b - a) * f for a, b in zip(p, np.roll(p, -1, 0))]); ink = (e[:, 0][:, None] + (e[:, 1] - e[:, 0])[:, None] * f).reshape(-1, 2)
        if (np.hypot(*(rim[:, None] - ink).transpose(2, 0, 1)).min(1) < .05).mean() > .75: return [p]
    return [p for p in (outline(e[lab == q].reshape(-1, 2)) for q in range(lab.max() + 1)) if p is not None]

def bodies(t):                                    # a piece as upright blocks: outline, from, to. A new one begins where the outline changes
    y0, y1 = t[:, :, 1].min(), t[:, :, 1].max(); p = outline(t.reshape(-1, 3)[:, [0, 2]])
    if p is None: return []
    if len(np.unique(np.round(t[:, :, 1], 3))) == 2: return [(p, y0, y1)]
    n = int(np.clip(np.ceil((y1 - y0) / .06), 1, 60)); h = (y1 - y0) / n; done, live = [], []
    for i in range(n):
        now = []
        for p in level(t, y0 + h * (i + .5)):
            for b in live:
                q = outline(np.concatenate([b[0], p]))
                if q is not None and area(q) < 1.25 * min(area(b[0]), area(p)) + .004: b[0], b[2] = q, y0 + h * (i + 1); now.append(b); live = [c for c in live if c is not b]; break
            else: now.append([p, y0 + h * i, y0 + h * (i + 1)])
        done += live; live = now
    return [tuple(b) for b in done + live]

def levels(t, at):                                # where a line straight down through a point meets a piece
    a, b, c = t[:, 0], t[:, 1], t[:, 2]; d = (b[:, 2] - c[:, 2]) * (a[:, 0] - c[:, 0]) + (c[:, 0] - b[:, 0]) * (a[:, 2] - c[:, 2]); ok = np.abs(d) > 1e-9; a, b, c, d = a[ok], b[ok], c[ok], d[ok]
    u = ((b[:, 2] - c[:, 2]) * (at[0] - c[:, 0]) + (c[:, 0] - b[:, 0]) * (at[1] - c[:, 2])) / d; v = ((c[:, 2] - a[:, 2]) * (at[0] - c[:, 0]) + (a[:, 0] - c[:, 0]) * (at[1] - c[:, 2])) / d
    return (u * a[:, 1] + v * b[:, 1] + (1 - u - v) * c[:, 1])[(u >= 0) & (v >= 0) & (u + v <= 1)]
def thick(t, p, top=99.):                         # how thick a piece is under a top, half way to its corners. What is above that top does not count
    return float(np.median([np.ptp(np.r_[y, y[:1]]) if len(y) else 0. for y in (h[h < top + .01] for h in (levels(t, (p.mean(0) + v) / 2) for v in p))]))

def height(b, q): return b[1] + (q - b[0].mean(0)) @ b[2]                         # of the top of a block over a point
def close(b, blocks, room):                       # the blocks about another one
    lo, hi = b[0].min(0) - room, b[0].max(0) + room
    return [c for c in blocks if c is not b and (c[4] < hi).all() and (c[5] > lo).all()]

blocks, niches, sides_ = [], [], []                           # a block: [outline, height in its middle, slope, thickness, its box (2), a cat can stand on it]
every = np.concatenate([t for k, t, _ in drawn if k in MADE]); middle = every.mean(1)
less, more = every.min(1), every.max(1)
def surface(q, y):                                # the drawn height that is nearest to y over every point
    k = np.flatnonzero((less[:, 0] < q[:, 0].max()) & (more[:, 0] > q[:, 0].min()) & (less[:, 2] < q[:, 1].max()) & (more[:, 2] > q[:, 1].min()) & (less[:, 1] < y.max() + .2) & (more[:, 1] > y.min() - .2))
    a, b, c = every[k, 0], every[k, 1], every[k, 2]; d = (b[:, 2] - c[:, 2]) * (a[:, 0] - c[:, 0]) + (c[:, 0] - b[:, 0]) * (a[:, 2] - c[:, 2]); ok = np.abs(d) > 1e-9; a, b, c, d = a[ok], b[ok], c[ok], d[ok]
    x, z = q[:, :1], q[:, 1:]
    u = ((b[:, 2] - c[:, 2]) * (x - c[:, 0]) + (c[:, 0] - b[:, 0]) * (z - c[:, 2])) / d; v = ((c[:, 2] - a[:, 2]) * (x - c[:, 0]) + (a[:, 0] - c[:, 0]) * (z - c[:, 2])) / d
    h = np.where((u >= 0) & (v >= 0) & (u + v <= 1), u * a[:, 1] + v * b[:, 1] + (1 - u - v) * c[:, 1], 99); far = np.abs(h - y[:, None])
    return h[np.arange(len(q)), far.argmin(1)] if len(d) else np.full(len(q), 99.)
for h in houses:                                  # a crate of oranges, a planter: many small parts that the exporter calls a house. One body, as wide and as high as it is drawn
    if not h['box'] or not in_place(*h['p'].mean(0)): continue
    c = every[(beyond(middle[:, [0, 2]], h['p']) < .02) & (more[:, 1] < h['top'] + .1) & (more[:, 1] > h['top'] - 1.2)]; p = outline(c.reshape(-1, 3)[:, [0, 2]]) if len(c) else None
    if p is None: continue
    q = p.mean(0) + (p[:, None] - p.mean(0)).repeat(8, 1).reshape(-1, 2) * np.tile(np.linspace(.1, .9, 8), len(p))[:, None]; y = surface(q, np.full(len(q), h['top'])); y = y[np.abs(y - h['top']) < .1]
    if len(y) > len(q) / 2: y = float(np.median(y)); blocks.append([p, y, np.zeros(2), y - float(ground(*p.mean(0))), p.min(0), p.max(0), 1])
made = list(pieces())
for _, t, _ in made:
    top = t[:, :, 1].max(); p = outline(t[(t[:, :, 1] > top - .01).all(1)].reshape(-1, 3)[:, [0, 2]])
    if p is None or narrow(p) < .6 or area(p) < 1 or t[:, :, 1].min() < stand(*p.mean(0), t[:, :, 1].min()) + 1.8: continue
    if any(h['full'] > top + 1 and (rim(h['p'], p) < .15).any() for h in houses): balconies.append((p, float(top)))
for name, t, n in made:
    q = t.reshape(-1, 3); lo, hi = q.min(0), q.max(0); wide = hi - lo; at = (lo + hi)[[0, 2]] / 2; whole = outline(q[:, [0, 2]])
    if wide.max() < .1 or np.sort(wide)[1] < .025 or whole is None or narrow(whole) < .028: continue   # a leaf, a wire
    if name == 'plain' and narrow(whole) < .08 and wide[1] > .3 and area(whole) > .01 and lo[1] > stand(*at, lo[1]) + .3 and len(t) < 20: continue   # washing: it gives way
    if any(h['box'] and beyond(at[None], h['p'])[0] < .05 and lo[1] < h['top'] + .1 for h in houses): continue             # measured already
    if any(h['full'] > h['top'] and abs(hi[1] - h['full']) < .13 and (rim(h['p'], whole) < .46).all() for h in houses): continue   # the stones that close a roof wall: the house has them
    if any(len(h['tris']) and h['top'] - .35 < hi[1] < h['top'] + .6 and (rim(h['p'], at[None]) < .45 if wide.max() < .5 else name in ('wood', 'metal') and wide.max() > 1.6 and wide[1] < .5 and (rim(h['p'], whole) < .9).all()) for h in houses): continue   # the rafters, the boards and the gutter of an eave: the roof has them
    w = wall(at, hi[1])
    if w and w[4] < 0 and lo[1] > houses[w[0]]['top'] - .3: w = None                # on the roof, beside its low wall
    base = stand(*(w[2] + w[3] * .5 if w else at), lo[1])                          # what one jumps from
    if hi[1] < base + .03 or lo[1] > base + (1.2 if name == 'bark' else 3.2) and (name == 'bark' or narrow(whole) < .2 or w and w[4] < 0): continue   # high up only what is as wide as a cat: an air conditioner, a balcony, an awning. Not the windows there
    if name == 'bark': k = t[:, :, 1].min(1) < base + 1.2; t, n = t[k], n[k]; q = t.reshape(-1, 3)   # the trunk; the crown is out of the way
    c = np.cross(t[:, 1] - t[:, 0], t[:, 2] - t[:, 0]); size = np.linalg.norm(c, axis=1) / 2; ok = size > 1e-8; t, n, c, size = t[ok], n[ok], c[ok], size[ok]
    up = c / (2 * size[:, None]); up[(up * n).sum(1) < 0] *= -1                    # the side that is drawn
    flat = [] if name == 'bark' else tops(t, up, size); heap = next((f for f in flat if f[3]), None); slant = next((f for f in flat if np.hypot(*f[2]) > .03 and area(f[0]) > .6 * area(whole) and all(area(g[0]) <= area(f[0]) for g in flat)), None)   # a leaning board, not the earth in a pot on a slope: that has its rim over it
    if w and ((whole - w[2]) @ w[3]).max() < .085: solid = []                      # a frame, a pane, a pipe: its body is the house
    elif slant: p, y, slope, _ = slant; flat = []; solid = [[p, y, slope, thick(t, p) or .02, 1]]
    elif heap: p, y, slope, _ = heap; flat = []; solid = [[whole if area(whole) < 1.3 * area(p) else p, y, slope, y - lo[1], 1]]
    else: solid = [[p, b, np.zeros(2), b - a, 0] for p, a, b in bodies(t) if narrow(p) > .028 and b - a > .05]
    for p, y, slope, _ in flat:                                                    # the top of a body carries; a top of another form is a floor that lies on it
        inner = w and ((p - w[2]) @ w[3]).min() <= -.1                             # in the wall
        mate = next((b for b in solid if abs(b[1] - y) < .012 and area(p) > .9 * area(b[0]) and not slope.any()), None)
        if mate: mate[1], mate[4] = y, 1
        elif y > base + .03:                                                       # it lies in the wall, or on a body. Else it is as thick as it is drawn: a seat on legs, the earth of a bed down to the ground, a sheet of cloth
            lies = inner or any(b[3] and b[1] > y - .05 and area(b[0]) > .5 * area(p) and beyond(p.mean(0)[None], b[0])[0] < 0 for b in solid)
            solid.append([p, y, slope, 0. if lies else thick(t, p, y) or (y - base if y < base + .3 else .02), 1])
        if not inner or slope.any(): continue
        # the recess of a window or a door. How deep it is open: the first thing that a level ray meets, at three heights
        side = np.array([-w[3][1], w[3][0]]); u = (p - w[2]) @ side; u0, u1 = u.min(), u.max()
        v = every[(np.abs(middle[:, [0, 2]] - w[2] - side * (u0 + u1) / 2).max(1) < 1.6) & (np.abs(middle[:, 1] - y) < 1.6)]
        v = np.stack([(v[:, :, [0, 2]] - w[2]) @ side, v[:, :, 1] - y, (v[:, :, [0, 2]] - w[2]) @ w[3]], 2); a, b, c = v[:, 0], v[:, 1], v[:, 2]
        d = (b[:, 1] - c[:, 1]) * (a[:, 0] - c[:, 0]) + (c[:, 0] - b[:, 0]) * (a[:, 1] - c[:, 1]); ok = np.abs(d) > 1e-9; a, b, c, d = a[ok], b[ok], c[ok], d[ok]; deep = .24
        for r in np.linspace(u0 + .04, u1 - .04, 80):
            for h in (.1, .2, .3):
                e = ((b[:, 1] - c[:, 1]) * (r - c[:, 0]) + (c[:, 0] - b[:, 0]) * (h - c[:, 1])) / d; f = ((c[:, 1] - a[:, 1]) * (r - c[:, 0]) + (a[:, 0] - c[:, 0]) * (h - c[:, 1])) / d
                z = (e * a[:, 2] + f * b[:, 2] + (1 - e - f) * c[:, 2])[(e >= 0) & (f >= 0) & (e + f <= 1)]; z = z[z < .01]
                if len(z): deep = min(deep, -z.max())
        jamb = q[np.abs((q[:, [0, 2]] - w[2]) @ side - u0) < .03][:, 1].max()
        if deep > .03 and jamb > y + .4: niches.append([w[0], y, jamb] + [k for r, z in ((u0, 0), (u0, -deep), (u1, -deep), (u1, 0)) for k in w[2] + side * r + w[3] * z]); sides_.append(w[1])
    blocks += [[p, y, slope, thick_, p.min(0), p.max(0), on] for p, y, slope, thick_, on in solid]
print(f'{len(blocks)} bodies and tops drawn, {len(niches)} windows and doors with a recess, {len(balconies)} balconies')

# a handle, a grill, a clamp on something bigger adds nothing
rest = []
for b in sorted(blocks, key=lambda b: area(b[0]) * max(b[3], .01)):
    for c in close(b, blocks, .05):
        if c[1] == -99 or not (beyond(b[0], c[0]) < .035).all(): continue
        over = height(c, b[0])
        if b[1] < over.max() + (.012 if b[6] else .06) and b[1] - b[3] > over.min() - c[3] - .06 and (c[3] or not b[3]): b[1] = -99; break
    else: rest.append(b)
blocks = rest

def walls(b):                                     # the walls about a block, as they are at its height: as they are, or with one of their recesses open
    lo, hi, all_ = b[4] - .5, b[5] + .5, []
    for i, h in enumerate(houses):
        if h['box'] or h['full'] < b[1] + .24 or (h['p'].min(0) > hi).any() or (h['p'].max(0) < lo).any() or b[1] > h['top'] - .3 and inside(h['p'], b[0].mean(0)[None])[0]: continue
        all_.append([h['p']])
        for n, k in zip(niches, sides_):
            c = np.array(n[3:]).reshape(4, 2)
            if n[0] == i and n[1] - .15 < b[1] and b[1] + .26 < n[2] and (c.min(0) < hi).all() and (c.max(0) > lo).all():
                a = h['p']; d = a[(k + 1) % len(a)] - a[k]; all_[-1].append(np.insert(a, k + 1, c if (c[3] - c[0]) @ d > 0 else c[::-1], axis=0))
    return all_
def fits(b):                                      # is there a spot on it for four paws, with room for the body above them and beside the wall
    near = close(b, blocks, .35); under, over = [c for c in near if c[6]] + [b], [c for c in near if c[3]]; about = walls(b)
    a, n = sides(b[0]); along = n[np.ptp(b[0] @ n.T, axis=0).argmin()][::-1] * [1, -1]   # its long axis
    x, z = np.meshgrid(*(np.arange(b[4][i] + .02, b[5][i], .04) for i in (0, 1))); mid = (b[0] @ np.stack([along, along[::-1] * [-1, 1]], 1)).T; mid = (mid.min(1) + mid.max(1)) / 2
    line = np.outer(np.linspace(-.5, .5, 21), along) + np.stack([along, along[::-1] * [-1, 1]], 1) @ mid                     # and the middle of it
    at = np.concatenate([np.stack([x.ravel(), z.ravel()], 1), line]); at = at[beyond(at, b[0]) < 0]
    for way in [along] + [np.array([np.sin(k * np.pi / 8), np.cos(k * np.pi / 8)]) for k in range(8)]:
        side = np.array([-way[1], way[0]]); ok = np.ones(len(at), bool)
        for far in (-.12, .12):
            for off in (-.055, .055):
                q = at + way * far + side * off; y = height(b, q)
                ok &= np.any([(beyond(q, c[0]) < 0) & (np.abs(height(c, q) - y) < .045) for c in under], axis=0)
        for far, wide in ((-.2, .09), (0, .09), (.21, .09)):
            q = at + way * far; y = height(b, q)
            for house in about: ok &= np.any([~inside(p, q) & (rim(p, q) > wide - .01) for p in house], axis=0)
            for c in over: ok &= ~((beyond(q, c[0]) < wide) & (height(c, q) > y + .05) & (height(c, q) - c[3] < y + .26))
        if ok.any(): return True
    return False
for b in blocks: b.append(bool(b[6]) and fits(b))
side_ = [b for b in blocks if b[6] and not b[7] and any(c[7] and (np.abs(height(c, b[0]) - height(b, b[0])) < .03).all() and beyond(b[0], c[0]).min() < .02 for c in close(b, blocks, .02))]   # the floor of a recess behind a sill: two paws stand there
for b in blocks: b[6] = b.pop() or any(b is c for c in side_)
def spots(b):                                     # a lattice of points on a top, of a long one a coarser one
    step = max(.03, np.sqrt(area(b[0]) / 600)); x, z = np.meshgrid(*(np.arange(b[4][i] + step / 2, b[5][i], step) for i in (0, 1))); q = np.stack([x.ravel(), z.ravel()], 1); return q[beyond(q, b[0]) < -.005]
off = 0
for b in blocks:                                  # no invisible floors: a top is where something is drawn, or it is none
    if not b[6]: continue
    q = spots(b); y = height(b, q)
    for c in close(b, blocks, 0):
        if c[6]: k = (beyond(q, c[0]) > 0) | (np.abs(height(c, q) - y - .06) > .05); q, y = q[k], y[k]   # the one a little higher is the top there
    if len(q) and (np.abs(surface(q, y) - y) < .035).mean() < .5: b[6] = False; off += 1
def rise(b): return b[1] - stand(*b[0].mean(0), b[1] - b[3])                    # its top over the street or the roof
blocks = [b for b in blocks if b[6] or b[3] > .05 and rise(b) > .24]              # what carries nobody and is lower than a stair is stepped over
def hollow(b):                                    # a top that is no body and lies on none: one would stand inside it, or come up through it
    m, y = b[0].mean(0), b[1] - .06
    return b[6] and not b[3] and .24 < rise(b) < 1.8 and not any(h['full'] > y and inside(h['p'], m[None])[0] for h in houses) and not any(
        c[3] and beyond(m[None], c[0])[0] < 0 and height(c, m) > y - .02 and height(c, m) - c[3] < y for c in close(b, blocks, 0))
bare = [f'{b[0].mean(0).round(2)} at {b[1]:.2f} m' for b in blocks if hollow(b)]

place['blocks'] = sorted([round(float(b[1]), 3), round(float(b[3]), 3), round(float(b[2][0]), 4) + 0., round(float(b[2][1]), 4) + 0., int(b[6]), *(round(float(v), 3) for v in b[0].ravel())] for b in blocks) + place.get('cars', [])
place['niches'] = sorted([n[0], *(round(float(v), 3) for v in n[1:])] for n in niches)
place['solids'] = [s for s in place['solids'] if len(s) > 4 and s[3] == .2 and s[4] == .42 and any(b[6] and beyond(np.array([[s[0], s[2]]]), b[0])[0] < 0 and abs(b[1] - s[1] - s[4]) < .03 for b in blocks)]
print(f'{len(blocks)} blocks, {sum(b[6] for b in blocks)} carry a cat, {off} tops were not drawn there, {len(niches)} recesses, {len(place["solids"])} rounds of the benches, {len(trees)} trees that carry')
text = json.dumps(place, separators=(',', ':'))
if not check: open(file, 'w').write(text)
elif text != open(file).read(): sys.exit(f'{file} is not what this place measures: run it without --check')
if bare: sys.exit(f'{len(bare)} tops lie on nothing: ' + ', '.join(bare))
