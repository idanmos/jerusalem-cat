"""Holds the shapes that loose.py and steps.py make to what was measured, and to the rules of the game.

    python3 ios/tools/check-models.py            (needs what loose.py needs)

No part of a thing hangs in the air and no edge is left open where it can be seen; its size is the one that was measured;
it has the outline by which Gameplay/Loose.swift lays it on the ground. The top of each step of the climb is where
World/CourtyardLedges.swift lets the cat stand, nothing is in its way there, and each paw tile has a wall behind it.
It cannot see a gap of less than 2 mm, nor whether a thing looks right: that takes pictures, by day and in the evening.
"""
import re, sys
from collections import Counter
import numpy as np
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components
from workshop import *
import steps

RULES = open(f'{HERE}/../JerusalemCat/Gameplay/Loose.swift').read(); TOUCH, bad = .002, []
def check(name, good, said=''): print('PASS' if good else 'FAIL', name, said); good or bad.append(name)
def read(file):                                            # a pack -> name: triangles
    raw = zlib.decompress(open(f'{HERE}/../Data/Places/{file}.things', 'rb').read(), -15); n = struct.unpack_from('<I', raw, 4)[0]; heads = [struct.unpack_from('<24s4I6f', raw, 8 + 64 * i) for i in range(n)]; at = 8 + 64 * n; out = {}
    dots = np.frombuffer(raw, DOT, sum(h[2] for h in heads), at); index = np.frombuffer(raw, '<u4', sum(h[4] for h in heads), at + dots.nbytes)
    for h in heads: out.setdefault(h[0].split(b'\0')[0].decode().split('.')[1], []).append(dots['p'][h[1]:h[1] + h[2]].astype(float)[index[h[3]:h[3] + h[4]].reshape(-1, 3)])
    return {k: np.concatenate(v) for k, v in out.items()}, sum(1 for h in heads if h[4])
def gap(p, t):                                             # from each point to the nearest triangle
    best = np.full(len(p), 9.)
    for k in range(0, len(t), 3000):
        a, b, c = t[k:k + 3000].transpose(1, 0, 2); n = np.cross(b - a, c - a); n /= np.linalg.norm(n, axis=1)[:, None] + 1e-15; q = p[:, None] - a; flat = np.abs((q * n).sum(-1)); inside = np.ones(flat.shape, bool)
        for u, v in ((a, b), (b, c), (c, a)):
            e = v - u; w = p[:, None] - u; inside &= (np.cross(e, w) * n).sum(-1) >= 0; s = np.clip((w * e).sum(-1) / ((e * e).sum(-1) + 1e-15), 0, 1); best = np.minimum(best, np.linalg.norm(w - s[..., None] * e, axis=-1).min(1))
        best = np.minimum(best, np.where(inside, flat, 9).min(1))
    return best
def cross(a, b, t):                                        # does any line a-b go through a triangle
    for k in range(0, len(t), 3000):
        p, u, v = t[k:k + 3000, 0], t[k:k + 3000, 1] - t[k:k + 3000, 0], t[k:k + 3000, 2] - t[k:k + 3000, 0]; d = (b - a)[:, None]; h = np.cross(d, v); det = (u * h).sum(-1); det = np.where(np.abs(det) < 1e-14, 1e9, det); s = a[:, None] - p; x = (s * h).sum(-1) / det; q = np.cross(s, u); y = (d * q).sum(-1) / det; w = (v * q).sum(-1) / det
        if ((x >= 0) & (y >= 0) & (x + y <= 1) & (w >= 0) & (w <= 1)).any(): return True
    return False
def whole(name, t, held=lambda q: False):
    """Every part touches another one, or what holds the thing; and no open edge lies free."""
    dot = np.unique(t.reshape(-1, 3).round(5), axis=0, return_inverse=True)[1].reshape(-1, 3); n = dot.max() + 1; part = connected_components(coo_matrix((np.ones(2 * len(dot)), (np.r_[dot[:, 0], dot[:, 1]], np.r_[dot[:, 1], dot[:, 2]])), (n, n)), False)[1][dot[:, 0]]
    q = [t[part == k] for k in np.unique(part)]; low, high = (np.array([getattr(x.reshape(-1, 3), w)(0) for x in q]) for w in ('min', 'max')); group = list(range(len(q)))
    def top(i):
        while group[i] != i: i = group[i]
        return i
    for i in range(len(q)):
        for j in range(i):
            if top(i) == top(j) or (low[i] > high[j] + TOUCH).any() or (low[j] > high[i] + TOUCH).any(): continue
            lo, hi = np.maximum(low[i], low[j]) - TOUCH, np.minimum(high[i], high[j]) + TOUCH; a, b = (x[((x.min(1) <= hi) & (x.max(1) >= lo)).all(1)] for x in (q[i], q[j]))
            if not len(a) or not len(b): continue
            ends = lambda x: (x.reshape(-1, 3), x[:, [1, 2, 0]].reshape(-1, 3))
            if min(gap(np.unique(a.reshape(-1, 3), axis=0), b).min(), gap(np.unique(b.reshape(-1, 3), axis=0), a).min()) < TOUCH or cross(*ends(a), b) or cross(*ends(b), a): group[top(i)] = top(j)
    tops = np.array([top(i) for i in range(len(q))]); free = [np.concatenate([q[i] for i in np.flatnonzero(tops == g)]) for g in np.unique(tops)]; free = [x for x in free if not held(x)] if held(t) else free[1:]
    check(f'{name}: {len(q)} parts, none in the air', not free, ' '.join(str(x.reshape(-1, 3).mean(0).round(3)) for x in free[:4]))
    pairs = np.sort(np.concatenate([dot[:, [0, 1]], dot[:, [1, 2]], dot[:, [2, 0]]]), 1); uses = Counter(map(tuple, pairs)); at = np.zeros((n, 3)); at[dot.ravel()] = t.reshape(-1, 3); open_ = np.array([e for e, k in uses.items() if k % 2]).reshape(-1, 2); seen = []
    for a, b in open_:                                     # a sheet may end where it meets another part
        own = (dot == a).any(1) & (dot == b).any(1); m = (at[a] + at[b]) / 2; near = min(.004, .25 * np.linalg.norm(at[a] - at[b])); close = t[~own & ((t.min(1) <= m + near) & (t.max(1) >= m - near)).all(1)]
        if not len(close) or gap(m[None], close)[0] > near: seen.append(m)
    check(f'{name}: no open edge in sight', not seen, f'{len(seen)} of {len(open_)}, first at {np.round(seen[0], 3)}' if seen else '')
def fall(t, x, z, y=99.):                                  # the highest face under a point, from y down
    a, b, c = t.transpose(1, 0, 2); d = (b[:, 0] - a[:, 0]) * (c[:, 2] - a[:, 2]) - (c[:, 0] - a[:, 0]) * (b[:, 2] - a[:, 2]); ok = np.abs(d) > 1e-12; d = np.where(ok, d, 1)
    u = ((x - a[:, 0]) * (c[:, 2] - a[:, 2]) - (c[:, 0] - a[:, 0]) * (z - a[:, 2])) / d; v = ((b[:, 0] - a[:, 0]) * (z - a[:, 2]) - (x - a[:, 0]) * (b[:, 2] - a[:, 2])) / d; h = a[:, 1] + u * (b[:, 1] - a[:, 1]) + v * (c[:, 1] - a[:, 1]); h = h[ok & (u >= 0) & (v >= 0) & (u + v <= 1) & (h <= y)]; return h.max() if len(h) else -99.

things, draws = read('loose'); size = {k: np.ptp(t.reshape(-1, 3), axis=0) for k, t in things.items()}
kinds = set(re.search(r'enum Kind[^{]*\{\s*case ([^\n]+)', RULES[RULES.index('struct Thing {'):])[1].split(', ')) | {'orange', 'football', 'hanging-jug', 'hanging-lamp', 'hanging-sign', 'spill-earth', 'spill-water'}
check('every loose thing has its shape', kinds == set(things), kinds ^ set(things) or f'{len(things)} things, {draws} pieces')
for name, t in things.items():
    if not name.startswith('spill'): whole(name, t)
# across, high, deep: from and to, in cm; see loose.py for where each was measured
for name, *span in [('chair', 53, 57, 80, 85, 52, 57), ('jug', 17, 19, 30, 31.5, 16.5, 17.5), ('bucket', 31, 34, 29, 31, 31, 34), ('tank', 58, 59, 88, 90.1, 58, 65), ('football', 21.6, 22.2, 21.6, 22.2, 21.6, 22.2), ('orange', 7, 7.6, 7, 7.6, 7, 7.6)]:
    s = size[name] * 100; check(f'{name}: as large as a real one', all(a <= v <= b for v, a, b in zip(s, span[::2], span[1::2])), f'{s.round(1)} cm')
seat = float(re.search(r'case \.chair: return ([\d.]+)', RULES)[1]); s = [fall(things['chair'], x, z, .6) for x in (-.12, 0, .12) for z in (-.08, 0, .08)]; check('the seat is where the cat sits', max(abs(v - seat) for v in s) < .002, f'{min(s):.4f}..{max(s):.4f}')
for name, high in (('crate', .32), ('tank', .90)): v = size[name][1]; check(f'{name}: its top is where the cat stands', -.004 < v - high < .012, f'{v:.3f} for {high}')
for name, cord in (('jug', .55), ('lamp', .45), ('sign', .50)): v = things['hanging-' + name][..., 1].max(); check(f'hanging {name}: its cord reaches the arm', 0 <= v - cord < .03, f'{v:.3f} for {cord}')
for kind, fx, fz, wx, wz, up in re.findall(r'case \.(\w+): \(\[([\d.]+), ([\d.]+)\], \[([\d.]+), ([\d.]+)\], ([\d.]+), \w+\)', RULES):
    p = things[kind].reshape(-1, 3); foot = np.abs(p[p[:, 1] < .012]).max(0); body = p[p[:, 1] < float(up) + .03]; body = body[np.hypot(body[:, 0], body[:, 2]) < .176] if kind == 'pot' else body; far = [np.abs(body[:, k]).max() for k in (0, 2)]
    check(f'{kind}: lies on its true outline', abs(foot[0] - float(fx)) < .006 and abs(foot[2] - float(fz)) < .006 and all(-.004 < v - float(w) < (.07 if kind == 'tank' else .018) for v, w in zip(far, (wx, wz))), f'foot {foot[0]:.3f} {foot[2]:.3f}, widest {far[0]:.3f} {far[1]:.3f}')

climb, draws = read('steps'); t = (climb['steps'] - steps.PLACE[1]) @ steps.TURN; check('the climb is a handful of draws', draws <= 5, draws)
# Structural tests below still use every step triangle. Check the attached ornament
# separately, including its support, closed edges and clearance above every landing.
niche = (climb['niche'] - steps.PLACE[1]) @ steps.TURN
whole('the niche', niche, lambda q: (np.abs(q[..., 2]) < TOUCH).any() or
      ((np.abs(q[..., 1] - steps.TOPS[0][2]) < TOUCH) & (np.abs(q[..., 0] + 1.119) < .12)).any())
for kind, along, h, depth, width, thick in steps.TOPS:
    if kind == 'roof': continue
    center = np.array([-along, h + .18, depth / 2])
    radius = np.array([.30, .18, .17])
    conflicts = ((niche.min(1) < center + radius) & (niche.max(1) > center - radius)).all(1)
    check(f'{kind} {h}: ornament clear of landing', not conflicts.any(), int(conflicts.sum()))
whole('the climb', t, lambda q: ((q[..., 2] < TOUCH) & (q[..., 2] > -steps.PARAPET - TOUCH)).any() or q[..., 1].min() < -.03)       # held by the wall, or standing on the ground
for kind, along, h, depth, width, thick in steps.TOPS:
    for inside in (False, True)[:1 + (kind == 'roof')]:
        u, y, z = steps.tile_at(kind, along, h, depth, inside); s = -1 if inside else 1; at = np.array([-u, y]); face = t[(t[..., :2].min(1) < at + .085).all(1) & (t[..., :2].max(1) > at - .085).all(1)][..., [0, 2, 1]] * [1, s, 1]      # looking at it, from the yard or from the roof
        spots = [at + d for d in product((-.08, 0, .08), repeat=2)]; shown = [fall(face, *p) - z * s for p in spots]; check(f"{kind} {h}: its tile is {'on the inside too' if inside else 'in place'} and in sight", .005 < min(shown) <= max(shown) < .018, f'{min(shown) * 1000:.1f}..{max(shown) * 1000:.1f} mm before its middle')
        if kind != 'roof': back = [z - fall(face, *p, z + min(shown) - .0125) for p in spots]; check(f'{kind} {h}: the tile is held all over', max(back) < .016, f'{max(back) * 1000:.0f} mm')
    if kind == 'roof': continue
    s = np.array([fall(t, -along + a * (width / 2 - .02), depth / 2 + b * (depth / 2 - .045), h + .5) - h for a in np.linspace(-1, 1, 101) for b in np.linspace(-1, 1, 5)]); low = (s < -.0011).mean()
    check(f'{kind} {h}: its top is where the cat stands', s.max() < .001 and low < .32, f'{np.median(s) * 1000:+.1f} mm, nothing higher than {s.max() * 1000:+.1f}, {low:.0%} of it grooves')
    p = t.reshape(-1, 3); p = p[(np.abs(p[:, 1] - h) < .012) & (np.abs(p[:, 0] + along) < width) & (np.abs(p[:, 0] + steps.tile_at(kind, along, h, depth)[0]) > .09)]; s = [np.abs(p[:, 0] + along).max() * 2 - width, p[:, 2].max() - depth]; check(f'{kind} {h}: its size', max(map(abs, s)) < .012, f'{s[0] * 1000:+.0f} mm wide, {s[1] * 1000:+.0f} mm deep')
print('all shapes hold' if not bad else f'{len(bad)} faults: ' + ', '.join(bad)); sys.exit(bool(bad))
