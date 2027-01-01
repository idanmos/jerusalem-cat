"""The flat roofs as they are in Jerusalem, and heaters on the houses further off.

    python3 ios/tools/roofs.py <Places/roaming.mesh> <Nahlaot.json> [--check]       (after green.py, before solids.py)

A flat roof is sealed with sheets of bitumen a metre wide and painted white against the sun, up the foot of its parapet too:
https://commons.wikimedia.org/wiki/File:איטום_הגג.jpg (5 November 2016, over the middle of Jerusalem). `roofSurface` in Surfaces.metal draws them
where uv1.y is 2 or more; here uv0 is laid along the longest side of each house. What stands up there is from the same picture and from two of Nahlaot itself:
https://commons.wikimedia.org/wiki/File:Jerusalem_Red_Roofs_of_Nahlaot.jpg (5 April 2012) and https://commons.wikimedia.org/wiki/File:Klal22.jpg (2008).
Nearly every roof on them has two to five heaters, side by side, the collectors flat on the tiles and a white tank upright behind each; poles with aerials,
a small shed under a sheet of iron, and pipes that run to the edge. Which house has what is not known and is chosen by dice.
Points made here carry a mark, and a run takes away what the one before made: twice is the same as once. Nothing is put in the way of a pomegranate, a kitten or the climb.
"""
import json, os, sys
import numpy as np
import mend
from mend import Mesh, Place, depth, far, inset, joined, parts, unit
from workshop import UP, bar, block, grid, join, pipe, soft, turn, turned

mend.TRACE = mend.TRACE.replace('thread::hardware_concurrency()', '4u')          # the machine has other work to do
MARK, WALL, FOOT, REACH = 83, .24, .17, 150                                                  # a byte of its points that nothing reads (green.py 71, court.py 77); the parapet's width; how far the paint goes up it; how far off a house gets heaters
BLACK, WHITE, GREY, STEEL, PANEL, TANK = (.018, .018, .020), (.66, .66, .62), (.30, .30, .29), (.30, .31, .32), (.008, .020, .048), (.758, .765, .738)
SHED, TABLE, AERIALS = (33, -19.3, -44.3), (53, 17.0, 3.7), {34: (-20.55, -33.0), 50: (-24.55, -3.2), 33: (-20.5, -50.3), 48: (-22.0, -28.9)}
VENTS = {34: [(-20.3, -40.8)], 51: [(-15.1, 1.2)], 33: [(-12.4, -43.1)], 50: [(-17.2, -4.0)], 48: [(-15.3, -18.0)], 47: [(-7.0, -17.0)], 49: [(-13.9, -12.6)], 32: [(-18.5, -62.0), (-6.0, -64.0)]}


def flat(v): return unit(np.asarray(v, float) * [1, 0, 1])
def bent(points, r):                                                             # a line with its corners rounded
    q = np.asarray(points, float); out = [q[0]]
    for a, b, c in zip(q, q[1:], q[2:]):
        cut = min(r, np.linalg.norm(b - a) * .48, np.linalg.norm(c - b) * .48); p, s = b + unit(a - b) * cut, b + unit(c - b) * cut
        out += [p * (1 - t) ** 2 + b * 2 * t * (1 - t) + s * t * t for t in (0, .5, 1)]
    return np.array(out + [q[-1]])


def boxed(part, scale=.5):                                                        # the picture laid on each side of a thing, from the nearest axis
    g = np.cross(part.p[:, 1] - part.p[:, 0], part.p[:, 2] - part.p[:, 0]); k = np.abs(g).argmax(1); u, v = np.where(k == 0, 2, 0), np.where(k == 1, 2, 1); r = np.arange(len(k))
    return np.stack([part.p[r, :, u], part.p[r, :, v]], -1) * scale


class Roofs:
    def __init__(s, m, place, life):
        s.m, s.place, s.keep = m, place, [np.array(q, float) for q in life['poms'] + life['kittens'] + [life['golden']]]
        s.flat = [k for k, h in enumerate(place.houses) if not h['tris'] and h['rim'] > 0 and h['far'] < 70]
        s.parts = parts(m, 'plain', 'metal', 'plaster', 'wood', 'bark', 'leaf'); s.lo, s.hi = np.array([q[3] for q in s.parts]), np.array([q[4] for q in s.parts]); s.said = []
        t = [(k, q[2].reshape(-1, 3, 3)) for k, q in enumerate(s.parts) if far((q[3] + q[4]) / 2) < 80]; s.who = np.concatenate([np.full(len(q), k) for k, q in t]); t = np.concatenate([q for _, q in t]); s.tlo, s.thi = t.min(1), t.max(1)   # a parapet runs round the whole roof, so every face counts for itself

    def put(s, kind, part, colour, uv=None, more=None):
        n = len(part.p); c = np.broadcast_to(np.asarray(colour, float), part.p.shape); s.m.new.append(([kind] * n, part.p, part.n, np.zeros((n, 3, 2)) if uv is None else uv, c, np.zeros((n, 3))))

    def free(s, k, lo, hi, own=(), room=.12):                                     # whether nothing stands on roof k in this box, and no find lies near it
        lo, hi = np.minimum(lo, hi) - [room, 0, room], np.maximum(lo, hi) + [room, 0, room]; on = ((s.tlo < hi) & (s.thi > lo)).all(1) & (s.thi[:, 1] > s.place.houses[k]['top'] + .05) & ~np.isin(s.who, own)
        return not on.any() and not any((q > lo - .5).all() and (q < hi + .5).all() for q in s.keep)

    # ---- the floor and the foot of the parapet
    def sheets(s):
        for name, (v, i) in s.m.parts.items():
            if not name.startswith('roof.'): continue
            p = v['p'][i].astype(float); level = np.ptp(p[..., 1], axis=1) < .02; c = p.mean(1)
            for k in [k for k, h in enumerate(s.place.houses) if not h['tris'] and (h['rim'] > 0 or h['top'] > 3)]:
                h = s.place.houses[k]; on = level & (np.abs(c[:, 1] - h['top']) < .06)
                if not on.any(): continue
                on[on] = depth(h['p'], c[on][:, [0, 2]]) < .05; ix = np.unique(i[on]); o, a, b = s.axes(k); q = v['p'][ix][:, [0, 2]] - o
                v['uv'][ix] = np.stack([q @ a, q @ b], 1) * .294; v['e'][ix, 1] = 2 + k / 256.
    def axes(s, k):                                                              # a corner, along the longest side, and inward from it
        p = s.place.houses[k]['p']; e = np.roll(p, -1, 0) - p; j = np.linalg.norm(e, axis=1).argmax(); a = unit(e[j]); b = np.array([-a[1], a[0]]); return p[j], a, b if depth(s.place.houses[k]['p'], (p[j] + e[j] / 2 + b * .5)[None])[0] < 0 else -b
    def foot(s, k):                                                              # painted up the parapet, its edge as the brush left it
        h = s.place.houses[k]; p = inset(h['p'], WALL); y = h['top']; d = np.random.default_rng(900 + k)
        for a, b in zip(p, np.roll(p, -1, 0)):
            long = np.linalg.norm(b - a); n = max(2, int(long / .8)); t = np.linspace(0, 1, n + 1)[:, None]; q = a * (1 - t) + b * t; e = unit(b - a); into = np.array([-e[1], e[0]]); into = into if depth(h['p'], ((a + b) / 2 + into * .3)[None])[0] < 0 else -into
            up = FOOT + d.uniform(-.022, .022, n + 1); q = q + into * .006; rows = np.stack([np.stack([q[:, 0], np.full(n + 1, y + g), q[:, 1]], 1) if np.isscalar(g) else np.stack([q[:, 0], y + g, q[:, 1]], 1) for g in (.05, up)]); low = rows[0] + np.array([into[0], 0, into[1]]) * .045; low[:, 1] = y + .002
            N = np.array([into[0], 0, into[1]]); part = join([grid([low, rows[0]], [[unit(N + UP)] * (n + 1)] * 2), grid(rows, N)]); along = ((part.p - [a[0], 0, a[1]]) * [e[0], 0, e[1]]).sum(-1)
            uv = np.stack([along * .294, (.35 + part.p[..., 1] - y) * .294], -1); part_uv = uv; s.put('roof', part, (.86, .86, .84), part_uv)

    # ---- two pipes from every tank to the nearest edge of its roof, wrapped against the cold
    def tanks(s, k):
        h = s.place.houses[k]; size, mid = s.hi - s.lo, (s.hi + s.lo) / 2; wide = np.hypot(size[:, 0], size[:, 2]); pale = np.array([q[5].min() for q in s.parts]) > .35; here = (depth(h['p'], mid[:, [0, 2]]) < 0) & (s.lo[:, 1] > h['top'] + .1) & (s.lo[:, 1] < h['top'] + 2)
        for j in np.flatnonzero(here & pale & (((np.abs(size[:, 1] - .59) < .06) & (wide > 1.35) & (wide < 2.05)) | ((size[:, 1] > .9) & (size[:, 1] < 1.7) & (wide > .5) & (wide < 1)))): yield j, mid[j], size[j]
    def pipes(s, k):
        h = s.place.houses[k]; y = h['top'] + .045; _, a, b = s.axes(k); made = 0
        for j, c, size in s.tanks(k):
            own = np.flatnonzero((np.hypot(*(s.lo + s.hi)[:, [0, 2]].T / 2 - c[[0, 2], None]) < 1.5) & (s.lo[:, 1] > h['top'] - .1) & (s.hi[:, 1] < h['top'] + 2.2)); start = c[[0, 2]] + np.array([0, -.36]); best = None   # the collector hangs to the south
            for w in (a, -a, b, -b):
                if w[1] > .5: continue                                            # not under its own collector
                t = np.arange(.3, 20, .05); q = start + w * t[:, None]; inside = depth(h['p'], q) < -(WALL + .16); out = len(t) if inside.all() else int(np.argmin(inside)); end = start + w * t[max(out - 1, 0)]; lo, hi = np.minimum(start, end), np.maximum(start, end)
                if s.free(k, [lo[0], y - .05, lo[1]], [hi[0], y + .1, hi[1]], own, .07) and (best is None or t[out - 1] < best[0]): best = (t[out - 1], w, end)
            if best is None: s.said.append(f'no free way for the pipes of the tank at {c.round(1)}'); continue
            _, w, end = best; over = np.array([-w[1], w[0]]); made += 1
            for f in (-.035, .035):
                g = lambda q, y: [q[0], y, q[1]]; line = bent([g(start + over * f, c[1] - size[1] / 2 + .12), g(start + over * f, y), g(end + over * f, y), g(end + over * f, h['top'] - .06)], .09); s.put('plain', pipe(line, .019, 5), BLACK)
        return made

    # ---- small things
    def vent(s, k, x, z):                                                        # the sewers breathe over the roof
        y = s.place.houses[k]['top']; tall = .42 + .1 * (abs(x * 7) % 1)
        if not s.free(k, [x - .1, y, z - .1], [x + .1, y + tall, z + .1]): s.said.append(f'no room for a vent at {x}, {z}'); return
        s.put('plain', turned([(.085, 0), (.075, .025), (.055, .03), (.055, tall - .11), (.05, tall - .11)], 10).moved((x, y, z)), GREY); s.put('plain', turned([(.05, tall - .09), (.095, tall - .07), (.088, tall - .02), (.03, tall), (0, tall)], 10).moved((x, y, z)), GREY)
    def aerial(s, k, x, z):                                                      # a pole held to the parapet, with an old aerial for the television that looks to the south
        h = s.place.houses[k]; y = h['top']; top = 3.1; to = np.array([.35, 0, .94]); side = np.cross(UP, to); at = np.array([x, y, z])
        s.put('metal', pipe([at, at + UP * top], .017, 6), STEEL); boom = at + UP * (top - .12); s.put('metal', pipe([boom - to * .45, boom + to * .6], .009, 4), STEEL)
        for d, half in ((-.42, .30), (-.25, .27), (-.05, .24), (.12, .22), (.28, .21), (.42, .20), (.56, .19)): s.put('metal', pipe([boom + to * d - side * half, boom + to * d + side * half], .005, 4), STEEL)
    def shed(s, k, x, z):                                                        # low walls of blocks, washed blue, under one sheet of iron that falls to the south
        _, a, _ = s.axes(k); a = a if a[0] > 0 else -a; X, Z = np.array([a[0], 0, a[1]]), np.array([-a[1], 0, a[0]]); M = np.stack([X, UP, Z], 1); at = np.array([x, s.place.houses[k]['top'], z]); w, d, low, high = 1.9, 1.35, 1.42, 1.62
        walls = []; tilt = (high - low) / d
        for f in (-1, 1): walls.append(('x', f * w / 2)); walls.append(('z', f * d / 2))
        corner = lambda i, j, y: np.array([i * w / 2, y, j * d / 2]); head = lambda j: high if j < 0 else low
        for (i, j), (q, r), n in (((-1, 1), (1, 1), (0, 0, 1)), ((1, 1), (1, -1), (1, 0, 0)), ((1, -1), (-1, -1), (0, 0, -1)), ((-1, -1), (-1, 1), (-1, 0, 0))):
            part = grid([[corner(i, j, 0), corner(q, r, 0)], [corner(i, j, head(j)), corner(q, r, head(r))]], n).moved(at, M); side = X if n[2] else Z; uv = np.stack([(part.p @ side) * .5, part.p[..., 1] * .5], -1); s.put('plaster', part, (.27, .47, .74), uv)
        slope = unit(np.array([0, -tilt, 1.])); up = np.cross(slope, [1., 0, 0]); up = up if up[1] > 0 else -up; c = np.array([0, (high + low) / 2 + .018, 0]); W, D = w / 2 + .10, (d / 2 + .12) / slope[2]; cut = np.linspace(-W, W, 53); parts_ = []
        for g, (x0, x1) in enumerate(zip(cut, cut[1:])):                          # flat for a paw, and waves by the light alone
            lean = (.55 if g % 2 else -.55); p = lambda u, v, t: c + np.array([u, 0, 0]) + slope * v + up * t; e0, e1 = unit(up + [lean * .2, 0, 0]), unit(up + [lean, 0, 0]); parts_.append(grid([[p(x0, -D, .012), p(x1, -D, .012)], [p(x0, D, .012), p(x1, D, .012)]], [[e1, e0], [e1, e0]]))
        ring = [(-W, -D), (W, -D), (W, D), (-W, D)]
        for (u, v), (U, V), n in zip(ring, ring[1:] + ring[:1], (-slope, np.array([1., 0, 0]), slope, np.array([-1., 0, 0]))): parts_.append(grid([[p(u, v, -.018), p(U, V, -.018)], [p(u, v, .012), p(U, V, .012)]], n))
        parts_.append(grid([[p(-W, -D, -.018), p(W, -D, -.018)], [p(-W, D, -.018), p(W, D, -.018)]], -up)); s.put('metal', join(parts_).moved(at, M), (.34, .35, .35))
        s.put('plain', block((.25, .62, d / 2 + .018), (.72, 1.20, .03), .004).moved(at, M), (.20, .26, .24)); s.put('metal', block((.52, .66, d / 2 + .045), (.03, .11, .025), .004).moved(at, M), BLACK)
        for f in (-.55, .55): q = block((f, high + .005, -.45), (.19, .10, .36), .01).moved(at, M); s.put('plaster', q, (.46, .44, .40), boxed(q))   # two blocks, or the wind takes it
    def table(s, k, x, z):                                                       # of white plastic, as the chairs
        at = np.array([x, s.place.houses[k]['top'], z]); M = turn(UP, .3); s.put('plain', block((0, .705, 0), (.80, .03, .80), .012, .27).moved(at, M), WHITE)
        for i in (-1, 1):
            s.put('plain', block((0, .665, i * .365), (.70, .05, .014), .003).moved(at, M), WHITE); s.put('plain', block((i * .365, .665, 0), (.014, .05, .70), .003).moved(at, M), WHITE)
            for j in (-1, 1): s.put('plain', bar((i * .335, .69, j * .335), (i * .365, 0, j * .365), .055, .055, .012).moved(at, M), WHITE)

    # ---- the houses further off: two to four heaters on the slope that looks to the sun, or in a row on a flat roof
    def heaters(s):
        P, K = [], []
        for name, (v, i) in s.m.parts.items():
            if name.startswith(('tiles.far', 'tiles.near', 'roof.far')): P.append(v['p'][i].astype(float)); K += [name.startswith('roof')] * len(i)
        P, K = np.concatenate(P), np.array(K); c = P.mean(1); away = far(c); q = (away > 58) & (away < REACH); P, K, c = P[q], K[q], c[q]; n = np.cross(P[:, 1] - P[:, 0], P[:, 2] - P[:, 0]); area = np.linalg.norm(n, axis=1) / 2; ok = area > 1e-4; P, K, c, n, area = P[ok], K[ok], c[ok], unit(n[ok]), area[ok]
        n = np.where(n[:, 1:2] < 0, -n, n); have = np.array([(q[3] + q[4]) / 2 for q in s.parts if q[5].min() > .35 and .9 < q[4][1] - q[3][1] < 1.7 and .5 < np.hypot(*(q[4] - q[3])[[0, 2]]) < 1] or [[0, 0, 0]]); made = 0
        planes = np.round(np.concatenate([n * 25, (n * c).sum(1)[:, None] * 2], 1)).astype(int); _, of = np.unique(np.concatenate([planes, joined(P)[:, None]], 1), axis=0, return_inverse=True); of = of.reshape(-1); order = np.argsort(of, kind='stable')
        for f in np.split(order, np.flatnonzero(np.diff(of[order])) + 1):
            N = unit((n[f] * area[f, None]).sum(0)); total = area[f].sum(); level = N[1] > .995
            if total < (30 if level else 12) or not level and (N[2] < .35 * np.hypot(N[0], N[2]) or N[1] < .6) or level != bool(K[f[0]]): continue
            T = P[f]; mid = (c[f] * area[f, None]).sum(0) / total
            if np.linalg.norm(have - mid, axis=1).min() < 7: continue
            d = np.random.default_rng(int(abs(mid[0]) * 100) * 1000 + int(abs(mid[2]) * 100)); south = np.array([0, 0, 1.]) if level else flat(N); down = south if level else unit(south - N * (south @ N)); side = np.cross(UP, south)
            if d.random() < .14: continue
            u, v = (T - mid) @ side, (T - mid) @ down; flat2 = np.stack([u, v], -1); count = int(d.integers(2, 5 if total > 30 else 3)); top = v.min() + (.9 if level else .75); row = []
            def holds(x, y):                                                     # all four corners of a collector lie on this slope
                for i, j in ((-.58, -.25), (.58, -.25), (.58, 1.95), (-.58, 1.95)):
                    A, B, C = flat2[:, 0], flat2[:, 1], flat2[:, 2]; D = (B[:, 1] - C[:, 1]) * (A[:, 0] - C[:, 0]) + (C[:, 0] - B[:, 0]) * (A[:, 1] - C[:, 1]); q = (x + i, y + j)
                    with np.errstate(all='ignore'): e = ((B[:, 1] - C[:, 1]) * (q[0] - C[:, 0]) + (C[:, 0] - B[:, 0]) * (q[1] - C[:, 1])) / D; g = ((C[:, 1] - A[:, 1]) * (q[0] - C[:, 0]) + (A[:, 0] - C[:, 0]) * (q[1] - C[:, 1])) / D
                    if not ((e > -1e-6) & (g > -1e-6) & (e + g < 1 + 1e-6)).any(): return False
                return True
            for y in np.arange(top, v.max() - 1.9, .35):
                free = [x for x in np.arange(u.min(), u.max(), .2) if holds(x, y)]; row = []
                for x in free:
                    if len(row) < count and (not row or x - row[-1] >= 1.28): row.append(x)
                if len(row) >= min(count, 2): break
            shift = d.uniform(0, max(0, (free[-1] - row[-1]))) if row else 0
            for x in row:
                if holds(x + shift, y): x = x + shift
                s.heater(mid + side * x + down * y, side, down, N, level); made += 1
        return made
    def heater(s, at, side, down, N, level):                                      # seen from sixty metres and more: 46 triangles at the most
        if level: down = unit(down * np.cos(.72) - UP * np.sin(.72)); N = np.cross(down, side); N = N if N[1] > 0 else -N; at = at + UP * (1.9 * np.sin(.72) + .12)
        o = at + N * .10; q = [o + side * i * .5 + down * j for i, j in ((-1, 0), (1, 0), (1, 1.85), (-1, 1.85))]; low = [p - N * .09 for p in q]; mid = sum(q) / 4; faces = [grid([[q[0], q[1]], [q[3], q[2]]], N)]
        for a, b in ((0, 1), (1, 2), (2, 3), (3, 0)): faces.append(grid([[low[a], low[b]], [q[a], q[b]]], unit((q[a] + q[b]) / 2 - mid)))
        s.put('plain', join(faces), PANEL); foot = at - down * .05 - flat(down) * .22; foot = foot + UP * (.25 if not level else .1)
        s.put('plain', turned([(.27, 0), (.27, 1.17), (0, 1.22)], 8).moved(foot), TANK); a = np.array([0, 2.1, 4.2, 6.3])
        for i in (-1, 1): c = foot + side * i * .2; ring = np.stack([np.cos(a), 0 * a, np.sin(a)], 1); s.put('plain', grid([c + ring * .025 - UP * (.65 if not level else 1.3), c + ring * .025 + UP * .02], [ring, ring]), STEEL)


def read(path, rules):
    m, place = Mesh(path), Place(rules)
    for name, (v, i) in m.parts.items(): m.parts[name][1] = i[v['b'][i[:, 0], 3] != MARK]
    for name, (v, i) in m.parts.items(): used, back = np.unique(i, return_inverse=True); m.parts[name] = [v[used], back.reshape(-1, 3).astype('<u4')]   # or the light of a second run would throw other dice
    m.parts = {name: q for name, q in m.parts.items() if len(q[1])}; return Roofs(m, place, json.load(open(os.path.join(os.path.dirname(rules), 'Life.json'))))


def furnish(s):
    s.sheets(); pipes = sum(s.pipes(k) for k in s.flat)
    for k in s.flat: s.foot(k)
    for k, q in VENTS.items(): [s.vent(k, *p) for p in q]
    for k, p in AERIALS.items(): s.aerial(k, *p)
    s.shed(*SHED); s.table(*TABLE); far_ = s.heaters(); m = s.m; before = sum(len(i) for _, i in m.parts.values()); m.settle(); new = 0
    for name, k in m.fresh.items(): m.parts[name][0]['b'][k:, 3] = MARK
    for name, (v, i) in m.parts.items():
        if name.startswith('roof.') and name in m.fresh: q = np.arange(len(v)) >= m.fresh[name]; v['e'][q, 1] = 2.5
    new = sum(len(i) for _, i in m.parts.values()) - before; print(f'{len(s.flat)} flat roofs, {pipes} pairs of pipes, {far_} heaters further off, {new} triangles'); [print('  ', q) for q in s.said]; return new


if __name__ == '__main__':
    path, rules = [a for a in sys.argv[1:] if a != '--check']; check = '--check' in sys.argv; s = read(path, rules); furnish(s); m = s.m
    m.path = path + '.new' if check else path; kept = {name: m.parts[name][0]['e'][:, 1].copy() for name in m.parts if name.startswith('roof.')}; m.finish()
    if check: same = open(m.path, 'rb').read() == open(path, 'rb').read(); os.remove(m.path); print('the roofs are as this tool makes them' if same else 'the roofs are NOT as this tool makes them'); sys.exit(not same)
