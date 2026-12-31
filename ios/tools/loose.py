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
# What tips and what hangs, at the sizes Play/Loose.swift gives them. A thing stands on its own
# zero, base in the middle; a hanging thing is centred on where it swings from its cord.
def solid(name, parts):  # parts: (points, faces, colour, glow) -> one piece, normals from the faces
    P, F, C, G = [], [], [], []
    for pts, faces, rgb, glow in parts:
        pts = np.asarray(pts, float); k = sum(len(x) for x in P)
        P.append(pts); F.append(np.asarray(faces) + k)
        C.append(np.tile(np.asarray(rgb, float), (len(pts), 1))); G.append(np.full(len(pts), glow))
    p, f, rgb = np.concatenate(P), np.concatenate(F), np.concatenate(C)
    g = np.cross(p[f[:, 1]] - p[f[:, 0]], p[f[:, 2]] - p[f[:, 0]]); n = np.zeros_like(p)
    for k in range(3): np.add.at(n, f[:, k], g)
    c = np.concatenate([np.sqrt(np.clip(rgb, 0, 1)) * 255, np.full((len(p), 1), 230)], 1).round()
    uv1 = np.stack([np.full(len(p), .12), np.concatenate(G)], 1)
    return (name, p, unit(n), np.zeros((len(p), 2)), uv1, c, f)
def lathe(profile, seg=22):  # (radius, height) from the foot up, open where the radius is not nought
    p, f = [], []
    for r, y in profile:
        for i in range(seg):
            a = i / seg * 2 * np.pi; p.append((r * np.cos(a), y, r * np.sin(a)))
    for j in range(len(profile) - 1):
        for i in range(seg):
            a, b = j * seg + i, j * seg + (i + 1) % seg; f += [(a, b, a + seg), (b, b + seg, a + seg)]
    return p, f
def box(at, size):
    x, y, z = np.asarray(at, float); a, b, c = np.asarray(size, float) / 2
    p = [(x + dx, y + dy, z + dz) for dy in (-b, b) for dz in (-c, c) for dx in (-a, a)]
    f = [(0, 1, 3), (0, 3, 2), (4, 6, 7), (4, 7, 5), (0, 4, 5), (0, 5, 1), (2, 3, 7), (2, 7, 6), (0, 2, 6), (0, 6, 4), (1, 5, 7), (1, 7, 3)]
    return p, f
def tube(line, r, seg=7):
    line = np.asarray(line, float); p, f = [], []
    for k, q in enumerate(line):
        d = unit((line[min(k + 1, len(line) - 1)] - line[max(k - 1, 0)])[None])[0]
        u = unit(np.cross(d, [.13, .02, 1.])[None])[0]; v = np.cross(d, u)
        for i in range(seg):
            a = i / seg * 2 * np.pi; p.append(q + (u * np.cos(a) + v * np.sin(a)) * r)
    for j in range(len(line) - 1):
        for i in range(seg):
            a, b = j * seg + i, j * seg + (i + 1) % seg; f += [(a, b, a + seg), (b, b + seg, a + seg)]
    return p, f
def shifted(part, by):
    p, f = part; return [(np.asarray(p) + by).tolist(), f]
clay, clay_dark, wood, wood_dark = [.55, .28, .16], [.42, .2, .12], [.52, .38, .22], [.4, .28, .16]
pot_body = lathe([(.001, 0), (.1, 0), (.13, .03), (.15, .2), (.16, .25), (.17, .27), (.17, .3), (.15, .3), (.14, .26)])
soil = lathe([(.001, .26), (.14, .26)])
leaves = [shifted((lambda d, f: (d * s + at, f))(*sphere(5)), [0, 0, 0]) for at, s in
          [((0, .36, 0), [.13, .09, .13]), ((.09, .32, .04), [.09, .07, .09]), ((-.09, .33, -.03), [.1, .07, .1]), ((.02, .42, -.05), [.08, .08, .08])]]
pot = solid('plain.pot', [(pot_body[0], pot_body[1], clay, 0), (soil[0], soil[1], [.16, .11, .07], 0)] +
            [(p, f, [.16, .3, .1], 0) for p, f in leaves])
jug_body = lathe([(.001, 0), (.085, 0), (.11, .08), (.115, .2), (.09, .32), (.055, .38), (.06, .44), (.075, .46), (.06, .46), (.045, .4)])
handle = tube([(.06, .42, 0), (.14, .4, 0), (.16, .3, 0), (.13, .2, 0), (.105, .16, 0)], .016)
jug = solid('plain.jug', [(jug_body[0], jug_body[1], clay_dark, 0), (handle[0], handle[1], clay_dark, 0)])
bucket_body = lathe([(.001, 0), (.11, 0), (.13, .04), (.15, .26), (.155, .3), (.14, .3), (.13, .24)])
bail = tube([(-.15, .28, 0), (-.12, .42, 0), (0, .47, 0), (.12, .42, 0), (.15, .28, 0)], .008)
bucket = solid('plain.bucket', [(bucket_body[0], bucket_body[1], [.2, .35, .5], 0), (bail[0], bail[1], [.45, .45, .47], 0)])
crate_parts = []
for sx in (-1, 1):
    for sz in (-1, 1): crate_parts.append((*box((sx * .19, .16, sz * .14), (.04, .32, .04)), wood_dark, 0))
for y in (.05, .16, .27):
    for sz in (-1, 1): crate_parts.append((*box((0, y, sz * .15), (.42, .07, .025)), wood, 0))
    for sx in (-1, 1): crate_parts.append((*box((sx * .2, y, 0), (.025, .07, .32)), wood, 0))
crate_parts.append((*box((0, .015, 0), (.42, .03, .32)), wood_dark, 0))
for at in [(-.11, .3, -.06), (.02, .31, .05), (.13, .3, -.05), (-.03, .3, -.1), (.1, .31, .08)]:
    d, f = sphere(8); crate_parts.append((d * .055 + np.asarray(at), f, [.83, .4, .05], 0))
crate = solid('plain.crate', crate_parts)
cord = tube([(0, .18, 0), (0, .52, 0)], .006)
hanging_jug = solid('plain.hanging-jug', [(np.asarray(jug_body[0]) + [0, -.23, 0], jug_body[1], clay_dark, 0),
                                          (np.asarray(handle[0]) + [0, -.23, 0], handle[1], clay_dark, 0), (*cord, [.3, .25, .2], 0)])
lamp_parts = [(*lathe([(.001, .16), (.09, .1), (.1, .07)]), [.25, .25, .27], 0),
              (*lathe([(.07, .07), (.075, -.06), (.05, -.1), (.001, -.1)]), [.95, .62, .25], .55),
              (*tube([(0, .16, 0), (0, .52, 0)], .006), [.25, .25, .27], 0)]
lamp = solid('plain.hanging-lamp', lamp_parts)
sign_parts = [(*box((0, 0, 0), (.6, .36, .035)), wood, 0), (*box((0, .1, .02), (.52, .07, .01)), [.75, .68, .5], 0),
              (*box((0, -.05, .02), (.4, .05, .01)), [.3, .42, .55], 0),
              (*tube([(-.24, .18, 0), (-.24, .52, 0)], .007), [.3, .3, .32], 0),
              (*tube([(.24, .18, 0), (.24, .52, 0)], .007), [.3, .3, .32], 0)]
sign = solid('plain.hanging-sign', sign_parts)
things = [orange, ball, pot, jug, bucket, crate, hanging_jug, lamp, sign]
print(write(things, 'loose'), 'bytes', [(t[0], len(t[1])) for t in things])
