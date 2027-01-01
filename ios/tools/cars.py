#!/usr/bin/env python3
"""Cars, scooters and an electric bicycle, parked along one wall of the three real roads of the roaming.

    python3 ios/tools/cars.py <Places/roaming.mesh> <Nahlaot.json> [--check]     (after everything that is drawn, before solids.py)

As they stand there: one row, close to the wall, all the way the street goes, and the other side free for people and cats.
Tavor, 14 December 2025, along the south wall and to the west: https://api.panoramax.xyz/#focus=pic&pic=37aa0a06-ba3e-428d-9d60-f119aaa62b01
Shomron, the same day, along the east wall and to the north: https://api.panoramax.xyz/#focus=pic&pic=0caacd94-ad24-4857-959f-d8906fa80c39
A corner of Mazkeret Moshe, May 2025: https://commons.wikimedia.org/wiki/File:130679_jerusalem-nahlaot_PikiWiki_Israel.jpg
Which way the streets go: https://www.openstreetmap.org/way/44122377, 44121596 and 44114615.
The shapes are our own and of no maker; only the sizes are those of common small cars.

One material, `plume`: its shine is kept in every point, so paint, rubber, lamps and dark glass are one draw for each road.
What a cat can stand on goes to Nahlaot.json as `cars`, in the form of `blocks`; solids.py takes it over from there.
The red sports car of the web game goes, with its posts. Twice is the same as once.
"""
import json, os, sys
from types import SimpleNamespace as Spec
import numpy as np
from PIL import Image
from scipy.interpolate import LinearNDInterpolator, PchipInterpolator
from scipy.ndimage import binary_dilation
from scipy.sparse import csr_matrix
from scipy.spatial import ConvexHull
import mend
from workshop import DOT, Part, block, grid, join, mix, noise, pipe, smooth, soft, turn, turned, unit, UP

DUST, MUD = np.array([.47, .40, .30]), np.array([.24, .19, .14])
def seen(r, g, b): v = np.array([r, g, b], float); return np.where(v < .04045, v / 12.92, ((v + .055) / 1.055) ** 2.4)     # a colour as one sees it, as light
def curve(*points):
    x, y = np.array(sorted(points), float).T; f = PchipInterpolator(x, y); g = lambda v: f(np.clip(v, x[0], x[-1])); g.x1 = x[-1]; return g
def mirror(q): return Part(q.p * [-1, 1, 1], q.n * [-1, 1, 1])
LOOK = {'black': ([.024, .025, .026], .30), 'rubber': ([.012, .012, .013], .18), 'under': ([.016, .015, .014], 0), 'dark': ([.009, .009, .010], .3), 'glass': ([.012, .016, .017], .80), 'lamp': ([.25, .27, .28], .95), 'clear': ([.52, .52, .50], .9),
        'red': ([.30, .012, .010], .85), 'amber': ([.62, .20, .018], .85), 'steel': ([.50, .51, .52], .6), 'rim': ([.36, .365, .37], .55), 'iron': ([.045, .045, .047], .35), 'tyre': ([.022, .021, .021], .1), 'yellow': ([.83, .55, .025], .45),
        'ink': ([.012, .012, .014], .3), 'blue': ([.02, .06, .33], .4), 'seat': ([.020, .020, .021], .22), 'white': ([.70, .70, .67], .5)}     # colour and shine

# ================ sheets: nets of points whose cells are of this or that
class Body:
    """x is its left, y up, z ahead. Every cell of a sheet knows what it is made of, and light runs softly over every bend but the sharp ones."""
    def __init__(s): s.t, s.kind = [], []
    def sheet(s, p, kind, to=None, both=True):
        """p[row][column]; kind: one name, or one for each cell. It looks away from the middle of the body, or towards `to`. both: and its mirror image."""
        p = np.asarray(p, float); a, b, c, d = p[:-1, :-1], p[:-1, 1:], p[1:, 1:], p[1:, :-1]
        short = (np.linalg.norm(a - c, axis=-1) <= np.linalg.norm(b - d, axis=-1))[..., None, None, None]                    # cut along the shorter way across
        q = np.where(short, np.stack([np.stack([a, b, c], 2), np.stack([a, c, d], 2)], 2), np.stack([np.stack([a, b, d], 2), np.stack([b, c, d], 2)], 2)).reshape(-1, 3, 3)
        k = np.repeat(np.broadcast_to(np.asarray(kind, object), (len(p) - 1, p.shape[1] - 1)).ravel(), 2); g = np.cross(q[:, 1] - q[:, 0], q[:, 2] - q[:, 0]); m = q.mean(1)
        if (g * ((m - np.stack([0 * m[:, 0], 0 * m[:, 0] + .62, np.clip(m[:, 2], -1.1, 1.1)], 1)) if to is None else (np.asarray(to) - m))).sum() < 0: q = q[:, [0, 2, 1]]
        s.t.append(q); s.kind.append(k)
        if both: s.t.append(q[:, [0, 2, 1]] * [-1, 1, 1]); s.kind.append(k)
    def parts(s, crease=48):
        p, kind = np.concatenate(s.t), np.concatenate(s.kind); g = np.cross(p[:, 1] - p[:, 0], p[:, 2] - p[:, 0]); keep = (np.linalg.norm(g, axis=1) > 2e-7) & (kind != 'none'); p, kind, g = p[keep], kind[keep], g[keep]; f = unit(g)
        at = np.unique(np.round(p.reshape(-1, 3) * 4000).astype(int), axis=0, return_inverse=True)[1].ravel(); n = len(at); one = csr_matrix((np.ones(n), (np.arange(n), at)))
        a, b = (one @ one.T).nonzero(); near = (f[a // 3] * f[b // 3]).sum(1) > np.cos(np.radians(crease)); a, b = a[near], b[near]
        N = np.zeros((n, 3)); np.add.at(N, a, g[b // 3]); return [(k, Part(p[kind == k], N.reshape(-1, 3, 3)[kind == k])) for k in np.unique(kind)]
def patch(a, b, c, d):
    """The soft sheet between four lines: a at one end and c at the other, both from the middle out; d down the middle and b down the side, both from a to c."""
    u = np.linspace(0, 1, len(a))[None, :, None]; v = along(b)[:, None, None]
    return a[None] * (1 - v) + c[None] * v + d[:, None] * (1 - u) + b[:, None] * u - (a[0] * (1 - u) * (1 - v) + a[-1] * u * (1 - v) + c[0] * (1 - u) * v + c[-1] * u * v)
def along(p): far = np.r_[0, np.linalg.norm(np.diff(p, axis=0), axis=1).cumsum()]; return far / far[-1]

# ================ a car
class Shell(Body):
    """The outline from above, from the middle of the nose round the left side to the middle of the tail, drawn at many heights; the bonnet, the windows and the roof lie on it."""
    def __init__(s, c):
        super().__init__(); s.c = c; X = lambda z: c.X - c.waist * z * z; slope = lambda f, t, h=1e-4: (f(t + h) - f(t - h)) / (2 * h)
        nose, tail, beside = lambda x: np.array([x, c.nose - c.bow * (x / c.xn) ** 2]), lambda x: np.array([x, c.tail + c.bowt * (x / c.xt) ** 2]), lambda z: np.array([X(z), z])
        def round_(p, dp, q, dq): k = np.linalg.solve(np.stack([dp, -dq], 1), q - p); m = p + dp * k[0]; return lambda t: p * (1 - t) ** 2 + m * 2 * t * (1 - t) + q * t * t
        ahead, behind = c.zf + c.arch + .008, c.zr - c.arch - .008; front, back = round_(nose(c.xn), slope(nose, c.xn), beside(ahead), slope(beside, ahead)), round_(beside(behind), slope(beside, behind), tail(c.xt), slope(tail, c.xt))
        s.lines, s.slope = {'nose': (nose, 1), 'front': (front, 1), 'beside': (beside, -1), 'back': (back, 1), 'tail': (tail, -1)}, slope
        arch = lambda z: [('beside', z + c.arch, c.sill, 'side')] + [('beside', z + c.arch * np.cos(a), c.R + c.arch * np.sin(a), 'arch') for a in np.linspace(0, np.pi, c.fine)] + [('beside', z - c.arch, c.sill, 'side')]
        col = [('nose', x, c.sill + .02, 'nose') for x in c.lampx] + [('front', t, c.sill + .02 - .02 * t, 'corner') for t in (.25, .5, .75)] + arch(c.zf) + [('beside', z, c.sill, 'side') for z in c.sidez] + arch(c.zr) + [('back', t, c.sill + .04 * t, 'bend') for t in (.25, .5, .75)] + [('tail', x, c.sill + .04, 'tail') for x in c.tailx]
        s.P = np.array([s.lines[f][0](v) for f, v, *_ in col]); d = np.array([slope(s.lines[f][0], v) * s.lines[f][1] for f, v, *_ in col]); s.N = unit(np.stack([-d[:, 1], d[:, 0]], 1)); s.where = [q[3] for q in col]; s.low = np.array([q[2] for q in col])
        s.high = c.top(s.P[:, 1]) + c.crown * np.where(np.array(s.where) == 'nose', 1 - (s.P[:, 0] / c.xn) ** 2, 0) + c.crownt * np.where(np.array(s.where) == 'tail', 1 - (s.P[:, 0] / c.xt) ** 2, 0)
    def at(s, p, n, y, high):                             # where the skin is at a height, over a point p of the outline that looks to n
        c = s.c; y, high = np.asarray(y, float), np.asarray(high, float); over = np.clip(1 - (high - y) / c.roll, 0, 1)
        off = n[..., 0] ** 2 * c.side(y) + n[..., 1] ** 2 * np.where(n[..., 1] > 0, c.face(y), c.rear(y)) + c.roll * (1 - np.sqrt(1 - over ** 2)); return np.stack([p[..., 0] - n[..., 0] * off, y, p[..., 1] - n[..., 1] * off], -1)
    def on(s, what, v, y):                                # a place on the skin and the way it looks: on the nose or the tail v is how far left, beside it how far ahead
        f, w = s.lines[what]; d = s.slope(f, v) * w; n = unit(np.array([-d[1], d[0]])); p = f(v); high = s.c.top(p[1]) + .05; a, b, e = s.at(p, n, y, high), s.at(p, n, y + .004, high), s.at(f(v + .004), n, y, high)
        g = unit(np.cross(b - a, e - a)); return a, g if g @ [n[0], 0, n[1]] > 0 else -g
    def lower(s):
        c = s.c; Y = np.array(c.levels); n = len(s.P); bend = s.high - c.roll; X = c.X - c.house
        y = np.concatenate([np.clip(np.broadcast_to(Y[:, None], (len(Y), n)), s.low, bend), [s.high - c.roll * .5], [s.high - c.roll * .134], [s.high]]); y[0] = s.low; net = s.net = s.at(s.P[None], s.N[None], y, s.high[None]); mid = [*(Y[1:] + Y[:-1]) / 2, 9, 9, 9]
        s.sheet(net, [[c.kind(h, *s.P[[j, j + 1]].mean(0), s.where[j] if s.where[j] not in ('side', 'arch') else 'bend' if s.where[j + 1] == 'bend' else 'side') for j in range(n - 1)] for h in mid])
        for z in (c.zf, c.zr):                            # the houses of the wheels: a lip, a dark vault, and the wall behind the wheel
            j = [k for k in range(n) if s.where[k] in ('arch', 'side') and abs(s.P[k, 1] - z) < c.arch + 1e-6]; foot = np.array([net[0, k] for k in j]); deep = foot * [0, 1, 1] + [X, 0, 0]
            s.sheet([foot, foot - [.03, 0, 0]], c.lip, to=[foot[:, 0].mean(), c.R, z]); s.sheet([foot - [.03, 0, 0], deep], 'under', to=[c.X, c.R, z]); s.sheet([deep, deep * [1, 0, 1] + [0, c.sill, 0]], 'under', to=[9, c.R, z])
        run = []                                          # the floor, narrower between the wheels
        for k in range(n):
            q = (net[0, k, 2], net[0, k, 0]); near = 'arch' in s.where[max(k - 1, 0):k + 2] and s.where[k] == 'side'
            if s.where[k] != 'arch': run += [q, (q[0], X)] if near and s.where[k + 1] == 'arch' else [(q[0], X), q] if near else [q]
        s.sheet([[(x, c.sill, z) for z, x in run], [(0, c.sill, z) for z, x in run]], 'under', to=[0, -9, 0]); s.sheet([net[0], net[0] * [1, 0, 1] + [0, c.sill, 0]], ['under' if w in ('nose', 'corner', 'bend', 'tail') else 'none' for w in s.where[:-1]])
    def lid(s, rear=False):                               # the bonnet, or the lid of the boot
        c = s.c; top = s.net[-1]; k = s.where.index('bend' if rear else 'corner') + 1
        if rear: j = max(i for i in range(k) if s.where[i] == 'side'); a, b, line, crown, sweep = top[k:][::-1], top[j:k + 1][::-1], c.boot, c.crownt, -c.sweep
        else: j = next(i for i in range(len(s.P)) if s.where[i] in ('arch', 'side') and s.P[i, 1] < c.cowl + .02); a, b, line, crown, sweep = top[:k + 1], top[k:j + 1], c.hood, c.crown, c.sweep
        end = b[-1]; x = np.linspace(0, 1, len(a)); back = np.stack([x * end[0], end[1] + crown * (1 - x ** 2), end[2] + sweep * (1 - x ** 2)], 1); z = a[0, 2] + (back[0, 2] - a[0, 2]) * along(b); mid = np.stack([0 * z, line(z), z], 1); mid[0], mid[-1] = a[0], back[0]
        net = patch(a, b, back, mid); s.sheet(net, 'paint'); d = -1 if rear else 1; dip = (x < 1)[:, None]; s.sheet([back, back - dip * [0, .02, 0], back - dip * [0, .028, 0] - [0, 0, .17 * d]], 'black', to=[0, 9, 0]); return net
    def glass(s):
        """What stands on the body: windscreen, pillars, windows, roof. Each column has a foot and a head."""
        c = s.c; Q = np.array([q[:4] for q in c.columns], float); kinds = [q[4] for q in c.columns]; foot, head = Q[:, :2], Q[:, 2:]; n = len(Q); d = np.gradient(head, axis=0); N = unit(np.stack([-d[:, 1], d[:, 0]], 1)); N[0], N[-1] = [0, 1], [0, -1]; N3 = np.stack([N[:, 0], 0 * N[:, 0], N[:, 1]], 1)
        V = np.array(c.rise)[:, None]; y0, y1 = c.belt(foot[:, 1]), c.roof(head[:, 1]) - c.edge; p = foot[None] * (1 - V[..., None]) + head[None] * V[..., None] + N[None] * (c.barrel * 4 * V * (1 - V))[..., None]; pane = np.stack([p[..., 0], y0 * (1 - V) + y1 * V, p[..., 1]], -1); m = len(V)
        k = np.array([['paint' if i in (0, m - 2) and q != 'black' else 'rubber' if i in (1, m - 3) and q == 'glass' else q for q in kinds[:-1]] for i in range(m - 1)], object); sunk = np.zeros((m, n), bool)
        for a, b in ((0, 0), (0, 1), (1, 0), (1, 1)): sunk[a:m - 1 + a, b:n - 1 + b] |= k == 'glass'
        s.pane = pane = pane - N3[None] * sunk[..., None] * .006; s.sheet(pane, k); lip = [pane[-1] - N3 * a + [0, h, 0] for a, h in ((0, 0), (.007, .016), (.022, .030), (.050, c.edge - .006))]; s.sheet(lip, 'paint')
        a, b = 6, n - 7; e = lip[-1]; front, side, rear = e[:a + 1], e[a:b + 1], e[b:][::-1]; z = front[0, 2] + (rear[0, 2] - front[0, 2]) * along(side); u = np.linspace(0, 1, len(front))
        s.top = patch(front, side, rear, np.stack([0 * z, z, z], 1)); s.top[..., 1] = c.roof(s.top[..., 2]) - .006 * u ** 2; s.top[0], s.top[-1], s.top[:, -1] = front, rear, side; s.sheet(s.top, 'paint')

def house(front, x, doors, rear):
    """The windows and pillars, from the middle of the windscreen round the left side to the middle of the rear glass: x and z of each foot, x and z of its head, and what follows it.
    front and rear: z of the foot and the head, half the width there, how far the middle stands out; x: the sides at the foot and the head; doors: where each window begins and ends."""
    f = lambda q, t, k: (t * q[2], q[0] - q[4] * t * t, t * q[3], q[1] - q[5] * t * t, k); a, b = f(front, 1, 0), f(rear, 1, 0); (s, S), (e, E) = doors[0], doors[-1]
    out = [f(front, t, k) for t, k in ((0, 'glass'), (.30, 'glass'), (.60, 'glass'), (.86, 'glass'), (.978, 'rubber'), (1, 'paint'))] + [(a[0] + .62 * (x[0] - a[0]), a[1] - .07, a[2] + .65 * (x[1] - a[2]), a[3] - .052, 'paint'), (x[0] - .002, s + .072, x[1] - .003, S + .055, 'paint')]
    for i in range(0, len(doors), 2):
        (p, P), (q, Q) = doors[i:i + 2]; out += [(x[0], z, x[1], Z, k) for z, Z, k in ((p, P, 'rubber'), (p - .012, P - .012, 'glass'), ((p + q) / 2, (P + Q) / 2, 'glass'), (q + .012, Q + .012, 'rubber'), (q, Q, 'paint' if i + 2 == len(doors) else 'black'))]
    out += [(x[0] - i, e + u * (b[1] - e), x[1] - j, E + u * (b[3] - E), 'paint') for u, i, j in ((.42, .008, .005), (.81, .020, .013), (.92, .038, .031))] + [(b[0] + .032, e + .985 * (b[1] - e), b[2] + .027, E + .985 * (b[3] - E), 'paint')]
    return out + [f(rear, t, k) for t, k in ((1, 'rubber'), (.978, 'glass'), (.66, 'glass'), (.33, 'glass'), (0, 'glass'))]
def hatch(**over):
    """A small hatchback with five doors, as long as those of the 2000s: 3.70 by 1.64 by 1.46."""
    c = Spec(X=.82, waist=.0085, nose=1.85, tail=-1.85, bow=.075, bowt=.030, xn=.60, xt=.66, zf=1.09, zr=-1.33, R=.29, arch=.335, sill=.185, fine=11, house=.27, roll=.045, crown=.020, crownt=0, cowl=.86, sweep=.046, lip='paint', boot=None, tyre=.165, rim=.178, slots=(9, .27), wheel='rim', around=22,
             lampx=(0, .12, .24, .36, .42, .51, .60), sidez=(.70, .28, -.12, -.30, -.62, -.93), tailx=(.66, .52, .36, .18, 0), levels=(.185, .235, .30, .40, .50, .56, .570, .585, .66, .715, .775, .84, .90), rise=(0, .05, .075, .36, .66, .895, .92, 1), edge=.042, barrel=.016,
             gaps=(.70, -.30, -.93), handles=(-.19, -.80), handle=.81, trim='black', bumper='black', strip=True, rear_lamps=False, guard=False, worn=False, wiper=True, number_at=.70, front_at=.468, steer=.10, aerial=.02, lamps=((.50, .682), (.12, .682)), seam=.598, tailgate=((0, .598), (.3, .598), (.52, .598), (.60, .61), (.615, .66), (.615, .80), (.60, .955)))
    c.side = curve((.18, .075), (.24, .040), (.34, .018), (.50, .003), (.62, 0), (.76, .008), (.88, .028), (.99, .052)); c.face = curve((.18, .09), (.235, .035), (.32, .004), (.42, 0), (.55, .004), (.570, .010), (.585, .040), (.66, .055), (.78, .092), (.82, .12))
    c.rear = curve((.18, .09), (.24, .03), (.32, .004), (.45, 0), (.55, .003), (.570, .008), (.585, .036), (.75, .042), (.90, .058), (1.0, .080)); c.top = curve((-1.85, .985), (-1.3, .985), (-.2, .966), (.80, .946), (1.10, .925), (1.35, .884), (1.55, .832), (1.70, .787), (1.80, .772))
    c.hood = curve((.80, .966), (.93, .961), (1.10, .944), (1.35, .901), (1.60, .840), (1.72, .806), (1.77, .790)); c.belt = curve((-1.85, .982), (-1.3, .982), (-.2, .962), (.60, .938), (.90, .946)); c.roof = curve((.12, 1.428), (-.15, 1.448), (-.60, 1.458), (-1.10, 1.450), (-1.56, 1.426))
    c.columns = house((.858, .112, .690, .548, .046, .028), (.750, .603), ((.600, -.090), (-.290, -.304), (-.372, -.384), (-1.048, -.988)), (-1.752, -1.552, .640, .505, -.018, -.014))
    def kind(y, x, z, where):
        if where in ('nose', 'corner'):
            if y < .585: return 'black' if y < .235 else 'dark' if .30 < y < .40 and x < .42 else c.bumper if y > .40 else 'paint'
            if y < .775: return 'lamp' if x > .42 and z > 1.56 else 'amber' if x > .42 else 'dark' if .66 < y < .715 and x < .36 else 'paint'
        elif where in ('bend', 'tail'):
            if y < .585: return 'black' if y < .235 else c.bumper if y > .40 else 'paint'
            if c.rear_lamps and .585 < y < .84 and x > .40: return 'amber' if where == 'bend' and .66 < y < .715 else 'clear' if where == 'tail' and .66 < y < .715 else 'red'
            if c.rear_lamps: return 'paint'
            if where == 'bend' and y < .93: return 'red' if y > .775 else 'amber' if y > .715 else 'clear' if y > .66 else 'red'
        elif c.strip and .50 < y < .56 and abs(z - .5 * (c.zf + c.zr)) < .5 * (c.zf - c.zr) - c.arch: return 'black'
        return 'paint'
    c.kind = kind; c.__dict__.update(over); return c
def saloon(**over):
    """An older saloon with a boot: 4.30 by 1.67 by 1.40."""
    c = hatch(X=.835, nose=2.15, tail=-2.15, bowt=.045, xt=.62, zf=1.36, zr=-1.19, R=.292, arch=.338, crown=.016, crownt=.012, cowl=1.02, sweep=.05, sidez=(.93, .55, .20, -.10, -.45, -.80), tailx=(.62, .50, .40, .20, 0), edge=.040, gaps=(.93, -.10, -.80), handles=(.01, -.67), handle=.79, number_at=.70, aerial=None,
              slots=(7, .30), wiper=False, tailgate=((0, .600), (.3, .600), (.374, .604), (.384, .64), (.386, .86)), rear_lamps=True, boot=curve((-2.12, .925), (-2.0, .942), (-1.8, .952), (-1.5, .956)))
    c.rear = curve((.18, .09), (.24, .03), (.32, .004), (.45, 0), (.55, .003), (.570, .008), (.585, .030), (.75, .034), (.86, .044), (.95, .068)); c.top = curve((-2.15, .905), (-2.0, .926), (-1.8, .938), (-1.53, .944), (-1.0, .942), (0, .925), (1.0, .926), (1.3, .908), (1.6, .864), (1.85, .812), (2.0, .776), (2.1, .762))
    c.hood = curve((1.0, .944), (1.2, .934), (1.4, .912), (1.65, .868), (1.9, .816), (2.02, .789), (2.07, .778)); c.belt = curve((-2.15, .938), (-1.0, .938), (0, .920), (.75, .908), (1.06, .924)); c.roof = curve((.30, 1.356), (0, 1.384), (-.40, 1.398), (-.80, 1.384), (-1.06, 1.352))
    c.columns = house((1.02, .28, .700, .545, .050, .030), (.765, .610), ((.755, .065), (-.085, -.115), (-.165, -.195), (-.93, -.85)), (-1.56, -1.02, .660, .500, -.030, -.020)); c.__dict__.update(over); return c
def van(**over):
    """A small van with windows, black bumpers and black wheels: 4.15 by 1.72 by 1.80."""
    c = hatch(X=.86, waist=.0045, nose=2.075, tail=-2.075, bow=.085, bowt=.012, xn=.62, xt=.745, zf=1.28, zr=-1.41, R=.31, arch=.36, sill=.20, crown=.022, cowl=1.36, sweep=.055, lampx=(0, .12, .24, .36, .43, .52, .62), sidez=(.86, .45, -.02, -.36, -.72, -1.0), tailx=(.745, .56, .38, .19, 0), levels=(.20, .25, .32, .42, .50, .575, .60, .612, .628, .68, .76, .85, .95),
              edge=.050, barrel=.010, gaps=(.85, -.06, -1.015), handles=(.07, -.17), handle=.90, number_at=.80, front_at=.50, wheel='iron', slots=(10, .20), aerial=.45, lamps=((.52, .765), (.12, .765)), tailgate=((0, .66), (.3, .66), (.6, .66), (.675, .67), (.69, .72), (.69, 1.0)), guard=True)
    c.side = curve((.20, .075), (.26, .036), (.36, .015), (.52, .002), (.65, 0), (.85, .008), (1.0, .024), (1.06, .034)); c.face = curve((.20, .09), (.25, .035), (.34, .004), (.45, 0), (.585, .004), (.600, .012), (.612, .040), (.70, .055), (.85, .095), (.92, .13))
    c.rear = curve((.20, .08), (.25, .03), (.34, .004), (.45, 0), (.585, .003), (.600, .010), (.612, .050), (.85, .054), (1.06, .062)); c.top = curve((-2.075, 1.042), (0, 1.036), (1.15, 1.034), (1.40, 1.026), (1.62, .984), (1.80, .930), (1.95, .874), (2.05, .842))
    c.hood = curve((1.36, 1.052), (1.50, 1.030), (1.68, .980), (1.85, .922), (1.94, .888), (1.98, .872)); c.belt = curve((-2.075, 1.038), (0, 1.032), (1.0, 1.026), (1.40, 1.030)); c.roof = curve((.66, 1.742), (.30, 1.780), (-.50, 1.800), (-1.40, 1.794), (-2.0, 1.768))
    c.columns = house((1.355, .64, .705, .600, .055, .035), (.800, .700), ((1.03, .43), (-.02, -.05), (-.10, -.13), (-.96, -.95), (-1.05, -1.04), (-1.72, -1.68)), (-2.015, -1.950, .700, .625, -.008, -.008))
    def kind(y, x, z, where):
        if where in ('nose', 'corner'):
            if y < .605: return 'black'
            if .68 < y < .85: return 'lamp' if x > .43 and z > 1.78 else 'amber' if x > .43 else 'dark' if y < .76 and x < .36 else 'paint'
        elif where in ('bend', 'tail'):
            if y < .605: return 'black'
            if where == 'bend' and y > .68: return 'red' if y > .95 or y < .76 else 'amber' if y > .85 else 'clear'
        elif y < .32 or .50 < y < .575 and abs(z - .5 * (c.zf + c.zr)) < .5 * (c.zf - c.zr) - c.arch: return 'black'
        return 'paint'
    c.kind = kind; c.__dict__.update(over); return c

# ================ what sits on a skin
def ribbon(p, n, wide=.006, lift=.0022):                  # a thin line along points p that look to n: the gap of a door
    p, n = np.asarray(p, float), unit(np.broadcast_to(np.asarray(n, float), np.shape(p))); side = unit(np.cross(np.gradient(p, axis=0), n)) * wide / 2; p = p + n * lift; return grid([p - side, p + side], [n, n])
def disc(at, n, r, lift=.002, around=12, flat=1.0):
    n = unit(np.asarray(n, float)); u = unit(np.cross(UP, n)); v = np.cross(n, u); a = np.arange(around + 1) / around * 2 * np.pi; c = np.asarray(at) + n * lift; p = c + r * (np.cos(a)[:, None] * u + np.sin(a)[:, None] * v * flat)
    return Part(np.stack([np.broadcast_to(c, (around, 3)), p[:-1], p[1:]], 1), np.broadcast_to(n, (around, 3, 3)))
def stick(a, b, wide, high, up=UP):                       # a plain bar with six sides
    a, b = np.asarray(a, float), np.asarray(b, float); z = unit(b - a); x = unit(np.cross(up if abs(z @ up) < .99 else [0, 0, 1.], z)); y = np.cross(z, x); s = [(-1, -1), (1, -1), (1, 1), (-1, 1)]; e = np.array([[q + x * i * wide / 2 + y * j * high / 2 for i, j in s] for q in (a, b)])
    return join([grid([[e[0, k], e[0, (k + 1) % 4]], [e[1, k], e[1, (k + 1) % 4]]], unit(e[0, k] + e[0, (k + 1) % 4] - 2 * a)) for k in range(4)] + [grid([[q[0], q[1]], [q[3], q[2]]], n) for q, n in ((e[0], -z), (e[1], z))])
def wheel(R, W, k, slots=(9, .27), cover='rim', around=22, hidden=False):
    """Its axle runs along x and it looks to the left; k: the edge of the tyre. The foot of the tyre is pressed flat where it stands."""
    lie = np.stack([[0, 0, 1.], [1., 0, 0], [0, 1., 0]], 1)
    if hidden: made = [('tyre', turned([(0, .02), (k, .01), (R - .03, 0), (R, .03), (R, W - .03), (R - .03, W), (k, W - .01), (0, W - .02)], 12))]
    else:
        made = [('tyre', turned([(k - .006, .012), (R - .035, -.003), (R - .008, .014), (R, .042), (R, W - .042), (R - .008, W - .014), (R - .035, W + .003), (k + .012, W), (k - .006, W - .012)], around)), ('under', turned([(0, .05), (k - .006, .012)], around)),
                (cover, turned([(k - .006, W - .012), (k - .012, W - .002), (k - .028, W - .015), (.075, W - .004), (.052, W + .004), (0, W + .006)], around))]
        for i in range(slots[0]): a = (i + np.array([-1, 1]) * slots[1]) * 2 * np.pi / slots[0]; r, h = np.array([.092, k - .042]), np.array([W - .0045, W - .0115]); made.append(('dark', grid(np.stack([np.stack([r * np.cos(b), h, r * np.sin(b)], 1) for b in a]), UP)))      # the holes of the cover
    return [(kind, Part(np.where(np.arange(3) == 1, np.maximum(q.p @ lie.T, -R + .012), q.p @ lie.T) - [W / 2, 0, 0], q.n @ lie.T)) for kind, q in made]

STROKES = {'0': [[(0, .25), (0, .75), (.25, 1), (.75, 1), (1, .75), (1, .25), (.75, 0), (.25, 0), (0, .25)]], '1': [[(.12, .74), (.62, 1), (.62, 0)]], '2': [[(0, .8), (.25, 1), (.75, 1), (1, .78), (1, .6), (0, 0), (1, 0)]],
           '3': [[(0, .84), (.25, 1), (.75, 1), (1, .77), (.75, .53), (1, .27), (.75, 0), (.25, 0), (0, .16)], [(.4, .53), (.75, .53)]], '4': [[(.62, 1), (0, .27), (1, .27)], [(.74, .5), (.74, 0)]], '5': [[(.95, 1), (.12, 1), (.06, .56), (.65, .6), (1, .32), (.7, 0), (.25, 0), (0, .16)]],
           '6': [[(.72, 1), (.12, .5), (0, .27), (.25, 0), (.75, 0), (1, .27), (.75, .55), (.3, .55), (.1, .45)]], '7': [[(0, 1), (1, 1), (.35, 0)]], '8': [[(.25, .53), (.03, .77), (.25, 1), (.75, 1), (.97, .77), (.75, .53), (.25, .53), (0, .27), (.25, 0), (.75, 0), (1, .27), (.75, .53)]], '-': [[(.1, .45), (.9, .45)]]}
STROKES['9'] = [[(1 - x, 1 - y) for x, y in STROKES['6'][0]]]
def plate(rows_, at, m, size=(.52, .11)):
    """A yellow plate with a blue end. It faces z of m. Its numbers are of series that nobody was given: https://en.wikipedia.org/wiki/Vehicle_registration_plates_of_Israel"""
    w, h = size; tall = h * .62 / len(rows_) ** .8; blue = min(.04, w * .12); quad = lambda x0, x1, z: grid([[(x0, -h / 2, z), (x1, -h / 2, z)], [(x0, h / 2, z), (x1, h / 2, z)]], (0, 0, 1)); parts = [('black', stick((0, 0, -.012), (0, 0, -.0005), w + .012, h + .012)), ('yellow', quad(-w / 2, w / 2, 0)), ('blue', quad(-w / 2, blue - w / 2, .001))]; ink = []
    for k, text in enumerate(rows_):
        y = (len(rows_) - 1 - 2 * k) * h * .235 - tall / 2; step = min(tall * .78, (w - blue - .03) / len(text)); x = blue / 2 - step * len(text) / 2
        for sign in text:
            for q in STROKES[sign]: q = np.array(q, float); ink.append(ribbon(np.stack([x + step * (.17 + .66 * q[:, 0]), y + tall * q[:, 1], 0 * q[:, 0]], 1), (0, 0, 1), tall * .15, .0016))
            x += step
    return [(k, q.moved(at, m)) for k, q in parts + [('ink', join(ink))]]

def slab(p, thick, carries=True):
    """What stands in the rules for a drawn top with the points p: its convex outline, and the plane that lies nearest to them. Up to 39 degrees a cat walks on it."""
    q = np.unique(np.asarray(p, float).reshape(-1, 3).round(4), axis=0); hull = [*q[ConvexHull(q[:, [0, 2]]).vertices][:, [0, 2]]]; A = np.c_[q[:, [0, 2]], np.ones(len(q))]; k = np.linalg.lstsq(A, q[:, 1], rcond=None)[0]; off = q[:, 1] - A @ k; k[2] += (off.max() + off.min()) / 2
    while len(hull) > 4:                                  # corners that hardly are any go
        a = np.array(hull); d = np.roll(a, -1, 0) - np.roll(a, 1, 0); e = a - np.roll(a, 1, 0); far = np.abs(d[:, 0] * e[:, 1] - d[:, 1] * e[:, 0]) / np.hypot(*d.T)
        if far.min() > .012: break
        hull.pop(int(far.argmin()))
    a = np.array(hull); return np.stack([a[:, 0], np.c_[a, np.ones(len(a))] @ k, a[:, 1]], 1), thick, carries and np.hypot(*k[:2]) < .81, np.ptp(off) / 2
def longer(top, end, by):
    """The same plane, drawn out at its front (1) or its back (-1): it dips under its neighbour, and nobody steps between the two."""
    p = top[0].copy(); k = np.linalg.lstsq(np.c_[p[:, [0, 2]], np.ones(len(p))], p[:, 1], rcond=None)[0]; far = p[:, 2] * end > (p[:, 2] * end).max() - .13; p[far] += np.array([0, k[1], 1]) * end * by; return (p, *top[1:])
def two(p): p = np.reshape(p, (-1, 3)); return np.concatenate([p, p * [-1, 1, 1]])
def planes(net, thick, first=0, corner=0, least=.06, off=.018):
    """As few planes as lie within 1.8 cm of a drawn lid, row after row from the cabin to its end; each goes on 3 cm under the one before it, the first as much as told.
    The last is narrower by so many columns as bend down at the corner, and what is shorter there than `least` is left out."""
    out, j = [], len(net) - 1; cut = lambda i, j: slab(two(net[i:j + 1, :net.shape[1] - corner * (i == 0)]), thick)
    while j:
        i = j - 1
        while i and cut(i - 1, j)[3] <= off: i -= 1
        if i or abs(net[0, 0, 2] - net[j, 0, 2]) > least: out.append(longer(cut(i, j), np.sign(net[j, 0, 2] - net[i, 0, 2]), .03 if out else first))
        j = i
    return out
def car(c, wall, number):
    """The skin, all that sits on it, the four wheels, and what they are in the rules. Its feet are at y = 0. wall: the side it has the wall on, 1 left."""
    s = Shell(c); s.lower(); hood = s.lid(); boot = s.lid(True) if c.boot else None; s.glass(); more = []; free = 1 if wall < 0 else 0
    def add(kind, q, both=False): more.append((kind, q)); both and more.append((kind, mirror(q)))
    def beside(kind, q): add(kind, q if wall < 0 else mirror(q))                                                               # only where one can see it
    on = s.on; line = lambda q, **k: ribbon([a for a, _ in q], [n for _, n in q], **k)
    for z in c.gaps: beside('dark', line([on('beside', z, y) for y in np.linspace(c.sill + .012, float(c.belt(z)) - .012, 8)]))
    add('dark', ribbon(hood[1:, -2], [.05, 1, .1], lift=.003), True); add('dark', ribbon(hood[1, :-1], [0, .85, .5], lift=.003), True); add('dark', line([on('tail', *q) for q in c.tailgate], lift=.0045), True)
    if c.boot: add('dark', ribbon(boot[1:, -2], [.05, 1, -.1], lift=.003), True)
    for z in c.handles: a, n = on('beside', z, c.handle); beside(c.trim, block(a + n * .014, (.024, .026, .155), .008, m=turn(UP, np.arctan2(n[0], n[2]) - np.pi / 2))); beside('dark', disc(a, n, .04, .0025, 8, .6))
    if c.guard:                                           # a van: the rail of its sliding door, two doors behind, and the stripes that the law asks for
        a, b = on('beside', -1.03, .985), on('beside', -1.80, .985); beside('dark', stick(a[0] + a[1] * .004, b[0] + b[1] * .004, .012, .022)); add('dark', line([on('tail', 0, y) for y in np.linspace(.63, 1.0, 5)], wide=.008)); add('paint', stick(s.pane[0, -1] + [0, 0, -.004], s.pane[-1, -1] + [0, 0, -.004], .05, .02, [0, 0, 1.])); a, n = on('tail', .06, .90); add('black', block(a - [0, 0, .012], (.05, .12, .022), .008))
        for k in range(10): x = -.63 + .14 * k; add('red' if k % 2 else 'yellow', line([on('tail', x + d, .638) for d in (-.066, 0, .066)], wide=.045, lift=.003))
    foot = c.columns[8][1]
    for side in (1, -1):                                  # mirrors: beside the wall they are folded
        a = np.array([side * (c.X - .035), float(c.belt(foot)) + .073, foot + .06]); m = turn(UP, side * (1.33 if side == wall else .08)); q = join([block((side * .105, 0, 0), (.185, .118, .075), .026), stick((side * -.02, -.045, 0), (side * .05, -.03, 0), .05, .035)])
        add(c.trim, q.moved(a, m)); add('glass', grid([[(side * .025, -.045, -.0385), (side * .185, -.045, -.0385)], [(side * .025, .045, -.0385), (side * .185, .045, -.0385)]], (0, 0, -1)).moved(a, m))
    a = on('nose', *c.lamps[0]); add('dark', disc(*a, .060, .0022), True); add('steel', disc(*a, .048, .0032), True); a = on('front', *c.lamps[1]); add('steel', disc(*a, .036, .0026), True); a, n = on('beside', c.zf - c.arch - .012, .70); add('amber', stick(a - [0, 0, .025], a + [0, 0, .025], .016, .024), True)
    more.extend(plate([number], (0, c.front_at, c.nose + .006), np.eye(3))); a, n = on('tail', 0, c.number_at); more.extend(plate([number], a + n * .005, turn([0, 1, 0], np.pi) @ turn([1, 0, 0], -np.arcsin(n[1]))))
    f = lambda u, v: (s.pane[2][0] * (1 - v) + s.pane[5][0] * v) * [0, 1, 1] + [u, 0, 0]; lean = unit(np.cross([1., 0, 0], f(0, 1) - f(0, 0))); lean = lean * np.sign(lean[1])
    for u in (-.42, .12): a, b = f(u, -.05) + lean * .012, f(u + .47, .10) + lean * .008; add('black', stick(a, b, .016, .012, lean)); add('black', stick(f(u, -.13) + lean * .012, a, .02, .016, lean))
    if c.wiper: a, b = s.pane[2, -1] * [0, 1, 1], s.pane[3, -2] * [.9, 1, 1]; add('black', stick(a + [.05 * c.guard, 0, -.012], b + [0, 0, -.010], .014, .012, [0, 0, 1.]))
    if c.worn:                                            # a key along two doors, and a cat was here: over the wing, the bonnet and the glass to the roof
        for y, a, b in ((.645, .80, -.62), (.632, .30, -.35)): beside('clear', line([on('beside', z, y + .012 * np.sin(5 * z)) for z in np.linspace(a, b, 12)], wide=.0028, lift=.0012))
        top = two(hood); lie = LinearNDInterpolator(top[:, [0, 2]], top[:, 1]); glass = s.pane[:, :6].reshape(-1, 3); glass = two(glass[glass[:, 1] > .5]); up = LinearNDInterpolator(glass[:, [0, 2]], glass[:, 1])
        for k in range(11):
            z, x = c.hood.x1 - .22 - .145 * k, -wall * (.52 - .045 * k) + .032 * (-1) ** k; q = lambda a, b: np.array([x + a, np.nanmax([float(lie(x + a, z + b)), float(up(x + a, z + b)), 0]), z + b]); at = q(0, 0); n = np.cross(q(0, -.02) - q(0, .02), q(.02, 0) - q(-.02, 0))
            if at[1] > .5: add('clean', join([disc(q(a, b), n * np.sign(n[1]), r, .0016, e, f) for a, b, r, e, f in ((0, 0, .0125, 7, .8), (-.015, -.014, .0055, 5, 1.2), (-.0055, -.021, .0058, 5, 1.2), (.0055, -.021, .0058, 5, 1.2), (.015, -.014, .0055, 5, 1.2))]))
    z = c.tail; add('under', pipe(smooth([(-.42, .22, z + .07), (-.42, .225, z + .25), (-.30, .25, z + .6), (0, .26, 0)], 9), [.022] * 9, 7)); add('under', stick((-.62, .27, c.zr), (.62, .27, c.zr), .09, .07)); add('under', stick((-.38, .245, z + .20), (-.38, .245, z + .64), .24, .12))
    if c.aerial is not None: y, z = float(c.roof(c.aerial)), c.aerial; add('black', pipe([(0, y, z), (0, y + .10, z - .07), (0, y + .24, z - .165)], [.007, .0035, .002], 5))
    x = c.X - .028 - c.tyre / 2; wheels = []
    for z, steer in ((c.zf, c.steer), (c.zr, 0)):
        for side in (1, -1): m = turn(UP, steer); wheels.append(((side * x, z), [(k, Part(q.p * [side, 1, 1] @ m.T + [side * x, c.R - .012, z], q.n * [side, 1, 1] @ m.T)) for k, q in wheel(c.R, c.tyre, c.rim, c.slots, c.wheel, c.around, hidden=side == wall)]))
    # in the rules: the body up to the edge of the bonnet, the bonnet, the glass, the cabin, the roof, the wheels
    net, belt = s.net, s.net[-1]; low = float(belt[0, 1]) - .015; body = net[(net[..., 1] < low)]; solid = [slab(two(body * [1, 0, 1] + [0, low, 0]), low - c.sill, 0)]
    solid += planes(hood, .22, .10, 4); front = next(k for k, q in enumerate(c.columns) if q[4] == 'paint')
    pane = s.pane; behind = lambda q, e: longer(longer(slab(two(q), .30), e, .06), -e, .05); glass = behind(pane[1:, :front + 1], 1); solid.append(glass); solid.append(slab(two(belt[[k for k in range(len(belt)) if (c.tail + .5 if c.boot else -9) < belt[k, 2] < c.cowl]]), .30, 0))
    if c.boot: solid += planes(boot, .22, .10, 2) + [behind(pane[1:, -(front + 1):], -1)]
    low, top = float(pane[0, 9, 1]), float(pane[-1, 9, 1]) - .01
    for a, b in ((low, (low + top) / 2), ((low + top) / 2, top)):                                                             # the cabin in two steps, no wider than it is drawn half way up each
        row = np.array([[np.interp((a + b) / 2, pane[:, k, 1], pane[:, k, i]) for i in range(3)] for k in range(pane.shape[1])]); lead, back = (np.interp(b - .03 * glass[2], pane[:, k, 1], pane[:, k, 2]) - e * .32 * glass[2] for k, e in ((0, 1), (-1, -1)))      # a nose behind the glass, or it stops the cat that comes up there
        row[:, 2] = np.clip(row[:, 2], back if c.boot else -9, lead); solid.append(slab(two(row * [1, 0, 1] + [0, b, 0]), b - a, 0))
    *roof, edge = planes(s.top[:, :-1], .12, least=0); solid += [*roof, longer(edge, 1, .02)]
    for (x, z), _ in wheels: solid.append(slab([(x + i * c.tyre / 2, c.sill + .02, z + e * (c.R - .03)) for i in (-1, 1) for e in (-1, 1)], c.sill + .02, 0))
    return s.parts() + more, wheels, solid, (c.nose - c.tail, 2 * c.X, float(c.roof(-.5)))

# ================ two wheels
def loft(rings, axis=2, n=2.8, around=16, x=0.):
    """A soft body along an axis (1 up, 2 ahead): rings of where it is, how high (or how far ahead), half the width and half the height; n: 2 is round, more is boxy."""
    r = np.asarray(rings, float); a = np.arange(around + 1) / around * 2 * np.pi; round_ = lambda v: np.sign(v) * np.abs(v) ** (2 / n); p = np.zeros((len(r), around + 1, 3)); p[..., 0] = x + r[:, 2:3] * round_(np.cos(a)); p[..., 3 - axis] = r[:, 1:2] + r[:, 3:4] * round_(np.sin(a)); p[..., axis] = r[:, :1]; p[:, -1] = p[:, 0]
    mid = p[:, :-1].mean(1, keepdims=True); w = np.concatenate([p[:, -2:-1], p, p[:, 1:2]], 1); N = np.cross(w[:, 2:] - w[:, :-2], np.gradient(p, axis=0)); N = unit(N * np.sign((N * (p - mid)).sum(-1, keepdims=True))); end = np.eye(3)[axis] * np.sign(r[-1, 0] - r[0, 0])
    return join([grid(p, N), grid([np.broadcast_to(mid[0], p[0].shape), p[0]], -end), grid([np.broadcast_to(mid[-1], p[0].shape), p[-1]], end)])
def round_wheel(z, R, W, k, spokes, hub=.035, around=20):  # seen from both sides
    lie = np.stack([[0, 0, 1.], [1., 0, 0], [0, 1., 0]], 1); h = W / 2; made = [('tyre', turned([(k, -h + .01), (R - .022, -h), (R, -h * .5), (R, h * .5), (R - .022, h), (k, h - .01)], around, 50)), ('rim', turned([(k, h - .012), (k - .02, h - .02), (k - .02, .02 - h), (k, .012 - h)], around)), ('iron', turned([(0, -h - .012), (hub, -h - .008), (hub, h + .008), (0, h + .012)], 10))]
    for i in range(spokes): a = i * 2 * np.pi / spokes; made.append(('rim', stick(np.array([np.cos(a), 0, np.sin(a)]) * hub * .8, np.array([np.cos(a), 0, np.sin(a)]) * (k - .012), .026, .022)))
    return [(kind, Part(np.where(np.arange(3) == 1, np.maximum(q.p @ lie.T, -R + .006), q.p @ lie.T) + [0, R - .006, z], q.n @ lie.T)) for kind, q in made]
def guard(z, y, r, a, b, w=.062):                         # a strip over a wheel, from one angle to another
    t = np.radians(np.linspace(a, b, 9))[:, None]; x = np.array([-1, -.8, 0, .8, 1.]); R = r - np.array([.022, .004, 0, .004, .022]); p = np.stack([np.broadcast_to(x * w, (9, 5)), y + R * np.sin(t), z + R * np.cos(t)], -1); n = np.stack([np.broadcast_to(x * .6, (9, 5)), np.sin(t) * np.ones(5), np.cos(t) * np.ones(5)], -1); return join([grid(p, n), grid(p - n * .003, -n)])
def bars(half, y, z, high, back):                          # handlebar, grips and brake levers
    pipes = [('black', pipe(smooth([(-half, y, z - back), (-half * .55, y + high, z - back * .3), (0, y, z), (half * .55, y + high, z - back * .3), (half, y, z - back)], 13), .012, 7))]
    for i in (1, -1): a, b = np.array([i * half, y, z - back]), np.array([i * half * .66, y + high * .8, z - back * .5]); pipes += [('rubber', pipe([b, a], .018, 8)), ('steel', pipe([b + [0, 0, .015], a * [.95, 1, 1] + [0, -.012, .052]], .005, 5))]
    return pipes
def leaning(parts, tops, by=.13):                         # on its side stand, to the left
    m = np.stack([[np.cos(by), -np.sin(by), 0], [np.sin(by), np.cos(by), 0], [0, 0, 1.]], 1); return [(k, q.moved(m=m)) for k, q in parts], [slab(np.asarray(p, float) @ m.T, *more) for p, *more in tops]
def flat(x, y, a, b): return [(i * x, y, z) for i in (-1, 1) for z in (a, b)]
def scooter(box):
    """1.90 by .72 by 1.10 without its mirrors, seat at .80. box: how big the case behind the seat is, and of what."""
    def made(wall, number):
        R, zf, zr = .24, .655, -.625; w, h, d, kind = box; low, back = .875, -.665 - d / 2; parts = round_wheel(zf, R, .10, .168, 5) + round_wheel(zr, R, .115, .160, 5, .05)
        parts += [('paint', loft([(-.945, .705, .03, .025), (-.92, .70, .07, .05), (-.80, .665, .125, .095), (-.56, .60, .158, .14), (-.28, .55, .168, .185), (-.08, .50, .158, .215), (0, .47, .13, .19)])), ('paint', loft([(.22, .43, .14, .045), (.30, .46, .205, .07), (.50, .49, .228, .085), (.70, .48, .205, .09), (.84, .455, .15, .08), (.93, .43, .085, .055), (.975, .415, .05, .035)], 1)),
                  ('paint', block((0, .285, .22), (.36, .075, .52), .025)), ('rubber', block((0, .327, .20), (.29, .012, .36), .004)), ('black', block((0, .33, -.30), (.22, .20, .50), .05)), ('iron', block((.10, .27, -.47), (.085, .15, .46), .035)), ('paint', guard(zf, R, .272, -12, 140)), ('black', guard(zr, R, .280, 40, 185, .07)),
                  ('seat', loft([(.06, .735, .07, .028), (.02, .742, .115, .045), (-.20, .745, .140, .050), (-.35, .752, .146, .056), (-.41, .782, .146, .066), (-.60, .79, .138, .062), (-.68, .79, .09, .04)], n=3.6)), ('paint', block((0, 1.0, .415), (.25, .14, .16), .05)), ('clear', block((0, .995, .492), (.18, .085, .02), .009)), ('black', block((0, 1.068, .36), (.17, .03, .11), .012)),
                  ('red', block((0, .672, -.942), (.17, .052, .03), .012)), ('iron', pipe(smooth([(-.10, .20, -.28), (-.15, .22, -.42), (-.168, .29, -.58), (-.172, .335, -.86)], 9), np.interp(np.arange(9), [0, 3, 5, 8], [.018, .024, .052, .050]), 10)), ('steel', stick((-.172, .335, -.905), (-.172, .337, -.93), .03, .03)), ('steel', pipe([(.13, .30, -.62), (.12, .56, -.52)], .020, 7)),
                  ('black', stick((0, .64, -.90), (0, .43, -.985), .10, .02, [0, 0, 1.])), ('iron', pipe([(.10, .20, .06), (.245, .034, .02)], .011, 6))] + bars(.34, 1.02, .39, .025, .09)
        parts += plate(number, (0, .49, -.993), turn([0, 1, 0], np.pi) @ turn([1, 0, 0], .30), (.17, .17))
        for i in (1, -1):
            m = turn(UP, .10 * i); parts += [('iron', pipe([(i * .062, R, zf), (i * .05, .62, .52)], .017, 7)), ('amber', block((i * .115, .672, -.915), (.07, .042, .035), .012)), ('amber', block((i * .155, .80, .515), (.075, .035, .03), .012)), ('black', pipe([(i * .17, 1.06, .355), (i * .245, 1.20, .33)], .005, 5)), ('black', block((i * .275, 1.235, .33), (.135, .082, .024), .012, m=m)), ('glass', grid([[(i * .275 - .058, 1.200, .3165), (i * .275 + .058, 1.200, .3165)], [(i * .275 - .058, 1.270, .3165), (i * .275 + .058, 1.270, .3165)]], (0, 0, -1)))]
            parts.append(('iron', stick((i * .09, low - .012, -.56), (i * .09, low - .012, back - d * .3), .02, .018))); parts.append(('iron', stick((i * .09, low - .02, -.80), (i * .06, .74, -.76), .016, .016)))
        parts += case(back, low, w, h, d, kind); tops = [(flat(.17, .50, -.86, .84), .50, 0), (flat(.16, .74, -.90, 0), .30, 0), (flat(.21, .97, .40, .57), .60, 0), (flat(.13, .795, -.37, .05), .12), (flat(.13, .853, -.66, -.37), .12), (flat(w / 2 - .01, low + h, back - d / 2 + .01, back + d / 2 - .01), h)]
        parts, tops = leaning(parts, tops); return parts, [((0, zf), []), ((0, zr), [])], tops, (1.90 + max(0, d - .28), .74, 1.12)
    return made
def case(z, low, w, h, d, kind):                          # a box for what is brought: a lid with an edge, a strip that shines back
    y = low + h * .72; q = [(kind, block((0, low + h * .36, z), (w, h * .72, d), .018)), (kind, block((0, y + h * .14, z), (w + .012, h * .28 - .004, d + .012), .022)), ('dark', block((0, y - .001, z), (w - .004, .008, d - .004), .001)), ('black', block((0, y, z - d / 2 - .006), (.06, .05, .014), .004))]
    for at, n, a in (((0, 0, -d / 2), (0, 0, -1), (w * .42, 0, 0)), ((w / 2, 0, 0), (1, 0, 0), (0, 0, d * .42)), ((-w / 2, 0, 0), (-1, 0, 0), (0, 0, d * .42))): p, a = np.array(at) + [0, low + h * .30, z] + np.array(n) * .0015, np.array(a); q.append(('clear', grid([[p - a - [0, .018, 0], p + a - [0, .018, 0]], [p - a + [0, .018, 0], p + a + [0, .018, 0]]], n)))
    return q
def bicycle(wall, number):
    """An electric delivery bicycle with small fat wheels: 1.62 by .64 by 1.12, saddle at .95. It has a plate of its own since August 2024, whose look is not known to us: left out."""
    R, zf, zr = .255, .53, -.50; parts = round_wheel(zf, R, .075, .190, 6) + round_wheel(zr, R, .075, .190, 6, .075); two_ = lambda kind, *line, r=.012, n=6: [(kind, pipe([np.array(p) * [i, 1, 1] for p in line], r, n)) for i in (1, -1)]
    parts += [('paint', pipe([(0, .59, .405), (0, .87, .325)], .027, 9)), ('paint', pipe(smooth([(0, .70, .375), (0, .50, .19), (0, .355, .02), (0, .31, -.09)], 8), .046, 10, .8)), ('paint', pipe([(0, .29, -.06), (0, .63, -.17)], .024, 8)), ('steel', pipe([(0, .62, -.167), (0, .90, -.255)], .015, 7)), ('black', block((0, .47, -.215), (.085, .33, .085), .02, m=turn([1, 0, 0], -.31))),
              ('seat', loft([(.02, .918, .014, .010), (-.05, .922, .026, .018), (-.18, .926, .072, .026), (-.28, .930, .100, .032), (-.345, .930, .088, .028), (-.36, .930, .05, .016)], n=2.4)), ('black', pipe([(0, .86, .328), (0, 1.055, .275)], .017, 7)), ('black', block((0, 1.10, .265), (.085, .055, .022), .008, m=turn([1, 0, 0], -.7))), ('black', block((0, .93, .365), (.065, .065, .05), .015)), ('clear', disc((0, .93, .3905), (0, 0, 1), .026, .001, 10)),
              ('black', guard(zf, R, .282, 20, 170, .045)), ('black', guard(zr, R, .282, 25, 175, .045)), ('iron', stick((-.055, .30, -.05), (-.055, .30, -.049), .15, .15)), ('iron', pipe([(-.085, .30, -.05), (-.085, .20, .085)], .010, 5)), ('iron', pipe([(.085, .30, -.05), (.085, .40, -.185)], .010, 5)), ('rubber', block((-.135, .195, .09), (.095, .022, .07), .006)), ('rubber', block((.135, .405, -.19), (.095, .022, .07), .006)),
              ('iron', stick((-.06, .335, -.05), (-.06, .290, zr), .014, .012)), ('iron', stick((-.06, .265, -.05), (-.06, .222, zr), .014, .012)), ('iron', pipe([(.07, .28, -.30), (.215, .029, -.34)], .010, 6)), ('red', block((0, .585, -.80), (.07, .035, .02), .006))] + bars(.31, 1.07, .27, .015, .11)
    parts += two_('iron', (.052, R, zf), (.050, .59, .405), r=.014) + two_('paint', (.045, .31, -.09), (.060, R, zr)) + two_('paint', (.030, .58, -.155), (.060, .265, zr)) + two_('iron', (.075, .60, -.20), (.075, .60, -.79), r=.008, n=5) + two_('iron', (.075, .60, -.70), (.066, .27, zr), r=.007, n=5) + [('iron', stick((-.075, .60, z), (.075, .60, z), .014, .010)) for z in (-.24, -.50, -.78)]
    parts += case(-.59, .61, .40, .36, .40, 'black'); tops = [(flat(.05, .62, -.74, .77), .62, 0), (flat(.05, .87, .24, .44), .30, 0), (flat(.075, .955, -.35, -.10), .12, 0), (flat(.19, .97, -.78, -.40), .36)]
    parts, tops = leaning(parts, tops, .11); return parts, [((0, zf), []), ((0, zr), [])], tops, (1.62, .68, 1.10)

# ================ the street
def points(parts, m, at, paint, seed):
    """Triangles in the frame of a car, as points of the street: place, normal, colour and shine. mend.py gives them their light."""
    out = []
    for kind, q in parts:
        rgb, shine = paint if kind == 'paint' else (paint[0] * .62, paint[1]) if kind == 'clean' else LOOK[kind]; k = q.p.shape[:2]; c = np.broadcast_to(np.asarray(rgb, float), (*k, 3)); g = np.full(k, float(shine))
        if kind not in ('under', 'tyre', 'ink', 'dark', 'clean'):  # dust lies on top, and the road is thrown up from below
            dull = noise(q.p * 4, seed) * .6 + noise(q.p * 13, seed + 1) * .4; dust = soft(.35, .95, q.n[..., 1]) * (.06 + .30 * dull) * (.25 if kind == 'glass' else .5 if kind != 'paint' else 1); mud = (1 - soft(.16, .62, q.p[..., 1])) * (.12 + .55 * dull); c = mix(mix(c, DUST, dust), MUD, mud); g = g * (1 - .55 * np.maximum(dust * 1.2, mud))
        r = np.zeros(k, DOT); s8 = lambda v: np.clip(np.round(v * 127), -127, 127); P, N = q.p @ m.T + at, q.n @ m.T; T = unit(np.cross(np.where(np.abs(N[..., 1:2]) > .9, [1., 0, 0], UP), N))
        r['p'] = P.round(5); r['n'][..., :3], r['t'][..., :3], r['b'][..., :3] = s8(N), s8(T), s8(np.cross(N, T)); r['n'][..., 3] = 127; r['c'][..., 3] = 255; r['e'][..., 1] = g.round(3)
        r['c'][..., :3] = np.round(255 * np.sqrt(np.clip(c / (1 - .11 * (1 - soft(.3, .6, g)))[..., None], 0, 1))); out.append(r)           # the shader darkens what is dull by that much
    return np.concatenate(out).reshape(-1)
def packed(rows):
    one, f = np.unique(rows.view('V44'), return_inverse=True); f = f.reshape(-1, 3); return one.view(DOT).copy(), f[(f[:, 0] != f[:, 1]) & (f[:, 1] != f[:, 2]) & (f[:, 0] != f[:, 2])].astype('<u4')

class Street:
    """What is drawn there already, and how something finds its place beside a wall."""
    def __init__(s, m, rules):
        tris = {n: v['p'][i].astype(float) for n, (v, i) in m.parts.items() if '.cars' not in n and not n.startswith('hill')}; s.floor = np.concatenate([q for n, q in tris.items() if n.startswith('ground')]); s.rest = np.concatenate([q for n, q in tris.items() if n.split('.')[0] not in ('ground', 'grass', 'leaf')]); s.rules = rules; s.taken = []
        s.keep = [(*d[:2], .95) for d in rules['doors']] + [(*q, .40) for q in rules['streets']]                            # room to go in and out, and the middle of every lane
    def ground(s, q):                                     # how high the drawn street is
        a, b, c = s.floor.transpose(1, 0, 2); out = []; D = (b[:, 2] - c[:, 2]) * (a[:, 0] - c[:, 0]) + (c[:, 0] - b[:, 0]) * (a[:, 2] - c[:, 2]); D = np.where(np.abs(D) < 1e-12, 1e-12, D)
        for x, z in np.reshape(q, (-1, 2)): u, v = ((b[:, 2] - c[:, 2]) * (x - c[:, 0]) + (c[:, 0] - b[:, 0]) * (z - c[:, 2])) / D, ((c[:, 2] - a[:, 2]) * (x - c[:, 0]) + (a[:, 0] - c[:, 0]) * (z - c[:, 2])) / D; k = (u > -1e-6) & (v > -1e-6) & (u + v < 1 + 1e-6); out.append((u * a[:, 1] + v * b[:, 1] + (1 - u - v) * c[:, 1])[k].max())
        return np.array(out)
    def stands(s, near, tall):                            # points on everything drawn within 6 m that is as high as this thing
        y = s.ground([near])[0]; lo, hi = s.rest.min(1), s.rest.max(1); q = s.rest[(np.abs((lo + hi)[:, [0, 2]] / 2 - near).max(1) < 6 + (hi - lo)[:, [0, 2]].max(1) / 2) & (lo[:, 1] < y + tall + .1) & (hi[:, 1] > y + .06)]
        long = np.linalg.norm(q - np.roll(q, 1, 1), axis=2).max(1); n = np.clip(np.ceil(long / .05), 1, 160).astype(int); out = []
        for k in np.unique(n): i, j = np.meshgrid(np.arange(k + 1), np.arange(k + 1)); w = np.stack([i, j, k - i - j], -1)[i + j <= k] / k; out.append(np.einsum('kc,tcx->tkx', w, q[n == k]).reshape(-1, 3))
        p = np.concatenate(out); return p[(np.abs(p[:, [0, 2]] - near).max(1) < 6) & (p[:, 1] < y + tall + .1) & (p[:, 1] > y + .06)]
    def beside(s, name, near, ahead, size, wall, gap):
        """The place nearest to `near` where a thing of this size stands a gap from the wall and meets nothing. ahead: the way it looks; wall: 1 left of it, -1 right."""
        long, wide, tall = size; near = np.asarray(near, float); F = unit(np.asarray(ahead, float)); out = -wall * np.array([F[1], -F[0]]); p = s.stands(near, tall)[:, [0, 2]] - near; u, w = p @ F, p @ out
        for slide in sorted(np.arange(-40, 41) * .05, key=abs):
            k = np.abs(u - slide) < long / 2 + .22; back = w[k & (w < 0)]; face = back.max() if len(back) else -9; off = face + gap + wide / 2; at = near + F * slide + out * off
            if abs(off) > .45 or (k & (w > face + .01) & (w < off + wide / 2 + .25)).any(): continue
            clear = lambda x, z, r: np.hypot(max(abs((np.array([x, z]) - at) @ F) - long / 2, 0), max(abs((np.array([x, z]) - at) @ out) - wide / 2, 0)) >= r
            if not all(clear(*q) for q in s.keep) or not all(abs((c - at) @ F) > (long + l) / 2 + .28 or np.hypot(*(c - at)) > 8 for c, l in s.taken): continue
            s.taken.append((at, long)); return at, F
        sys.exit(f'no room for {name} near {near}: nothing written')
    def seat(s, at, F, feet):
        """A frame that lies as the street does under the feet, (left, ahead) each, and how far each foot must still come down or go up."""
        L = np.array([F[1], -F[0]]); L = np.array([[F[1], -F[0]], F]); q = np.asarray(feet, float); h = s.ground(q @ L + at); A = np.c_[q, np.ones(len(q))] if len(q) > 3 else np.c_[0 * q[:, 0], q[:, 1], np.ones(len(q))]; k = np.linalg.lstsq(A, h, rcond=None)[0]
        Z = unit(np.array([F[0], k[1], F[1]])); X = np.array([L[0][0], k[0], L[0][1]]); X = unit(X - Z * (X @ Z)); return np.stack([X, np.cross(Z, X), Z], 1), np.array([at[0], k[2], at[1]]), h - A @ k

def rule(top, m, at):                                     # a top in the frame of a car, as one of the `blocks` of Nahlaot.json
    p, thick, carries, _ = top; q = p @ m.T + at; mid = q.mean(0); k = np.linalg.lstsq(np.c_[(q - mid)[:, [0, 2]], np.ones(len(q))], q[:, 1], rcond=None)[0]; return [round(float(k[2]), 3), round(float(thick), 3), round(float(k[0]), 4) + 0., round(float(k[1]), 4) + 0., int(carries), *(round(float(v), 3) for v in q[:, [0, 2]].ravel())]

WHITE, SILVER, GREY, GOLD, NIGHT, BROWN = (seen(.87, .87, .84), .66), (seen(.66, .67, .68), .68), (seen(.36, .37, .39), .70), (seen(.68, .63, .53), .66), (seen(.13, .15, .19), .72), (seen(.25, .19, .16), .70)
FAR = dict(fine=4, around=12, lampx=(0, .36, .42, .60), levels=(.185, .235, .40, .57, .585, .66, .775, .90), rise=(0, .05, .075, .5, .895, .92, 1))                                          # seen from 14 m and more: nobody gets there
def rows_():
    """road, name, shape, paint, number, about where, the way it looks, the side of its wall, how far from it. A cat has room behind each."""
    west, tavor, natsiv, shomron = (.107, -.994), (-.9925, .122), (-.998, .057), (-.06, -.998)
    return [(0, 'the white hatchback', hatch(), WHITE, '615-27-398', (-27.4, -23.4), west, 1, .36),
            (0, 'the silver hatchback', hatch(bumper='paint', strip=False, slots=(6, .30), aerial=None), SILVER, '84-206-93', (-27.0, -27.4), west, 1, .36),
            (0, 'the old saloon', saloon(worn=True), GOLD, '27-318-49', (-26.7, -33.1), (.079, -.997), 1, .36),
            (0, 'the scooter with a box', scooter((.42, .40, .42, 'white')), NIGHT, ('358', '41-672'), (-29.3, 8.4), (.02, -1), 1, .25),
            (0, 'the bicycle', bicycle, NIGHT, None, (-29.2, 5.9), (.05, -1), 1, .22),
            (0, 'the grey scooter', scooter((.36, .25, .33, 'black')), GREY, ('64', '205-97'), (-28.8, -.4), (.08, -1), 1, .25),
            (1, 'the van', van(), WHITE, '284-61-573', (12.2, 40.6), tavor, 1, .36),
            (1, 'the brown hatchback', hatch(aerial=None), BROWN, '39-752-46', (6.6, 41.3), tavor, 1, .36),
            (1, 'the white saloon', saloon(bumper='paint', strip=False, slots=(5, .32)), WHITE, '473-80-659', (-6.5, 42.2), natsiv, 1, .36),
            (1, 'the grey hatchback', hatch(bumper='paint', slots=(8, .24)), GREY, '592-14-786', (-12.9, 42.6), natsiv, 1, .36),
            (2, 'the grey saloon', saloon(bumper='paint', aerial=-.93, **FAR), GREY, '148-93-561', (59.7, 9.9), shomron, -1, .36),
            (2, 'the last hatchback', hatch(**FAR), WHITE, '51-467-92', (59.9, 14.4), shomron, -1, .36)]
RED = ([-23.6, .9, -48.2], [-21.3, 2.6, -43.9])           # where the sports car of the web game stands

if __name__ == '__main__':
    check = '--check' in sys.argv; mesh, file = [a for a in sys.argv[1:] if a != '--check']; m = mend.Mesh(mesh); rules = json.load(open(file)); posts = len(rules['solids']); gone = 0
    rules['solids'] = [q for q in rules['solids'] if not (RED[0][0] < q[0] < RED[1][0] and RED[0][2] < q[2] < RED[1][2])]
    for name in [n for n in m.parts if n.startswith('plain.near')]:
        v, i = m.parts[name]; P = v['p'][i].astype(float); near = np.flatnonzero((np.abs(P.mean(1) - np.mean(RED, 0)) < 3).all(1))
        if len(near): of = mend.joined(P[near]); part = np.array([(P[near[of == k]].reshape(-1, 3) > RED[0]).all() and (P[near[of == k]].reshape(-1, 3) < RED[1]).all() for k in range(of.max() + 1)]); drop = np.zeros(len(i), bool); drop[near[part[of]]] = True; gone += int(drop.sum())
        if len(near) and drop.any(): m.drop(name, drop)
    old = {n: m.parts.pop(n) for n in list(m.parts) if '.cars' in n}; m.touched += [v['p'] for v, _ in old.values()]; street = Street(m, rules); new, solid, log = {}, [], []
    for k, (road, name, c, paint, number, near, ahead, wall, gap) in enumerate(rows_()):
        parts, wheels, tops, size = car(c, wall, number) if isinstance(c, Spec) else c(wall, number); at, F = street.beside(name, near, ahead, size, wall, gap); M, at, sag = street.seat(at, F, [w for w, _ in wheels])
        skin = np.concatenate([q.p.reshape(-1, 3) for _, q in parts] + [q.p.reshape(-1, 3) + [0, float(d), 0] for (_, w), d in zip(wheels, sag) for _, q in w]); skin = np.unique(skin[skin[:, 1] < .03].round(4), axis=0); low = skin @ M.T + at; low = low[:, 1] - street.ground(low[:, [0, 2]]); air = max(abs(low[np.hypot(*(skin[:, [0, 2]] - f).T) < .3].min()) for f, _ in wheels); worst = max(t[3] for t in tops if t[2])
        if air > .01 or worst > .02: sys.exit(f'{name}: a tyre {air * 100:.1f} cm off the street, a top {worst * 100:.1f} cm off what is drawn: nothing written')
        rows = [points(parts, M, at, paint, 17 * k)] + [points(w, M, at + M[:, 1] * float(d), paint, 17 * k) for (_, w), d in zip(wheels, sag) if w]; new.setdefault(road, []).extend(rows); solid += [rule(t, M, at) for t in tops]
        log.append(f'{name}: at {at[0]:.2f}, {at[2]:.2f}, {sum(len(r) for r in rows) // 3} triangles, its tops within {worst * 100:.1f} cm, its tyres within {air * 1000:.0f} mm of the street')
    made = {f'plume.near.cars{road}': packed(np.concatenate(r)) for road, r in new.items()}; bare = lambda v: (v['p'].tobytes(), v['n'].tobytes(), v['c'][:, :3].tobytes(), v['e'][:, 1].tobytes())
    same = not gone and posts == len(rules['solids']) and rules.get('cars') == solid and sorted(old) == sorted(made) and all(bare(old[n][0]) == bare(v) and (old[n][1] == f).all() for n, (v, f) in made.items()); print('\n'.join(log)); print(sum(len(f) for _, f in made.values()), 'triangles')
    if check: sys.exit(0 if same else 'the file is not what this tool draws: run it without --check')
    if same: print('nothing to do'); sys.exit()
    for n, (v, f) in made.items(): m.parts[n] = [v, f]; m.fresh[n] = 0; m.touched.append(v['p'])
    m.finish(); light = os.path.join(os.path.dirname(file), 'ground_light.png'); px = np.array(Image.open(light)); n = len(px); at = (np.arange(n) + .5) / n * 124 - 62                # the shade on the street, as in bake.cpp:
    near = np.zeros((n, n), bool); q = np.floor((np.concatenate(m.touched)[:, [2, 0]] + 62) / 124 * n).astype(int); q = q[((q >= 0) & (q < n)).all(1)]; near[q[:, 0], q[:, 1]] = True; near = binary_dilation(near, np.ones((3, 3)), 9)      # 1.4 m round all that came or went
    q = np.argwhere(near); a = np.zeros(len(q), [('p', '<f4', 3), ('n', '<f4', 3), ('rays', '<i4'), ('seed', '<i4')]); xz = np.stack([at[q[:, 1]], at[q[:, 0]]], 1); a['p'] = np.stack([xz[:, 0], mend.Place(file).ground(xz), xz[:, 1]], 1); a['n'] = UP; a['rays'] = 100; a['seed'] = q[:, 0] * n + q[:, 1]
    px[q[:, 0], q[:, 1], :2] = np.round(255 * np.sqrt(np.clip(m.trace('light', m.soup('leaf', 'hill', 'grass')[0], a, '<f4').reshape(-1, 2), 0, 1))); Image.fromarray(px).save(light, optimize=True)
    rules['cars'] = solid; json.dump(rules, open(file, 'w'), separators=(',', ':'))
