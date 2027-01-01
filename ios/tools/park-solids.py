"""Solids for the park courses (3 Gazelle Valley, 9 Sacher Park, 10 Biblical Zoo).

Their browser levels carry almost no `solid` fx, so the cat ran through trunks,
logs and lamp posts. This reads the packed mesh of the place, takes bark, metal
and wood triangles at a cat's body height near the way, clusters them into round
solids, and writes them as `solid` zones into the course data. Solids whose
centre is within 2.2 m of the way are skipped, and so is every solid that one of
the recorded runs comes near (they leave the way too), so the recordings stay as
they are; anywhere else a trunk is a trunk.

    python3 ios/tools/park-solids.py        (from the repository root, idempotent)
"""
import json, struct, zlib
import numpy as np
from scipy import ndimage

COURSES = (3, 9, 10)
MATS = ('bark', 'metal', 'wood')          # trunks and logs, lamp posts, benches and fences
CELL = 0.25                               # cluster net, metres in course measure


def mesh(n):
    data = zlib.decompress(open(f'ios/Data/Places/{n}.mesh', 'rb').read(), -15)
    cnt = struct.unpack('<I', data[4:8])[0]
    heads = []
    for i in range(cnt):
        off = 8 + i * 64
        heads.append((data[off:off + 24].split(b'\0')[0].decode(),
                      *struct.unpack('<4I', data[off + 24:off + 40])))
    total = max(v0 + vc for _, v0, vc, _, _ in heads)
    itotal = max(i0 + ic for _, _, _, i0, ic in heads)
    point = np.dtype([('p', '<f4', 3), ('n', 'i1', 4), ('rest', 'V28')])
    base = 8 + cnt * 64
    pts = np.frombuffer(data[base:base + total * 44], point)
    idx = np.frombuffer(data[base + total * 44:base + total * 44 + itotal * 4], '<u4')
    for name, v0, vc, i0, ic in heads:
        if name.split('.')[0] in MATS and '.near.' in name:
            yield pts['p'][idx[i0:i0 + ic].reshape(-1, 3) + v0].astype(np.float64)


def ground(course, x, z):
    """The course's own ground height (a height every two metres), as Course.height."""
    best = -99.0
    for g in course['ground']:
        if g['x'] <= x < g['x'] + 32 and g['z'] <= z < g['z'] + 32:
            u, v = (x - g['x']) / 2, (z - g['z']) / 2
            i, j = min(15, int(u)), min(15, int(v))
            a, b = u - i, v - j
            h = lambda ii, jj: g['h'][jj * 17 + ii] / 100
            best = (h(i, j) * (1 - a) + h(i + 1, j) * a) * (1 - b) + \
                   (h(i, j + 1) * (1 - a) + h(i + 1, j + 1) * a) * b
    return best


for n in COURSES:
    course = json.load(open(f'ios/Data/Courses/{n}.json'))
    way = np.array([w[:3] for w in course['way']])
    # sample the way every metre, for distance checks
    samples = []
    for a, b in zip(way, way[1:]):
        steps = max(1, int(np.hypot(*(b - a)[[0, 2]])))
        samples += [a + (b - a) * t / steps for t in range(steps)]
    samples = np.array(samples)

    centres = []
    for tris in mesh(n):
        c = tris.mean(1)
        # near the way in plan, and spanning a cat's body height above its ground
        d = np.min(np.hypot(c[:, 0, None] - samples[None, :, 0],
                            c[:, 2, None] - samples[None, :, 2]), axis=1)
        keep = d < 14
        c, tris = c[keep], tris[keep]
        if not len(c):
            continue
        g = np.array([ground(course, x, z) for x, z in c[:, [0, 2]]])
        lo, hi = tris[:, :, 1].min(1) - g, tris[:, :, 1].max(1) - g
        keep = (lo < 0.9) & (hi > 0.25) & (g > -90)
        centres.append(np.stack([c[keep, 0], g[keep], c[keep, 2]], 1))
    centres = np.concatenate(centres)
    print(f'{n}: {len(centres)} body-height triangles near the way')

    # cluster on a 25 cm net; a cluster is one trunk, post or bench end
    ij = np.floor(centres[:, [0, 2]] / CELL).astype(int)
    origin = ij.min(0)
    net = np.zeros(tuple(ij.max(0) - origin + 1), bool)
    net[ij[:, 0] - origin[0], ij[:, 1] - origin[1]] = True
    lab, count = ndimage.label(net, np.ones((3, 3)))
    cell_lab = lab[ij[:, 0] - origin[0], ij[:, 1] - origin[1]]

    runs = [json.load(open(f'ios/tools/linux/runs/{n}-{how}.json'))['places'] for how in ('stick', 'swipe', 'tilt')]
    ran = np.concatenate([np.array(r).reshape(-1, 3) for r in runs])

    solids = []
    for k in range(1, count + 1):
        sel = centres[cell_lab == k]
        if len(sel) < 6:
            continue
        x, z = np.median(sel[:, 0]), np.median(sel[:, 2])
        wide = max(sel[:, 0].max() - sel[:, 0].min(), sel[:, 2].max() - sel[:, 2].min())
        if wide > 3.2:
            continue                      # a fence or a hedge line, not one round thing
        if np.min(np.hypot(samples[:, 0] - x, samples[:, 2] - z)) < 2.2:
            continue                      # on the way: the recordings keep their line
        y = float(np.median(sel[:, 1]))
        r = float(np.clip(wide / 2 + 0.18, 0.32, 1.1))
        if np.min(np.hypot(ran[:, 0] - x, ran[:, 2] - z)) < r + 1.6:
            continue                      # a recorded run passes here
        solids.append({'kind': 'solid', 'at': [round(float(x), 3), round(y, 3), round(float(z), 3)],
                       'radius': round(r, 3)})
    # one solid where two overlap
    solids.sort(key=lambda s: -s['radius'])
    kept = []
    for s in solids:
        if all(np.hypot(s['at'][0] - t['at'][0], s['at'][2] - t['at'][2]) > s['radius'] + t['radius'] * 0.5
               for t in kept):
            kept.append(s)
    before = [z for z in course['zones'] if z['kind'] != 'solid']
    course['zones'] = before + kept
    json.dump(course, open(f'ios/Data/Courses/{n}.json', 'w'), separators=(',', ':'))
    print(f'{n}: {len(kept)} solids written, {len(course["zones"])} zones in all')
