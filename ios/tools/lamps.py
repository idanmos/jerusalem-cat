#!/usr/bin/env python3
"""The lamps of the roaming after dark. Before, a light from nowhere went with the cat, and not one lamp of the lanes shone.
    python3 ios/tools/lamps.py            hangs the street lamps (Data/Places/lamps.mesh) and works out what all lamps light (Data/ground_lamps.png)
    python3 ios/tools/lamps.py --check    only looks whether both still fit the street
It only reads the street, so it goes last, after every tool that changes Places/roaming.mesh or Nahlaot.json. Twice is the same as once.

What is real: in December 2024 the lanes of Nahlaot had small flat white lamps on thin bent arms, some 4 m up on the walls, one side of a lane, one after
the other, and here and there a lamp over a door. The stone kept its own colour. Under a lamp a wall is bright and above it dark, and where there is no lamp
the lane is nearly black. https://commons.wikimedia.org/wiki/File:123394_jerusalem_nachlaot_neighborhood_PikiWiki_Israel.jpg and, in the same walk, 123382 and 123410
What is not known: on which houses they hang. STREET is a guess, one about every 18 m where no lantern burns. Nothing hangs on a place of worship."""
import json, os, re, struct, subprocess, sys, tempfile, zlib
import numpy as np
from PIL import Image
from panes import POINT, load

here = os.path.dirname(os.path.abspath(__file__)); data = here + '/../Data/'; MESH, PICTURE, OWN = data + 'Places/roaming.mesh', data + 'ground_lamps.png', data + 'Places/lamps.mesh'
STREET = [(-4.9, -56), (-5, -43), (6.3, -18.5), (-6.6, 7.5), (18, -56), (18, -41), (18.5, -29), (19.4, 2), (-27.4, -33), (-26.6, -49), (-26.4, 7), (-38, 19.2), (-14.5, 13.4), (26.5, 9.4),
          (43.5, 7.4), (-32, 38), (-22, 44.2), (4, 41.8), (25.5, 32.3), (44, 33), (-13.5, -28.8)]   # x, z near the wall that carries it
HIGH, OUT = 4.2, 1.02                                        # metres over the ground, and from the wall to the middle of the lamp
KINDS = {1: (4.2, 13.), 2: (11., 25.), 3: (2.6, 10.), 4: (8., 20.)}   # a lantern, a street lamp, the small lamp on the iron arm, a lamp on a post in the park: how strong (1: a white thing a metre away is as light as white in the sun of noon), and how far it reaches
APART = 5.5                                                  # of lanterns so near to each other only one burns
HOLY = [(29.8, 47.6), (52.9, 58.4), (-7.5, 72.5), (37.9, 77.9)]   # as in dress.py
N, WIDE, MOST = 512, 124., 1.5                               # the picture, over the original Nahlaot square; MOST is the light that 255 stands for


def houses(tops=False):
    """The houses alone. The rules keep low walls, beds and steps in the same list, but a house rises more than 2.6 m over its ground."""
    # Joined streets have independent east-west and north-south sample counts.
    with open(data + 'Nahlaot.json') as source:
        d = json.load(source)
    g = d['ground']
    n = g['n']
    rows = g.get('m', n)
    h = np.array(g['h'], float).reshape(rows, n)
    found = []
    for q in d['houses']:
        p = np.array(q['p'], float); i, j = np.round(p.mean(0) - [g['x'], g['z']]).astype(int)
        if not (0 <= i < n and 0 <= j < rows) or q['top'] - h[j, i] > 2.6: found.append((p, q['top']))
    return [t if tops else p for p, t in found]
def within(p, h):
    a, b = h, np.roll(h, 1, 0); m = (a[:, 1] > p[1]) != (b[:, 1] > p[1])
    return bool((m & (p[0] < (b[:, 0] - a[:, 0]) * (p[1] - a[:, 1]) / np.where(m, b[:, 1] - a[:, 1], 1) + a[:, 0])).sum() % 2)
def wall(p, all_):
    """The nearest wall: a point on it, the way out of the house, and which house."""
    best = None
    for i, h in enumerate(all_):
        for a, b in zip(h, np.roll(h, -1, 0)):
            e = b - a; k = np.clip((p - a) @ e / (e @ e), 0, 1); m = a + e * k; d = np.hypot(*(p - m))
            if best is None or d < best[0]: n = np.array([e[1], -e[0]]) / np.hypot(*e); best = (d, m, -n if within(m + n * .05, h) else n, i)
    return best[1:]


def whole():
    """The street with one piece for each material. cells.py cuts it where it likes, through a lantern too: here equal points on both sides of a cut are one again."""
    raw, parts, points, index = load(MESH); made, P, I = [], [], []; v = k = 0
    # connect-market.py tags the imported cells. Their second UV stores baked
    # illumination, while the park uses that channel to identify actual fixtures.
    def material(name):
        """Keep the imported shading data separate while retaining all shadow geometry."""
        kind, _, suffix = name.partition('.')
        if kind == 'plain' and suffix.split('.')[-1].startswith(('shop', 'city')):
            return 'plain.market'
        return kind
    for kind in sorted({material(p[0]) for p in parts}):
        c = np.concatenate([points[index[i:i + n].astype(int) + a] for name, a, _, i, n in parts if material(name) == kind]); _, first, back = np.unique(c.view(np.dtype((np.void, points.dtype.itemsize))), return_index=True, return_inverse=True)
        made.append((kind, v, len(first), k, len(c))); P.append(c[first]); I.append(back.reshape(-1)); v += len(first); k += len(c)
    return raw, made, np.concatenate(P), np.concatenate(I)
def faces(parts, points, index, kinds=None):
    return [(name, (index[i:i + k].astype(int) + v).reshape(-1, 3)) for name, v, _, i, k in parts if kinds is None or name.split('.')[0] in kinds]
def height(T, x, z):
    """Of the ground under a point, from its faces."""
    a, b, c = T[:, 0], T[:, 1], T[:, 2]; D = (b[:, 2] - c[:, 2]) * (a[:, 0] - c[:, 0]) + (c[:, 0] - b[:, 0]) * (a[:, 2] - c[:, 2]); D = np.where(abs(D) < 1e-9, 1e9, D)
    u = ((b[:, 2] - c[:, 2]) * (x - c[:, 0]) + (c[:, 0] - b[:, 0]) * (z - c[:, 2])) / D; v = ((c[:, 2] - a[:, 2]) * (x - c[:, 0]) + (a[:, 0] - c[:, 0]) * (z - c[:, 2])) / D
    m = (u >= -1e-6) & (v >= -1e-6) & (u + v <= 1 + 1e-6); return float((u * a[:, 1] + v * b[:, 1] + (1 - u - v) * c[:, 1])[m].max())
def bodies(part, points, index):
    """The separate bodies of a piece: lists of points."""
    _, v, n, i, k = part; _, same = np.unique(np.round(points['p'][v:v + n] * 200).astype(int), axis=0, return_inverse=True); same = same.ravel(); head = np.arange(same.max() + 1)
    def top(a):
        while head[a] != a: head[a] = head[head[a]]; a = head[a]
        return a
    for a, b, c in same[index[i:i + k].reshape(-1, 3).astype(int)]: head[top(a)] = head[top(b)] = top(c)
    root = np.array([top(a) for a in range(len(head))])[same]; order = np.argsort(root, kind='stable'); return [v + g for g in np.split(order, np.where(np.diff(root[order]))[0] + 1)]
def lanterns(parts, points, index):
    """The glass of every lantern over a door: 12 by 12 by 18 cm, warm white."""
    found = []
    for part in parts:
        if part[0].split('.')[0] != 'plain': continue
        for g in bodies(part, points, index):
            p = points['p'][g]; q = np.ptp(p, 0)
            if len(g) == 20 and .15 < q[1] < .21 and max(q[0], q[2]) < .2 and tuple(points['c'][g[0], :3]) == (249, 225, 180): found.append((g, (p.min(0) + p.max(0)) / 2))
    return found


def others(parts, points, index, glass):
    """What another tool made and marked as shining, as the lamps of the park: each a place and a kind. A flat one that looks down is a street lamp."""
    mine = np.concatenate([g for g, _ in glass]); found = []
    for part in parts:
        if part[0] == 'plain.market': continue
        if part[0].split('.')[0] != 'plain' or not (points['e'][part[1]:part[1] + part[2], 1] > 0).any(): continue
        for g in bodies(part, points, index):
            on = g[points['e'][g, 1] > 0]
            if len(on) and not np.isin(on[0], mine): found.append(((points['p'][on].min(0) + points['p'][on].max(0)) / 2, 2 if points['n'][on, 1].mean() < -40 else 4))
    return found


def lamp(at, out):
    """One street lamp, its points and their order: a box on the wall, a bent arm, a flat head, and its light, which looks down."""
    own = np.array([[out[1], 0, -out[0]], [0, 1, 0], [out[0], 0, out[1]]]); made, order = [], []      # its own three ways: along the wall, up, out of the wall
    def put(p, n, c, tris, e=0.):
        q = np.zeros(len(p), POINT); n = np.asarray(n, float) @ own; spare = np.where(np.abs(n[:, 1:2]) < .9, np.cross([0., 1, 0], n), [1., 0, 0]); spare /= np.linalg.norm(spare, axis=1)[:, None]
        q['p'] = np.asarray(p, float) @ own + at; q['n'][:, :3] = np.round(n * 127); q['n'][:, 3] = 127; q['t'][:, :3] = np.round(spare * 127); q['b'][:, :3] = np.round(np.cross(n, spare) * 127)
        q['uv'] = (0, 1); q['c'] = [*(np.round(255 * np.sqrt(c))), 97]; q['e'] = (.06, e); order.append(np.asarray(tris).reshape(-1) + sum(map(len, made))); made.append(q)   # 97: a third of the sky
    def box(x, y0, y1, z0, z1, c, e=0., sides=range(6)):
        q = np.array([[a, b, d] for a in (-x, x) for b in (y0, y1) for d in (z0, z1)]); F = [(0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)]; N = [(-1, 0, 0), (1, 0, 0), (0, -1, 0), (0, 1, 0), (0, 0, -1), (0, 0, 1)]
        for k in sides: put(q[list(F[k])], [N[k]] * 4, c, [(0, 1, 2), (0, 2, 3)], e)
    grey, pale, n = (.42, .43, .44), (.60, .60, .58), 6
    box(.075, -.62, -.40, 0, .075, pale); box(.085, 0, .055, OUT - .24, OUT + .24, pale); box(.065, -.004, .1, OUT - .17, OUT + .2, (.93, .92, .88), 2., [2])   # 2: a white light, see plainSurface
    way = np.array([(0, -.42, .04), (0, -.20, .05), (0, -.05, .16), (0, .015, .42), (0, .03, .84)]); turn = np.gradient(way, axis=0); turn /= np.linalg.norm(turn, axis=1)[:, None]; a = np.arange(n) * 2 * np.pi / n
    round_ = np.cos(a)[None, :, None] * np.array([1., 0, 0]) + np.sin(a)[None, :, None] * np.cross(turn, [1., 0, 0])[:, None]; k, i = [v.ravel() for v in np.mgrid[0:len(way) - 1, 0:n]]; i2 = (i + 1) % n
    put((way[:, None] + .019 * round_).reshape(-1, 3), round_.reshape(-1, 3), grey, np.stack([k * n + i, k * n + n + i2, k * n + n + i, k * n + i, k * n + i2, k * n + n + i2], 1)); return np.concatenate(made), np.concatenate(order)


def face(L, x, y):
    """How far the wall stands out of its line at a point, the nearest thing behind a lamp there. L: faces as seen from the lamp, along the wall, up and out of it."""
    a, b, c = L[:, 0], L[:, 1], L[:, 2]; D = (b[:, 1] - c[:, 1]) * (a[:, 0] - c[:, 0]) + (c[:, 0] - b[:, 0]) * (a[:, 1] - c[:, 1]); D = np.where(abs(D) < 1e-9, 1e9, D)
    u = ((b[:, 1] - c[:, 1]) * (x - c[:, 0]) + (c[:, 0] - b[:, 0]) * (y - c[:, 1])) / D; v = ((c[:, 1] - a[:, 1]) * (x - c[:, 0]) + (a[:, 0] - c[:, 0]) * (y - c[:, 1])) / D
    m = (u >= 0) & (v >= 0) & (u + v <= 1); return (u * a[:, 2] + v * b[:, 2] + (1 - u - v) * c[:, 2])[m].max() if m.any() else -9.
def hang(parts, points, index):
    """Where each street lamp hangs: near its place in STREET, where the wall is bare and nothing is in the way of its arm."""
    all_, top = houses(), houses(tops=True); F = np.concatenate([points['p'][f] for _, f in faces(parts, points, index, {'ground'})]).astype(float); S = np.concatenate([points['p'][f] for n, f in faces(parts, points, index) if n.split('.')[0] not in ('ground', 'hill')]).astype(float); found = []
    for want in STREET:
        p = np.array(want, float); m, out, h = wall(p, all_); side = np.array([-out[1], out[0]])
        if any(within(q, all_[h]) for q in HOLY): print('a place of worship, left alone:', want); continue
        for slide in sorted(np.arange(-3, 3.01, .25), key=abs):
            q = m + side * slide; q2, out2, h2 = wall(q + out * .1, all_)
            if h2 != h or out2 @ out < .99 or np.hypot(*(q2 - q)) > .12: continue       # past the corner
            g = height(F, *(q2 + out * 1.)); y = min(g + HIGH, top[h] - .45)
            if y < g + 2.9: continue
            L = S - [q2[0], y, q2[1]]; L = np.stack([L[..., 0] * side[0] + L[..., 2] * side[1], L[..., 1], L[..., 0] * out[0] + L[..., 2] * out[1]], -1); lo, hi = L.min(1), L.max(1)
            near = (hi[:, 0] > -.24) & (lo[:, 0] < .24) & (hi[:, 1] > -.72) & (lo[:, 1] < .2) & (hi[:, 2] > -.3) & (lo[:, 2] < OUT + .35)
            flat = [face(L[near & (hi[:, 2] < .2)], a, b) for a in (-.22, 0, .22) for b in (-.7, -.5, -.3, -.1, .1)]; stone = max(flat)   # dressed stone stands out a little
            if stone - min(flat) > .045 or stone < -.04 or (near & (hi[:, 2] > stone + .035)).any(): continue                                 # a window, a door, or something in the way
            found.append((np.array([q2[0] + out[0] * stone, y, q2[1] + out[1] * stone]), out)); break
        else: print('no bare wall near', want)
    return found
def arm(F):
    """The small lamp on the iron arm by the teal door, as Loose.roamingDressing hangs it: a place near the wall, a height and a length."""
    x, z, up, length = map(float, re.search(r'\(\.lamp, V2\((.+?), (.+?)\), (.+?), (.+?)\)', open(here + '/../JerusalemCat/Gameplay/RoofFloor.swift').read()).groups())
    by = np.array([x, z]); m, _, _ = wall(by, houses()); x, z = m + (by - m) / np.hypot(*(by - m)) * .42; return np.array([x, height(F, x, z) + up - length, z])


def work():
    _, parts, points, index = whole(); glass = lanterns(parts, points, index)
    F = np.concatenate([points['p'][f] for _, f in faces(parts, points, index, {'ground'})]).astype(float)
    park = others(parts, points, index, glass); street = hang(parts, points, index); small = arm(F)
    lit = []; first = np.array([-5.45, -8.54])                                         # the lantern over the teal door, then from the start outwards
    for g, c in sorted(glass, key=lambda a: -1 if np.hypot(*(a[1][[0, 2]] - first)) < .5 else np.hypot(a[1][0] + 4, a[1][2] - 6)):
        if all(np.hypot(*(c - d)[[0, 2]]) > APART for d in lit): lit.append(c)
    lamps = [(*c, 1) for c in lit] + [(*(a + [out[0] * OUT, -.02, out[1] * OUT]), 2) for a, out in street] + [(*small, 3)] + [(*c, k) for c, k in park]
    # the light
    with tempfile.TemporaryDirectory() as t:
        own = np.array([l[:3] for l in lamps]); T, K = [], []
        for name, f in faces(parts, points, index):
            kind = name.split('.')[0]
            if kind in ('leaf', 'feather', 'grass', 'glass', 'hill', 'water'): continue
            q = points['p'][f]; house = kind in ('wall', 'facade', 'ashlar', 'plaster', 'roof', 'tiles')
            if not house and kind != 'ground': q = q[(np.linalg.norm(q[:, :, None] - own.astype('f4')[None, None], axis=3).max(1) > .42).all(1)]  # a lamp is not in its own way
            T.append(q); K.append(np.full(len(q), 0 if kind == 'ground' else 1 if house else 2, 'i1'))
        T, K = np.concatenate(T).astype('<f4'), np.concatenate(K); open(t + '/f', 'wb').write(struct.pack('<i', len(T)) + T.tobytes() + K.tobytes())
        open(t + '/l', 'w').write('\n'.join('%f %f %f %d %f %f' % (*l, *KINDS[l[3]]) for l in lamps)); open(t + '/h', 'w').write('\n'.join(' '.join('%f %f' % tuple(p) for p in h) for h in houses()))
        subprocess.check_call(['g++', '-O3', '-std=c++17', '-pthread', here + '/lamps.cpp', '-o', t + '/lamps']); subprocess.check_call(['nice', t + '/lamps', t + '/f', t + '/l', t + '/h', t + '/o'])
        o = open(t + '/o', 'rb').read(); light = np.frombuffer(o, '<f4', N * N * 2).reshape(N, N, 2); pair = np.frombuffer(o, 'u1', N * N * 2, N * N * 8).reshape(N, N, 2).astype(int)
    # the picture: red and green are the light of the warm and of the white lamps, as square roots; blue is which two lamps, by their number in the last rows
    both = pair.min(2) * 256 + pair.max(2); who, count = np.unique(both[both > 0], return_counts=True); who = list(who[np.argsort(-count)]); print(f'{len(lit)} lanterns of {len(glass)}, {len(street)} street lamps, {len(park)} of the park, {len(who)} pairs')
    keep = who[:255 - len(lamps)]; number = {w: i + 1 for i, w in enumerate(keep)}; single = {}
    for w in who[255 - len(lamps):]:                                                   # rare pairs: only the stronger of the two
        a = np.unique(pair[both == w][:, 0])[0]; key = int(a)
        if key not in number and key not in single: single[key] = len(number) + len(single) + 1
        number[w] = number.get(key) or single[key]
    number.update({k: v for k, v in single.items()}); px = np.zeros((N, N, 3), 'u1'); px[..., :2] = np.round(255 * np.sqrt(np.clip(light / MOST, 0, 1)))
    for w, i in number.items(): px[..., 2][both == w] = i
    px[-4:] = 0
    for w, i in number.items():
        for k, l in enumerate((w % 256, w // 256)):
            if l: px[N - 1 - i // (N // 4), i % (N // 4) * 4 + k * 2], px[N - 1 - i // (N // 4), i % (N // 4) * 4 + k * 2 + 1] = coded(lamps[l - 1])
    Image.fromarray(px).save(PICTURE, optimize=True)
    made = [lamp(a, out) for a, out in street]; P = np.concatenate([p for p, _ in made]); I = np.concatenate([i + k * len(made[0][0]) for k, (_, i) in enumerate(made)]).astype('<u4')
    write(OWN, 'plain.near.lamps', P, I)
def write(path, name, P, I):
    """A mesh of one piece, as World.swift reads it."""
    z = zlib.compressobj(9, wbits=-15); open(path, 'wb').write(z.compress(b'CAT1' + struct.pack('<I', 1) + name.encode().ljust(24, b'\0') + struct.pack('<4I', 0, len(P), 0, len(I)) + P['p'].min(0).astype('<f4').tobytes() + P['p'].max(0).astype('<f4').tobytes() + P.tobytes() + I.astype('<u4').tobytes()) + z.flush())
def coded(l):
    """A lamp in six bytes: x in two, height in one (5 cm), z in two, kind."""
    x, z = (round((v / WIDE + .5) * 65535) for v in (l[0], l[2])); return (x >> 8, x & 255, round((l[1] + 4) / .05)), (z >> 8, z & 255, l[3])


def check():
    """Check lamps against one street snapshot. Inspect the lighting at hour 21 separately."""
    walls = houses()
    _, parts, points, index = whole(); px = np.asarray(Image.open(PICTURE).convert('RGB')).astype(int); wrong = []; glass = np.array([c for _, c in lanterns(parts, points, index)]); park = others(parts, points, index, lanterns(parts, points, index))
    for name, start, count, _, _ in parts:
        if name == 'plain.market':
            baked = points['e'][start:start + count, 1]
            if not np.isfinite(baked).all() or baked.min() < 0 or baked.max() > 1:
                wrong.append('invalid market lighting samples')
            print(f'Checked {count} imported shading values. The local lamp atlas covers Nahlaot only.')
    table = {tuple(px[N - 1 - i // (N // 4), i % (N // 4) * 4 + k * 2]) + tuple(px[N - 1 - i // (N // 4), i % (N // 4) * 4 + k * 2 + 1]) for i in range(1, 256) for k in (0, 1)} - {(0,) * 6}
    told = {k: np.array([(((a * 256 + b) / 65535 - .5) * WIDE, c * .05 - 4, ((d * 256 + e) / 65535 - .5) * WIDE) for a, b, c, d, e, q in table if q == k]).reshape(-1, 3) for k in KINDS}
    if len(glass) < 20: return [f'only {len(glass)} lanterns over the doors: lanterns() knows them by their shape, which has changed']
    _, _, P, I = load(OWN); A = P['p'][I.reshape(-1, 3)].astype(float); inwards = ((np.cross(A[:, 1] - A[:, 0], A[:, 2] - A[:, 0]) * P['n'][I.reshape(-1, 3), :3].sum(1)).sum(1) <= 0).sum()
    if inwards: wrong.append(f'{inwards} faces of the street lamps look inwards')
    heads = P['p'][P['e'][:, 1] > 1.5].reshape(-1, 4, 3).mean(1); near = lambda a, b: np.linalg.norm(a[:, None] - b[None], axis=2).min(1) if len(a) and len(b) else np.full(len(a), 9.)
    F = np.concatenate([points['p'][f] for _, f in faces(parts, points, index, {'ground'})]).astype(float)
    for what, there, asked in (('the lamp on the iron arm is not in the picture', arm(F)[None], told[3]), ('a street lamp hangs where the picture has none', heads, told[2]), ('the picture has a lantern where the street has none', told[1], glass), ('a lamp of the park is not in the picture', np.array([c for c, _ in park]).reshape(-1, 3), np.concatenate([told[2], told[4]]))):
        for p in there[near(there, asked) > .2]: wrong.append(f'{what}: {p[0]:.1f}, {p[2]:.1f}')
    light = (px[:-4, :, :2] / 255.) ** 2 * MOST; spot = lambda x, z: light[int((z / WIDE + .5) * N), int((x / WIDE + .5) * N)].sum()
    for x, y, z in np.concatenate([told[1], told[2], told[4]]):
        if max(spot(x + a, z + b) for a in np.arange(-1.5, 1.6, .5) for b in np.arange(-1.5, 1.6, .5) if abs(x + a) < 61 and abs(z + b) < 60) < .15: wrong.append(f'the lamp at {x:.1f}, {z:.1f} gives its ground no light')
    # the opening looks straight at one door, and by night has no light but the lantern over it: every dot across the leaf has to name it
    x, z = map(float, re.search(r'doorway = V2\((.+?), (.+?)\)', open(here + '/../JerusalemCat/World/Life.swift').read()).groups()); m, out, _ = wall(np.array([x + .5, z]), houses())
    def named(i): return [((a[0] * 256 + a[1]) / 65535 - .5, (b[0] * 256 + b[1]) / 65535 - .5) for a, b in (px[N - 1 - i // (N // 4), i % (N // 4) * 4 + k * 2:][:2] for k in (0, 1)) if b[2] == 1]
    for s in np.arange(-.45, .46, .15):
        q = m + np.array([-out[1], out[0]]) * s + out * .3; i = px[int((q[1] / WIDE + .5) * N), int((q[0] / WIDE + .5) * N), 2]
        if not any(np.hypot(*(np.array(l) * WIDE - m)) < 1 for l in (named(i) if i else [])): wrong.append(f'the door of the opening does not know its lantern {s:.2f} m beside its middle')
    for x, y, z in heads:
        m, out, _ = wall(np.array([x, z]), walls)
        if not -.1 < np.hypot(x - m[0], z - m[1]) - OUT < .25: wrong.append(f'the street lamp at {x:.1f}, {z:.1f} has no wall to hang on'); continue
        for s in np.arange(-.6, .61, .15):                                             # a place on the wall asks 30 cm before it, as byLamps does
            q = m + np.array([-out[1], out[0]]) * s + out * .3
            if px[int((q[1] / WIDE + .5) * N), int((q[0] / WIDE + .5) * N), 2] == 0: wrong.append(f'the wall under the street lamp at {x:.1f}, {z:.1f} is dark {s:.1f} m beside it'); break
    return wrong


if __name__ == '__main__':
    if '--check' not in sys.argv: work()
    wrong = check(); print('\n'.join(wrong) or 'every lamp hangs on a wall and lights its own place'); sys.exit(bool(wrong))
