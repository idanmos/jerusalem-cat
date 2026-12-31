"""Gives a solid shape to everything in the free roaming that a cat could walk into and that has none yet,
and finds what it can stand on and which trees would carry it.

    python3 tools/solids.py <folder of export.js> <app data folder>        (after pack.py)
    python3 tools/solids.py --mesh <Places/roaming.mesh> <app data folder> (the same, from the packed place)

All that is drawn is cut at three heights of a cat's body. What is not covered there by a house or a solid
gets round solids of its own. Then the flat tops a cat can stand on (a bench is already there from the
exporter; here: crates, door steps, window sills and flower boxes, the top of an air conditioner) become
solids with a height, tiled with discs, and a tree with a thick trunk and a fork becomes a tree:
[x, ground, z, trunk radius, fork height, seat radius] in Nahlaot.json. A cypress has no fork to sit in
and a climber on a wall is not a tree: neither is one.
"""
import json, struct, sys, zlib
import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage
from scipy.spatial import ConvexHull

mesh_mode = sys.argv[1] == '--mesh'
raw, out = sys.argv[2:4] if mesh_mode else sys.argv[1:3]
file = out + '/Nahlaot.json'
place = json.load(open(file))
place['solids'] = [s[:4] if s[3] == .11 else s for s in place['solids']]   # posts of an earlier run get their height again below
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
            if '.near.' not in name: continue
            tris = idx[i0:i0 + ic].reshape(-1, 3) + v0
            yield name.split('.')[0], pts['p'][tris].astype(np.float64), pts['n'][tris][:, 0, 1] / 127
    else:
        d = json.load(open(raw + '/raw.json'))
        corner = np.array(list(map(float, open(raw + '/raw.parts').readline().split())))
        points = np.fromfile(raw + '/raw.bin', '<f4')
        for name, first, count in d['parts']:
            t = points[first // 4:first // 4 + count * 14].reshape(-1, 14)
            yield name, (t[:, :3] - corner).reshape(-1, 3, 3).astype(np.float64), t.reshape(-1, 3, 14)[:, 0, 4]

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

if not mesh_mode:
    seen = np.zeros(N, bool)
    for name, t, _ in drawn:
        if name in SOFT: continue
        t = t[(t[:, :, 0].min(1) > OX + 1) & (t[:, :, 0].max(1) < OX + WIDE - 1) & (t[:, :, 2].min(1) > OZ + 1) & (t[:, :, 2].max(1) < OZ + DEEP - 1)]
        for lift in (.12, .22, .32):                  # where each triangle meets that height
            y = t[:, :, 1] - ground(t[:, :, 0], t[:, :, 2]) - lift
            m = (y.min(1) < 0) & (y.max(1) > 0)
            ends = []
            for a, b in ((0, 1), (1, 2), (2, 0)):
                cut = y[m, a] * y[m, b] < 0
                k = np.where(cut, y[m, a] / np.where(cut, y[m, a] - y[m, b], 1), np.nan)
                ends.append(t[m, a] + (t[m, b] - t[m, a]) * k[:, None])
            for a, b in ((0, 1), (1, 2), (0, 2)):
                for s in np.linspace(0, 1, 60):
                    q = ends[a] + (ends[b] - ends[a]) * s
                    q = ((q[~np.isnan(q[:, 0])] - [OX, 0, OZ]) / CELL).astype(int)
                    seen[q[:, 2], q[:, 0]] = True

    covered = Image.new('L', (N[1], N[0]))
    draw, at = ImageDraw.Draw(covered), lambda x, z: ((x - OX) / CELL, (z - OZ) / CELL)
    for h in place['houses']: draw.polygon([at(*q) for q in h['p']], fill=1); draw.line([at(*q) for q in h['p'] + h['p'][:1]], fill=1, width=5)
    for s in place['solids']: x, z = at(s[0], s[2]); r = (s[3] + .08) / CELL; draw.ellipse((x - r, z - r, x + r, z + r), fill=1)
    def bare(): return seen & (np.asarray(covered) == 0)   # drawn once, then each new solid is drawn in

    left = bare()
    print(f'{seen.sum()} spots of 10 cm are drawn at the height of a cat, {left.sum()} of them without a solid')
    added = 0
    while left.any():                                 # the thickest rest first
        near = ndimage.uniform_filter(left.astype(np.float32), 3) * left
        j, i = np.unravel_index(near.argmax(), near.shape)
        js, is_ = np.where(left[max(0, j - 1):j + 2, max(0, i - 1):i + 2])
        x, z = (max(0, i - 1) + is_.mean() + .5) * CELL + OX, (max(0, j - 1) + js.mean() + .5) * CELL + OZ
        place['solids'].append([round(x, 3), round(float(ground(x, z)), 3), round(z, 3), .11]); added += 1
        px, pz = at(x, z); r = (.11 + .08) / CELL; draw.ellipse((px - r, pz - r, px + r, pz + r), fill=1)
        left = bare()
    print(f'{added} solids added, {len(place["solids"])} in all')

# ---- flat tops to stand on, and the fork of a tree: up-facing triangles, sampled onto a 5 cm net
PCELL = .05
PS = (int(np.ceil(DEEP / PCELL - 1e-9)), int(np.ceil(WIDE / PCELL - 1e-9)))
top = np.full(PS, -9, np.float32); mat = np.zeros(PS, np.int8)
MATS = ['plaster', 'metal', 'wood', 'plain', 'prop', 'ashlar', 'bark']
rng = np.random.default_rng(7)
for name, p, nor in drawn:
    if name not in MATS or not len(p): continue
    c = p.mean(1); h = c[:, 1] - ground(c[:, 0], c[:, 2])
    keep = (nor > .85) & in_place(c[:, 0], c[:, 2]) & (h > .12) & (h < 2.4)
    p = p[keep]
    if not len(p): continue
    a, b, cc = p[:, 0], p[:, 1], p[:, 2]
    area = np.abs((b[:, 0] - a[:, 0]) * (cc[:, 2] - a[:, 2]) - (cc[:, 0] - a[:, 0]) * (b[:, 2] - a[:, 2])) / 2
    tri = np.repeat(p, np.clip((area / .0012).astype(int), 1, 400), axis=0)
    u, v = rng.random(len(tri)), rng.random(len(tri)); su = np.sqrt(u)
    q = tri[:, 0] * (1 - su)[:, None] + tri[:, 1] * (su * (1 - v))[:, None] + tri[:, 2] * (su * v)[:, None]
    ij = np.floor((q[:, [0, 2]] - [OX, OZ]) / PCELL).astype(int); ok = (ij >= 0).all(1) & (ij[:, 0] < PS[1]) & (ij[:, 1] < PS[0]); ij, q = ij[ok], q[ok]
    hh = q[:, 1] - ground(q[:, 0], q[:, 2]); ok = (hh > .12) & (hh < 2.4); ij, q = ij[ok], q[ok]
    order = np.argsort(q[:, 1]); ij, q = ij[order], q[order]
    top[ij[:, 1], ij[:, 0]] = q[:, 1]; mat[ij[:, 1], ij[:, 0]] = MATS.index(name) + 1

def patches():
    net = top
    q = np.where(net > -9, np.round(net / .07).astype(np.int32), -999)
    for v in np.unique(q[q > -999]):
        lab, count = ndimage.label(q == v, np.ones((3, 3)))
        for i in range(1, count + 1):
            sel = lab == i; area = sel.sum() * PCELL * PCELL
            if area < .03: continue
            ys, xs = np.where(sel)
            cells = np.stack([xs * PCELL + OX, ys * PCELL + OZ], 1)
            yield {'area': float(area), 'cells': cells, 'at': cells.mean(0), 'y': float(np.median(net[sel])),
                   'mat': MATS[int(np.median(mat[sel])) - 1],
                   'wide': float((xs.max() - xs.min() + 1) * PCELL), 'deep': float((ys.max() - ys.min() + 1) * PCELL)}
all_patches = list(patches())

def inside_house(x, z):
    for house in place['houses']:
        p, answer, j = house['p'], False, len(house['p']) - 1
        for i in range(len(p)):
            if (p[i][1] > z) != (p[j][1] > z) and x < (p[j][0] - p[i][0]) * (z - p[i][1]) / (p[j][1] - p[i][1]) + p[i][0]: answer = not answer
            j = i
        if answer: return True
    return False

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
            c = p.mean(1); keep = (nor > .85) & (np.hypot(c[:, 0] - cx, c[:, 2] - cz) < .7) & (c[:, 1] - gy > .8) & (c[:, 1] - gy < 2.4)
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
# the fragments of the trunk itself are not separate things to bump into any more
place['solids'] = [s for s in place['solids'] if not any(np.hypot(s[0] - t[0], s[2] - t[2]) < t[3] * .95 and len(s) <= 4 for t in trees)]

# ---- standable tops, tiled with discs of 16 cm (the benches of the exporter are 20 cm and stay)
place['solids'] = [s for s in place['solids'] if not (len(s) > 4 and s[3] != .2)]  # discs of an earlier run of this tool
have = [(s[0], s[2]) for s in place['solids'] if len(s) > 4]
discs, carry = [], []
for p in all_patches:
    h = p['y'] - float(ground(*p['at']))
    thin = min(p['wide'], p['deep'])
    if p['mat'] == 'bark' or not .14 < h < 1.35 or p['area'] < .07: continue
    if thin < .16 and not (p['area'] >= .1 and thin >= .09 and h > .5): continue   # a sill is narrow, and still a seat
    if inside_house(*p['at']): continue                                          # a roof, a crate of the houses: already there
    cells = p['cells']
    carry.append(p)
    if thin > 1:                                                                 # a well, a wide step: rounds inside its outline until it is covered
        edges = ConvexHull(cells).equations
        room = -(cells @ edges[:, :2].T + edges[:, 2]).max(1)                     # how far each spot is from the edge
        covers = np.hypot(*(cells[:, None] - cells).transpose(2, 0, 1)) < np.where(room > .12, room + .07, 0)[:, None]
        left = np.ones(len(cells), bool)
        while (covers & left).sum(1).max() > len(cells) * .005:
            k = (covers & left).sum(1).argmax(); left &= ~covers[k]
            x, z = cells[k]; gy = float(ground(x, z))
            discs.append([round(float(x), 3), round(gy, 3), round(float(z), 3), round(float(room[k]), 2), round(p['y'] - gy, 3)])
        continue
    axis = np.linalg.svd(cells - p['at'], full_matrices=False)[2][0]
    along = (cells - p['at']) @ axis
    middle = max(p['wide'], p['deep']) < .6                                       # the seat of a chair holds one cat
    for t in [0] if middle else np.arange(along.min() + .1, along.max() - .05, .3):
        at = p['at'] + axis * t
        if np.min(np.hypot(*(cells - at).T)) > .12 or inside_house(*at): continue
        if any(np.hypot(at[0] - x, at[1] - z) < .29 for x, z in have + [(d[0], d[2]) for d in discs]): continue
        gy = float(ground(*at)); hh = p['y'] - gy
        if .12 < hh < 1.4: discs.append([round(float(at[0]), 3), round(gy, 3), round(float(at[1]), 3), .16, round(float(hh), 3)])
place['solids'] += discs

# ---- a post at the edge of such a top ends there too, unless what is drawn goes on more than a stair above it
corners = np.concatenate([p.reshape(-1, 3) for name, p, _ in drawn if name not in SOFT])
lowered = 0
for s in place['solids']:
    if s[3] != .11: continue
    above = corners[np.hypot(corners[:, 0] - s[0], corners[:, 2] - s[2]) < .16][:, 1]
    levels = [p['y'] for p in carry if np.min(np.hypot(*(p['cells'] - [s[0], s[2]]).T)) < .12
              and not ((above > p['y'] + .26) & (above < s[1] + 1.6)).any()]
    if levels: s.append(round(max(levels) - s[1], 3)); lowered += 1
print(f'{lowered} posts end at the top they stand beside')
print(f'{len(discs)} standable discs, {len(trees)} trees that carry, {len(place["solids"])} solids in all')
json.dump(place, open(file, 'w'), separators=(',', ':'))
