# loose.py : round things that roll -> Data/Places/loose.things
# An orange: 7.4 cm, pores, a green star where the stalk was. A football: 22 cm, the classic 12 black and 20 white patches (a truncated icosahedron) with their seams.
import numpy as np
from sculpt import write, unit
def sphere(n):                                          # a cube blown up to a ball: even points, no poles
    p, f = [], []
    for axis in range(3):
        for s in (1, -1):
            a = np.tan(np.linspace(-np.pi / 4, np.pi / 4, n + 1)); u, v = np.meshgrid(a, a); q = np.zeros((n + 1, n + 1, 3)); q[..., axis] = s; q[..., (axis + 1) % 3] = u * s; q[..., (axis + 2) % 3] = v
            k = sum(len(x) for x in p); p.append(q.reshape(-1, 3)); i = np.arange(n)[:, None] * (n + 1) + np.arange(n) + k; i = i.ravel()
            f += [np.stack([i, i + 1, i + n + 2], 1), np.stack([i, i + n + 2, i + n + 1], 1)]
    return unit(np.concatenate(p)), np.concatenate(f)
def piece(name, d, f, rgb, r):
    g = np.cross(r[f[:, 1], None] * d[f[:, 1]] - r[f[:, 0], None] * d[f[:, 0]], r[f[:, 2], None] * d[f[:, 2]] - r[f[:, 0], None] * d[f[:, 0]]) ; n = np.zeros_like(d)
    for k in range(3): np.add.at(n, f[:, k], g)
    c = np.concatenate([np.sqrt(np.clip(rgb, 0, 1)) * 255, np.full((len(d), 1), 230)], 1).round()
    return (name, d * r[:, None], unit(n), np.zeros((len(d), 2)), np.tile([.12, 0], (len(d), 1)), c, f)
rng = np.random.default_rng(3)
d, f = sphere(14); pores = np.sin(d @ rng.normal(0, 38, (3, 5))).mean(1); top = np.arccos(np.clip(d[:, 1], -1, 1)); a = np.arctan2(d[:, 2], d[:, 0])
star = np.clip((.17 + .05 * np.cos(5 * a) - top) / .05, 0, 1)[:, None]
orange = piece('plain.orange', d, f, np.array([.83, .29, .02]) * (1 + .07 * pores[:, None]) * (1 - star) + np.array([.12, .2, .04]) * star, .037 * (1 + .006 * pores - .05 * np.exp(-(top / .16) ** 2)))
g = (1 + 5 ** .5) / 2; ico = unit(np.array([(0, s, t * g) for s in (1, -1) for t in (1, -1)] + [(s, t * g, 0) for s in (1, -1) for t in (1, -1)] + [(t * g, 0, s) for s in (1, -1) for t in (1, -1)], float))
faces = unit(np.array([ico[i] + ico[j] + ico[k] for i in range(12) for j in range(i) for k in range(j) if min(ico[i] @ ico[j], ico[j] @ ico[k], ico[i] @ ico[k]) > .4]))
d, f = sphere(32); H = np.concatenate([d @ ico.T / .9393, d @ faces.T / .9151], 1)           # how near each patch's plane is: the highest one is the patch
two = np.sort(H, 1)[:, -2:]; black = (H.argmax(1) < 12)[:, None]; seam = np.clip(1 - (two[:, 1] - two[:, 0]) / .022, 0, 1)
ball = piece('plain.football', d, f, np.where(black, [.03, .03, .035], [.78, .77, .74]) * (1 - .55 * seam[:, None]), .11 * (1 - .012 * seam))
print(write([orange, ball], 'loose'), 'bytes', len(orange[1]), len(ball[1]), 'points')
