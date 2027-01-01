"""Shapes for what hangs on a wall, as triangles in (u, y, d): along the wall to the right, up, and out of it. They look out of the wall. For dress.py and balconies.py."""
import math
import numpy as np

def quads(*q): return np.array(q, float).reshape(-1, 4, 3)[:, [0, 1, 2, 0, 2, 3]].reshape(-1, 3, 3)
def fan(p): return np.array([(p[0], p[i], p[i + 1]) for i in range(1, len(p) - 1)], float)
def flat(p, d): return fan([(u, y, d) for u, y in p])
def rim(p, d0, q, d1, skip=()): m = len(p); return quads(*[((*p[i], d0), (*p[(i + 1) % m], d0), (*q[(i + 1) % m], d1), (*q[i], d1)) for i in range(m) if i not in skip])
def inset(p, e):                                  # an outline, its corners drawn in by e
    p = np.asarray(p, float); a, b = p - np.roll(p, 1, 0), np.roll(p, -1, 0) - p; a, b = a / np.hypot(*a.T)[:, None], b / np.hypot(*b.T)[:, None]
    n = np.stack([-a[:, 1] - b[:, 1], a[:, 0] + b[:, 0]], 1); return p + n * (e / (1 + (a * b).sum(1)))[:, None]
def box(u0, u1, y0, y1, d0, d1, faces='flrtb'):
    a = {'f': ((u0, y0, d1), (u1, y0, d1), (u1, y1, d1), (u0, y1, d1)), 'l': ((u0, y0, d0), (u0, y0, d1), (u0, y1, d1), (u0, y1, d0)), 'r': ((u1, y0, d1), (u1, y0, d0), (u1, y1, d0), (u1, y1, d1)),
         't': ((u0, y1, d1), (u1, y1, d1), (u1, y1, d0), (u0, y1, d0)), 'b': ((u0, y0, d0), (u1, y0, d0), (u1, y0, d1), (u0, y0, d1)), 'k': ((u1, y0, d0), (u0, y0, d0), (u0, y1, d0), (u1, y1, d0))}
    return quads(*[a[f] for f in faces])
def tube(path, r, facets=4, wrap=(-.6, math.pi + .6)):   # the side of a pipe or a cable that one sees, from below (0) over the front to the top (pi), and its round normals
    unit = lambda v: v / np.linalg.norm(v, axis=1)[:, None]; p = np.asarray(path, float); way = unit(np.diff(p, axis=0)); t = unit(np.concatenate([way[:1], way[:-1] + way[1:], way[-1:]]))
    side = unit(np.cross(t, [0, 0, 1.])); face = np.cross(side, t); a = np.linspace(*wrap, facets + 1); side *= 1 / np.maximum((t * np.concatenate([way, way[-1:]])).sum(1), .6)[:, None]   # as wide at a bend as before it
    n = np.cos(a)[None, :, None] * side[:, None] + np.sin(a)[None, :, None] * face[:, None]; q = p[:, None] + n * r
    pick = [((j, i + 1), (j, i), (j + 1, i), (j + 1, i + 1)) for j in range(len(p) - 1) for i in range(facets)]; pick = [(c[a], c[b], c[d]) for c in pick for a, b, d in ((0, 1, 2), (0, 2, 3))]
    return np.array([[q[s] for s in c] for c in pick]), np.array([[n[s] for s in c] for c in pick])
