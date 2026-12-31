"""The loose things of the yard -> Data/Places/loose.things

    python3 ios/tools/loose.py            (needs what sculpt.py needs, and a C++ compiler for shade.cpp)

What rolls, what tips and what hangs, at real sizes; Gameplay/Loose.swift gives them their weight. A thing
stands on its own zero, its foot in the middle; a hanging one swings about a point CORD metres above it.
Measured from, in cm (width x depth x height):
  chair     53 x 57 x 81, seat 43: a stacking armchair, webstaurantstore.com 383US282304. The seat here is 47, as the rules have it
  jug       17 x 17 x 30.5: a water pitcher, West Bank, collection.internationalfolkart.org/objects/25985
  bucket    30 high, 31 across the top, 22 at the foot: 12 litres
  drum      58 across, 88 high: the common 200 litre drum; a wooden lid brings it to the 90 a cat stands on
  football  22 across, an orange 7.4
The size of a flower pot, a fruit crate and a yard lamp is judged, not measured.
"""
import numpy as np
from workshop import *

CORD = {'jug': .55, 'lamp': .45, 'sign': .50}               # as long as Loose.swift hangs them in the yard

# ---- balls: an orange with pores and a green star where the stalk was; a football of 12 black and 20 white patches
def sphere(n):                                              # a cube blown up to a ball: even points, no poles
    p, f = [], []
    for axis in range(3):
        for s in (1, -1):
            a = np.tan(np.linspace(-np.pi / 4, np.pi / 4, n + 1)); u, v = np.meshgrid(a, a); q = np.zeros((n + 1, n + 1, 3)); q[..., axis] = s; q[..., (axis + 1) % 3] = u * s; q[..., (axis + 2) % 3] = v
            k = sum(len(x) for x in p); p.append(q.reshape(-1, 3)); i = np.arange(n)[:, None] * (n + 1) + np.arange(n) + k; i = i.ravel()
            f += [np.stack([i, i + 1, i + n + 2], 1), np.stack([i, i + n + 2, i + n + 1], 1)]
    return unit(np.concatenate(p)), np.concatenate(f)
def ball(name, n, look):                                    # look: directions -> colour, radius
    d, f = sphere(n); rgb, r = look(d); p = d * r[:, None]; g = np.cross(p[f[:, 1]] - p[f[:, 0]], p[f[:, 2]] - p[f[:, 0]]); m = np.zeros_like(p); same = np.unique(d.round(6), axis=0, return_inverse=True)[1].ravel()
    for k in range(3): np.add.at(m, same[f[:, k]], g)
    t = Thing(name).add('plain', Part(p[f], m[same][f]), lambda *_: rgb[f]); return t.pieces(np.full((len(f), 3), .72))      # it turns: every side sees the same sky
rng = np.random.default_rng(3); PORES = rng.normal(0, 38, (3, 5))
def peel(d):
    pores = np.sin(d @ PORES).mean(1); top = np.arccos(np.clip(d[:, 1], -1, 1)); a = np.arctan2(d[:, 2], d[:, 0]); star = np.clip((.17 + .05 * np.cos(5 * a) - top) / .05, 0, 1)[:, None]
    return np.array([.83, .29, .02]) * (1 + .07 * pores[:, None]) * (1 - star) + np.array([.12, .2, .04]) * star, .037 * (1 + .006 * pores - .05 * np.exp(-(top / .16) ** 2))
def patches(d):
    g = (1 + 5 ** .5) / 2; ico = unit(np.array([(0, s, t * g) for s in (1, -1) for t in (1, -1)] + [(s, t * g, 0) for s in (1, -1) for t in (1, -1)] + [(t * g, 0, s) for s in (1, -1) for t in (1, -1)], float))
    faces = unit(np.array([ico[i] + ico[j] + ico[k] for i in range(12) for j in range(i) for k in range(j) if min(ico[i] @ ico[j], ico[j] @ ico[k], ico[i] @ ico[k]) > .4]))
    H = np.concatenate([d @ ico.T / .9393, d @ faces.T / .9151], 1); two = np.sort(H, 1)[:, -2:]; black = (H.argmax(1) < 12)[:, None]; seam = np.clip(1 - (two[:, 1] - two[:, 0]) / .022, 0, 1)   # how near each patch's plane is: the highest one is the patch
    dust = (.86 + .2 * noise(d * 3.1, 7))[:, None]; return np.where(black, [.035, .035, .04], np.array([.74, .72, .67]) * dust) * (1 - .55 * seam[:, None]), .11 * (1 - .012 * seam)

# ---- clay
CLAY, SALT = [.56, .30, .175], [.70, .60, .49]
def earthen(rgb, wet=0.0):                                  # fired unevenly, white with salt where water comes through
    base = worn(rgb, grain=.13, size=11, dirt=.5, grime=(.20, .12, .08), edge=[.66, .42, .28], edges_=.6)
    return lambda p, n, e, sky: mix(base(p, n, e, sky), SALT, wet * soft(.42, .8, noise(p * [9, 14, 9], 21)) * (1 - soft(.05, .75, p[..., 1] / max(p[..., 1].max(), .01))))
def jug():
    out = smooth([(.050, .004), (.066, .035), (.083, .085), (.0855, .125), (.074, .172), (.050, .208), (.0335, .232), (.031, .258), (.036, .285), (.042, .300)], 26)
    lines = []                                              # three combed lines round the shoulder
    for r, y in out: lines += [(r - .0014 * (.183 < y < .199 and i % 2), y) for i, y in ([(0, y)] if not .180 < y < .200 else [(i, y + i * .0024) for i in range(4)])]
    hollow = [(.0405, .3045), (.0375, .3035), (.031, .287), (.0255, .256), (.028, .232), (.044, .206), (.067, .170), (.078, .124), (.075, .085), (.058, .034), (.040, .012), (0, .010)]
    line = smooth([(.0405, .282), (.055, .291), (.079, .284), (.093, .255), (.092, .218), (.083, .187), (.0755, .166)], 16); wide = np.interp(np.linspace(0, 1, 16), [0, .16, .5, .84, 1], [.0165, .0115, .0098, .0115, .017])
    return turned([(0, .003), (.040, .003), (.043, 0), (.048, 0), *lines, *hollow], 44), pipe([(x, y, 0) for x, y in line], wide, 12, flat=.72)
def plant():                                                # a rosette: a rib, a tip that leans, two faces to a blade
    blades = []
    for k in range(32):
        a = k * 2.39996; u, v = np.array([np.cos(a), 0, np.sin(a)]), np.array([-np.sin(a), 0, np.cos(a)]); t = np.linspace(0, 1, 9)[:, None]; long, high = .185 - .0043 * k, .10 + .005 * k
        mid = u * (.016 + long * t ** 1.45) + UP * (.262 + high * t + .055 * np.sin(np.pi * t)) + v * .012 * np.sin(k) * t ** 2; w = .0025 + .030 * np.sin(np.pi * np.clip(t * .93 + .05, 0, 1)) ** .8
        p = np.stack([mid - v * w + UP * w * .34, mid, mid + v * w + UP * w * .34], 1); way = np.gradient(p, axis=0); over = np.gradient(p, axis=1); n = np.cross(way, over); n *= np.sign(n[..., 1:2].sum()); q = grid(p, n)
        blades.append(q + Part(q.p, -q.n))
    return join(blades)
def leaf(p, n, e, sky):
    far = np.hypot(p[..., 0], p[..., 2]) / .19; c = mix([.10, .22, .055], [.17, .30, .10], soft(.15, .8, far)); c = mix(c, [.36, .16, .09], .75 * soft(.82, 1.02, far)); return c * (.82 + .36 * noise(p * 31, 5))[..., None] * np.where(n[..., 1:2] < 0, .8, 1)
def pot():
    wall = [(0, .006), (.030, .006), (.034, 0), (.098, 0), (.106, .008), *smooth([(.110, .03), (.129, .13), (.146, .228)], 6), (.150, .230), (.166, .234), (.1705, .240), (.174, .286), (.1725, .296), (.166, .300), (.154, .299), (.149, .294), (.147, .262)]
    a = np.linspace(0, 2 * np.pi, 41); r = np.linspace(0, 1, 7)[:, None]; soil = np.stack([r * .149 * np.cos(a), .259 + .012 * (1 - r ** 2) + .006 * noise(np.stack([r * np.cos(a) * 9, r * 0 + a * 0, r * np.sin(a) * 9], -1), 3) * (r < .95), r * .149 * np.sin(a)], -1); soil[:, -1] = soil[:, 0]; k = np.gradient(soil, axis=0); m = np.cross(np.gradient(soil, axis=1), k); m[0] = UP
    t = Thing('pot').add('plaster', turned([*wall, (0, .250)], 44), earthen(CLAY, .6), scale=2.6, about=(0, 0)).add('plain', grid(soil, m * np.sign(m[..., 1:2] + 1e-9)), worn([.085, .052, .030], grain=.5, size=60)).add('plain', plant(), leaf)
    return t.pieces(t.sky())

# ---- plastic and tin
def bucket():
    wall = [(0, .010), (.096, .010), (.099, 0), (.108, 0), (.111, .006), *[(.1110 + .0375 * t, .006 + .262 * t) for t in (.2, .4, .6, .8)], (.1465, .254), (.1515, .257), (.1515, .263), (.1478, .266), (.1485, .280), (.156, .2815), (.1585, .287), (.158, .295), (.1545, .300), (.149, .2995), (.146, .294), (.1435, .262), *[(.1080 + .0355 * t, .012 + .25 * t) for t in (.75, .5, .25)], (.1075, .014), (0, .013)]
    t = Thing('bucket').add('plain', turned(wall, 44), worn([.075, .20, .40], grain=.16, size=14, dirt=.55, edge=[.34, .43, .55], edges_=.6, foot=.05, streak=.18, seed=4))
    for s in (-1, 1): t.add('plain', cutout([(-.017, 0), (.017, 0), (.017, .020), (.008, .030), (-.008, .030), (-.017, .020)], .007, .0015), worn([.075, .20, .40], seed=5), m=turn(UP, np.pi / 2), at=(s * .1595, .262, 0))
    f = np.linspace(0, np.pi, 25); lean = np.radians(67); wire = np.stack([.1665 * np.cos(f), .281 - .166 * np.sin(f) ** .9 * np.cos(lean), .166 * np.sin(f) ** .9 * np.sin(lean)], 1)       # nobody holds it: it lies against the side
    wire = np.vstack([[.150, .281, 0], wire, [-.150, .281, 0]]); grip = wire[10:17]; t.add('metal', pipe(wire, .0026, 6), [.42, .41, .39]).add('plain', pipe(grip, .0095, 10), worn([.05, .05, .055], grain=.3))
    return t.pieces(t.sky())
def drum():
    steel = worn([.13, .27, .33], grain=.22, size=6, dirt=.5, grime=(.20, .085, .035), edge=[.27, .11, .045], edges_=.9, foot=.14, streak=.75, seed=9); r, bead = .2845, lambda y: [(.2845, y - .016), (.2885, y - .009), (.2925, y), (.2885, y + .009), (.2845, y + .016)]
    wall = [(0, .016), (.276, .016), (.279, .002), (.286, 0), (.2915, .003), (.2915, .013), (r, .020), (r, .10), (r, .19), *bead(.30), (r, .39), (r, .49), *bead(.585), (r, .68), (r, .78), (r, .860), (.2915, .867), (.2915, .876), (.287, .879), (.280, .877), (.277, .866), (0, .866)]
    t = Thing('tank').add('plain', turned(wall, 56), lambda p, n, e, sky: mix(steel(p, n, e, sky), [.24, .095, .035], .8 * soft(.52, .74, noise(p * [7, 5, 7], 12)) * (soft(.25, .0, p[..., 1]) + soft(.70, .86, p[..., 1])).clip(0, 1)))
    planks, x0 = [.118, .124, .112, .121, .083], -.279                    # a round lid of planks, nailed on two battens: the cat stands on it, at .90
    for i, w in enumerate(planks):
        x1 = x0 + w - .004; a = [np.arcsin(np.clip(x / .283, -1, 1)) for x in (x0, x1)]; q = np.linspace(a[0], a[1], 7); edge = [(.283 * np.sin(b), .283 * np.cos(b)) for b in q]; board = [*edge, *[(x, -y) for x, y in edge[::-1]]]
        t.add('wood', cutout(board, .020, .0025, sharp=30), worn([.86, .74, .58], grain=.22, size=5, dirt=.5, edge=[.95, .86, .72], seed=20 + i), scale=20 + 3 * i, about=(0, 0, 1), m=turn([1, 0, 0], -np.pi / 2), at=(0, .890, 0)); x0 += w
    t.add('metal', pipe([(0, .10, .275), (0, .10, .300)], .017, 12), [.40, .26, .10]).add('metal', pipe([(0, .10, .285), (0, .10, .333), (0, .094, .342), (0, .068, .344)], .0105, 10), [.45, .30, .11]).add('metal', pipe([(0, .108, .318), (0, .128, .318)], .006, 8), [.40, .26, .10]).add('metal', pipe([(-.026, .131, .318), (.026, .131, .318)], .005, 8, flat=.6), [.45, .30, .11])
    return t.pieces(t.sky())
def lamp():
    tin = worn([.045, .11, .085], grain=.18, size=20, edge=[.02, .02, .02], edges_=.8, dirt=.4, grime=(.14, .07, .035), seed=2); top = CORD['lamp']
    shade = [(0, .118), (.016, .118), (.020, .112), (.021, .086), (.030, .078), (.066, .062), (.103, .036), (.110, .026), (.112, .020), (.109, .018), (.1065, .024), (.100, .032), (.064, .056), (.030, .071), (0, .073)]
    t = Thing('hanging-lamp').add('plain', turned(shade, 40), lambda p, n, e, sky: np.where(((n[..., 1] < -.2) & (np.hypot(p[..., 0], p[..., 2]) < .108))[..., None], np.array([.70, .68, .60]), tin(p, n, e, sky)))
    t.add('plain', turned([(0, .076), (.020, .076), (.022, .070), (.022, .044), (.030, .040), (.030, .032), (0, .032)], 24), [.05, .05, .05])
    t.add('plain', turned([(0, .034), (.027, .034), *smooth([(.030, .024), (.041, .004), (.044, -.030), (.036, -.062), (.018, -.080), (0, -.084)], 11)], 24), [.93, .74, .44], glow=.8)
    for i in range(4): a = i * np.pi / 2 + .4; c, s = np.cos(a), np.sin(a); t.add('metal', pipe([(c * r, y, s * r) for r, y in smooth([(.030, .036), (.049, .010), (.052, -.030), (.043, -.066), (.0, -.091)], 10)], .0016, 5), [.10, .10, .10])
    t.add('metal', ring((0, -.012, 0), UP, .0515, .0016, 28, 5), [.10, .10, .10]).add('plain', pipe([(0, .112, 0), (.002, .20, 0), (-.001, .32, 0), (0, top - .008, 0)], .0036, 7), [.035, .035, .04])
    t.add('metal', ring((0, top - .004, 0), [0, .3, 1], .0165, .0030, 18, 6), [.12, .12, .12]); return t.pieces(t.sky(None))
def hanging_jug():
    t = Thing('hanging-jug'); at = (0, -.150, 0); top = CORD['jug']; body, handle = jug(); rope = worn([.40, .31, .19], grain=.4, size=70, dirt=.3)
    for q in (body, handle): t.add('plaster', q, earthen(CLAY, .5), scale=2.6, about=(0, 0), at=at)
    t.add('plain', ring((0, .098, 0), UP, .0335, .0048, 30, 7), rope).add('plain', ring((0, .106, 0), [.05, 1, .03], .0325, .0045, 30, 7), rope)
    for s in (-1, 1): t.add('plain', pipe(smooth([(0, .10, s * .037), (0, .15, s * .043), (0, .20, s * .026), (0, .235, 0)], 9), .0042, 7), rope)
    t.add('plain', pipe([(0, .222, 0), (0, .232, 0), (0, .244, 0), (0, .252, 0)], [.006, .0105, .0105, .006], 9), rope).add('plain', pipe(np.linspace([0, .24, 0], [0, top - .006, 0], 7) + np.array([[.0015 * (-1) ** i, 0, 0] for i in range(7)]) * np.r_[0, np.ones(5), 0][:, None], .0044, 7), rope)
    t.add('plain', pipe([(0, top - .022, 0), (0, top - .012, 0), (0, top + .010, 0), (0, top + .018, 0)], [.008, .0175, .0175, .008], 12), rope); return t.pieces(t.sky(None))     # tied round the iron arm
def standing_jug():
    t = Thing('jug')
    for q in jug(): t.add('plaster', q, earthen(CLAY, .5), scale=2.6, about=(0, 0))
    return t.pieces(t.sky())

# ---- wood
PINE = [.93, .80, .60]
def plank(t, at, size, seed): t.add('wood', block(at, size, .002, .11), worn(PINE, grain=.2, size=7, dirt=.6, grime=(.17, .12, .08), edge=[1, .9, .74], seed=seed), scale=seed * 5 + 3, about=np.eye(3)[np.argmax(size)])
def crate():
    t = Thing('crate'); k = 0
    for sx, sz in product((-1, 1), repeat=2): plank(t, (sx * .182, .160, sz * .132), (.032, .318, .032), k); k += 1
    for y in (.050, .158, .266):
        for s in (-1, 1): plank(t, (0, y, s * .1535), (.418, .080, .010), k); plank(t, (s * .2035, y, 0), (.010, .080, .296), k + 1); k += 2
    for z in (-.112, -.038, .038, .112): plank(t, (0, .008, z), (.396, .012, .066), k); k += 1
    for sx, y, sz, dx in product((-1, 1), (.034, .066, .142, .174, .250, .282), (-1, 1), (0,)): t.add('metal', pipe([(sx * .182, y, sz * .156), (sx * .182, y, sz * .1592)], .0032, 6), [.16, .13, .11])
    d, f = sphere(4); r = .0365; low = np.array([(x * .0735 + (.036 if row % 2 else 0) - .150, .215 + .010 * noise([x * 1.7, row * 1.3, 0], 2), row * .0655 - .098) for row in range(4) for x in range(5 - row % 2)])
    lie = lambda x, z: (x, max(p[1] + np.sqrt(max((2 * r - .003) ** 2 - (p[0] - x) ** 2 - (p[2] - z) ** 2, 0)) for p in low if np.hypot(p[0] - x, p[2] - z) < 2 * r), z)       # one more rests on those under it; none stands much over the rim, where the cat does
    for i, at in enumerate([*low, lie(-.075, -.030), lie(.012, .026), lie(.082, -.034)]): t.add('plain', Part(d[f] * r, d[f]), np.array([.80, .30, .025]) * (.86 + .24 * noise([i * 3.7, 0, 0], 3)), at=at)
    t.add('plain', block((0, .102, 0), (.352, .176, .252), .03), [.30, .11, .015]); return t.pieces(t.sky())       # the oranges below them, seen only through the gaps
def sign():
    t = Thing('hanging-sign'); top = CORD['sign']; plank(t, (0, .09, 0), (.60, .176, .022), 40); plank(t, (0, -.09, 0), (.60, .176, .022), 41)
    for s in (-1, 1): plank(t, (s * .24, 0, -.017), (.045, .33, .014), 42 + s)
    for f in (-1, 1): t.add('plain', block((0, .095, f * .0115 if f > 0 else -.0115), (.50, .070, .004), .001), worn([.74, .68, .52], grain=.2, dirt=.3)).add('plain', block((0, -.070, f * .0115), (.38, .046, .004), .001), worn([.16, .29, .45], grain=.2, dirt=.3))
    for s in (-1, 1): t.add('metal', ring((s * .24, .186, 0), [0, 0, 1], .010, .0024, 16, 6), [.2, .2, .2]).add('plain', pipe([(s * .24, .194, 0), (s * .24, .35, 0), (s * .24, top, 0)], .0036, 7), worn([.40, .31, .19], grain=.4, size=70))
    return t.pieces(t.sky(None))

# ---- the white plastic armchair, moulded in one piece: one closed skin
def melt(a, b, k): h = np.maximum(k - np.abs(a - b), 0) / k; return np.minimum(a, b) - h * h * k / 4
def round_(x, y): return np.hypot(np.maximum(x, 0), np.maximum(y, 0)) + np.minimum(np.maximum(x, y), 0)
def board(out, off, r): return round_(out + r, off + r) - r                                       # how far outside its outline, how far off its middle; its edges rounded
def window(x, y, cx, cy, hx, hy, r): return round_(np.abs(x - cx) - hx + r, np.abs(y - cy) - hy + r) - r
def ribbon(p, line, across, wide, thick, r):                                                     # a bent strip; `across` is the way its width lies
    best = np.full(len(p), 9.); across = np.broadcast_to(np.asarray(across, float), line.shape); wide = np.broadcast_to(wide, len(line))
    for a, b, s0, s1, w0, w1 in zip(line, line[1:], across, across[1:], wide, wide[1:]):
        d = b - a; L = d @ d; t = np.clip((p - a) @ d / L, 0, 1); way = d / np.sqrt(L); q = p - a - t[:, None] * d; s = s0 + (s1 - s0) * t[:, None]; s = unit(s - (s @ way)[:, None] * way); n = np.cross(way, s)
        k = round_(np.abs((q * s).sum(1)) - (w0 + (w1 - w0) * t) / 2 + r, np.abs((q * n).sum(1)) - thick / 2 + r) - r; best = np.minimum(best, np.hypot(np.maximum(k, 0), q @ way) + np.minimum(k, 0))
    return best
def armchair():
    X = np.array([1., 0, 0]); face = lambda line: np.cross(unit(np.gradient(line, axis=0)), X)     # off the flat of a strip
    arm = smooth([(.170, .612, -.212), (.196, .645, -.206), (.224, .667, -.155), (.243, .674, -.06), (.250, .668, .06), (.2505, .645, .15), (.248, .590, .197), (.2425, .47, .212), (.238, .24, .222), (.236, .006, .234)], 30)
    hind = smooth([(.172, .735, -.244), (.186, .64, -.222), (.196, .54, -.200), (.203, .45, -.193), (.219, .24, -.216), (.234, .006, -.240)], 16)
    low = lambda line: np.clip((.45 - line[:, 1]) / .45, 0, 1); start = lambda line, n: np.clip(np.arange(len(line)) / n, 0, 1); leg = np.clip((.64 - arm[:, 1]) / .16, 0, 1) * (arm[:, 2] > .1)
    a_wide, a_deep = .030 + .018 * start(arm, 5) + .010 * leg - .022 * low(arm), .006 + .016 * start(arm, 5) + .024 * leg - .012 * low(arm); h_wide, h_deep = .020 + .036 * start(hind, 4) - .020 * low(hind), .008 + .036 * start(hind, 4) - .012 * low(hind)
    strips = [((arm, X, a_wide, .0105, .005), (arm + (a_wide / 2 - .004)[:, None] * X - face(arm) * (a_deep / 2)[:, None], face(arm), a_deep, .008, .0038)),      # an arm and the front leg it runs down into; each leg an angle
              ((hind, X, h_wide, .009, .0042), (hind + (h_wide / 2 - .004)[:, None] * X + face(hind) * (h_deep / 2)[:, None], face(hind), h_deep, .008, .0038))]
    rail = np.array([(.221, .460, -.18), (.229, .458, 0), (.236, .452, .19)])
    def far(p):
        x, y, z = np.abs(p[:, 0]), p[:, 1], p[:, 2]; q = np.stack([x, y, z], 1); front, rear = np.maximum(z - .150, 0), np.maximum(-.135 - z, 0)
        top = .47 + .022 * soft(.150, .235, x) - 6.5 * front ** 2 + 4.5 * rear ** 2                 # the seat: flat where one sits, turned up at the sides and behind, rolled down in front
        seat = board(window(x * (1 + .16 * (.23 - z)), z, 0, .012, .232, .222, .045), np.abs(y - top + .0045) / np.sqrt(1 + (13 * front) ** 2 + (9 * rear) ** 2) - .0045, .0042)
        lean = -.203 - .235 * (y - .46) + .85 * x ** 2; out = np.maximum(np.maximum(window(x, y, 0, .62, .213 - .05 * np.maximum(y - .70, 0), .30, .02), (y - .806 + x ** 2) * .93), .452 - y)
        back = board(out, np.abs(z - lean) / np.sqrt(1.055 + (1.7 * x) ** 2) - .0048, .0045); slot = np.min([window(x, y, c, .632 - .5 * c * c, .0105, .105 - .4 * c * c, .0105) for c in (0, .047, .094, .141)], 0)
        d = melt(seat, -melt(-back, slot, .006), .022)
        for strip, lip in strips: d = melt(d, melt(ribbon(q, *strip), ribbon(q, *lip), .008), .012)
        return melt(d, ribbon(q, rail, UP, .050, .008, .0038), .012)
    t = Thing('chair').add('plain', skin(far, (-.30, -.02, -.32), (.30, .84, .27), .0026, 8500), worn([.80, .785, .72], grain=.05, dirt=.55, foot=.05, streak=.10)); return t.pieces(t.sky())

# ---- what a pot and a bucket leave on the stones
def spill(name, tint, rough):                               # rough: how high the lumps of earth are; water has none
    a = np.linspace(0, 2 * np.pi, 41)[:-1]; edge = .150 + .045 * np.sin(2 * a + 1) + .030 * np.sin(3 * a) + .016 * np.sin(7 * a + 2); t = Thing('spill-' + name); drops = [(.23, .7, .020), (.25, 2.5, .013), (.21, 4.0, .024), (.26, 5.3, .015)]
    if rough: drops += [(.17 + .13 * rng.random(), 6.283 * rng.random(), .006 + .010 * rng.random()) for _ in range(12)]
    for r, at in [(edge, (0, 0))] + [(d * (1 + .16 * np.sin(3 * a + i)), (R * np.cos(b), R * np.sin(b))) for i, (R, b, d) in enumerate(drops)]:
        k = (np.r_[np.linspace(0, .9, 10), .97, 1] if rough and r is edge else np.array([0, .45, .8, .95, 1]))[:, None]; x, z = at[0] + k * r * np.cos(a), at[1] + k * r * np.sin(a); lumps = noise(np.stack([x * 34, x * 0, z * 34], -1), 3) + .5 * noise(np.stack([x * 90, x * 0, z * 90], -1), 4)
        y = .0052 * np.sqrt(np.clip(1 - k ** 4, 0, 1)) + rough * (lumps + 1.4 * (1 - k * k) ** 2 * (r is edge)) * ((1 - k ** 4) if r is edge else (k < .99)); p = np.stack([x, y, z], -1); p = np.concatenate([p, p[:, :1]], 1)
        n = np.cross(np.gradient(p, axis=1), np.gradient(p, axis=0)); n[0] = UP; n[-1] = n[-2]; t.add('plain', grid(p, n * np.sign(n[..., 1:2] + 1e-9)), worn(tint, grain=.4 if rough else .05, size=40, dirt=0))
    return t.pieces(t.sky())

if __name__ == '__main__':
    made = [ball('orange', 10, peel), ball('football', 28, patches), pot(), standing_jug(), bucket(), crate(), hanging_jug(), lamp(), sign(), armchair(), drum(), spill('earth', [.11, .066, .036], .010), spill('water', [.065, .085, .09], 0)]
    print(pack([piece for thing in made for piece in thing], 'loose'), 'bytes'); print(*(f'{n} {len(f)}' for thing in made for n, _, f in thing), sep=', ')
