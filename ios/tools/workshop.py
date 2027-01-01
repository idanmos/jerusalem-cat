"""What things are made of, from numbers: cut stone, bent pipe, turned clay, pressed sheet, moulded plastic.

Every maker gives triangles whose corners carry a normal of their own, so an edge can be cut and still catch
the light. A Thing joins them, lays the picture on them, works out how much of the sky each point sees
(shade.cpp), wears them, and packs them as the app loads them. Used by loose.py and steps.py.
Needs what sculpt.py needs. Metres, y up.
"""
import os, struct, subprocess, tempfile, zlib
from itertools import product
import numpy as np
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components
from sculpt import Body, unit

HERE = os.path.dirname(os.path.abspath(__file__))
UP = np.array([0., 1, 0])

class Part:
    """Triangles: corners p, their normals n, and e, how much of an edge a corner is (1 wears first)."""
    def __init__(self, p, n, e=None):
        p = np.asarray(p, float).reshape(-1, 3, 3); n = unit(np.asarray(n, float).reshape(-1, 3, 3)); e = np.zeros(p.shape[:2]) if e is None else np.asarray(e, float).reshape(-1, 3)
        g = np.cross(p[:, 1] - p[:, 0], p[:, 2] - p[:, 0]); keep = np.linalg.norm(g, axis=1) > 1e-11; p, n, e, g = p[keep], n[keep], e[keep], g[keep]
        back = (g * n.sum(1)).sum(1) < 0
        for x in (p, n, e): x[back] = x[back][:, [0, 2, 1]]
        self.p, self.n, self.e = p, n, e
    def moved(self, at=(0, 0, 0), m=None):
        m = np.eye(3) if m is None else m; return Part(self.p @ m.T + at, self.n @ m.T, self.e)
    def __add__(self, other): return Part(np.concatenate([self.p, other.p]), np.concatenate([self.n, other.n]), np.concatenate([self.e, other.e]))
def join(parts): return Part(*(np.concatenate([getattr(q, k) for q in parts]) for k in 'pne'))
def turn(axis, angle):
    x, y, z = unit(np.asarray(axis, float)); c, s = np.cos(angle), np.sin(angle); k = np.array([[0, -z, y], [z, 0, -x], [-y, x, 0]]); return np.eye(3) + s * k + (1 - c) * k @ k
def grid(p, n, e=None):                                    # a net of points, in rows
    p = np.asarray(p, float); n = np.broadcast_to(n, p.shape); e = np.zeros(p.shape[:2]) if e is None else e
    cut = lambda x: np.stack([x[:-1, :-1], x[:-1, 1:], x[1:, 1:], x[:-1, :-1], x[1:, 1:], x[1:, :-1]], 2).reshape(-1, 3, *x.shape[2:])
    return Part(cut(p), cut(n), cut(e))
def smooth(points, n):                                     # a soft line through points, evenly cut
    q = np.asarray(points, float); a = np.vstack([2 * q[0] - q[1], q, 2 * q[-1] - q[-2]]); t = np.linspace(0, len(q) - 1, len(q) * 24); i = np.minimum(t.astype(int), len(q) - 2); f = (t - i)[:, None]
    b = [a[i + k] for k in range(4)]; c = .5 * (2 * b[1] + (b[2] - b[0]) * f + (2 * b[0] - 5 * b[1] + 4 * b[2] - b[3]) * f ** 2 + (3 * b[1] - b[0] - 3 * b[2] + b[3]) * f ** 3)
    far = np.r_[0, np.linalg.norm(np.diff(c, axis=0), axis=1).cumsum()]; s = np.linspace(0, far[-1], n); return np.stack([np.interp(s, far, c[:, k]) for k in range(q.shape[1])], 1)

def block(at, size, r=.004, cell=1.0, m=None):
    """A box with cut edges. cell: how far apart its points are, for the shade to change along it."""
    h = np.asarray(size, float) / 2; r = min(r, *(h * .45)); parts = []; cuts = [np.linspace(-1, 1, max(1, int(np.ceil(2 * a / cell))) + 1) for a in h]
    for k in range(3):
        u, v = (k + 1) % 3, (k + 2) % 3
        for s in (-1, 1):
            p = np.zeros((len(cuts[u]), len(cuts[v]), 3)); p[..., k] = s * h[k]; p[..., u] = cuts[u][:, None] * (h[u] - r); p[..., v] = cuts[v] * (h[v] - r)
            e = np.zeros(p.shape[:2]); e[[0, -1]] = 1; e[:, [0, -1]] = 1; parts.append(grid(p, np.eye(3)[k] * s, e))
        for a, b in product((-1, 1), repeat=2):
            p = np.zeros((len(cuts[k]), 2, 3)); n = np.zeros_like(p); p[..., k] = cuts[k][:, None] * (h[k] - r)
            p[:, 0, u], p[:, 0, v], p[:, 1, u], p[:, 1, v] = a * h[u], b * (h[v] - r), a * (h[u] - r), b * h[v]; n[:, 0, u], n[:, 1, v] = a, b; parts.append(grid(p, n, np.ones(p.shape[:2])))
    s = np.array(list(product((-1, 1), repeat=3)), float); parts.append(Part(s[:, None] * (h - r) + s[:, None] * np.eye(3) * r, s[:, None] * np.eye(3), np.ones((8, 3))))
    return join(parts).moved(at, m)
def bar(a, b, wide, high, r=.002, cell=1.0, up=UP):
    """A straight bar from a to b; high is measured along `up` as far as the bar allows."""
    a, b = np.asarray(a, float), np.asarray(b, float); z = unit(b - a); x = unit(np.cross(up, z)) if abs(z @ up) < .999 else np.array([1., 0, 0]); return block((a + b) / 2, (wide, high, np.linalg.norm(b - a)), r, cell, np.stack([x, np.cross(z, x), z], 1))
def pipe(line, r, around=10, flat=1.0):
    """A bent pipe with rounded ends; r may change along it. A line that comes back to its start is a ring. flat: how thick it is against how wide."""
    line = np.asarray(line, float); ring = np.allclose(line[0], line[-1]); r = np.broadcast_to(np.asarray(r, float), len(line)); way = unit(np.gradient(line, axis=0))
    if ring: way[0] = way[-1] = unit(line[1] - line[-2])
    u = [unit(np.cross(way[0], UP if abs(way[0] @ UP) < .95 else [1., 0, 0]))]
    for w in way[1:]: u.append(unit(u[-1] - w * (u[-1] @ w)))
    u = np.array(u); v = np.cross(way, u)
    if ring: u[-1], v[-1] = u[0], v[0]
    mid, wide, lean = [*line], [*r], [0.] * len(line); U, V, W = [*u], [*v], [*way]
    if not ring:                                           # each end: two smaller rings and a point
        for i, s in ((0, -1), (-1, 1)):
            for out, w, l in ((.38, .72, .75), (.5, 0, 1)):
                k = 0 if s < 0 else len(mid); mid.insert(k, line[i] + way[i] * s * out * r[i]); wide.insert(k, w * r[i]); lean.insert(k, s * l); U.insert(k, u[i]); V.insert(k, v[i]); W.insert(k, way[i])
    a = np.arange(around + 1) / around * 2 * np.pi; c, s = np.cos(a)[None, :, None], np.sin(a)[None, :, None]; U, V, W, l = np.array(U)[:, None], np.array(V)[:, None], np.array(W)[:, None], np.array(lean)[:, None, None]
    off = U * c + V * s * flat; n = unit(U * c + V * s / flat) * np.sqrt(1 - l ** 2) + W * l
    p = np.array(mid)[:, None] + off * np.array(wide)[:, None, None]; p[:, -1] = p[:, 0]; return grid(p, n)
def ring(at, axis, R, r, seg=32, around=6):
    x = unit(np.cross(axis, UP if abs(unit(np.asarray(axis, float)) @ UP) < .9 else [1., 0, 0])); y = np.cross(unit(np.asarray(axis, float)), x); a = np.linspace(0, 2 * np.pi, seg + 1)[:, None]; return pipe(np.asarray(at) + R * (x * np.cos(a) + y * np.sin(a)), r, around)

def edges(outline, closed=False, sharp=35):                # the pieces of an outline, with a normal to the right of the way at each end, soft where it only bends
    q = np.asarray(outline, float); q = np.vstack([q, q[:1]]) if closed else q; d = np.diff(q, axis=0); d, q0, q1 = d[k := np.linalg.norm(d, axis=1) > 1e-9], q[:-1][k], q[1:][k]; m = unit(np.stack([d[:, 1], -d[:, 0]], 1))
    near = lambda a, b: np.where(((a * b).sum(1) > np.cos(np.radians(sharp)))[:, None], unit(a + b), a); before, after = np.roll(m, 1, 0), np.roll(m, -1, 0)
    if not closed: before[0], after[-1] = m[0], m[-1]
    return list(zip(q0, q1, near(m, before), near(m, after)))
def turned(outline, around=40, sharp=35):
    """Off the potter's wheel: (radius, height) from the middle of the foot, up the outside and back down the hollow to the middle."""
    a = np.arange(around + 1) / around * 2 * np.pi; c = np.stack([np.cos(a), np.zeros_like(a), np.sin(a)], 1); parts = []
    for p, q, m, n in edges(outline, sharp=sharp): parts.append(grid([c * p[0] + UP * p[1], c * q[0] + UP * q[1]], [c * m[0] + UP * m[1], c * n[0] + UP * n[1]]))
    for x in parts: x.p[np.abs(x.p) < 1e-12] = 0
    return join(parts)
def moulding(way, outline, cell=1.0, sharp=35):
    """An outline (out, up) carried along a level way (x, y, z) with mitred corners. Out is to the right of the way, which may come back to its start."""
    way = np.asarray(way, float); d = unit(np.diff(way, axis=0)); out = np.stack([-d[:, 2], np.zeros(len(d)), d[:, 0]], 1); parts = []; meet = lambda a, b: (a + b) / (1 + a @ b); round_ = np.allclose(way[0], way[-1])
    corner = np.array([meet(out[-1], out[0]) if round_ else out[0]] + [meet(a, b) for a, b in zip(out, out[1:])] + [meet(out[-1], out[0]) if round_ else out[-1]])
    for i in range(len(d)):
        t = np.linspace(0, 1, max(1, int(np.ceil(np.linalg.norm(way[i + 1] - way[i]) / cell))) + 1)[:, None]; at, to = way[i] * (1 - t) + way[i + 1] * t, corner[i] * (1 - t) + corner[i + 1] * t
        for p, q, m, n in edges(outline, sharp=sharp): parts.append(grid(np.stack([at + to * p[0] + UP * p[1], at + to * q[0] + UP * q[1]]), np.stack([np.broadcast_to(out[i] * w[0] + UP * w[1], at.shape) for w in (m, n)])))
    return join(parts)
def side(a, b): return a[..., 0] * b[..., 1] - a[..., 1] * b[..., 0]   # flat: is b to the left of a
def ears(q):                                               # a flat outline, either way round, as triangles
    q = np.asarray(q, float); left = list(range(len(q))); left = left if side(q, np.roll(q, -1, 0)).sum() > 0 else left[::-1]; out = []
    while len(left) > 3:
        for k in range(len(left)):
            a, b, c = left[k - 1], left[k], left[(k + 1) % len(left)]; A, B, C = q[a], q[b], q[c]
            if side(B - A, C - B) <= 1e-13: continue
            rest = q[[i for i in left if i not in (a, b, c)]]
            if any(((side(B - A, rest - A) > -1e-12) & (side(C - B, rest - B) > -1e-12) & (side(A - C, rest - C) > -1e-12))): continue
            out.append((a, b, c)); left.pop(k); break
        else: left.pop(min(range(len(left)), key=lambda k: abs(side(q[left[k]] - q[left[k - 1]], q[left[(k + 1) % len(left)]] - q[left[k]]))))   # only points on one line are left
    return np.array(out + [tuple(left)])
def cutout(outline, thick, r=.002, cell=1.0, sharp=35):
    """An outline in x and y, cut from a board `thick` deep in z, about z = 0, its edges broken by r."""
    q = np.asarray(outline, float); q = q if side(q, np.roll(q, -1, 0)).sum() > 0 else q[::-1]; h = thick / 2; r = min(r, h * .45); parts = []
    a, b = unit(q - np.roll(q, 1, 0)), unit(np.roll(q, -1, 0) - q); na, nb = (np.stack([v[:, 1], -v[:, 0]], 1) for v in (a, b)); inner = q - (na + nb) / np.maximum(1 + (na * nb).sum(1), .35)[:, None] * r
    z = np.linspace(-h + r, h - r, max(1, int(np.ceil(thick / cell))) + 1); at = lambda p, z: np.stack([np.full(len(z), p[0]), np.full(len(z), p[1]), z], 1); E = edges(q, True, sharp); I = np.roll(inner, -1, 0)
    for (p0, p1, n0, n1), i0, i1 in zip(E, inner, I):
        n = np.array([[*n0, 0], [*n1, 0]]); parts.append(grid(np.stack([at(p0, z), at(p1, z)]), np.repeat(n[:, None], len(z), 1)))
        for s in (-1, 1): e = [0, 0, s]; parts.append(grid([[(*p0, s * (h - r)), (*i0, s * h)], [(*p1, s * (h - r)), (*i1, s * h)]], [[n[0], e], [n[1], e]], np.ones((2, 2))))
    t = inner[ears(inner)]
    for s in (-1, 1): parts.append(Part(np.concatenate([t, np.full((*t.shape[:2], 1), s * h)], 2), np.tile([0, 0, s], (*t.shape[:2], 1)), np.ones(t.shape[:2])))
    return join(parts)
def skin(far, low, high, step, faces):
    """One closed skin round everything where far(points) is below nought."""
    body = Body(.01); body.far = far; p, n, f = body.skin(low, high, step, faces); part = connected_components(coo_matrix((np.ones(2 * len(f)), (np.r_[f[:, 0], f[:, 1]], np.r_[f[:, 1], f[:, 2]])), (len(p), len(p))), False)[1][f[:, 0]]
    f = f[part == np.bincount(part).argmax()]; return Part(p[f], n[f])                               # but for the bubbles where strips meet

def noise(p, seed=0):                                      # soft chance in space, 0 to 1
    p = np.asarray(p, float); i = np.floor(p).astype(np.int64); f = p - i; f = f * f * (3 - 2 * f); all_ = 0
    for o in product((0, 1), repeat=3):
        q = i + o; k = (q[..., 0] * 374761393 + q[..., 1] * 668265263 + q[..., 2] * 1440662683 + seed * 1442695) & 0xffffffff; k = ((k ^ (k >> 13)) * 1274126177) & 0xffffffff
        all_ = all_ + ((k ^ (k >> 16)) & 0xffff) / 65535 * np.prod(np.where(np.array(o) == 1, f, 1 - f), -1)
    return all_
def soft(a, b, x): t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)
def mix(a, b, t): t = np.asarray(t)[..., None]; return np.asarray(a) * (1 - t) + np.asarray(b) * t
def worn(rgb, grain=.10, size=9., grime=(.16, .13, .10), dirt=.45, edge=None, edges_=.5, foot=0.0, streak=0.0, seed=0):
    """A colour that has been outside: uneven, dirty where little sky reaches, rubbed at the edges, muddy at the foot, streaked by rain."""
    def look(p, n, e, sky):
        c = np.asarray(rgb, float) * (1 + grain * (noise(p * size, seed) + .6 * noise(p * size * 2.7, seed + 1) - .8))[..., None]
        c = mix(c, grime, dirt * (1 - soft(.0, .34, sky)) * (.55 + .45 * noise(p * size * 1.7, seed + 2)))
        if streak: c = mix(c, grime, streak * soft(.55, .85, noise(p * [31, 1.6, 31], seed + 3)) * (np.abs(n[..., 1]) < .5))
        if foot: c = mix(c, grime, .7 * (1 - soft(0, foot, p[..., 1])) * (.4 + .6 * noise(p * 23, seed + 4)))
        if edge is not None: c = mix(c, edge, e * edges_ * soft(.35, .75, noise(p * size * 2.1, seed + 5)))
        return c
    return look

class Thing:
    """One thing under one name. A piece of it for each material: the app draws a piece at once."""
    def __init__(self, name): self.name, self.parts = name, []
    def add(self, material, part, colour, glow=0.0, scale=1.0, about=None, m=None, at=(0, 0, 0), gain=1.0):
        """scale: how much of the picture lies on a metre; about: (x, z) of the axis when the picture goes round it.
        Wood: `scale` is the number of a board in the picture, and `about` the way its grain runs. A wall's stone: `about` is its
        place in the picture, left top right bottom. gain: glaze and enamel take more light than the sky they see."""
        self.parts.append((material, part.moved(at, m) if m is not None or np.any(at) else part, colour, glow, scale, about, gain)); return self
    def sky(self, floor=0.0, among=None):
        """The part of the sky each corner sees; `floor` is the ground it stands on, None for a thing in the air; `among`: what stands around it."""
        tris = [q.p for _, q, *_ in self.parts]
        if floor is not None: L = 40; tris.append(np.array([[(-L, floor, -L), (-L, floor, L), (L, floor, L)], [(-L, floor, -L), (L, floor, L), (L, floor, -L)]], float))
        if among is not None: tris.append(among)
        tris = np.concatenate(tris).astype('<f4'); p, n = (np.concatenate([getattr(q, k) for _, q, *_ in self.parts]).reshape(-1, 3) for k in 'pn'); rows, back = np.unique(np.concatenate([p, n], 1).round(4), axis=0, return_inverse=True)
        with tempfile.TemporaryDirectory() as box:
            subprocess.run(['c++', '-O3', '-std=c++17', '-pthread', f'{HERE}/shade.cpp', '-o', f'{box}/shade'], check=True)
            with open(f'{box}/in', 'wb') as f: f.write(struct.pack('<2I', len(tris), len(rows)) + tris.tobytes() + rows.astype('<f4').tobytes())
            subprocess.run([f'{box}/shade', f'{box}/in', f'{box}/out'], check=True); sky = np.fromfile(f'{box}/out', '<f4')[back.ravel()].reshape(-1, 3).astype(float)
        for _ in range(4):                                 # a corner inside another part is as light as the rest of its triangle
            known = sky >= 0; mean = np.where(known, sky, 0).sum(1) / np.maximum(known.sum(1), 1); sky = np.where(known | (known.sum(1) == 0)[:, None], sky, mean[:, None])
        return np.maximum(sky, 0)
    def pieces(self, sky, open_=.45, light=(.09, .07), place=None):
        """sky: from self.sky. open_: how much of it the houses round the yard leave; light: from the walls, on what stands up and on what lies.
        place: a turn and a place in the world, for what never moves."""
        out, at = {}, 0
        for material, q, colour, glow, scale, about, gain in self.parts:
            k = len(q.p); s = sky[at:at + k]; at += k; rgb = colour(q.p, q.n, q.e, s) if callable(colour) else np.broadcast_to(colour, q.p.shape)
            g = np.cross(q.p[:, 1] - q.p[:, 0], q.p[:, 2] - q.p[:, 0]); axis = np.abs(g).argmax(1); f = np.zeros_like(g); f[np.arange(k), axis] = np.sign(g[np.arange(k), axis]); t = np.where((axis == 1)[:, None], [1., 0, 0], np.cross(UP, f)); b = np.cross(f, t)
            uv = np.stack([(q.p * t[:, None]).sum(-1), -(q.p * b[:, None]).sum(-1)], -1) * scale; T = np.repeat(t[:, None], 3, 1)
            if material == 'wood':                         # one board of the picture on each plank; the shader reads the two the other way round
                grain = unit(np.asarray(about, float)); over = np.cross(f, grain); end = np.linalg.norm(over, axis=1) < .3; over[end] = np.roll(grain, 1); over = unit(over); all_ = q.p.reshape(-1, 3); mid = (all_.min(0) + all_.max(0)) / 2
                row, x0, x1 = BOARDS[int(scale) % len(BOARDS)]; tight = .045 / max(np.ptp(all_ @ o) for o in np.eye(3) if abs(o @ grain) < .5); long = np.ptp(all_ @ grain); run = min(tight, (x1 - x0 - .02) / long); start = x0 + .01 + (x1 - x0 - .02 - run * long) * (scale * .381 % 1)
                uv = np.stack([row + ((q.p - mid) * over[:, None]).sum(-1) * tight, start + (q.p @ grain - (all_ @ grain).min()) * run], -1)
            elif about is not None and len(about) == 4:   # one stone of the picture on each side of a block, at its true size where the picture is large enough
                for way in np.unique(f, axis=0):
                    k_ = (f == way).all(1); v = uv[k_]; low, long = v.reshape(-1, 2).min(0), np.maximum(np.ptp(v.reshape(-1, 2), axis=0), 1e-6); room = np.array([about[2] - about[0], about[3] - about[1]]); use = np.minimum(long / 3, room)
                    uv[k_] = [about[0], about[1]] + (room - use) / 2 + (v - low) / long * use
            elif about is not None:                        # round the axis, but for what lies flat
                side = np.abs(q.n[..., 1]).mean(1) < .8; x, z = q.p[..., 0] - about[0], q.p[..., 2] - about[1]; a = np.arctan2(z, x); a = a[:, :1] + (a - a[:, :1] + np.pi) % (2 * np.pi) - np.pi
                uv[side] = np.stack([-a * np.hypot(x, z).mean(), -q.p[..., 1]], -1)[side] * scale; T[side] = np.cross(UP, q.n)[side]
            if material in ('plain', 'metal'): uv[:] = 0; T = np.cross(np.where(np.abs(q.n[..., 1:2]) > .9, [1., 0, 0], UP), q.n)
            T = unit(T - q.n * (T * q.n).sum(-1, keepdims=True)); lie = np.abs(q.n[..., 1]); P, N = q.p, q.n
            if place is not None: P, N, T = P @ place[0].T + place[1], N @ place[0].T, T @ place[0].T
            row = np.zeros((k, 3), DOT); s8 = lambda v: np.clip(np.round(v * 127), -127, 127)
            row['p'], row['uv'] = P.round(5), uv.round(4); row['n'][..., :3], row['t'][..., :3], row['b'][..., :3] = s8(N), s8(T), s8(np.cross(N, T)); row['n'][..., 3] = 127
            row['c'][..., :3] = np.round(np.sqrt(np.clip(rgb, 0, 1)) * 255); row['c'][..., 3] = np.round(np.clip(s * open_ * gain, 0, 1) * 255); row['e'][..., 0] = (light[0] * (1 - lie) + light[1] * lie).round(3); row['e'][..., 1] = -1 if about is not None and len(about) == 4 else glow   # -1: a stone cut by itself, the shader leaves it its own place in the picture
            out.setdefault(material, []).append(row)
        made = []
        for material, rows in out.items():
            rows = np.concatenate(rows).reshape(-1); one, index = np.unique(rows.view('V44'), return_inverse=True); f = index.reshape(-1, 3); f = f[(f[:, 0] != f[:, 1]) & (f[:, 1] != f[:, 2]) & (f[:, 0] != f[:, 2])]; made.append((f'{material}.{self.name}', one.view(DOT), f))
        return made
BOARDS = [(.0503, 0, .599), (.209, .323, .807), (.2661, .212, .576), (.3223, .029, .516), (.3745, .12, .741), (.478, .485, .837), (.5293, .415, .746), (.6328, .096, .469),
          (.6855, 0, .477), (.7358, .149, .773), (.7866, .5, 1), (.8389, .344, .909), (.8916, .124, .742), (.9429, .443, 1)]   # whole boards in Data/wood.jpg: the middle of a row, and from where to where
DOT = np.dtype([('p', '<f4', 3), ('n', 'i1', 4), ('t', 'i1', 4), ('b', 'i1', 4), ('uv', '<f4', 2), ('c', 'u1', 4), ('e', '<f4', 2)])   # 44 bytes, as World.layout in the app

def pack(pieces, name):
    """pieces: (name, points, faces) -> Data/Places/<name>.things"""
    heads, v, i = [], 0, 0
    for title, p, f in pieces: heads.append(struct.pack('<24s4I6f', title.encode(), v, len(p), i, f.size, *p['p'].min(0), *p['p'].max(0))); v += len(p); i += f.size
    z = zlib.compressobj(9, zlib.DEFLATED, -15); whole = b''.join([b'CAT1', struct.pack('<I', len(pieces)), *heads, *(p.tobytes() for _, p, _ in pieces), *(f.astype('<u4').tobytes() for *_, f in pieces)]); packed = z.compress(whole) + z.flush()
    open(f'{HERE}/../Data/Places/{name}.things', 'wb').write(packed); return len(packed)
