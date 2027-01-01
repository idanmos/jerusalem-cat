"""What grows in the lanes and courts, and what it grows in. Models only: green.py says where they stand.

Leaves and flowers are painted here, one by one at their true size, into the cell of Data/leaves.png that nothing used,
and stand in the world as small flat cards. Pots, tins, tubs and boxes are turned or bent by workshop.py. Metres, y up.
Sizes: 18 litre tin 23.8 x 23.8 x 34.9 cm (Japanese standard, ja.wikipedia.org/wiki/一斗缶; the Israeli one is not known), round 28.5 x 33 and
a pail 30.5 x 36.8 (pachmas.com, 18 l), foam box 60 x 40 x 25 (tingstad.com), half a concrete block 19 cm, clay pots 11 x 10 to 32 x 28
(rhsplants.co.uk). Leaves: geranium 5-8 cm, ivy 5-10, jade 3-9, loquat 12-30 x 3-9 (Wikipedia). Not known: how wide a saucer is.
In January: geranium, aloe, jade, ivy, lemon and loquat are green, the lemon has its fruit and the loquat its last flowers; vine, fig and
pomegranate are bare, of the last leaves a few hang on. Bougainvillea is thin but in flower: photographs from here show it full (24 Feb 2014)
and nearly bare (25 Feb 2016), none of them is dated January. The sources with their addresses are in docs/realism.md.
"""
import numpy as np
from PIL import Image, ImageDraw
from loose import CLAY, earthen
from trees import Tree, blob
from workshop import UP, Part, Thing, block, grid, join, mix, moulding, noise, soft, turn, turned, unit, worn

FREE, SS = 1536, 4                                           # where the cell begins, and how much finer the pictures are painted first
# name: left, top, wide, high on the free cell of 512; and its true size in metres
PICTURES = {'snake': (6, 6, 28, 208, .055, .46), 'banana': (46, 6, 56, 208, .34, 1.30), 'spray': (114, 6, 136, 208, .23, .35), 'runner': (262, 6, 120, 208, .20, .35), 'blade': (394, 6, 14, 208, .020, .38), 'aloe': (420, 6, 36, 208, .060, .36), 'stem': (468, 6, 12, 208, .010, .20),
            'twig': (6, 226, 112, 160, .17, .24), 'loquat': (130, 226, 48, 160, .065, .22), 'herb': (190, 226, 56, 160, .07, .20), 'pad': (258, 226, 64, 104, .15, .24), 'dry': (334, 226, 76, 76, .09, .09), 'panicle': (422, 226, 72, 84, .11, .13),
            'lemon': (258, 342, 32, 44, .042, .085), 'leaf': (302, 342, 30, 44, .042, .062),
            'geranium': (6, 398, 92, 92, .075, .075), 'ivy': (110, 398, 92, 92, .075, .075), 'jade': (214, 398, 84, 92, .085, .093), 'head': (344, 398, 72, 92, .062, .079), 'bracts': (428, 398, 78, 78, .062, .062)}

def paint_(h): return np.array([h >> 16, h >> 8 & 255, h & 255], float)
def grain(shape, seed, *cells):                              # soft chance over a picture
    r = np.random.default_rng(seed); out = 0
    for k, n in enumerate(cells): a = np.asarray(Image.fromarray((r.random((n + 1, max(2, int(n * shape[1] / shape[0]) + 1))) * 255).astype(np.uint8)).resize(shape[::-1], Image.BICUBIC)) / 255; out = out + a / 2 ** k
    return out / sum(.5 ** k for k in range(len(cells)))
def blank(name): _, _, w, h, *_ = PICTURES[name]; return np.zeros((h * SS, w * SS, 4))
def plane(w, h):                                             # s: from the root to the tip, x: across, -1 to 1
    y, x = np.mgrid[0:h * SS, 0:w * SS]; return 1 - (y + .5) / (h * SS), (x + .5) / (w * SS) * 2 - 1

def straight(w, h, half, dark, light, veins=0, lean=1.2, seed=1, rib=.6, trim=None):
    """A leaf from the root up: half(s) is how wide it is, veins: how many on a side."""
    s, x = plane(w, h); H = np.maximum(half(s), 1e-4); t = x / H; a = np.abs(t); c = np.asarray(dark) + (np.asarray(light) - dark) * (.35 + .45 * np.where(t > 0, 1 - a, .25 + .3 * a) + .35 * (grain(s.shape, seed, 5, 13) - .5))[..., None]
    if veins: k = (s * veins - a * lean) % 1; c = c * (1 + .13 * np.exp(-((k - .5) / .10) ** 2) - .07 * np.exp(-((k - .30) / .12) ** 2))[..., None]
    c = c * (1 + rib * np.exp(-(x / .055 / (1.25 - s)) ** 2))[..., None]; c = c * (1 - .22 * soft(.78, 1, a))[..., None]
    if trim is not None: c = c + (np.asarray(trim) - c) * soft(.70, .86, a)[..., None]
    return np.dstack([np.clip(c, 0, 255), (a < 1) * (H > .002) * 255.])
def lobed(w, h, outline, tips, mid, dark, light, seed, ring=None):
    """A leaf with lobes: its outline and the tips its veins run to, both from the middle of the root, in halves of its width."""
    im = Image.new('L', (w * SS, h * SS)); at = lambda p: [(w * SS / 2 * (1 + q[0]), h * SS - q[1] * w * SS / 2) for q in p]; ImageDraw.Draw(im).polygon(at(outline), fill=255); m = np.asarray(im) / 255.; s, x = plane(w, h); y = s * 2 * h / w
    c = np.asarray(dark) + (np.asarray(light) - dark) * (.40 + .5 * (grain(s.shape, seed, 4, 11) - .5) + .18 * x)[..., None]; v = np.zeros_like(x)
    for q in tips: d = np.subtract(q, mid); L = np.hypot(*d); u = ((x - mid[0]) * d[0] + (y - mid[1]) * d[1]) / L ** 2; far = np.hypot(x - mid[0] - d[0] * np.clip(u, 0, 1), y - mid[1] - d[1] * np.clip(u, 0, 1)); v = np.maximum(v, np.exp(-(far / (.028 * (1.3 - .7 * np.clip(u, 0, 1)))) ** 2))
    c = c + (np.asarray(light) * 1.28 - c) * (.62 * v)[..., None]
    if ring is not None: r = np.hypot(x - mid[0], y - mid[1]) / .62; c = c * (1 - ring * np.exp(-((r - 1) / .22) ** 2))[..., None]
    return np.dstack([np.clip(c, 0, 255), m * 255])
def put(on, pic, at, turn, size, shade=1.):
    """Lays a picture on a bigger one: its root at `at` (parts of the width and height, from below), turned clockwise from upright, `size` dots high."""
    h, w = on.shape[:2]; k = size * SS / pic.shape[0]; im = Image.fromarray(pic.clip(0, 255).astype(np.uint8), 'RGBA'); im = im.resize((max(2, int(pic.shape[1] * k)), max(2, int(pic.shape[0] * k))), Image.LANCZOS); W, H = im.size; big = Image.new('RGBA', (2 * H + W, 2 * H + W)); big.paste(im, (H, H + W // 2 - H)); big = big.rotate(-np.degrees(turn), Image.BICUBIC, center=(H + W / 2, H + W // 2))
    x, y = int(at[0] * w - H - W / 2), int((1 - at[1]) * h - H - W // 2); a = np.asarray(big).astype(float); x0, y0, x1, y1 = max(0, x), max(0, y), min(w, x + a.shape[1]), min(h, y + a.shape[0])
    if x0 >= x1 or y0 >= y1: return
    a = a[y0 - y:y1 - y, x0 - x:x1 - x]; m = a[..., 3:] / 255; b = on[y0:y1, x0:x1]; b[..., :3] = b[..., :3] * (1 - m) + a[..., :3] * shade * m; b[..., 3:] = np.maximum(b[..., 3:], a[..., 3:])
def stem(on, line, w0, w1, color):                           # line in parts of the picture, widths in dots
    h, w = on.shape[:2]; im = Image.new('L', (w, h)); d = ImageDraw.Draw(im); P = [(p[0] * w, (1 - p[1]) * h) for p in line]; n = len(P) - 1
    for i in range(n): k = (w0 + (w1 - w0) * i / n) * SS; d.line([P[i], P[i + 1]], fill=255, width=max(1, int(k))); d.ellipse((P[i + 1][0] - k / 2, P[i + 1][1] - k / 2, P[i + 1][0] + k / 2, P[i + 1][1] + k / 2), fill=255)
    m = np.asarray(im)[..., None] / 255.; on[..., :3] = on[..., :3] * (1 - m) + paint_(color) * (.85 + .3 * grain((h, w), 3, 9, 30))[..., None] * m; on[..., 3:] = np.maximum(on[..., 3:], m * 255)

oval = lambda fat, tip=1.: lambda s: np.sin(np.pi * np.clip(s, 0, 1) ** fat) ** tip * .98
def arc(points, n=60):
    q = np.array(points, float); t = np.linspace(0, len(q) - 1, n); return np.stack([np.interp(t, range(len(q)), q[:, k]) for k in (0, 1)], 1)

def paint():
    P, size = {}, lambda k: PICTURES[k][2:4]; r = np.random.default_rng(11)
    # geranium: round and scalloped, a notch where its stalk begins, a brown ring over the green
    a = np.linspace(-np.pi, np.pi, 200); R = (.93 + .035 * np.cos(a * 13)) * (1 - .62 * np.exp(-((np.pi - np.abs(a)) / .24) ** 2)); mid = (0, .84); P['geranium'] = lobed(*size('geranium'), np.stack([R * np.sin(a), mid[1] + R * np.cos(a)], 1), [(.86 * np.sin(k), mid[1] + .86 * np.cos(k)) for k in np.linspace(-2.5, 2.5, 8)], mid, paint_(0x4C6B2C), paint_(0x87A648), 2, .30)
    # ivy: five points, dark, its veins pale
    half = [(0, .10), (.30, -.0), (.42, .12), (.62, .34), (.52, .62), (.95, .98), (.52, 1.12), (.38, 1.20), (.24, 1.52), (0, 1.96)]; q = np.array(half); q = np.concatenate([arc(q, 80), arc(q[::-1] * [-1, 1], 80)]); P['ivy'] = lobed(*size('ivy'), q, [(0, 1.9), (.88, .97), (-.88, .97), (.55, .36), (-.55, .36)], (0, .22), paint_(0x1F3A1C), paint_(0x4C6E38), 5)
    # a dry vine leaf: the same, wider and with teeth, brown, its rim curled
    n = 160; a = np.linspace(-np.pi, np.pi, n); R = (.70 + .20 * np.abs(np.cos(a * 2.5)) ** 1.5 + .05 * np.sign(np.sin(a * 21))) * (1 - .7 * np.exp(-((np.pi - np.abs(a)) / .2) ** 2)); P['dry'] = lobed(*size('dry'), np.stack([R * np.sin(a), .95 + R * np.cos(a)], 1), [(.8 * np.sin(k), .95 + .8 * np.cos(k)) for k in (0, 1.25, -1.25, 2.4, -2.4)], (0, .95), paint_(0x6A4726), paint_(0xA87C42), 8)
    P['leaf'] = straight(*size('leaf'), lambda s: np.sin(np.pi * np.clip(s, 0, 1) ** .62) ** .9 * .95, paint_(0x3E5C27), paint_(0x7C9A47), 7, seed=4)
    P['lemon'] = straight(*size('lemon'), lambda s: np.sin(np.pi * np.clip(s, 0, 1) ** .85) ** .8 * .95, paint_(0x2F4F1C), paint_(0x6E9139), 9, seed=6)
    P['loquat'] = straight(*size('loquat'), lambda s: np.sin(np.pi * np.clip(s, 0, 1) ** 1.25) ** .75 * (.93 + .05 * np.sin(s * 95)), paint_(0x2C4722), paint_(0x64854A), 15, .8, 7, .8)
    P['snake'] = straight(*size('snake'), lambda s: np.minimum(.62 + .7 * s, 1) * np.clip((1 - s) / .16, 0, 1) ** .55 * .97, paint_(0x2E4A33), paint_(0x59775A), 0, seed=9, rib=0, trim=paint_(0xB9B25E)); s, x = plane(*size('snake')); band = .5 + .5 * np.sin(s * 74 + 2.2 * np.sin(x * 2.4 + s * 20) + 3 * grain(s.shape, 3, 14)); P['snake'][..., :3] *= (1 + .34 * (band - .5) * (np.abs(x) < .72))[..., None]
    P['blade'] = straight(*size('blade'), lambda s: np.minimum(1, .7 + s) * np.clip((1 - s) / .5, 0, 1) ** .6 * .95, paint_(0x35552A), paint_(0x6F934A), 0, seed=10, rib=.3)
    P['aloe'] = straight(*size('aloe'), lambda s: (1 - s) ** .72 * (.90 + .10 * (np.sin(s * 120) > .3)), paint_(0x4B6B4E), paint_(0x86A383), 0, seed=12, rib=0); s, x = plane(*size('aloe')); P['aloe'][..., :3] = P['aloe'][..., :3] * (1 + .10 * (grain(s.shape, 5, 40) > .72))[..., None] + (paint_(0x8C5A3A) - P['aloe'][..., :3]) * (.75 * soft(.90, 1, s))[..., None]
    P['banana'] = straight(*size('banana'), lambda s: np.sin(np.pi * np.clip(s * .94 + .05, 0, 1) ** .9) ** .42 * .97, paint_(0x4B6E2A), paint_(0x92AF50), 34, .5, 13, .9); s, x = plane(*size('banana')); tear = (grain((s.shape[0], 8), 21, 46)[:, :1] > .70) & (np.abs(x) > .16 + .5 * grain((s.shape[0], 8), 22, 9)[:, 1:2]); P['banana'][tear, 3] = 0; dry = soft(.62, 1, np.abs(x)) * soft(.4, .7, grain(s.shape, 23, 9, 25)); P['banana'][..., :3] += (paint_(0x9A7440) - P['banana'][..., :3]) * (.8 * dry)[..., None]
    P['pad'] = straight(*size('pad'), lambda s: np.minimum(1, np.sin(np.pi * np.clip(s * .98 + .015, 0, 1) ** 1.35) ** .55) * .96, paint_(0x4E6D45), paint_(0x86A070), 0, seed=14, rib=0); s, x = plane(*size('pad')); u, v = (x * 3 + s * 5.2) % 1 - .5, (x * 3 - s * 5.2) % 1 - .5; P['pad'][..., :3] += (paint_(0xC9BE96) - P['pad'][..., :3]) * (.8 * (np.hypot(u, v) < .13))[..., None]
    P['stem'] = straight(*size('stem'), lambda s: .9 + 0 * s, paint_(0x5C6B3A), paint_(0x8E9A5C), 0, seed=15, rib=0); s, x = plane(*size('stem')); P['stem'][..., :3] = P['stem'][..., :3] + (paint_(0x7A6148) - P['stem'][..., :3]) * (1 - soft(.25, .7, s))[..., None]
    # three papery bracts round three cream trumpets, almost white: the points give their colour
    one = straight(40, 40, lambda s: np.sin(np.pi * np.clip(s, 0, 1) ** .72) ** .75 * .92, paint_(0xC2B8BE), paint_(0xFFF8FC), 6, 1.4, 16, .12); b = blank('bracts')
    for k, t in enumerate((.25, 2.35, 4.4)): put(b, one, (.5, .5), t, 37, (.90, 1, .95)[k])
    s, x = plane(*size('bracts'))
    for u, v in ((.05, .05), (-.09, .0), (.03, -.10)): m = np.hypot(x - u, s * 2 - 1 - v) < .085; b[m, :3] = paint_(0xF4EFD2) if u != .03 else paint_(0xE8DDB0)
    P['bracts'] = b
    # a head of geranium flowers on its stalk
    b = blank('head'); s, x = plane(*size('head')); y = s * 2 * 92 / 72; stem(b, [(.5, 0), (.49, .3)], 3.4, 3, 0x7C8C4A); petal = straight(16, 12, lambda s: np.sin(np.pi * np.clip(s, 0, 1) ** 1.5) ** .6 * .95, paint_(0xC9BFBF), paint_(0xFFFBFB), 0, seed=17, rib=.05)
    for k in range(33, -1, -1):                              # those in front last
        z = 1 - 1.5 * (k + .5) / 34; q = np.sqrt(max(0, 1 - z * z)); a = k * 2.39996; u, v = q * np.cos(a), q * np.sin(a) * .86 + .05
        if v < -.72: continue
        for j in range(5): put(b, petal, (.5 + .36 * u, .62 + .29 * v), a + j * 1.2566, 11 + 2 * z, .60 + .42 * (1 - k / 34) + .10 * v)
    P['head'] = b
    # jade: fat round leaves in pairs on a thick stalk, their rims red from the cold
    fat = straight(28, 36, lambda s: np.sin(np.pi * np.clip(s, 0, 1) ** 1.35) ** .62 * .95, paint_(0x46682F), paint_(0x8DAD5B), 0, seed=18, rib=.0, trim=paint_(0x9A6A48)); b = blank('jade'); stem(b, [(.5, 0), (.48, .35), (.5, .62)], 9, 5, 0x7D7A55)
    for k, (h, t, z, c) in enumerate(((.18, 1.5, 34, .7), (.18, -1.5, 34, .74), (.34, 1.15, 38, .82), (.34, -1.2, 38, .8), (.46, .75, 38, .95), (.46, -.7, 38, .92), (.56, .28, 36, 1.05), (.56, -.33, 34, 1.0), (.55, 1.7, 26, .98), (.55, -1.75, 26, .95))): put(b, fat, (.49, h), t, z, c)
    P['jade'] = b
    # twigs: a lemon with its leaves, a shoot of ivy that hangs, rosemary, and the last flowers of a loquat
    b = blank('twig'); mid = arc([(.5, 0), (.47, .3), (.52, .6), (.5, .80)], 12); stem(b, mid, 3.4, 1.6, 0x5E7038)
    for k in range(11): i = min(11, 1 + k); put(b, P['lemon'], mid[i], (1. if k % 2 else -1.) * (1.1 - .06 * k) + r.normal(0, .14) if k < 10 else .1, (50 + 8 * r.random()) * (1 - .15 * (k > 8)), .72 + .34 * k / 10)
    P['twig'] = b
    b = blank('runner'); mid = arc([(.5, 0), (.46, .3), (.54, .6), (.49, .80)], 20); stem(b, mid, 3, 1.4, 0x6B5A3E)
    for k in range(19): i = 1 + k; put(b, P['ivy'], mid[i] + np.array([.05 if k % 2 else -.05, -.02]), (1.0 if k % 2 else -1.0) * (.35 + .75 * r.random()) if k < 18 else 0, (47 - .9 * k) * (.80 + .30 * r.random()), .70 + .36 * r.random())
    P['runner'] = b
    needle = straight(6, 24, lambda s: np.minimum(1, 8 * s) * np.clip((1 - s) / .12, 0, 1) * .9, paint_(0x4E6146), paint_(0x90A583), 0, seed=19, rib=.5); b = blank('herb')
    for x0, lean, tall in ((.5, 0, .84), (.44, -.12, .62), (.57, .13, .70)):
        mid = arc([(x0, 0), (x0 + lean * .6, tall * .5), (x0 + lean * 1.3, tall)], 30); stem(b, mid, 2.6, 1.2, 0x6E6A52)
        for i in range(3, 30):
            for sgn in (-1, 1): put(b, needle, mid[i], sgn * (.75 + .3 * r.random()) * (1.1 - .6 * i / 30), 17 + 5 * r.random(), .70 + .42 * i / 30)
    P['herb'] = b
    b = blank('panicle'); s, x = plane(*size('panicle')); stem(b, [(.5, 0), (.5, .7)], 5, 2.5, 0x8A6A48); dot = straight(16, 16, lambda s: np.sqrt(np.clip(1 - (2 * s - 1) ** 2, 0, 1)) * .98, paint_(0x9A7750), paint_(0xF1E8D2), 0, seed=20, rib=0)
    for k in range(90): h = .14 + .76 * r.random() ** .8; w = .40 * (1 - h) ** .7 + .03; put(b, dot, (.5 + r.uniform(-w, w), h - .05), r.random() * 6, 7 + 4 * r.random(), r.uniform(.60, 1.08))
    P['panicle'] = b
    # a cane of bougainvillea in winter: few leaves, its bracts in bunches at the end
    b = blank('spray'); mid = arc([(.42, 0), (.40, .3), (.52, .62), (.56, .86)], 16); stem(b, mid, 3.4, 1.8, 0x8A7D66); tri = P['bracts'].copy(); tri[..., :3] = tri[..., :3] * [.80, .13, .50] + paint_(0x140008)
    side = [(4, -.9, .20), (6, .9, .19), (8, -.75, .22), (10, .8, .19), (12, -.7, .13)]
    for i, t, L in side: a = mid[i]; e = a + np.array([np.sin(t) * L * 208 / 136, np.cos(t) * L]); stem(b, [a, (a + e) / 2 + [0, .012], e], 2, 1.4, 0x8A7D66); [put(b, P['leaf'], a + (e - a) * u, t + v, 26, .9 + .2 * r.random()) for u, v in ((.35, .8), (.6, -.7))]
    ends = [mid[i] + np.array([np.sin(t) * L * 208 / 136, np.cos(t) * L]) for i, t, L in side] + [mid[-1]]
    for k, e in enumerate(ends):
        for j in range(4 if k < 5 else 6): t = r.uniform(-2.2, 2.2); q = e - [0, .02] + np.array([np.sin(t) * 1.5, np.cos(t)]) * .042 * r.random(); L = 27 + 7 * r.random(); put(b, tri, np.clip(q - np.array([0, L / 416]), [.12, 0], [.88, .98 - L / 208]), r.normal(0, .25), L, .70 + .42 * r.random())
    P['spray'] = b
    return P

def sheet(P):
    cell = np.zeros((512 * 1, 512, 4))
    for name, (x, y, w, h, *_) in PICTURES.items():
        a = P[name]; m = a[..., 3:] / 255; small = lambda q: q.reshape(h, SS, w, SS, -1).mean((1, 3)); al = small(m); c = small(a[..., :3] * m) / np.maximum(al, 1e-4); wide = np.zeros((h + 12, w + 12, 4)); wide[6:-6, 6:-6, :3] = c * (al > .02); wide[6:-6, 6:-6, 3:] = al * 255
        known = np.zeros((h + 12, w + 12), bool); known[6:-6, 6:-6] = al[..., 0] > .25; full = wide[..., :3] * known[..., None]
        while not known.all():                               # its colour runs on under what is seen through, so that nothing dark or foreign comes in from afar
            n = np.zeros_like(full); k = np.zeros(known.shape)
            for dy, dx in ((0, 1), (1, 0), (0, -1), (-1, 0)): q = np.pad(known, 1)[1 + dy:, 1 + dx:][:known.shape[0], :known.shape[1]] if dy >= 0 and dx >= 0 else np.roll(np.roll(np.pad(known, 1), -dy, 0), -dx, 1)[1:-1, 1:-1]; g = np.roll(np.roll(np.pad(full, ((1, 1), (1, 1), (0, 0))), -dy, 0), -dx, 1)[1:-1, 1:-1]; n += g * q[..., None]; k += q
            new = ~known & (k > 0); full[new] = n[new] / k[new][:, None]; known |= new
        wide[..., :3] = full; cell[y - 6:y + h + 6, x - 6:x + w + 6] = wide
    return cell.round().clip(0, 255).astype(np.uint8)


class Leaves:
    """Small pictures on flat cards: a leaf, a flower or a twig each. `at` and `m`: the place and the turn of what they grow on;
    `room` is asked with the corners of every card, and may refuse it."""
    def __init__(s): s.p, s.n, s.uv, s.c, s.e = [], [], [], [], []; s.at, s.m, s.room = np.zeros(3), np.eye(3), None
    def card(s, name, p, way, face, tint=1., size=1., n=None, bend=0., steps=1, dark=.62, moves=(0, .12), long=None):
        """Its root at p, it grows along `way` and looks to `face`. bend: how far it curls over; dark: how dark it is at its root; moves: how much of the wind its root and its tip take."""
        x, y, w, h, wide, high = PICTURES[name]; high = long or high * size; half = wide * size / 2; way = unit(np.asarray(way, float)); side = np.cross(way, face); side = side / max(np.linalg.norm(side), 1e-9); face = np.cross(side, way); rows = [np.asarray(p, float)]
        for k in range(steps): a = bend * (k + .5) / steps; rows.append(rows[-1] + (way * np.cos(a) - face * np.sin(a)) * high / steps)
        rows = np.array(rows); q = np.stack([rows - side * half, rows + side * half], 1) @ s.m.T + s.at
        if s.room is not None and not s.room(q.reshape(-1, 3)): return False
        n = s.m @ unit(np.asarray(n if n is not None else face + UP * .6, float)); t = np.linspace(0, 1, steps + 1); u = (FREE + x + np.array([0, w])) / 2048; v = (FREE + y + (1 - t) * h) / 2048; tint = np.asarray(tint, float) * np.ones(3)
        for k in range(steps):
            i = [(k, 0), (k, 1), (k + 1, 1), (k + 1, 0)]; s.p.append([q[a] for a in i]); s.uv.append([(u[b], v[a]) for a, b in i]); s.c.append([tint * (dark + (1 - dark) * t[a]) for a, _ in i]); s.e.append([1 - moves[0] - (moves[1] - moves[0]) * t[a] for a, _ in i]); s.n.append([n] * 4)
        return True


# ---- What they stand in, its foot in the middle at nought. parts: as Thing.add takes them; half: its reach along the wall and out of it; high: its rim; earth: how high that is; inner: how far the earth reaches
class Pot:
    def __init__(s, parts, half, high, earth, inner, round_=True): s.parts, s.high, s.earth, s.round, s.lift = parts, high, earth, round_, 0; s.half, s.inner = (np.broadcast_to(np.asarray(q, float), 2) for q in (half, inner))
EARTH = np.array([.075, .050, .032])
def dressed(part, look, earth):                              # its colours; whatever lies at the height of the earth is earth
    rgb = np.array(look(part.p, part.n, part.e, np.full(part.p.shape[:2], .55))); on = (np.abs(part.p[..., 1] - earth) < 1e-6).all(1); rgb[on] = EARTH * (.55 + .9 * noise(part.p[on] * 34, 5))[..., None]; return rgb
def thrown(line, look, earth, around, material='plain'): part = turned([*line, (0, earth)], around); return material, part, dressed(part, look, earth)
def square(a, b): return np.array([(-a, 0, b), (a, 0, b), (a, 0, -b), (-a, 0, -b), (-a, 0, b)], float)
def cane(line, rad, around=4):                               # a round stem or a wire, open at both ends
    line = np.asarray(line, float); d = unit(np.gradient(line, axis=0)); u = unit(np.cross(d, [.31, .05, 1.])); v = np.cross(d, u); a = np.arange(around + 1) / around * 2 * np.pi
    m = u[:, None] * np.cos(a)[None, :, None] + v[:, None] * np.sin(a)[None, :, None]; return grid(line[:, None] + m * np.broadcast_to(rad, len(line))[:, None, None], m)

def clay(d, w=.24, tall=.88):                                # .88 as high as wide, its foot .62; many have a saucer
    r, h = w / 2, w * tall; f = r * .62; rim = .18 * w; around = 11 if w > .2 else 8; e = h - .12 * h; tone = np.array(CLAY) * d.uniform(.78, 1.1); line = [(f, 0), (r * .86, h - rim), (r * .985, h - rim + .004), (r, h - .006), (r * .97, h), (r * .87, h - .004), (r * .85, e)]
    if d.random() > .5: return Pot([thrown(line, earthen(tone, d.uniform(.15, .8)), e, around, 'plaster')], r, h, e, r * .8)
    s = f * 1.45; dish = turned([(s * .82, 0), (s, .024), (s * .88, .012), (0, .012)], around); look = earthen(tone * .85, .8); part, body, rgb = thrown(line, earthen(tone, d.uniform(.15, .8)), e, around, 'plaster')
    return Pot([(part, body.moved([0, .010, 0]), rgb), ('plaster', dish, look(dish.p, dish.n, dish.e, np.full(dish.p.shape[:2], .5)))], r, h + .010, e + .010, r * .8)
PAINT = {'gold': ([.40, .29, .09], [.10, .19, .11]), 'white': ([.52, .50, .44], [.10, .18, .32]), 'red': ([.33, .065, .05], [.52, .46, .33]), 'blue': ([.09, .17, .29], [.50, .41, .16]), 'green': ([.10, .20, .12], [.50, .47, .37]), 'bare': ([.30, .285, .26], [.31, .295, .27])}
RUST = np.array([.17, .068, .030])
def tin(d, paint='gold', drum=False):                        # 18 litres of olives, oil or cheese once; its lid cut out, and rust where the paint is gone
    body, band = (np.array(c) for c in PAINT[paint]); s = int(d.integers(99)); H, w = (.330, .1425) if drum else (.349, .119); e = H - .05; foot, side, top = [(w - .002, 0), (w, .014), (w - .004, .018)], [(w - .004, y) for y in (.018, .086, .160, .234, H - .045)], [(w - .004, H - .045), (w, H - .038), (w - .002, H), (w - .007, H), (w - .007, e)]
    if drum: q = turned(foot + side[1:] + top[1:] + [(0, e)], 12)
    else: ring = square(w, w); q = join([moulding(ring, [(x - w, y) for x, y in line], cell) for line, cell in ((foot, 1), (side, .085), (top + [(0, e)], 1))])
    p = q.p; mid = p[..., 1].mean(1); c = mix(body, band, ((mid > .086) & (mid < .234))[:, None] * (1 - .8 * soft(.52, .74, noise(p * [15, 13, 15], s + 7)))) * (.80 + .34 * noise(p * 11, s))[..., None]; c = mix(c, [.20, .16, .11], .45 * soft(.45, .8, noise(p * [27, 2.2, 27], s + 1)))
    rust = (1 - soft(0, .11, p[..., 1])) * (.35 + noise(p * 19, s + 2)) + .75 * soft(H - .06, H, p[..., 1]) * noise(p * 23, s + 3) + soft(.60, .78, noise(p * [8, 5, 8], s + 4)) * (.9 if paint == 'bare' else .6); c = mix(c, RUST, np.clip(rust, 0, .95))
    c[(np.abs(p[..., 1] - e) < 1e-6).all(1)] = EARTH; return Pot([('plain', q, c)], w, H, e, w * .85, drum)
POLY = {'blue': [.045, .17, .42], 'sea': [.10, .36, .38], 'red': [.42, .05, .05], 'pale': [.42, .56, .44], 'green': [.05, .22, .09], 'white': [.66, .65, .60], 'black': [.028, .028, .030], 'yellow': [.55, .42, .06], 'lime': [.40, .52, .10], 'pink': [.52, .20, .24], 'purple': [.19, .045, .27]}
def plastic(d, colour): c = np.array(POLY[colour]); return worn(c, grain=.14, size=9, dirt=.5, edge=c * .5 + .3, edges_=.5, foot=.07, streak=.4, seed=int(d.integers(99)))
def tub(d, colour='blue', w=.48, h=.20):                     # a wash tub, a basin
    r = w / 2; f = r * .80; e = h - .05; return Pot([thrown([(f - .01, 0), (f, .008), ((f + r) / 2, h * .5), (r * .97, h - .028), (r * 1.045, h - .022), (r * 1.03, h), (r * .95, h - .004), (r * .92, e)], plastic(d, colour), e, 15 if w > .4 else 11)], r * 1.045, h, e, r * .85)
def bucket(d, colour='blue', w=.31, h=.30):                  # 12 litres as the one in loose.py; .305 x .368 is a pail of paint
    r = w / 2; f = r * (.71 if h < .35 else .88); e = h - .045; a = np.linspace(0, np.pi, 7); lean = np.radians(66); wire = cane(np.stack([r * 1.02 * np.cos(a), h - .024 - r * np.sin(a) ** .9 * np.cos(lean), r * 1.02 * np.sin(a) ** .9 * np.sin(lean) + .004], 1), .003, 3)
    return Pot([thrown([(f, 0), ((f + r) / 2, h * .5), (r * .955, h - .045), (r, h - .040), (r * .98, h - .012), (r * 1.02, h - .004), (r * .96, h), (r * .93, e)], plastic(d, colour), e, 11), ('metal', wire, np.broadcast_to([.40, .39, .37], wire.p.shape))], r * 1.02, h, e, r * .85)
def crate(look, a, b, line, earth, material='plain'): q = moulding(square(a, b), [*line, (-b, earth)]); return material, q, dressed(q, look, earth)   # an open box that reaches a and b
HALF = .19                                                   # half a concrete block: a small pot stands on one, or a cat would walk through it: what is lower than a stair is no body for solids.py
def half(d): q = moulding(square(HALF / 2, HALF / 2), [(0, -.05), (0, HALF), (-HALF / 2, HALF)]); return 'plaster', q, worn([.50, .48, .44], grain=.24, size=30, dirt=.5, foot=.08, streak=.3, seed=int(d.integers(99)))(q.p, q.n, q.e, np.full(q.p.shape[:2], .55))
def foam(d):                                                 # vegetables came in it
    h = .25; e = h - .05; look = worn([.74, .74, .71], grain=.10, size=9, dirt=.55, grime=(.30, .26, .19), foot=.10, streak=.5, seed=int(d.integers(99)))
    return Pot([crate(look, .30, .20, [(-.010, 0), (0, .010), (0, h * .42), (-.006, h * .44), (-.006, h - .03), (0, h - .025), (-.003, h), (-.024, h), (-.027, e)], e)], (.30, .20), h, e, (.26, .16), False)
def wood(d, a=.26, b=.14, h=.27):                            # three boards on a side, once painted
    c = np.array([[.80, .66, .46], [.30, .42, .40], [.62, .56, .46], [.28, .36, .25]][int(d.integers(4))]); s = int(d.integers(99)); e = h - .04; third = h / 3; line = [(0, 0)]
    for k in range(3): line += [(0, k * third + .002), (0, (k + 1) * third - .005)] + ([(-.007, (k + 1) * third - .003), (-.007, (k + 1) * third)] if k < 2 else [(-.002, h), (-.016, h), (-.018, e)])
    _, q, rgb = crate(worn(c, grain=.22, size=7, dirt=.6, edge=c * 1.25, foot=.08, streak=.5, seed=s), a, b, line, e); mid = q.p.mean(1)[:, 1]; gap = (np.abs((mid / third + .5) % 1 - .5) * third < .0035) & (mid > .02) & (mid < h - .02); rgb[gap] *= .25
    soil = (np.abs(q.p[..., 1] - e) < 1e-6).all(1); long = np.abs(q.n[:, :, 2]).mean(1) > .5; pick = lambda on: Part(q.p[on], q.n[on], q.e[on])
    return Pot([('plain', pick(soil), rgb[soil])] + [('wood', pick(on), np.clip(rgb[on] * 1.3, 0, 1), 0, s, grain) for on, grain in ((~soil & long, (1., 0, 0)), (~soil & ~long, (0, 0, 1.)))], (a, b), h, e, (a - .03, b - .03), False)
GLAZE = {'cobalt': [.028, .070, .30], 'sea': [.05, .24, .22], 'ochre': [.42, .22, .045], 'cream': [.62, .56, .42], 'brown': [.13, .055, .030]}
def glazed(d, colour='cobalt', w=.30, tall=.94):             # bare clay at its foot, where the glaze stopped
    r = w / 2; h = w * tall * d.uniform(.95, 1.06); f = r * .60; s = int(d.integers(99)); e = h - .05; base = worn(GLAZE[colour], grain=.20, size=7, dirt=.35, edge=[.34, .20, .11], edges_=.6, seed=s); look = lambda p, n, k, sky: mix(base(p, n, k, sky), [.30, .17, .09], 1 - soft(.10, .22, p[..., 1] / h + .10 * noise(p * [22, 0, 22], s)))
    return Pot([thrown([(f, 0), (r * .84, h * .22), (r * .99, h * .50), (r * .97, h * .74), (r * .86, h * .90), (r * .97, h * .97), (r * .94, h), (r * .82, h - .004), (r * .80, e)], look, e, 12 if w > .2 else 9)], r, h, e, r * .72)
def pebbled(d, w=.42, h=.38):                                # washed concrete, as one in Ohel Moshe
    s = int(d.integers(99)); e = h - .05; base = worn([.40, .36, .30], grain=.22, size=40, dirt=.5, foot=.10, streak=.6, seed=s); look = lambda p, n, k, sky: base(p, n, k, sky) * (.75 + .5 * noise(p * 90, s))[..., None]; a = w / 2
    return Pot([crate(look, a, a, [(-.05, 0), (-.004, h - .06), (0, h - .055), (0, h - .006), (-.004, h), (-.034, h), (-.038, e)], e, 'plaster')], a, h, e, a * .8, False)
def cookpot(d, w=.30, h=.20):                                # an enamel pot whose bottom went, with its two ears
    c = [[.05, .15, .11], [.16, .035, .03], [.05, .09, .20]][int(d.integers(3))]; r = w / 2; e = h - .04; parts = [thrown([(r - .012, 0), (r, .012), (r, h - .008), (r + .006, h - .004), (r - .003, h), (r - .006, e)], worn(c, grain=.16, size=10, dirt=.4, edge=[.03, .03, .03], edges_=.9, seed=int(d.integers(99))), e, 12)]
    for k in (-1, 1): q = cane([(k * (r - .002), h - .045, -.045), (k * (r + .030), h - .040, -.030), (k * (r + .030), h - .040, .030), (k * (r - .002), h - .045, .045)], .006); parts.append(('plain', q, np.broadcast_to([.03, .03, .03], q.p.shape)))
    return Pot(parts, r + .02, h, e, r * .85)


# ---- What grows in them, as it is in January. at: the middle of the earth, inner: how far that reaches, big: 1 for a grown plant
FLOWER = {'red': (.62, .020, .020), 'pink': (.72, .16, .28), 'salmon': (.74, .20, .12), 'white': (.78, .76, .72), 'magenta': (.50, .03, .20)}
flat = lambda a: np.array([np.cos(a), 0, np.sin(a)])
def spots(d, inner, n):                                      # where stalks come out of the earth, and the way each leans
    a, b = inner; first = d.random() * 6.283
    for k in range(n): t = first + k * 2.39996; q = np.sqrt((k + .5) / n) * .8; p = np.array([np.cos(t) * q * a, 0, np.sin(t) * q * b]); yield p, unit(p / max(a, b) + flat(t) * .25)
def geranium(L, d, at, inner, big, flower='red', rich=1.):   # leggy, green all winter, with a head of flowers here and there; rich: how many leaves, for one that is only seen from afar
    n = int(round((3 if inner[0] < .2 else 5) + 2 * big)); c = np.array(FLOWER[flower]); heads = 0
    for k, (p, out) in enumerate(spots(d, inner, n)):
        up = unit(out * d.uniform(.15, .75) + UP); foot = at + p; top = foot + up * big * d.uniform(.13, .30) * (1 - .4 * (k > n - 3)); long = np.linalg.norm(top - foot); first = d.random() * 6.283; many = int((8 + 4 * big) * rich)
        for f in (np.cross(up, UP + [.1, 0, .2]), out): L.card('stem', foot, up, f, (.72, .62, .5), 1.1, long=long)
        for i in range(many):                                # a dome of leaves that look outwards, each on a stalk of its own
            high = 1 - i / many; a = first + i * 2.39996 + d.normal(0, .2); v = unit(flat(a) * (1.15 - .75 * high) + out * .25 + UP * (.15 + .9 * high * high)); q = top - up * long * .62 * (1 - high) + v * (.030 + .035 * (1 - high)); way = unit(v - UP * (.75 + .5 * d.random()) + d.normal(0, .15, 3))
            L.card('geranium', q - way * .018, way, unit(v + UP * .25 + d.normal(0, .16, 3)), np.array([.88, 1, .74]) * d.uniform(.66, 1.) * (.72 + .28 * high), d.uniform(.72, 1.12), n=v * .8 + UP * .6, dark=.78)
        if d.random() < .32 or not heads and k == n - 1:
            heads += 1; way = unit(up + d.normal(0, .16, 3)); held = L.card('stem', top, way, out, (.7, .95, .55), .45, long=.11); q = top + way * .062
            for a in (0, 1.57)[:2 * held]: L.card('head', q, way, flat(a + d.random()), c * d.uniform(.8, 1.05), d.uniform(.75, 1.1), n=UP + out * .4, dark=.75)
def aloe(L, d, at, inner, big):
    n = int(11 + 8 * big)
    for k in range(n): a = k * 2.39996 + d.normal(0, .1); deep = k / n; out = flat(a); way = unit(out * (1.25 - 1.05 * deep) + UP * (.35 + .9 * deep)); L.card('aloe', at + out * .025 * (1 - deep), way, unit(UP - way * way[1] - out * .15), np.array([.92, 1, .90]) * d.uniform(.72, 1.), big * d.uniform(.62, .95), n=out * .7 + UP * .6, bend=-.55 * (1 - deep), steps=2, dark=.55, moves=(0, 0))
def jade(L, d, at, inner, big):
    top = at + UP * .13 * big; n = 3 * int(5 + 5 * big); r = .15 * big
    for k in range(4): a = k * 1.57 + d.random(); v = unit(flat(a) * .7 + UP); L.card('stem', at + flat(a) * .02, v, np.cross(v, flat(a)), (.75, .58, .42), 2.2, long=.17 * big, moves=(0, 0))
    for k in range(n): z = 1 - 1.35 * (k + .5) / n; a = k * 2.39996; w = np.sqrt(max(0, 1 - z * z)); v = np.array([w * np.cos(a), z * .85, w * np.sin(a)]); way = unit(v + UP * .55); L.card('jade', top + v * r * d.uniform(.55, .85), way, np.cross(way, flat(d.random() * 6.3)), d.uniform(.68, 1.), d.uniform(.8, 1.15) * (.6 + .5 * big), n=v + UP * .4, dark=.6, moves=(0, 0))
def snake(L, d, at, inner, big):
    for p, out in spots(d, inner, int(6 + 7 * big)): L.card('snake', at + p * .8, UP + out * .16 + d.normal(0, .02, 3), flat(d.random() * 6.283), d.uniform(.72, 1.), big * d.uniform(.75, 1.2), n=out + UP * .3, dark=.5, moves=(0, 0))
def herb(L, d, at, inner, big):                              # rosemary
    for p, out in spots(d, inner, int(9 + 11 * big)): way = unit(out * d.uniform(.1, .75) + UP); L.card('herb', at + p * .7, way, np.cross(way, flat(d.random() * 6.3)), np.array([.95, 1, .9]) * d.uniform(.68, 1.), big * d.uniform(.75, 1.15), n=out * .7 + UP * .6, dark=.5)
def strap(L, d, at, inner, big):                             # clivia, spider plant: long leaves that bend over
    n = int(18 + 16 * big)
    for k in range(n): a = k * 2.39996 + d.normal(0, .2); out = flat(a); way = unit(out * d.uniform(.25, .7) + UP); L.card('blade', at + out * .03, way, unit(UP * .8 - out * .3), d.uniform(.60, 1.), big * d.uniform(.8, 1.15), n=out * .6 + UP * .7, bend=d.uniform(.9, 1.9), steps=3, dark=.5)
def pear(L, d, at, inner, big):                              # a prickly pear, pad on pad
    pads = [(at + flat(a) * .02, unit(flat(a) * .25 + UP), flat(a + 1.57), big) for a in (d.random() * 3, 2 + d.random())]
    for k in range(int(6 + 5 * big)):
        p, way, face, size = pads[k]; L.card('pad', p, way, face, d.uniform(.74, 1.), size, n=face * .5 + UP * .6, dark=.7, moves=(0, 0)); high = PICTURES['pad'][5] * size
        for s in (-1, 1): side = np.cross(way, face); pads.append((p + way * high * .90 + side * s * high * .16, unit(way * .8 + side * s * d.uniform(.5, .9) + d.normal(0, .15, 3)), unit(face + d.normal(0, .45, 3)), size * d.uniform(.72, .95)))
def trail(L, d, at, inner, big):                             # ivy that spills over the rim
    for p, out in spots(d, inner, int(7 + 6 * big)): L.card('runner', at + out * max(inner) * .33, unit(out + UP * d.uniform(.25, .8)), UP + out * .2, d.uniform(.62, 1.), d.uniform(.75, 1.05) * (.6 + .4 * big), n=out * .5 + UP * .7, bend=d.uniform(1.2, 2.2), steps=3, dark=.75)
def sapling(L, d, at, inner, big):                           # a young lemon
    top = at + UP * .52 * big; n = int(14 + 12 * big)
    for f in ((1, 0, 0), (0, 0, 1)): L.card('stem', at, UP, f, (.6, .5, .4), 1.8, long=.52 * big)
    for k in range(n): z = 1 - 1.5 * (k + .5) / n; a = k * 2.39996; w = np.sqrt(max(0, 1 - z * z)); v = np.array([w * np.cos(a), z, w * np.sin(a)]); way = unit(v * .8 + UP * .45 + d.normal(0, .25, 3)); L.card('twig', top + v * d.uniform(0, .09) * big - way * .03, way, unit(v + UP * .5 + d.normal(0, .5, 3)), d.uniform(.55, 1.), d.uniform(.62, .95) * big, n=v + UP * .4, dark=.6)
def dead(L, d, at, inner, big):                              # nobody watered it
    for p, out in spots(d, inner, 5): v = unit(out * .5 + UP); L.card('stem', at + p * .5, v, np.cross(v, out), (.5, .36, .27), .8, long=d.uniform(.12, .30)); L.card('dry', at + p + UP * .012, flat(d.random() * 6.3), UP, d.uniform(.6, .95), .8, n=UP)


# ---- Climbers and trees. They grow as trees.py has them grow, towards free places, and every branch is as thick as what it carries
class Shoot:
    """A stem along the points of `root` that parts towards the places of `crown`; room says whether a joint may be there, and what grows on from one that may not goes with it.
    wood: its skin; P, parent, load: its joints, for what grows on them."""
    def __init__(s, seed, root, crown, thick, least, around=5, near=.13, step=.17, reach=1.1, pull=(0, .06, 0), power=.46, room=None):
        t = Tree(seed); s.d = t.r; P, parent, *_ = t.grow([(p, k - 1 if k else None) for k, p in enumerate(root)], crown, near, step, reach, pull); ok = np.ones(len(P), bool)
        for k in range(len(root), len(P)): ok[k] = ok[parent[k]] and (room is None or room(P[k]))
        new = np.cumsum(ok) - 1; s.P = P[ok]; s.parent = [None if parent[k] is None else int(new[parent[k]]) for k in np.flatnonzero(ok)]; s.load = np.ones(len(s.P)); s.load[0] = 0; kids = [[] for _ in s.P]
        for k in range(len(s.P) - 1, 0, -1): kids[s.parent[k]].append(k); s.load[s.parent[k]] += s.load[k]
        s.drawn = t.branches(s.P, s.parent, kids, s.load, thick, power, around, least) > least; s.ends = np.array([k for k in range(len(root), len(s.P)) if s.drawn[k] and not s.drawn[kids[k]].any()]); sides = [1 - int((f[:, 1] - f[:, 0]).min()) for _, _, f in t.wood]; lines = [p.reshape(-1, k, 3).mean(1) for (p, _, _), k in zip(t.wood, sides)]
        for j, (p, _, _) in enumerate(t.wood[1:], 1):        # a twig starts on the line its branch is drawn along, and a thick branch is drawn with fewer bends than it has
            a = np.concatenate([q[:-1] for i, q in enumerate(lines) if i != j]); b = np.concatenate([q[1:] for i, q in enumerate(lines) if i != j]) - a; c = lines[j][0]; on = a + b * np.clip(((c - a) * b).sum(1) / np.maximum((b * b).sum(1), 1e-12), 0, 1)[:, None]; p[:sides[j]] += on[np.linalg.norm(on - c, axis=1).argmin()] - c
        s.wood = join([Part(p[f[:, [0, 1, 2, 0, 2, 3]].reshape(-1, 3)], n[f[:, [0, 1, 2, 0, 2, 3]].reshape(-1, 3)]) for p, n, f in t.wood])
    def twigs(s, n, limit):                                  # places on its thin shoots, and the way each of them goes; what is too thin to be drawn says only where to
        thin = np.flatnonzero(s.load <= limit); thin = thin[thin >= 1]
        for k in s.d.choice(thin, n):
            a = k
            while not s.drawn[a]: a = s.parent[a]
            if a == k: a = s.parent[k]; yield s.P[k] + (s.P[a] - s.P[k]) * s.d.random(), unit(s.P[k] - s.P[a])
            else: yield s.P[a], unit(s.P[k] - s.P[a])
def bougainvillea(L, g, n, limit=2.5, out=(0, 0, 1.)):       # some of its flowers faded, some canes bare, as in winter; its flowers sit at the ends
    d = g.d; out = np.asarray(out)
    for p, along in g.twigs(n, limit):
        way = unit(along * .55 + out * .45 + UP * .15 + d.normal(0, .45, 3)); tint = np.array([.88, .78, .84] if d.random() < .2 else [1, 1, 1.]) * d.uniform(.66, 1.08); L.card('spray', p - way * .05, way, unit(out + UP * .3 + d.normal(0, .55, 3)), tint, d.uniform(.95, 1.45), n=out * .7 + UP * .6, dark=.7, moves=(.05, .6))
    for p, along in g.twigs(n // 6, limit): way = unit(along * .7 + out * .5 + UP * .3 + d.normal(0, .4, 3)); L.card('stem', p, way, unit(out + d.normal(0, .5, 3)), (.62, .52, .47), .7, long=d.uniform(.22, .48), moves=(.05, .5))
def ivy(L, d, places, tops):                                 # flat on a wall (x along it, z out of it), shoot over shoot; tops: how near each place is to the edge
    for p, k in zip(places, tops):                           # a shoot, and one leaf that stands off it
        lean = d.normal(0, .95 - .45 * k); way = unit(np.array([np.sin(lean), np.cos(lean), .16 + .25 * k])); held = L.card('runner', p - way * .12 + [0, 0, .045 + .035 * d.random()], way, unit(np.array([d.normal(0, .2), .15, 1.])), d.uniform(.5, 1.) * (1 + .15 * k), d.uniform(.95, 1.45) * (1 - .3 * k), n=(0, .5, 1), dark=.85, moves=(0, .10))
        q = p + np.append(d.normal(0, .06, 2), .075 + .04 * d.random()); way = unit(np.append(d.normal(0, .7), [-.7 + d.normal(0, .5), .35])); held and L.card('ivy', q, way, unit(np.array([0, .4, 1.]) + d.normal(0, .3, 3)), np.array([.95, 1, .9]) * d.uniform(.6, 1.1), d.uniform(.8, 1.4), n=(0, .5, 1), dark=.85, moves=(0, .10))
def lemon(L, high=2.9, seed=3):                              # a round dark crown almost down to the knee of a man, yellow with fruit in January
    d = np.random.default_rng(seed); mid = np.array([.05, high * .66, 0]); wide = np.array([.92, .84, .92]) * high / 2.9; g = Shoot(seed, [(0, -.1, 0), (.004, .14, .002), (.016, .36, .006), (.034, .58, .002), (.05, .76, -.012)], blob(d, 260, mid, wide * .92, .35), .062, .0065, 6, .15, .13, 1.4)
    for p, along in g.twigs(430, 2.5): out = (p - mid) / wide; deep = min(1, np.linalg.norm(out)); out = unit(out); way = unit(along * .7 + out * .6 + UP * .15 + d.normal(0, .45, 3)); L.card('twig', p, way, unit(out * .7 + UP * .7 + d.normal(0, .5, 3)), (.34 + .70 * deep ** 1.5) * d.uniform(.85, 1.1), d.uniform(.85, 1.25), n=out + UP * .35, dark=.8, moves=(.15, .7))
    fruit = turned([(0, 0), (.026, .014), (.026, .050), (0, .070)], 6); hang = []
    for p, along in sorted(g.twigs(110, 2.5), key=lambda q: -np.linalg.norm((q[0] - mid) / wide))[:26]: c = np.array([.86, .60, .040]) * d.uniform(.85, 1.05); q = fruit.moved(p + unit((p - mid) / wide) * [.05, .02, .05] + [0, -.085, 0], turn((d.normal(), 0, d.normal()), d.uniform(0, .5))); hang.append(('plain', q, np.broadcast_to(c, q.p.shape)))
    return [('bark', g.wood, np.ones(3), 0, 1.2), *hang]
def loquat(L, high=3.3, seed=5):                             # big stiff leaves in stars at the ends of its branches, the last flowers between them
    d = np.random.default_rng(seed); mid = np.array([0, high * .66, .05]); wide = np.array([1.05, .95, 1.05]) * high / 3.3; g = Shoot(seed, [(0, -.1, 0), (-.012, .16, .006), (-.020, .42, .016), (-.010, .70, .028), (.012, .96, .04)], blob(d, 300, mid, wide * .85, .40), .066, .008, 6, .19, .16, 1.6)
    for k in g.ends:
        p, along = g.P[k], unit(g.P[k] - g.P[g.parent[k]]); out = unit((p - mid) / wide); up = unit(along * .5 + out * .6 + UP * .5); x = unit(np.cross(up, [.3, .1, 1])); z = np.cross(up, x); n = 7 + int(d.integers(4))
        for i in range(n): a = i * 2.39996 + d.random() * .3; v = x * np.cos(a) + z * np.sin(a); way = unit(v + up * d.uniform(-.1, .9)); L.card('loquat', p - up * .03 * i / n, way, unit(up - way * (up @ way) + d.normal(0, .1, 3)), d.uniform(.62, 1.05), d.uniform(.85, 1.3), n=up * .8 + v * .4, bend=d.uniform(.2, .7), steps=1, dark=.7, moves=(.15, .6))
        if d.random() < .55: [L.card('panicle', p, up, v, d.uniform(.75, 1.), d.uniform(.8, 1.1), n=up, moves=(.15, .3)) for v in (x, z)]
    return [('bark', g.wood, np.ones(3), 0, 1.2)]
def fig(L, high=3.2, seed=8):                                # bare: a short thick trunk, limbs that turn up at their ends
    d = np.random.default_rng(seed); mid = np.array([0, high * .62, 0]); crown = blob(d, 170, mid, np.array([1.25, 1.0, 1.25]) * high / 3.2, .55); g = Shoot(seed, [(0, -.1, 0), (.010, .10, .006), (.030, .28, .014), (.046, .46, .010), (.05, .62, 0)], crown[crown[:, 1] > .9], .085, .0085, 7, .24, .15, 1.7, (0, .22, 0), .42)
    for p, along in g.twigs(12, 1.2): L.card('dry', p, unit(-UP + d.normal(0, .4, 3)), unit(d.normal(0, 1, 3)), d.uniform(.7, 1.), d.uniform(1.0, 1.7), moves=(.2, .9))
    return [('bark', g.wood, np.ones(3), 0, 1.2)]
def bed(d, r=.62, high=.20, n=10):                           # a ring of rough stones with earth in it, for a tree in paving
    long = 2 * r * np.tan(np.pi / n) - .010; parts = []
    for k in range(n):
        a = (k + .5) / n * 2 * np.pi; tall = high + d.uniform(-.018, .018); q = block((0, tall / 2 - .06, 0), (long * d.uniform(.93, 1.), tall + .12, .15 + d.uniform(-.012, .012)), .014); m = turn(UP, np.pi / 2 - a + d.uniform(-.05, .05)); parts.append(('plaster', q.moved([r * np.cos(a), 0, r * np.sin(a)], m), worn(np.array([.80, .74, .62]) * d.uniform(.78, 1.05), grain=.24, size=8, dirt=.6, foot=.10, streak=.4, seed=int(d.integers(99))), 0, .5))
    q = np.linspace(0, r, 5)[:, None]; a = np.linspace(0, 2 * np.pi, 15); p = np.stack([q * np.cos(a), np.zeros((5, 15)), q * np.sin(a)], -1); p[..., 1] = high - .055 + .035 * (1 - q / r) * noise(p * 5, 3); p[:, -1] = p[:, 0]; soil = grid(p, UP); parts.append(('plain', soil, lambda p, n, e, sky: EARTH * 1.5 * (.6 + .8 * noise(p * 17, 6))[..., None])); return parts
def banana(L, seed=4, high=.95):                             # a young one; the cold has torn and browned its leaves
    d = np.random.default_rng(seed); stem = turned([(.085, 0), (.075, high * .4), (.055, high), (0, high + .05)], 9); look = lambda p, n, e, sky: mix([.30, .31, .13], [.16, .10, .05], soft(.45, .75, noise(p * [26, 2.5, 26], 5)))
    for k in range(9): a = k * 2.39996 + d.normal(0, .2); old = k < 2; out = flat(a); way = unit(out * (.9 if old else d.uniform(.35, .6)) + UP * (.3 if old else 1)); L.card('banana', out * .05 + UP * (high - .02 - .08 * old), way, unit(UP - out * .5), (.52, .36, .20) if old else np.array([1, 1, .92]) * d.uniform(.75, 1.02), d.uniform(.72, 1.05), n=UP + out * .3, bend=2.1 if old else d.uniform(.9, 1.5), steps=4, dark=.7, moves=(0, .7))
    return [('plain', stem, look)]
