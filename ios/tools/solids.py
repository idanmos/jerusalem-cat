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

mesh_mode = sys.argv[1] == '--mesh'
raw, out = sys.argv[2:4] if mesh_mode else sys.argv[1:3]
file = out + '/Nahlaot.json'
place = json.load(open(file))
# run again, it begins from what the exporter and the first cut gave: the heights and the tops below are found anew
def top_of(s): return len(s) > 4 and (s[3] == .16 or s[3] == .2 and s[4] == .42)
place['solids'] = [s if top_of(s) else s[:4] for s in place['solids']]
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
    for s in place.get('slabs', []):                  # a bed or a planter has its own exact shape
        (x, z, a, b, l, w), g1 = s[:6], .12
        draw.polygon([at(x + a * i * (l + g1) - b * j * (w + g1), z + b * i * (l + g1) + a * j * (w + g1)) for i, j in ((-1, -1), (-1, 1), (1, 1), (1, -1))], fill=1)
    left = seen & (np.asarray(covered) == 0)
    print(f'{seen.sum()} spots of 10 cm are drawn at the height of a cat, {left.sum()} of them without a solid')
    added, rows, cols = 0, *N
    def thick(j0, j1, i0, i1):                        # how many of the nine spots around each bare one are bare
        w = np.pad(left, 1)[j0:j1 + 2, i0:i1 + 2] if j0 == i0 == 0 else left[j0 - 1:j1 + 1, i0 - 1:i1 + 1]
        w = w.astype(np.int8)
        return sum(w[a:w.shape[0] - 2 + a, b:w.shape[1] - 2 + b] for a in range(3) for b in range(3)) * w[1:-1, 1:-1]
    near = np.zeros(N, np.int8); near[:] = thick(0, rows, 0, cols); best = near.max(1)
    while best.max():                                 # the thickest rest first; only the surroundings of a new solid are counted again
        j = int(best.argmax()); i = int(near[j].argmax())
        js, is_ = np.where(left[max(0, j - 1):j + 2, max(0, i - 1):i + 2])
        x, z = (max(0, i - 1) + is_.mean() + .5) * CELL + OX, (max(0, j - 1) + js.mean() + .5) * CELL + OZ
        place['solids'].append([round(x, 3), round(float(ground(x, z)), 3), round(z, 3), .11]); added += 1
        px, pz = at(x, z); r = (.11 + .08) / CELL
        disc = Image.new('L', (13, 13)); ImageDraw.Draw(disc).ellipse((px - r - (i - 6), pz - r - (j - 6), px + r - (i - 6), pz + r - (j - 6)), fill=1)
        left[j - 6:j + 7, i - 6:i + 7] &= np.asarray(disc) == 0
        near[j - 7:j + 8, i - 7:i + 8] = thick(j - 7, j + 8, i - 7, i + 8); best[j - 7:j + 8] = near[j - 7:j + 8].max(1)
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
    for s in place.get('slabs', []): dx, dz = c[:, 0] - s[0], c[:, 2] - s[1]; keep &= (np.abs(dx * s[2] + dz * s[3]) > s[4] + .06) | (np.abs(dz * s[2] - dx * s[3]) > s[5] + .06)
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
        for i, box in enumerate(ndimage.find_objects(lab), 1):   # each patch in its own small window
            sel = lab[box] == i; area = sel.sum() * PCELL * PCELL
            if area < .03: continue
            ys, xs = np.where(sel); ys, xs = ys + box[0].start, xs + box[1].start
            cells = np.stack([xs * PCELL + OX, ys * PCELL + OZ], 1)
            yield {'area': float(area), 'cells': cells, 'at': cells.mean(0), 'y': float(np.median(net[box][sel])),
                   'mat': MATS[int(np.median(mat[box][sel])) - 1],
                   'wide': float((xs.max() - xs.min() + 1) * PCELL), 'deep': float((ys.max() - ys.min() + 1) * PCELL)}
all_patches = list(patches())

FRAMES = [(min(q[0] for q in h['p']), max(q[0] for q in h['p']), min(q[1] for q in h['p']), max(q[1] for q in h['p'])) for h in place['houses']]
def inside_house(x, z):
    for house, (x0, x1, z0, z1) in zip(place['houses'], FRAMES):
        if not (x0 <= x <= x1 and z0 <= z <= z1): continue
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
place['solids'] = [s for s in place['solids'] if not (len(s) > 4 and s[3] < .19)]  # discs of an earlier run of this tool
have, discs = {}, []                                  # the seats there are, by the metre they stand in
def keep_seat(x, z): have.setdefault((int(x // 1), int(z // 1)), []).append((x, z))
def taken(x, z): return any(np.hypot(x - a, z - b) < .3 for i in (-1, 0, 1) for j in (-1, 0, 1) for a, b in have.get((int(x // 1) + i, int(z // 1) + j), ()))
for s in place['solids']:
    if len(s) > 4: keep_seat(s[0], s[2])
for p in all_patches:
    h = p['y'] - float(ground(*p['at']))
    thin = min(p['wide'], p['deep'])
    if p['mat'] == 'bark' or not .14 < h < 1.35 or p['area'] < .07: continue
    if thin < .16 and not (p['area'] >= .1 and thin >= .09 and h > .5): continue   # a sill is narrow, and still a seat
    if inside_house(*p['at']): continue                                          # a roof, a crate of the houses: already there
    cells = p['cells']
    axis = np.linalg.svd(cells - p['at'], full_matrices=False)[2][0]
    along = (cells - p['at']) @ axis
    for t in np.arange(along.min() + .1, along.max() - .05, .3):
        at = p['at'] + axis * t
        if np.min(np.hypot(*(cells - at).T)) > .12 or inside_house(*at): continue
        if taken(*at): continue
        gy = float(ground(*at)); hh = p['y'] - gy
        if .12 < hh < 1.4: discs.append([round(float(at[0]), 3), round(gy, 3), round(float(at[1]), 3), .16, round(float(hh), 3)]); keep_seat(discs[-1][0], discs[-1][2])
place['solids'] += discs

# ---- a thing is as high as it is drawn, no more: the leg of a bench is no post of a man's height beside the seat
near = {}
for i, s in enumerate(place['solids']):
    if len(s) == 4: near.setdefault((int(s[0] // 1), int(s[2] // 1)), []).append(i)
tall = {}
for name, p, _ in drawn:
    if name in SOFT: continue
    lowest = p[:, :, 1].min(1) - ground(p[:, :, 0].mean(1), p[:, :, 2].mean(1))
    p = p[(lowest < 1.3) & in_place(p[:, 0, 0], p[:, 0, 2])]
    if not len(p): continue
    a, b, cc = p[:, 0], p[:, 1], p[:, 2]
    size = np.linalg.norm(np.cross(b - a, cc - a), axis=1) / 2
    tri = np.repeat(p, np.clip((size / .0015).astype(int), 3, 900), axis=0)
    u, v = np.sqrt(rng.random(len(tri)))[:, None], rng.random(len(tri))[:, None]
    q = np.concatenate([tri[:, 0] * (1 - u) + tri[:, 1] * (u * (1 - v)) + tri[:, 2] * (u * v), p.reshape(-1, 3)])
    key = np.floor(q[:, [0, 2]]).astype(int)
    order = np.lexsort((key[:, 1], key[:, 0])); q, key = q[order], key[order]
    edge = np.flatnonzero(np.any(np.diff(key, axis=0) != 0, axis=1)) + 1
    boxes = {tuple(key[i]): (i, j) for i, j in zip(np.r_[0, edge], np.r_[edge, len(key)])}
    for (kx, kz), those in near.items():
        for dx in (-1, 0, 1):
            for dz in (-1, 0, 1):
                if (kx + dx, kz + dz) not in boxes: continue
                i, j = boxes[kx + dx, kz + dz]; w = q[i:j]
                for k in those:
                    s = place['solids'][k]
                    hit = w[np.hypot(w[:, 0] - s[0], w[:, 2] - s[2]) < s[3] + .03, 1] - s[1]
                    hit = hit[hit < 1.6]
                    if len(hit): tall[k] = max(tall.get(k, 0), float(hit.max()))
low = 0
for k, s in enumerate(place['solids']):
    if k in tall and tall[k] < 1.2: place['solids'][k] = s[:4] + [round(max(tall[k], .1), 3)]; low += 1
print(f'{low} things are lower than a cat can jump, and may be stepped on')
print(f'{len(discs)} standable discs, {len(trees)} trees that carry, {len(place["solids"])} solids in all')
json.dump(place, open(file, 'w'), separators=(',', ':'))
