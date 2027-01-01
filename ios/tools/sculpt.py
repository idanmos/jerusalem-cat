# sculpt.py : living bodies from numbers. A body is a handful of rounded bones and muscles that melt into one skin; each point of the skin knows the two bones that carry it.
# Used by gazelles.py. Needs: numpy, scikit-image, fast-simplification
import struct, zlib, os
import numpy as np

def unit(v): return v / np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-9)

class Body:
    """Ellipsoids and cones. `melt` is how far, in metres, they flow into each other."""
    def __init__(self, melt, folds=None): self.melt, self.parts, self.dents, self.folds = melt, [], [], folds # folds: a function that pushes the skin of a cloth in and out
    def ball(self, bone, at, size, tip=0.0, turn=0.0, melt=None):          # tip: about x, turn: about y
        c, s, C, S = np.cos(tip), np.sin(tip), np.cos(turn), np.sin(turn)
        m = np.array([[C, 0, S], [0, 1, 0], [-S, 0, C]]) @ np.array([[1, 0, 0], [0, c, -s], [0, s, c]])
        at, size = np.array(at, float), np.array(size, float)
        def far(p): q = (p - at) @ m; a = np.linalg.norm(q / size, axis=-1); return a * (a - 1) / np.maximum(np.linalg.norm(q / size ** 2, axis=-1), 1e-9)
        self.parts.append((bone, far, melt or self.melt))
    def cone(self, bone, a, b, ra, rb, wide=1.0, melt=None):               # wide: how broad it is from side to side
        a, b = np.array(a, float), np.array(b, float); k = np.array([1 / wide, 1, 1]); ab = b - a; L = ab @ ab
        def far(p): t = np.clip((p - a) @ ab / L, 0, 1); return (np.linalg.norm((p - a - t[..., None] * ab) * k, axis=-1) - (ra + (rb - ra) * t)) * min(1, wide)
        self.parts.append((bone, far, melt or self.melt))
    def far(self, p):                                                       # how far a point is from the skin
        d = np.stack([f(p) for _, f, _ in self.parts]); k = np.array([m for *_, m in self.parts]).reshape(-1, *[1] * (p.ndim - 1))
        low = d.min(0); e = np.exp(-np.minimum((d - low) / k, 60)); all = e.sum(0); low = low - .7 * (e * k).sum(0) / all * np.log(all)
        for f, m in self.dents: q = -f(p); top = np.maximum(low, q); low = top + m * np.log(np.exp(-np.minimum((top - low) / m, 60)) + np.exp(-np.minimum((top - q) / m, 60)))
        return low if self.folds is None else low - self.folds(p)
    def dent(self, at, size, tip=0.0, turn=0.0, melt=.004): self.ball(0, at, size, tip, turn); self.dents.append((self.parts.pop()[1], melt))
    def slope(self, p, h=8e-4): return unit(np.stack([self.far(p + e) - self.far(p - e) for e in np.eye(3) * h], -1))
    def bones(self, p, soft):                                              # the two bones that carry a point, and the weight of the second
        n = max(1, max(b for b, *_ in self.parts)) + 1; w = np.zeros((len(p), n)); d = np.stack([f(p) for _, f, _ in self.parts], -1); d -= d.min(-1, keepdims=True)
        for i, (b, *_ ) in enumerate(self.parts): w[:, b] = np.maximum(w[:, b], np.exp(-d[:, i] / soft))
        o = np.argsort(-w, 1); i = np.arange(len(p)); a, b = o[:, 0], o[:, 1]; k = w[i, b] / (w[i, a] + w[i, b]); return a, np.where(k > .01, b, a), np.where(k > .01, k, 0)
    def skin(self, low, high, step, faces):
        from skimage.measure import marching_cubes
        import fast_simplification
        """points, normals and faces of one closed skin"""
        n = [int((h - l) / step) // 4 * 4 + 4 for l, h in zip(low, high)]; q = np.stack(np.meshgrid(*[np.arange(k // 4) for k in n], indexing='ij'), -1).reshape(-1, 3)   # blocks of 4 x 4 x 4: only those near the skin are looked at closely
        mid = self.far(np.array(low) + (q * 4 + 1.5) * step); d = np.repeat(np.repeat(np.repeat(np.sign(mid).reshape([k // 4 for k in n]), 4, 0), 4, 1), 4, 2).astype(np.float32); q = q[np.abs(mid) < step * 5]
        o = np.stack(np.meshgrid(*[np.arange(4)] * 3, indexing='ij'), -1).reshape(-1, 3)
        for part in np.array_split(q, len(q) // 4000 + 1): at = (part[:, None] * 4 + o).reshape(-1, 3); d[at[:, 0], at[:, 1], at[:, 2]] = self.far(np.array(low) + at * step)
        p, f, *_ = marching_cubes(d, 0); p = np.array(low) + p * step
        p, f = fast_simplification.simplify(p.astype(np.float32), f[:, ::1].astype(np.int32), target_count=faces, agg=3); p = p.astype(float)
        for _ in range(3): n = self.slope(p); p -= n * self.far(p)[:, None]
        n = self.slope(p); q = p[f]; out = (np.cross(q[:, 1] - q[:, 0], q[:, 2] - q[:, 0]) * n[f].sum(1)).sum(1) < 0; f[out] = f[out][:, ::-1]
        return p, n, f
    def shade(self, p, n, reach=.09):                                      # how open the sky is over a point: 0 in a deep fold
        return np.clip(1 - sum((s * reach - self.far(p + n * s * reach)) / (s * reach) * w for s, w in ((.25, .35), (.6, .35), (1, .3))) * .8, .25, 1)

def tube(line, radius, around=10, ring=None, wide=None):
    """A closed tube along a line; `ring` is a factor for each point of the line"""
    line = np.array(line, float); n = len(line); r = np.array([radius(i / (n - 1)) for i in range(n)]) * (1 if ring is None else ring); d = unit(np.gradient(line, axis=0)); u = unit(np.cross(d, [.13, .02, 1.0])); v = np.cross(d, u)
    a = np.arange(around) / around * 2 * np.pi; off = u[:, None] * np.cos(a)[None, :, None] * (1 if wide is None else np.array(wide)[:, None, None]) + v[:, None] * np.sin(a)[None, :, None]
    p = (line[:, None] + off * r[:, None, None]).reshape(-1, 3); m = unit(off).reshape(-1, 3); f = []
    for i in range(n - 1):
        for j in range(around): A, B = i * around + j, i * around + (j + 1) % around; f += [(A, B, A + around), (B, B + around, A + around)]
    p = np.vstack([p, line[-1:]]); m = np.vstack([m, d[-1:]]); f += [((n - 1) * around + j, (n - 1) * around + (j + 1) % around, n * around) for j in range(around)]
    return outward(p, m, np.array(f))
def globe(at, size, w=16, h=10):
    p, f = [], []
    for j in range(h + 1):
        for i in range(w): a, b = i / w * 2 * np.pi, j / h * np.pi; p.append((np.sin(b) * np.cos(a), np.cos(b), np.sin(b) * np.sin(a)))
    for j in range(h):
        for i in range(w): A, B = j * w + i, j * w + (i + 1) % w; f += [(A, B, A + w), (B, B + w, A + w)]
    p = np.array(p); return outward(p * size + at, unit(p / np.array(size)), np.array(f))
def outward(p, n, f):
    q = p[f]; g = np.cross(q[:, 1] - q[:, 0], q[:, 2] - q[:, 0]); keep = np.linalg.norm(g, axis=1) > 1e-12; f, g = f[keep], g[keep]; back = (g * n[f].sum(1)).sum(1) < 0; f = f.copy(); f[back] = f[back][:, ::-1]; return p, n, f

def write(pieces, name, bumps=True):
    """pieces: (name, p, n, uv0, uv1, color as bytes, faces) -> Data/Places/<name>.things, 44 bytes a point as in bake.cpp. No bumps: a shader that never reads the tangents, which then point one way and pack to nothing"""
    heads, points, index, v0, i0 = [], [], [], 0, 0
    dot = np.dtype([('p', '<f4', 3), ('n', 'i1', 4), ('t', 'i1', 4), ('b', 'i1', 4), ('uv', '<f4', 2), ('c', 'u1', 4), ('e', '<f4', 2)])
    for title, p, n, uv, e, c, f in pieces:
        b = np.zeros(len(p), dot); t = unit(np.cross(np.where(np.abs(n[:, 1:2]) > .9, [[1, 0, 0]], [[0, 1, 0]]), n)); s8 = lambda v: np.clip(np.round(v * 127), -127, 127); side = np.cross(n, t)
        if not bumps: t, side = np.where(np.abs(n[:, :1]) > .9, [[0, 0, 1]], [[1, 0, 0]]), np.array([[0, 1, 0]])
        b['p'], b['uv'], b['e'], b['c'] = p, uv, e, c; b['n'][:, :3], b['t'][:, :3], b['b'][:, :3] = s8(n), s8(t), s8(side); b['n'][:, 3] = 127
        heads.append(struct.pack('<24s4I6f', title.encode(), v0, len(p), i0, f.size, *p.min(0), *p.max(0))); points.append(b.tobytes()); index.append(f.astype('<u4').tobytes()); v0 += len(p); i0 += f.size
    z = zlib.compressobj(9, zlib.DEFLATED, -15); whole = b'CAT1' + struct.pack('<I', len(pieces)) + b''.join(heads + points + index); packed = z.compress(whole) + z.flush()
    open(os.path.join(os.path.dirname(os.path.abspath(__file__)), '../Data/Places', name + '.things'), 'wb').write(packed); return len(packed)
