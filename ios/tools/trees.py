# trees.py : the trees of Jerusalem -> Data/leaves.png, and a file of shapes for export.js, which plants them where the web game has its trees
#   python3 ios/tools/trees.py /tmp/trees.json        (export.js runs it by itself)
# Olive, cypress, carob and pine. A tree grows as a real one does: its twigs reach for free places in the crown, and every branch is as thick as what it carries.
# The leaves are drawn here, twig by twig, at their real size: 5 cm for an olive leaf, 9 cm for a needle.
import json, os, sys
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
from sculpt import Body, unit

CELL, SS = 512, 3                                                         # one twig on the sheet, and how much finer it is drawn first
def col(c, k=1.0): return tuple(int(max(0, min(255, v * k))) for v in c) + (255,)
class Twig:
    """A twig seen from above on a square of `size` metres; it grows from the middle of the lower side"""
    def __init__(self, size, seed): self.r = np.random.default_rng(seed); self.size = size; self.k = CELL * SS / size; self.im = Image.new('RGBA', (CELL * SS,) * 2); self.d = ImageDraw.Draw(self.im); self.later = []
    def at(self, p): return (CELL * SS / 2 + p[0] * self.k, CELL * SS - p[1] * self.k)
    def line(self, pts, w0, w1, c):
        for i in range(len(pts) - 1): w = (w0 + (w1 - w0) * i / max(1, len(pts) - 2)) * self.k; self.d.line([self.at(pts[i]), self.at(pts[i + 1])], fill=c, width=max(1, int(w))); x, y = self.at(pts[i + 1]); self.d.ellipse((x - w / 2, y - w / 2, x + w / 2, y + w / 2), fill=c)
    def leaf(self, p, a, L, W, c, belly=.45, order=0.0): self.later.append((order + self.r.random() * .6, p, a, L, W, c, belly))
    def leaves(self):                                                      # the ones behind first, and darker
        self.later.sort(key=lambda q: q[0]); n = len(self.later)
        for i, (_, p, a, L, W, c, belly) in enumerate(self.later):
            d = np.array([np.sin(a), np.cos(a)]); s = np.array([d[1], -d[0]]); t = np.linspace(0, 1, 9); w = np.sin(np.pi * t ** (np.log(.5) / np.log(belly))) ** .8 * W / 2; bend = (self.r.random() - .5) * .22 * L; mid = [np.array(p) + d * L * u + s * bend * u * u for u in t]
            k = (.60 + .46 * i / n) * (.88 + .24 * self.r.random()); lit = 1.10 if s @ [.5, .85] > 0 else .84
            for side, shade in ((1, lit), (-1, 1.94 - lit)): self.d.polygon([self.at(m) for m in mid] + [self.at(m + s * side * v) for m, v in zip(mid[::-1], w[::-1])], fill=col(c, k * shade))
            if W * self.k > 14: self.line(mid, .0006, .0003, col(c, k * 1.3))
    def done(self):
        a = np.array(self.im.resize((CELL, CELL), Image.LANCZOS)).astype(float); m = a[..., 3:] / 255; mean = (a[..., :3] * m).sum((0, 1)) / m.sum(); soft = np.array(self.im.resize((CELL, CELL), Image.BOX).filter(ImageFilter.GaussianBlur(6))).astype(float)
        b = np.where(soft[..., 3:] > 8, soft[..., :3], mean); a[..., :3] = np.where(m > .3, a[..., :3], b); a[..., 3] = np.clip(a[..., 3] * 1.25, 0, 255); return Image.fromarray(a.clip(0, 255).astype(np.uint8), 'RGBA')
    def shoot(self, p, a, L, n=9, curl=.5):                                # a bent stem as a list of points and its direction at each
        out, dirs = [np.array(p, float)], []; turn = (self.r.random() - .5) * curl / n
        for _ in range(n): a += turn + (self.r.random() - .5) * .10; dirs.append(a); out.append(out[-1] + [np.sin(a) * L / n, np.cos(a) * L / n])
        return out, dirs + [a]
def olive(seed):
    t = Twig(.50, seed); r = t.r; stem, dirs = t.shoot((0, 0), 0, .40, 11); shoots = [(stem, dirs, 1.0)]
    for i in range(1, 10): shoots.append((*t.shoot(stem[i], dirs[i] + (1 if i % 2 else -1) * (.55 + .4 * r.random()), .21 * (1 - i / 16) + .03, 7), .8))
    for pts, ds, k in shoots:
        t.line(pts, .0040 * k, .0014, col((112, 104, 88)))
        for i in range(1, len(pts)):
            for s in (1, -1):
                for _ in range(2): under = r.random() < .30; t.leaf(pts[i] - (pts[i] - pts[i - 1]) * r.random(), ds[i] + s * (.45 + .55 * r.random()), .044 + .020 * r.random(), .0105 + .003 * r.random(), (158, 166, 146) if under else (92, 106, 70), .48, 0 if under else .3)
        t.leaf(pts[-1], ds[-1], .05, .011, (104, 118, 80), .48, .5)
    t.leaves(); return t.done()
def carob(seed):                                                           # each leaf is a row of three to five pairs of round, leathery ones
    t = Twig(.56, seed); r = t.r; stem, dirs = t.shoot((0, 0), 0, .36, 10, .4); t.line(stem, .0070, .0030, col((104, 84, 66)))
    for i in range(1, 11):
        for s in (1, -1):
            rib, ds = t.shoot(stem[i], dirs[i] + s * (.6 + .7 * r.random()) * (1 if i < 9 else .5), .13 + .06 * r.random(), 5); t.line(rib, .0020, .0012, col((120, 92, 58))); young = r.random() < .14; c = (122, 138, 74) if young else (62, 86, 44); o = r.random()
            for j in range(1, 6):
                for q in (1, -1): t.leaf(rib[j], ds[j] + q * (1.0 if j < 5 else .45), .034 + .012 * r.random(), .026 + .006 * r.random(), c, .52, o)
    t.leaves(); return t.done()
def pine(seed):                                                            # needles in pairs, thick at the ends of the shoots
    t = Twig(.52, seed); r = t.r; stem, dirs = t.shoot((0, 0), 0, .38, 10, .5); shoots = [(stem, dirs, .5)]
    for i in range(2, 10): shoots.append((*t.shoot(stem[i], dirs[i] + (1 if i % 2 else -1) * (.6 + .4 * r.random()), .16 * (1 - i / 18), 6), .15))
    for pts, ds, bare in shoots:
        t.line(pts, .0055, .0025, col((118, 92, 66)))
        for i in range(1, len(pts)):
            if i / len(pts) < bare: continue
            for _ in range(26): a = ds[i] + (r.random() - .5) * 2.1; t.leaf(pts[i] - (pts[i] - pts[i - 1]) * r.random(), a, .062 + .034 * r.random(), .0026, (92, 116, 62) if r.random() < .75 else (128, 142, 82), .4, i / 12)
    t.leaves(); return t.done()
def cypress(seed):                                                         # fine green fronds that all rise
    t = Twig(.44, seed); r = t.r
    def frond(p, a, L, w, deep):
        pts, ds = t.shoot(p, a, L, 7, .5); c = (66, 88, 52) if r.random() < .7 else (88, 108, 64); t.line(pts, w, w * .6, col(c, .62 + .16 * deep + .3 * r.random()))
        if deep < 3:
            for i in range(1, 8): frond(pts[i], ds[i] + (1 if i % 2 else -1) * (.45 + .3 * r.random()), L * (.52 - .02 * i), w * .82, deep + 1)
    for x, a, L in ((0, -.34, .21), (0, .34, .21), (-.01, -.16, .26), (.01, .17, .26), (0, 0, .30)): frond((x, 0), a, L, .0052, 0)
    return t.done()

KINDS = {'olive': (0, .50), 'cypress': (2, .44), 'carob': (4, .56), 'pine': (6, .52)}   # which cell of the sheet, two for each, and the size of its twig

class Tree:
    def __init__(self, seed): self.r = np.random.default_rng(seed); self.wood, self.cards = [], []      # wood: points, normals, faces
    def tube(self, line, rad, around):
        line, n = np.array(line), len(line); d = unit(np.gradient(line, axis=0)); u = unit(np.cross(d, [.31, .05, 1.0])); v = np.cross(d, u); a = np.arange(around) / around * 2 * np.pi; m = u[:, None] * np.cos(a)[None, :, None] + v[:, None] * np.sin(a)[None, :, None]; p = line[:, None] + m * np.array(rad)[:, None, None]
        i, j = np.meshgrid(np.arange(n - 1), np.arange(around), indexing='ij'); k = (j + 1) % around; self.wood.append((p.reshape(-1, 3), m.reshape(-1, 3), np.stack([i * around + j, i * around + k, (i + 1) * around + k, (i + 1) * around + j], -1).reshape(-1, 4)))
    def card(self, kind, p, way, face, size, light):                       # a twig: it starts at p, grows along `way`, and looks to `face`
        cell, _ = KINDS[kind]; cell += int(self.r.random() * 2); way = unit(np.array(way)[None])[0]; side = np.cross(way, face); side = side / max(1e-6, np.linalg.norm(side)); flip = 1 if self.r.random() < .5 else -1; u0, v0 = cell % 4 / 4, 1 - (cell // 4 + 1) / 4; e = .004
        q = [(p + side * x * size / 2 + way * y * size, (u0 + (x * flip / 2 + .5) * (.25 - 2 * e) + e, v0 + y * (.25 - 2 * e) + e)) for x, y in ((-1, 0), (1, 0), (1, 1), (-1, 1))]; self.cards.append((q, light, face))
    def grow(self, base, crown, near, step, reach, pull=(0, .12, 0)):
        """From the points of `base` ([place, parent]) towards the free places in `crown`; gives places, parents and thickness"""
        P, parent = [np.array(p, float) for p, _ in base], [q for _, q in base]; free = np.array(crown)
        for _ in range(140):
            if not len(free): break
            A = np.array(P); D = np.linalg.norm(free[:, None] - A[None], axis=2); i = D.argmin(1); d = D.min(1); ok = d < reach
            if not ok.any(): break
            new = 0
            for k in np.unique(i[ok]):
                w = unit(free[ok & (i == k)] - A[k]).sum(0) + np.array(pull); w = w / max(1e-6, np.linalg.norm(w)) + self.r.normal(0, .16, 3); q = A[k] + w / np.linalg.norm(w) * step
                if min(np.linalg.norm(A - q, axis=1)) > step * .4: P.append(q); parent.append(k); new += 1
            free = free[np.linalg.norm(free[:, None] - np.array(P)[None], axis=2).min(1) > near]
            if not new: break
        n = len(P); load = np.zeros(n); kids = [[] for _ in range(n)]
        for k in range(n - 1, 0, -1): load[k] = max(load[k], 1); load[parent[k]] += load[k]; kids[parent[k]].append(k)
        return np.array(P), parent, kids, load
    def branches(self, P, parent, kids, load, thick, power, around, least):                      # one tube for each run of points, on through the strongest child
        R = thick * (load / load.max()) ** power
        for k in range(len(P)):
            top = parent[k] is None or max(kids[parent[k]], key=lambda c: load[c]) != k
            if not top: continue
            run = [k] if parent[k] is None else [parent[k], k]
            while kids[run[-1]]: run.append(max(kids[run[-1]], key=lambda c: load[c]))
            rad = R[run]; rad[0] = min(rad[0], R[run[1]] * 1.15) if len(run) > 1 else rad[0]; keep = [i for i in range(len(run)) if rad[i] > least]
            if around > 6 and len(keep) > 2 and rad[keep].max() < thick * .45: keep = keep[:-1:2] + keep[-1:]                # a thin branch needs fewer bends
            if len(keep) > 1: self.tube(P[np.array(run)[keep]], rad[keep], max(3, min(around, int(3 + rad[keep].max() * (42 if around > 6 else 14)))))
        return R
    def out(self):
        w, c = [], []
        for p, n, f in self.wood: base = len(w); w += np.round(np.concatenate([p, n], 1), 3).tolist(); c += (f + base).tolist()
        return {'wood': w, 'faces': c, 'cards': [[[round(float(v), 3) for v in (*p, light, u + 8, t)] for p, (u, t) in q] + [[round(float(v), 3) for v in n]] for q, light, n in self.cards]}

def blob(r, n, at, size, hollow=.45):                                     # places in the outer part of a round crown
    d = unit(r.normal(size=(n, 3))); return np.array(at) + d * (hollow + (1 - hollow) * r.random((n, 1)) ** .5) * np.array(size)
def leaf_out(t, kind, P, parent, kids, load, mid, wide, count, size, limit, up=.35):              # twigs on the thin branches: outwards, up, and looking at the sky
    r = t.r; thin = np.where(load <= limit)[0]; thin = thin[thin > 0]
    for i in range(count):
        k = thin[int(r.random() * len(thin))]; p = P[k] + (P[parent[k]] - P[k]) * r.random(); out = (p - mid) / wide; deep = min(1, np.linalg.norm(out)); out = unit(out[None])[0]; way = unit((P[k] - P[parent[k]])[None])[0] * .8 + out * .55 + [0, up, 0] + r.normal(0, .42, 3)
        face = unit((out * .7 + [0, .75, 0] + r.normal(0, .5, 3))[None])[0]; way = way - face * (way @ face) * .8; n = unit((out + [0, .35, 0])[None])[0]
        t.card(kind, p, way, face, size * (.8 + .4 * r.random()), .30 + .72 * deep ** 1.5); t.cards[-1] = (*t.cards[-1][:2], n)

def make(kind, seed, h, full):
    t = Tree(seed * 131 + len(kind) * 7 + 5); r = t.r
    if kind == 'olive':                                                    # an old one: a short, hollow, twisted trunk that parts low, and a round open crown
        R = h * .062; lean = r.normal(0, .05, 2) * h; fork = np.array([lean[0], h * .24, lean[1]])
        if full:
            b = Body(h * .012, lambda p: .010 * h / 5 * np.sin(np.arctan2(p[..., 2], p[..., 0]) * 7 + p[..., 1] * 5) + .012 * h / 5 * np.sin(p[..., 1] * 9 + p[..., 0] * 11) * np.cos(p[..., 2] * 13))
            for i in range(5): a = i * 1.257 + r.random() * .5; q = np.array([np.cos(a), 0, np.sin(a)]); a2 = a + .75; q2 = np.array([np.cos(a2), 0, np.sin(a2)]); b.cone(0, q * R * 1.25 - [0, .1, 0], q2 * R * .62 + fork * .55, R * .62, R * .50); b.cone(0, q2 * R * .62 + fork * .55, q2 * R * .75 + fork * 1.02, R * .50, R * .36)
            b.dent((R * .9, h * .075, R * .3), (R * .55, h * .05, R * .5), melt=.03); p, n, f = b.skin((-R * 2.6 + min(0, lean[0]), -.06, -R * 2.6 + min(0, lean[1])), (R * 2.6 + max(0, lean[0]), h * .30, R * 2.6 + max(0, lean[1])), R * .16, 700); t.wood.append((p, n, np.concatenate([f, -np.ones((len(f), 1), int)], 1)))
        else: t.tube([[0, -.1, 0], fork * .5, fork], [R * 1.5, R * 1.1, R], 6)
        crown = np.concatenate([blob(r, 90, (np.cos(a) * h * .20 + lean[0], h * y, np.sin(a) * h * .20 + lean[1]), np.array([.24, .20, .24]) * h) for a, y in ((r.random(), .62), (2.0 + r.random() * .5, .70), (4.2 + r.random() * .6, .60), (3.1, .80))])
        base = [(fork * .9, None)] + [(fork + np.array([np.cos(a), .5, np.sin(a)]) * R * .8, 0) for a in (r.random(), 2.1 + r.random() * .5, 4.2 + r.random() * .5)]; g = t.grow(base, crown, h * .055, h * .032, h * .6); t.branches(*g, R * .95, .46, 8 if full else 4, h * (.012 if full else .024))
        leaf_out(t, 'olive', *g, np.array([lean[0], h * .62, lean[1]]), np.array([.42, .32, .42]) * h, 1100 if full else 150, .57 if full else 1.25, 4 if full else 12)
    elif kind == 'cypress':
        t.tube([[0, -.1, 0], [0, h * .3, 0], [0, h * .85, 0]], [h * .021, h * .015, h * .004], 8 if full else 5); lumps = r.random((9, 3)) * 6.3
        for i in range(1000 if full else 150):
            y = r.random() ** 1.12; prof = .088 * h * min(1, (y / .10 + .25)) * max(0, 1 - y) ** .55 * (1 + .16 * sum(np.sin(lumps[k, 0] + y * (7 + k * 3)) for k in range(3)) / 2); a = r.random() * 6.283; k = .55 + .45 * r.random(); s = np.array([np.cos(a), 0, np.sin(a)]); p = s * prof * k + [0, h * (.035 + .93 * y), 0]
            face = unit((s + r.normal(0, .35, 3))[None])[0]; t.card('cypress', p - [0, .12, 0], np.array([0, 1, 0]) + s * .28 + r.normal(0, .12, 3), face, (.48 if full else 1.05) * (.75 + .5 * r.random()) * (1 - .35 * y), .34 + .66 * k ** 2); t.cards[-1] = (*t.cards[-1][:2], unit((s + [0, .25, 0])[None])[0])
    elif kind == 'carob':                                                  # wide and dark, its leaves almost down to a man's head
        R = h * .042; fork = np.array([r.normal(0, .02) * h, h * .24, r.normal(0, .02) * h]); t.tube([[0, -.1, 0], [0, .06 * h, 0], fork * .6, fork], [R * 1.7, R * 1.15, R, R], 12 if full else 6)
        crown = np.concatenate([blob(r, 220, (fork[0], h * .62, fork[2]), np.array([.44, .33, .44]) * h, .55), blob(r, 90, (h * .16, h * .74, -h * .06), np.array([.26, .20, .26]) * h), blob(r, 90, (-h * .14, h * .66, h * .16), np.array([.28, .22, .28]) * h)]); crown = crown[crown[:, 1] > h * .33]
        g = t.grow([(fork * [1, .90, 1], None)], crown, h * .055, h * .032, h * .6); t.branches(*g, R, .46, 8 if full else 4, h * (.0070 if full else .024)); leaf_out(t, 'carob', *g, np.array([fork[0], h * .60, fork[2]]), np.array([.46, .36, .46]) * h, 1250 if full else 170, .64 if full else 1.45, 4 if full else 12, .2)
    else:                                                                  # a pine of the city's hills: a bare leaning trunk and flat clouds of needles
        H = h * 1.12; R = h * .030; a = r.random() * 6.283; bow = np.array([np.cos(a), 0, np.sin(a)]) * h * .10; line = [bow * (y ** 1.6) + [0, H * y - .1, 0] for y in np.linspace(0, .80, 9)]; base = [(p, i - 1 if i else None) for i, p in enumerate(line)]
        crown = []
        for i in range(9): y = .46 + .52 * i / 8; a = i * 2.4 + r.random(); q = h * (.30 if y < .8 else .16) * (1.1 - .5 * abs(y - .66)); crown.append(blob(r, 46, bow * min(y, .8) ** 1.6 + [np.cos(a) * q, H * y, np.sin(a) * q], np.array([.19, .075, .19]) * h, .2))
        g = t.grow(base, np.concatenate(crown), h * .05, h * .032, h * .5, (0, .05, 0)); t.branches(*g, R, .42, 9 if full else 4, h * (.0068 if full else .020)); leaf_out(t, 'pine', *g, np.array([0, H * .62, 0]) + bow * .5, np.array([.44, .46, .44]) * h, 1050 if full else 150, .60 if full else 1.35, 5 if full else 12, .75)
    return t.out()

if __name__ == '__main__':
    here = os.path.dirname(os.path.abspath(__file__)); sheet = Image.new('RGBA', (CELL * 4,) * 2)
    for i, im in enumerate((olive(3), olive(8), cypress(2), cypress(5), carob(1), carob(4), pine(2), pine(6))): sheet.paste(im, (i % 4 * CELL, i // 4 * CELL))
    sheet.paste(Image.open(here + '/../../a/leaves.webp').convert('RGBA').resize((CELL * 4, CELL * 2), Image.LANCZOS), (0, CELL * 2)); sheet.save(here + '/../Data/leaves.png', optimize=True)      # the lower half: the bushes of the web game
    trees = {f'{k},{s},{int(full)}': make(k, s, h, full) for k, h in (('olive', 5), ('cypress', 8), ('carob', 7), ('pine', 7)) for s in (1, 2, 3) for full in (True, False)}
    json.dump(trees, open(sys.argv[1], 'w'), separators=(',', ':')); print(', '.join(f"{k} {sum(2 if f[3] >= 0 else 1 for f in t['faces'])}+{len(t['cards']) * 2}" for k, t in trees.items() if ',1,' in k), 'faces')
