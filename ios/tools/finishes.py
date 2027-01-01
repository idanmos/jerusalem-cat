#!/usr/bin/env python3
"""What the houses of the roaming are made of. Before, every wall wore the same rock-faced stone.
    python3 ios/tools/finishes.py [<Places/roaming.mesh> <Nahlaot.json>]            chooses for every house, and writes the choice into its walls
    python3 ios/tools/finishes.py [<Places/roaming.mesh> <Nahlaot.json>] --check    only looks. Both read a finished street too
    python3 ios/tools/finishes.py --paint <folder>      makes Data/walls.jpg and walls_n.jpg again (needs scipy, and _diff, _nor_gl in 2k of the three walls below in the folder)
It runs after steps.py and before lamps.py, mast.py and cells.py. Nothing comes, goes or moves: one number in uv1.y of a wall, as Surfaces.metal reads it (madeOf). Twice is the same as once.

What is real: 77 photographs of Nahlaot, Mazkeret Moshe and Ohel Moshe on Wikimedia Commons, 2007 to 2025, counted twice by eye, some 105 walls of houses. Of 100 walls
21 have rock-faced stone in courses, 22 dressed or bush-hammered stone with thin joints, 18 rough stones in courses in wide or flush mortar, 4 rubble, 27 painted plaster, 5 bare
cement, 3 cladding or sheet metal, which are not made here. The two counts differ by up to 7, and people photograph the pretty walls. One house in seven has a second finish.
  rubble beside dressed stone https://commons.wikimedia.org/wiki/File:123396_jerusalem_nachlaot_neighborhood_PikiWiki_Israel.jpg, stones in wide mortar File:Nahlaot_IMG_9601.jpg,
  flush mortar File:Jerusalem,_Nahlaot_P1060233.JPG, bush-hammered File:Jerusalem,_Nahlaot_blue_door_P1060250.JPG, smooth with a course that stands out File:123404_jerusalem_...,
  plaster over a floor of stone File:123382_jerusalem_..., ochre over a white painted foot File:Nahlaot_IMG_9590.jpg, brown over white File:PikiWiki_Israel_873_A_street_in_Nahlaot.JPG,
  cement File:123409_jerusalem_..., terracotta File:Jerusalem,_Nahlaot_P1060257.JPG
Which house wears what: 54 of the photographs carry the place of the camera, which laid over the map (100.7 and 232.0 m from the origin of tools/data/geo.py, no turn) falls into these
lanes. Two name their house by its address, thirteen were taken a few metres from one (SEEN; such a place is good to some ten metres, so this is likely and not sure). For all other houses it is
not known: the dice choose, always the same, and no house as its neighbour. In 123396 the end of the house one climbs seems to be rubble beside dressed stone; it stays as it is, for its steps.
The stones were photographed by Poly Haven, CC0: https://polyhaven.com/a/medieval_blocks_05, /a/white_sandstone_blocks_02 and /a/medieval_blocks_03, cut here from joint to joint."""
import json, os, re, sys, zlib
import numpy as np
from PIL import Image

here = os.path.dirname(os.path.abspath(__file__)); data = here + '/../Data/'
LOOKS = ['rock', 'dressed', 'worn', 'wide', 'rubble', 'cement', 'cream', 'ochre', 'white', 'clay', 'brown']      # 0 to 10, as in Surfaces.metal
SHARE = dict(zip(LOOKS, (22, 23, 11, 8, 4, 5, 9, 5, 7, 2, 4)))                                                   # of 100 parts of the walls one walks past
FAR = dict(zip(LOOKS, (30, 45, 5, 0, 0, 4, 8, 0, 8, 0, 0)))                                                      # of the city behind: judged. Since the British days a house there has to be faced with stone
HOLY = [(29.8, 47.6), (52.9, 58.4), (-7.5, 72.5), (37.9, 77.9)]                                                  # as in dress.py: left as they are
KEPT = HOLY + [(-6.5, -36.2), (12., -8.)]                                                                        # and so are the house of the opening and the one the cat climbs, whose steps are cut from the same rock
SEEN = [((34.8, 16.6), 'clay', 'P1060257, by its address'), ((-11.5, -58.9), 'dressed', 'P1060250, by its address'), ((3.7, 20.2), 'worn', '123397'), ((-9.4, 21.4), 'rock', '123400'), ((21.9, 18.), 'rubble', 'P1060249'), ((4.9, 30.1), 'wide', 'P1060249'),
        ((-35.2, 12.6), 'dressed', '130679'), ((-21.6, 5.5), 'dressed', '130679'), ((-34.6, 1.4), 'cream', '130679'), ((-44.6, .8), 'cement', '123409'), ((-32.8, 52.1), 'dressed', '123404'), ((-43., 30.), 'worn', 'Nahlaot_CC_wall'),
        ((67.8, -3.8), 'cement', '123393'), ((40.9, -75.8), 'worn', 'P1060233'), ((76.4, 36.9), 'wide', 'IMG_9601'),
        ((-10.5, -7.3), 'wide', 'by hand: the wall in the first picture of the game')]
START = (-4., 6.)                                                                                                # where the cat begins: the houses round it are seen most, so no two of them are alike
STEP, TWO = 256, .05                                                                                             # the number: look below + 16 x look above + 256 x where they meet, in steps of 5 cm


# ---- the picture of the walls
WIDE, TALL, ROWS = 1024, 2048, (160, 136)                    # dots; a run of 1.82 m is as wide as the picture, a row is 32 or 27 cm high
AIM = (0.659, 0.592, 0.509)                                  # the mean light of the five courses of block.jpg: every stone here is as pale as those, so light.py holds for all
WALLS = {'field': ('medieval_blocks_05', 2.0, (62, 210, 354, 505, 656, 866), 'n'), 'worn': ('white_sandstone_blocks_02', 2.0, (10, 91, 192, 292, 401, 513, 597, 682, 765, 856, 947), 'n'),
         'dressed': ('medieval_blocks_03', 2.0, (206, 413, 626, 829, 1020), 'c')}     # a wall: its picture, metres, its beds in 1024ths by eye, and whether its joints are found by height or by colour
CUT = [('field', 0, [(0, 938, 1856)]), ('field', 0, [(1, 973, 1839)]), ('field', 0, [(3, 701, 1670)]), ('field', 0, [(5, 963, 1987)]), ('field', 0, [(2, 962, 1823)]), ('field', 0, [(4, 968, 1992)]),
       ('worn', 1, [(6, 43, 830)]), ('worn', 1, [(7, 160, 950)]), ('worn', 1, [(8, 56, 944)]), ('worn', 1, [(9, 279, 1020)]),
       ('dressed', 1, [(0, 43, 1067), (2, 768, 970)]), ('dressed', 1, [(1, 21, 1045), (4, 478, 793)]), ('dressed', 1, [(2, 317, 1341), (4, 141, 478)]), ('dressed', 1, [(3, 5, 1029), (0, 43, 286)])]
                                                             # the rows from the top: which wall, how high, and its pieces: under which bed, from which upright joint to which
LOOK = {'field': dict(mortar=.60, flat=.75, hue=.45, apart=.10, bump=.85), 'worn': dict(mortar=1.0, flat=.9, hue=.8, apart=.16, bump=1.9), 'dressed': dict(mortar=1.12, flat=.55, hue=.7, apart=.10, bump=.8)}
                                                             # mortar beside the stones (0.6 on IMG_9601, pale on P1060233), how much of their own light, dark and colour stays, how far one stone is from the next
linear = lambda a: np.where(a <= .04045, a / 12.92, ((a + .055) / 1.055) ** 2.4)
screen = lambda a: np.where(a <= .0031308, a * 12.92, 1.055 * np.maximum(a, .0031308) ** (1 / 2.4) - .055)


def paint(folder):
    from scipy.ndimage import gaussian_filter as soft, label, map_coordinates as at
    def see(name, size): return np.asarray(Image.open(f'{folder}/{name}_2k.jpg').convert('RGB').resize((size, size), Image.LANCZOS)) / 255.
    def relief(n, metres):                                   # the height of a tiling wall out of its normals, without what is wider than half a metre
        n = n * 2 - 1; z = np.maximum(n[..., 2], .25); w = len(n); x, y = np.meshgrid(*[np.fft.fftfreq(w) * 2 * np.pi] * 2); k = x ** 2 + y ** 2; k[0, 0] = 1
        h = (1j * x * np.fft.fft2(n[..., 0] / z) - 1j * y * np.fft.fft2(n[..., 1] / z)) / k; h[0, 0] = 0; return np.fft.ifft2(h / (1 + (2 * np.pi / np.sqrt(k) * metres / w / .6) ** 4)).real
    def cheapest(cost, steep, start=None):                   # the cheapest way from the first column to the last
        d = np.where(np.arange(len(cost)) == start, cost[:, 0], 1e9) if start is not None else cost[:, 0].copy(); back = []
        for c in cost.T[1:]: o = np.stack([d, np.r_[1e9, d[:-1]] + steep, np.r_[d[1:], 1e9] + steep]); i = o.argmin(0); back.append(i); d = o.min(0) + c
        p = [int(d.argmin()) if start is None else start]
        for i in back[::-1]: p.append(p[-1] + (0, -1, 1)[i[p[-1]]])
        return np.array(p[::-1], float)
    made = {}
    for kind, (name, metres, beds, how) in WALLS.items():
        light, bump = linear(see(name + '_diff', 2048)), see(name + '_nor_gl', 2048) * 2 - 1
        if how == 'n': h = relief(see(name + '_nor_gl', 1024), metres); lo, hi, power = *np.percentile(h, [10, 75]), 1.5
        else: q = see(name + '_diff', 1024); h = soft((q[..., 0] - q[..., 2]) / (q.sum(2) + .05), 1.2, mode='wrap'); h -= soft(h, 14, mode='wrap'); lo, hi, power = *np.percentile(h, [1, 60]), 1.
        k = np.clip((h - lo) / (hi - lo), 0, 1) ** power + .02; three = np.concatenate([k] * 3); reach = 45 if how == 'n' else 14; lines = []     # k: 0 in the mortar, 1 on a stone
        for y in beds: q = three[y + 1024 - reach:y + 1024 + reach]; lines.append(soft(cheapest(q, .15, int(cheapest(q, .15)[-1])) + y - reach, 2, mode='wrap'))
        made[kind] = light, bump, k, lines
    def piece(kind, bed, x0, x1, wide, high):                # what lies between two upright joints, its edges pulled straight
        light, bump, k, lines = made[kind]; top, bot = lines[bed], lines[(bed + 1) % len(lines)] + (1024 if bed == len(lines) - 1 else 0); n = int((bot - top).mean()); s = (np.arange(n) + .5) / n
        def joint(x0): x = np.arange(-40, 41) + x0; q = np.stack([at(k, [top[x % 1024] * (1 - t) + bot[x % 1024] * t, x % 1024], order=1, mode='grid-wrap') for t in s], 1); return soft(cheapest(q + .0004 * (x[:, None] - x0) ** 2, .12) - 40 + x0, 2)
        v, u = (np.arange(high * 3) + .5)[:, None] / (high * 3), (np.arange(wide * 3) + .5) / (wide * 3); l, r = [np.interp(v, s, joint(q)) for q in (x0, x1)]; x = l * (1 - u) + r * u; i = np.arange(-1024, 3072); y = np.interp(x, i, top[i % 1024]) * (1 - v) + np.interp(x, i, bot[i % 1024]) * v
        def take(a, f): return np.stack([at(a[..., c], [y * f + (f - 1) / 2, x * f + (f - 1) / 2], order=1, mode='grid-wrap') for c in range(a.shape[2])], -1).reshape(high, 3, wide, 3, -1).mean((1, 3))
        return take(light, 2), take(bump, 2), take(k[..., None], 1)[..., 0]
    def coloured(c, k, seed, mortar, flat, hue, apart, bump):
        r = np.random.RandomState(seed); l = np.maximum(c, .004).mean(2); own = np.maximum(c, .004) / l[..., None]; s = np.clip((soft(k, .8) - .22) / .3, 0, 1); own = (own / ((own * s[..., None]).sum((0, 1)) / s.sum())) ** hue
        l = l / ((l * s).sum() / s.sum()); m = label(np.concatenate([s] * 3, 1) > .6)[0][:, WIDE:2 * WIDE]; tone, tint = np.ones(k.shape), np.ones(c.shape)
        for i in np.unique(m)[1:]:                           # one stone after the other: none so pale that the eye finds it again further on
            on = m == i
            if on.sum() > 150: tone[on] = l[on].mean() ** -.6 * (1 + apart * r.uniform(-1, 1)); tint[on] = [(1, 1, 1), (1.04, 1, .90), (1.03, .985, .95), (.98, 1, 1.04)][r.choice(4, p=[.4, .25, .2, .15])]
        tone, tint = soft(tone, 1.5, mode=('nearest', 'wrap')), soft(tint, (1.5, 1.5, 0), mode=('nearest', 'wrap', 'nearest')); q = l ** flat * tone; q = np.where(q > 1.2, 1.2 + (q - 1.2) * .4, q); bed = mortar * (l / ((l * (1 - s)).sum() / max((1 - s).sum(), 1))) ** .7
        o = (q * s + bed * (1 - s))[..., None] * own * (tint * s[..., None] + np.array([1, .985, .95]) * (1 - s[..., None])); return o * np.array(AIM) / o.mean((0, 1))
    light, bump = [], []
    for j, (kind, h, parts) in enumerate(CUT):
        high, lines = ROWS[h], made[kind][3]; real = np.array([(b - a) / ((lines[(i + 1) % len(lines)] - lines[i]).mean() % 1024) for i, a, b in parts]); wide = np.diff(np.r_[0, np.round(np.cumsum(real) / real.sum() * WIDE)]).astype(int)
        c, n, k = [np.concatenate(q, 1) for q in zip(*[piece(kind, *q, w, high) for q, w in zip(parts, wide)])]; light.append(coloured(c, k, 7 + j, **LOOK[kind])); bump.append(n * [LOOK[kind]['bump'], LOOK[kind]['bump'], 1])
        print(f'row {j}: {kind}, drawn out {WIDE / real.sum() / high * (high / (.32, .27)[h]) / (WIDE / 1.82):.2f} times')
    c, n = np.concatenate(light), np.concatenate(bump); n /= np.linalg.norm(n, axis=2, keepdims=True)
    Image.fromarray((np.clip(screen(c), 0, 1) * 255 + .5).astype('u1')).save(data + 'walls.jpg', quality=88, subsampling=0); Image.fromarray((np.clip(n * .5 + .5, 0, 1) * 255 + .5).astype('u1')).save(data + 'walls_n.jpg', quality=92, subsampling=0)


# ---- which house wears what
def inside(x, z, p): a, b = np.array(p), np.roll(p, -1, 0); m = (a[:, 1] > z) != (b[:, 1] > z); return bool((m & (x < (b[:, 0] - a[:, 0]) * (z - a[:, 1]) / np.where(m, b[:, 1] - a[:, 1], 1) + a[:, 0])).sum() % 2)


class Street:
    def __init__(s, mesh, place):
        from mend import Mesh
        s.mesh, place = Mesh(mesh), json.load(open(place)); many = next(i for i, q in enumerate(place['houses']) if q['top'] < 1 and not q['tris'])     # the houses come first, then low walls and steps
        s.houses, s.top = [np.array(q['p'], float) for q in place['houses'][:many]], [q['top'] for q in place['houses'][:many]]; seg = np.array([(h, *p[(e + 1) % len(p)], *p[e]) for h, p in enumerate(s.houses) for e in range(len(p))]); A, D = seg[:, 1:3], seg[:, 3:5] - seg[:, 1:3]; L = np.hypot(*D.T); N = np.stack([-D[:, 1], D[:, 0]], 1) / L[:, None]
        s.walls, s.fronts, feet = [], [], {}                 # each: piece, faces, way to every edge, foot, area, height over the foot, colour, height of a front, house
        for name, (v, i) in s.mesh.parts.items():
            kind = name.split('.')[0]
            if kind not in ('wall', 'facade') or not len(i): continue
            q = v['p'][i].astype(float); c, n = q.mean(1)[:, [0, 2]], np.cross(q[:, 1] - q[:, 0], q[:, 2] - q[:, 0]); area = np.linalg.norm(n, axis=1) / 2; n = n[:, [0, 2]] / np.maximum(np.hypot(n[:, 0], n[:, 2]), 1e-9)[:, None]
            t = np.clip(((c[:, None] - A) * D).sum(2) / L ** 2, 0, 1); away = np.hypot(*np.moveaxis(c[:, None] - A - t[..., None] * D, 2, 0)) + .5 * (1 - np.abs((n[:, None] * N).sum(2))); high = (1 - v['uv'][i][:, :, 1].astype(float)) * 3; foot = np.round(q[..., 1] - high, 2).mean(1)
            (s.walls if kind == 'wall' else s.fronts).append([name, i, away, foot, area, high.mean(1), v['c'][i[:, 0], :3], np.round(v['e'][i[:, 0], 1].astype(float) % STEP, 3)])
            if kind == 'wall':
                for h, f, w in zip(seg[away.argmin(1), 0].astype(int), foot, area): feet.setdefault(h, {}); feet[h][f] = feet[h].get(f, 0) + w
        s.foot = {h: max((w, f) for f, w in q.items() if f < 8)[1] for h, q in feet.items() if max(q.values()) > 1}
        for w in s.walls:                                    # between two houses a wall stands on both outlines: it is the house's whose foot it is measured from. A low band has its own
            near = w[2] < .12; off = np.where(near, 0, 9.) + np.abs(np.array([s.foot.get(int(h), 99.) for h in seg[:, 0]])[None] - w[3][:, None]) * (w[3] < 8)[:, None] + w[2]; mine = seg[off.argmin(1), 0].astype(int)
            band = w[3] > 8; of = np.arange(w[1].max() + 1)  # a band is one thing from door to door, round the corner too: all of it goes to the house that most of it stands on
            for _ in range(99):
                low = of.copy(); np.minimum.at(low, w[1][band], np.repeat(of[w[1][band]].min(1)[:, None], 3, 1))
                if (low == of).all(): break
                of = low
            for k in np.unique(of[w[1][band][:, 0]]) if band.any() else (): on = band & (of[w[1][:, 0]] == k); h = mine[on]; mine[on] = max(set(h.tolist()), key=lambda q: w[4][on][h == q].sum())
            w.append(mine)
        for w in s.fronts: w.append(np.where(w[2].min(1) < .3, seg[w[2].argmin(1), 0].astype(int), -1))
        s.band = {}                                          # the band of pale stone that some houses wear between two floors: an added floor begins there
        for v, i in (q for k, q in s.mesh.parts.items() if k[:7] == 'plaster' and len(q[1])):
            q = v['p'][i].astype(float); q = q[(np.abs(np.ptp(q[..., 1], 1) - .15) < .012) & (np.hypot(*np.ptp(q[..., [0, 2]], axis=1).T) > 1.5)]; c = q[:, :, None, [0, 2]] - A; along = (c * D).sum(3) / L ** 2
            for k, e in zip(*np.nonzero((np.abs((c * N).sum(3) - .07) < .012).all(1) & (along > -.02).all(1) & (along < 1.02).all(1))): h = int(seg[e, 0]); s.band.setdefault(h, set()).add(round(float(q[k][:, 1].min() - s.foot.get(h, 0)), 2))
        s.up = {}; s.kept, s.chosen = {h for h, p in enumerate(s.houses) if any(inside(*q, p) for q in KEPT)}, {h: k for h, p in enumerate(s.houses) for q, k, _ in SEEN if inside(*q, p)}; s.open = {}
        for n in place['niches']: s.open.setdefault(n[0], []).append((n[1], n[2]))
        ends = [np.concatenate([p, (p + np.roll(p, -1, 0)) / 2]) for p in s.houses]; s.touch, s.face = {}, {}
        def apart(a, b):                                     # the least way between two outlines
            return min(np.hypot(*(q - (p + d * np.clip(((q - p) @ d) / (d @ d), 0, 1)))) for u, w in ((a, b), (b, a)) for q in ends[u] for p, d in zip(s.houses[w], np.roll(s.houses[w], -1, 0) - s.houses[w]))
        for a in range(len(s.houses)):
            for b in range(a):
                if np.hypot(*(s.houses[a].mean(0) - s.houses[b].mean(0))) > 45: continue
                d = apart(a, b)
                for u, w in ((a, b), (b, a)):
                    if d < .4: s.touch.setdefault(u, set()).add(w)
                    elif d < 7: s.face.setdefault(u, set()).add(w)

    def area(s, pieces, h, lo=-99., hi=99.): return sum(float(w[4][(w[-1] == h) & (w[5] > lo) & (w[5] <= hi)].sum()) for w in pieces)

    def storey(s, h):                                        # where a floor can have been added: between the windows
        foot, high = s.foot[h], s.top[h] - s.foot[h]; band = [b for b in s.band.get(h, ()) if b < high - 2]
        if band: return round(min(band) / TWO)
        free = [k for k in range(54, int((high - 2.2) / TWO)) if all(not b - .3 < foot + k * TWO < t + .45 for b, t in s.open.get(h, []))]; return min(free, key=lambda k: abs(k * TWO - 3.4)) if free else None

    def deal(s):
        walls = sorted(s.foot); free = [h for h in walls if h not in s.kept and h not in s.chosen]; size = {h: s.area(s.walls, h) for h in walls}; total = sum(size.values()) / 100; storeys = {h: s.storey(h) for h in walls}
        pairs = [(a, b) for a in walls for b in s.touch.get(a, ()) if b < a and b in size and not {a, b} <= s.kept]; across = [(a, b) for a in walls for b in s.face.get(a, ()) if b < a and b in size]
        row = [(a, b) for a in walls for b in {c for o in s.touch.get(a, ()) for c in s.touch.get(o, ())} if b < a and b in size]; first = [h for h in walls if np.hypot(*(s.houses[h].mean(0) - START)) < 30]; r = np.random.RandomState(7); any_ = lambda of: of[r.choice(len(of), p=np.array([SHARE[k] for k in of]) / sum(SHARE[k] for k in of))]
        def one(h):                                          # as on the photographs: one finish, or the foot painted white as high as an arm reaches, or plaster or later stone over an old floor
            dice = r.rand(); at = storeys[h]
            if dice < .06: return 'white', any_(['cream', 'ochre', 'brown']), r.randint(33, 48)
            if dice < .16 and at: return any_(LOOKS[:5]), any_(['cream', 'white', 'ochre']), at
            if dice < .22 and at: return any_(['worn', 'wide', 'rubble']), any_(['rock', 'dressed']), at
            k = any_(LOOKS); return k, k, 0
        def cost(made):
            got = dict.fromkeys(LOOKS, 0.); alike = lambda of: sum(made[a][0] == made[b][0] for a, b in of)
            kinds = [0, 0, 0]
            for h, (low, high, at) in made.items(): part = s.cut(h, at) if at else 1.; got[low] += size[h] / total * part; got[high] += size[h] / total * (1 - part); kinds[0 if low == 'white' else 1 if LOOKS.index(high) > 5 else 2] += at > 0
            return sum((got[k] - SHARE[k]) ** 2 / SHARE[k] for k in LOOKS) * 9 + 60 * alike(pairs) + 8 * alike(across) + 8 * alike(row) + 12 * (len(first) - len({made[h][0] for h in first})) + 20 * sum(made[h][0] == 'cement' for h in first) + 15 * sum(abs(k - n) for k, n in zip(kinds, (2, 2, 3)))
        made = {h: one(h) if h in free else (s.chosen.get(h, 'rock'),) * 2 + (0,) for h in walls}; best = cost(made)
        for _ in range(20000):                               # one house after the other tries something else, and keeps it if the street gets no worse
            h = free[r.randint(len(free))]; was = made[h]; made[h] = one(h); now = cost(made)
            if now > best: made[h] = was
            else: best = now
        fronts = sorted({int(h) for w in s.fronts for h in np.unique(w[-1]) if h >= 0} - set(walls) - s.kept - set(s.chosen)); wide = {h: s.area(s.fronts, h) for h in fronts}; got = dict.fromkeys(LOOKS, 0.); all_ = sum(wide.values()) / 100; made.update({h: ('rock', 'rock', 0) for h in s.kept}); made.update({h: (k, k, 0) for h, k in s.chosen.items()})
        for h in sorted(fronts, key=lambda h: -wide[h]):     # the outer houses, one finish each
            no = {k for o in s.touch.get(h, ()) if o in made for k in made[o][:2]}; of = [k for k in LOOKS if k not in no]; p = np.array([max(SHARE[k] - got[k], .15) for k in of]); k = of[r.choice(len(of), p=p / p.sum())]; made[h] = k, k, 0; got[k] += wide[h] / all_
        return made

    def cut(s, h, at):                                       # how much of its wall is lower than that
        if h not in s.up: high, area = (np.concatenate([w[k][w[-1] == h] for w in s.walls]) for k in (5, 4)); o = high.argsort(); s.up[h] = high[o], area[o].cumsum() / area.sum()
        high, share = s.up[h]; k = np.searchsorted(high, at * TWO); return float(share[k - 1]) if k else 0.

    def write(s, made):
        number = {h: LOOKS.index(a) + 16 * LOOKS.index(b) + 256 * k for h, (a, b, k) in made.items()}; far = np.cumsum([FAR[k] for k in LOOKS]) / sum(FAR.values())
        for w in s.walls:                                    # a point on the edge between two houses of one colour is one point: it becomes two
            (v, i), each = s.mesh.parts[w[0]], np.repeat([number.get(int(h), 0) for h in w[-1]], 3); own, back = np.unique(i.ravel().astype(np.int64) * 65536 + each, return_inverse=True)
            v = v[own // 65536]; v['e'][:, 1] = own % 65536; w[1] = back.reshape(-1, 3).astype('<u4'); s.mesh.parts[w[0]] = [v, w[1]]
        for name, i, _, _, _, _, tint, tall, house in s.fronts:
            look = np.array([LOOKS.index(made[int(h)][1]) if int(h) in made else int(np.searchsorted(far, (zlib.crc32(c.tobytes()) % 9973) / 9973)) for h, c in zip(house, tint)]) * (tall < 17); v = s.mesh.parts[name][0]; v['e'][i.ravel(), 1] = np.repeat(look * 256. + tall, 3)


def check(s):
    """Every wall of a house says the same, in numbers the shader knows; the shares and the neighbours are as they should be; and the picture is what the shader takes it for.
    It cannot prove that a wall looks right: for that, look at it beside a photograph. Nor that the real house there is made so, and for the houses of SEEN it is only likely."""
    wrong = []; code = open(here + '/../JerusalemCat/Surfaces.metal').read(); rows = [list(map(float, q)) for q in re.findall(r'float4\(([\d.]+), ([\d.]+), ([\d.]+), ([\d.]+)\)', re.search(r'STONES\[4\] = \{.*?\};', code, re.S)[0])]; paints = len(re.findall(r'float3\(', re.search(r'PAINTS\[6\] = \{.*?\};', code, re.S)[0]))
    if len(rows) + paints + 1 != len(LOOKS): wrong.append(f'the shader knows {len(rows) + paints + 1} looks, this tool {len(LOOKS)}')
    starts = np.r_[0, np.cumsum([ROWS[h] for _, h, _ in CUT])]; picture = linear(np.asarray(Image.open(data + 'walls.jpg').convert('RGB')) / 255.)
    for begin, high, many, metres in rows:
        if not {int(begin + k * high) for k in range(int(many) + 1)} <= set(starts.tolist()): wrong.append(f'the rows from {begin:.0f} on do not begin where the picture has a bed')
        if not .26 <= metres <= .33: wrong.append(f'a row is {metres * 100:.0f} cm high')
    for j in range(len(CUT)):
        tone = picture[starts[j]:starts[j + 1]].mean((0, 1)) / AIM
        if np.abs(tone - 1).max() > .04: wrong.append(f'row {j} is {tone.round(2)} times as light as the stone of block.jpg')
    said = {}
    for name, i, _, foot, *_, house in s.walls:
        e = s.mesh.parts[name][0]['e'][i][:, :, 1]
        if (np.ptp(e, 1) != 0).any() or (e != np.round(e)).any(): wrong.append(f'{name}: a face with two numbers')
        for h in np.unique(house): said.setdefault(int(h), set()).update(np.unique(e[(house == h) & (foot < 8)]).astype(int).tolist())
    made = {h: (min(q) % 16, min(q) // 16 % 16, min(q) // 256) for h, q in said.items() if q}; total = sum(s.area(s.walls, h) for h in made); got = np.zeros(len(LOOKS))
    for h, q in [(h, q) for h, q in said.items() if q]:
        low, high, at = made[h]; cut = s.cut(h, at) if at else 1.
        if len(q) > 1: wrong.append(f'house {h} says {sorted(q)}')
        if max(low, high) >= len(LOOKS): wrong.append(f'house {h} has a look nobody knows'); continue
        got[low] += s.area(s.walls, h) * cut; got[high] += s.area(s.walls, h) * (1 - cut)
        if h in s.kept and min(q): wrong.append(f'house {h} is not to be changed')
        if LOOKS[low] != s.chosen.get(h, LOOKS[low]): wrong.append(f'house {h} is {LOOKS[low]}, and {s.chosen[h]} on the photograph')
        for o in s.touch.get(h, ()):
            if o < h and o in made and made[o][0] == low and not {o, h} <= s.kept: wrong.append(f'houses {o} and {h} stand wall to wall and are both {LOOKS[low]}')
        if at and high < 5 and any(b - .15 < s.foot[h] + at * TWO < t + .15 for b, t in s.open.get(h, [])): wrong.append(f'the new floor of house {h} begins in the middle of a window')
    got = got / total * 100; second = sum(k > 0 for *_, k in made.values())
    for k, name in enumerate(LOOKS):
        if abs(got[k] - SHARE[name]) > 5: wrong.append(f'{got[k]:.0f} in 100 of the walls are {name}, not {SHARE[name]}')
    if not len(made) / 12 <= second <= len(made) / 4: wrong.append(f'{second} of {len(made)} houses have a second finish')
    print(f'{len(made)} houses, {second} with a second finish; of 100 parts of their walls ' + ', '.join(f'{got[k]:.0f} {name} ({SHARE[name]})' for k, name in enumerate(LOOKS))); return wrong


if __name__ == '__main__':
    args = [a for a in sys.argv[1:] if a[:2] != '--']
    if '--paint' in sys.argv: paint(args[0]); sys.exit()
    street = Street(*(args or (data + 'Places/roaming.mesh', data + 'Nahlaot.json')))
    if '--check' not in sys.argv:
        made = street.deal(); street.write(made); street.mesh.pack()
        for h in sorted(street.foot): a, b, k = made[h]; print(f'house {h}: {a}' + (f', from {k * TWO:.2f} m up {b}' if k else ''))
    wrong = check(street); print('\n'.join(wrong) or 'the walls are as they should be'); sys.exit(bool(wrong))
