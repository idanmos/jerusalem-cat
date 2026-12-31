"""The tin and the iron of the street: what the buttons, the loading screen and the pause are made of (`DesignSystem/Street.swift`).

    python3 ios/tools/street-art.py [Tin Slats ...]     all of them if none is named

Everything is drawn here, in relief under one light from above on the left. A plate and a slat carry only light and wear, and SwiftUI puts the colour
under them: one picture serves every enamel and every painting. The cat is our own, a picture from the game (`pictures/cat_front.png`) cut into a few flat
tones as a can of paint would, with eyes, nose and mouth drawn by hand. The letters of the name are our own strokes.
The pictures are drawn for 3x and made smaller for 2x, which is all that an iPad, a Mac and a television know. Needs numpy, scipy and Pillow.
"""
import json, math, sys
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage as nd

HERE = Path(__file__).parent
ASSETS = HERE.parent / 'JerusalemCat/Assets.xcassets/Street'
K, LIMIT = 3, 2_400_000                      # pixels a point; bytes for all the pictures together, 2x and 3x. Fewer colours would make bands in the soft light
SUN = np.array([-.30, -.80, .52])            # x to the right, y down, z to the eye
NIGHT, WARM = (.03, .04, .10), (1., .97, .90)
STEEL, INK, WHITE = (.66, .67, .68), (.045, .055, .115), (.98, .965, .93)
AMBER, TURQUOISE = (1., .70, .20), (.02, .49, .51)   # of the stick; it carries no words, so its turquoise may be lighter than the plates in Street.swift


# MARK: helpers

def smooth(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def noise(h, w, size, seed, octaves=4):
    """Soft spots about `size` pixels wide, that go on over the edges of the picture"""
    r, out = np.random.default_rng(seed), np.zeros((h, w), np.float32)
    for o in range(octaves):
        spots = nd.gaussian_filter(r.normal(size=(h, w)).astype(np.float32), max(.6, size / 2.4 / 2 ** o), mode='wrap')
        out += spots / spots.std() * .5 ** o
    return out / out.std()


def rounded(h, w, r, k=4):
    im = Image.new('L', (w * k, h * k))
    ImageDraw.Draw(im).rounded_rectangle((0, 0, w * k - 1, h * k - 1), r * k, fill=255)
    return np.asarray(im.resize((w, h), Image.LANCZOS)).astype(np.float32) / 255


def depth(mask):
    """How far a pixel is from the edge"""
    return nd.distance_transform_edt(np.pad(mask > .5, 1))[1:-1, 1:-1].astype(np.float32)


def grid(h, w):
    y, x = np.mgrid[0:h, 0:w].astype(np.float32)
    return x + .5, y + .5


def light(Z, shine=0., gloss=26, sky=(.56, .60, .68), sun=(.78, .72, .62), wrap=False):
    """The light on a form, as a part of what a flat sheet gets, and its shine. Heights are in pixels"""
    mode = 'wrap' if wrap else 'nearest'
    P = np.pad(Z, 1, mode='wrap' if wrap else 'edge')
    gy, gx = (g[1:-1, 1:-1] for g in np.gradient(P))
    n = np.stack([-gx, -gy, np.ones_like(Z)], -1)
    n /= np.linalg.norm(n, axis=-1, keepdims=True)
    L = SUN / np.linalg.norm(SUN)
    open_ = 1 - sum(.35 * np.clip((nd.gaussian_filter(Z, r * K, mode=mode) - Z) / (r * K * 1.1), 0, 1) for r in (1.5, 4.5))
    lit = np.clip(n @ L, 0, 1)[..., None]
    part = (np.array(sky) * np.clip(open_, .25, 1)[..., None] + np.array(sun) * lit) / (np.array(sky) + np.array(sun) * L[2])
    half = L + [0, 0, 1]
    spark = np.clip(n @ (half / np.linalg.norm(half)), 0, 1) ** gloss * shine
    return part, spark


def lit(Z, colour, shine=.07, gloss=26, **k):
    part, spark = light(Z, shine, gloss, **k)
    return np.clip(np.clip(np.asarray(colour) ** 2.2 * part + spark[..., None], 0, 1) ** (1 / 2.2), 0, 1)


class Film:
    """A picture with a clear ground, built up layer by layer"""
    def __init__(self, h, w): self.c, self.a = np.zeros((h, w, 3), np.float32), np.zeros((h, w), np.float32)

    def lay(self, colour, cover):
        cover = np.clip(cover, 0, 1)
        a = cover + self.a * (1 - cover)
        k = np.where(a > 1e-4, cover / np.maximum(a, 1e-4), 0)[..., None]
        self.c, self.a = self.c * (1 - k) + np.asarray(colour, np.float32) * k, a
        return self

    def relief(self, Z, shine=0., gloss=26, strength=1., cut=1., **k):
        """The light and the shadow of a form, for whatever colour lies under it"""
        part, spark = light(Z, 0, gloss, **k)
        half = light(Z, shine, gloss, **k)[1]
        m = part.mean(-1) ** (1 / 2.2)
        self.lay(NIGHT, (1 - m) * strength * cut)
        return self.lay(WARM, (np.clip(m - 1, 0, 1) * .9 + half) * strength * cut)

    def image(self): return Image.fromarray((np.clip(np.dstack([self.c, self.a]), 0, 1) * 255 + .5).astype(np.uint8), 'RGBA')


# MARK: tin

CORNER, CAP, SIDE = 8, 20, 128               # points: the corner of a plate, the part that never stretches, the whole picture


def tin():
    """What lies over the colour of any plate: a rolled rim, a groove, a strip of sky, four bolts, and chips where hammers and ladders met it.
    The middle of each side repeats, so no chip crosses its ends"""
    n = SIDE * K
    x, y = (v / K for v in grid(n, n))
    mask = rounded(n, n, CORNER * K)
    e = depth(mask) / K
    ends = np.maximum.reduce([np.exp(-((v - at) / 1.6) ** 2) for v in (x, y) for at in (CAP, SIDE - CAP)])
    spots = noise(n, n, 7 * K, 6) * (1 - ends)
    paint = smooth(.6, 2.1, e + .85 * spots + .75) * (1 - smooth(2.05, 2.5, .62 * spots + 1.5 * np.exp(-e / 5.2)))
    Z = 2.5 * (1 - np.exp(-e / 1.3)) - 1.1 * np.exp(-((e - 4.5) / 1.) ** 2) + .4 * paint
    bolt = np.zeros_like(e)
    for cx in (6.5, SIDE - 6.5):
        for cy in (6.5, SIDE - 6.5):
            d = np.hypot(x - cx, y - cy)
            bolt = np.maximum(bolt, smooth(2.75, 2.25, d))
            Z = Z + 1.8 * np.sqrt(np.clip(1 - (d / 2.8) ** 2, 0, 1)) - .5 * np.exp(-((d - 3.3) / .5) ** 2)
    f = Film(n, n)
    strip = np.exp(-((y - 9.5) / 4.2) ** 2) * smooth(4, 14, x) * smooth(4, 14, SIDE - x)
    f.lay(WARM, .17 * strip)                                                    # the sky in the enamel
    grain = 1 + .035 * noise(n, n, 3 * K, 8, 2)[..., None]
    f.relief(Z * K, shine=.07)
    bare = np.maximum(1 - paint, bolt)
    edge = smooth(.15, .85, nd.gaussian_filter(1 - paint, .5 * K)) * (1 - bare)  # the thick edge of the paint round a chip
    f.lay(NIGHT, .30 * edge)
    f.lay(lit(Z * K, np.array(STEEL) * grain, .10), bare)
    f.a *= mask
    return f.image()


def glow():
    """A warm light on the rim and the bolts, for the plate that can be pressed with effect now. It reaches 8 points beyond the plate"""
    out, side = 8, 64
    n = (side + 2 * out) * K
    x, y = (v / K - out for v in grid(n, n))
    mask = np.zeros((n, n), np.float32)
    mask[out * K:-out * K, out * K:-out * K] = rounded(side * K, side * K, CORNER * K)
    inside, beyond = depth(mask) / K, nd.distance_transform_edt(mask <= .5) / K
    f = Film(n, n)
    f.lay((1., .80, .40), .85 * np.exp(-(beyond / 3.4) ** 1.35) * (1 - mask))
    f.lay((1., .93, .66), mask * np.exp(-((inside - .9) / 1.1) ** 2) * (.95 - .35 * y / side))
    for cx in (6.5, side - 6.5):
        for cy in (6.5, side - 6.5):
            d = np.hypot(x - cx, y - cy)
            f.lay((1., .90, .58), .55 * np.exp(-(d / 4.4) ** 2) * mask)
            f.lay((1., .98, .86), .9 * smooth(2.5, 1.2, np.hypot(x - cx + .4, y - cy + .6)))
    return f.image()


def ring():
    """The hoop of the stick, enamel on iron, with its shadow"""
    room, r, w = 140, 64, 8.2
    n = room * K
    x, y = (v / K - room / 2 for v in grid(n, n))
    d = np.hypot(x, y)
    e = w / 2 - abs(d - r + w / 2)
    spots = noise(n, n, 6 * K, 6)
    paint = smooth(-.3, .5, e * .5 + spots * .5) * (1 - smooth(1.75, 2.1, spots))
    f = Film(n, n)
    shadow = smooth(w / 2 + .3, w / 2 - .3, abs(np.hypot(x - .8, y - 2.8) - r + w / 2))
    f.lay(NIGHT, .55 * nd.gaussian_filter(shadow, 1.8 * K))
    colour = np.array(STEEL) * (1 - paint[..., None]) + np.array(TURQUOISE) * 1.12 * paint[..., None]
    f.lay(lit(2.6 * (1 - np.exp(-np.clip(e, 0, 9) / 1.3)) * K, colour, .16, 14), smooth(-.25, .25, e))
    return f.image()


def knob():
    """The cap of a spray can seen from above"""
    room, r = 72, 28
    n = room * K
    x, y = (v / K - room / 2 for v in grid(n, n))
    d = np.hypot(x, y)
    Z = 4 * (1 - np.exp(-np.clip(r - d, 0, 99) / 2)) - 2.5 * np.exp(-((d - r * .68) / 1.3) ** 2) + 3.5 * smooth(r * .34, r * .26, d)
    teeth = .5 + .5 * np.cos(np.arctan2(y, x) * 34)
    colour = np.ones((n, n, 3), np.float32) * AMBER * (1 - .16 * teeth * smooth(r * .74, r * .80, d))[..., None]
    for part, to in ((smooth(r * .30, r * .26, d), (.97, .97, .97)), (smooth(r * .09, r * .05, d), INK)):
        colour = colour * (1 - part[..., None]) + np.array(to) * part[..., None]
    f = Film(n, n)
    f.lay(NIGHT, .6 * nd.gaussian_filter(smooth(r + .3, r - .3, np.hypot(x - .5, y - 3)), 2. * K))
    return f.lay(lit(Z * K, colour, .18, 20), smooth(r + .3, r - .3, d)).image()


# MARK: iron

SLAT, SLATS, WIDE = 23, 12, 320               # points: one slat, how many are in the picture, and its width


def slats():
    """The slats of a shutter, to lie over any painting: a round belly, a sharp groove and a small lip each. The wear is of the paint: scratches along them, chips, thin paint in the grooves"""
    h, w = SLAT * SLATS * K, WIDE * K
    _, y = grid(h, w)
    y = (y / K) % SLAT / SLAT
    Z = np.where(y < .86, np.sin(np.clip(y / .86, 0, .9999) * np.pi) ** .62 * 4.5, -1.75 * np.sin((y - .86) / .14 * np.pi)) + noise(h, w, 80 * K, 3, 2) * .5
    long_ = nd.gaussian_filter(np.random.default_rng(5).normal(size=(h, w)).astype(np.float32), (.7, 17 * K), mode='wrap')
    belly = np.exp(-((y - .42) / .16) ** 2)
    scratch = smooth(2.1, 3.0, long_ / long_.std() + 1.0 * belly)
    chip = smooth(2.75, 3.1, noise(h, w, 5 * K, 6) + .5 * belly)
    f = Film(h, w)
    f.lay((.60, .62, .63), np.clip(.30 * smooth(.80, .90, y) + .40 * scratch + .7 * chip, 0, 1))
    f.lay((.20, .15, .11), np.clip(.30 * smooth(.84, .93, y) + .035 * noise(h, w, 90 * K, 9, 2), 0, .5))
    return f.relief(Z * K, .085, 11, sky=(.50, .54, .64), sun=(.78, .71, .60), wrap=True).image()


def metal(h, w, Z, colour, seed, rust=(1.5, 2.2), more=0., shine=.10):
    """Bare iron with rust, opaque, that goes on over its left and right edges"""
    red = smooth(*rust, noise(h, w, 8 * K, seed + 3) + more)[..., None]
    colour = np.array(colour) * (1 + .06 * noise(h, w, 12 * K, seed)[..., None]) * (1 - red) + np.array([.34, .20, .12]) * red
    return Image.fromarray((lit(np.broadcast_to(Z, (h, w)) * K, np.clip(colour, 0, 1), shine, 10, wrap=True) * 255 + .5).astype(np.uint8))


def rail():
    x = grid(192 * K, 15 * K)[0] / K
    return metal(192 * K, 15 * K, np.interp(x, [0, 2, 4.5, 10, 12.5, 15], [0, 3.5, 4, 4, 3.5, 0]), (.30, .31, .33), 2, (1.8, 2.5))


def box():
    """The case the shutter rolls into, seen from the street. Its lower edge counts: above it as much is shown as there is room"""
    up = 72 - grid(72 * K, 192 * K)[1] / K
    return metal(72 * K, 192 * K, 4.5 * (1 - np.exp(-up / 2)) - 1.5 * np.exp(-((up - 13) / 1.5) ** 2), (.235, .27, .33), 4, (2.1, 2.8), 1.1 * np.exp(-up / 4))


def bar():
    y = grid(18 * K, 192 * K)[1] / K
    return metal(18 * K, 192 * K, np.interp(y, [0, 2, 14.5, 18], [0, 4, 4, -1]), (.42, .43, .45), 6, (1.8, 2.5), shine=.14)


def handle():
    h, w = 28 * K, 92 * K
    f = Film(h, w)
    grip = np.zeros((h, w), np.float32)
    grip[5 * K:18 * K, 8 * K:-8 * K] = rounded(13 * K, 76 * K, 6 * K)
    hole = np.zeros_like(grip)
    hole[10 * K:26 * K, 14 * K:-14 * K] = rounded(16 * K, 64 * K, 3.5 * K)
    grip = np.clip(grip - hole, 0, 1)
    f.lay(NIGHT, .8 * nd.gaussian_filter(nd.shift(grip, (3 * K, 1.5 * K), order=1), 1.6 * K))
    return f.lay(lit(np.minimum(depth(grip), 2.5 * K) * 1.2, np.ones((h, w, 3)) * (.74, .72, .66), .3, 12), grip).image()


# MARK: the switch of an electricity box

def breaker():
    """The body of a circuit breaker: white plastic, a screw above, the slot of its lever, and a socket below for the lamp"""
    h, w = 50, 34
    H, W = (h + 8) * K, (w + 8) * K
    x, y = (v / K - 4 for v in grid(H, W))
    body = np.zeros((H, W), np.float32)
    body[4 * K:-4 * K, 4 * K:-4 * K] = rounded(h * K, w * K, 3 * K)
    slot = np.zeros_like(body)
    slot[(4 + 11) * K:(4 + 39) * K, (4 + 9) * K:(4 + 25) * K] = rounded(28 * K, 16 * K, 3 * K)
    e, s = depth(body) / K, depth(slot) / K
    screw, socket = np.hypot(x - w / 2, y - 5.6), np.hypot(x - w / 2, y - 44.4)
    cross = smooth(.5, .25, np.minimum(abs(x - w / 2), abs(y - 5.6))) * smooth(2.0, 1.7, screw)
    Z = 2.2 * (1 - np.exp(-e / .9)) - 3. * (1 - np.exp(-s / .7)) + .8 * np.sqrt(np.clip(1 - (screw / 2.8) ** 2, 0, 1)) - .7 * cross - 1.2 * smooth(3.4, 2.6, socket)
    colour = np.ones((H, W, 3), np.float32) * (.93, .92, .88) * (1 - .82 * slot[..., None])
    for part, to in ((smooth(2.8, 2.4, screw), (.62, .60, .55)), (smooth(3.1, 2.7, socket), (.22, .08, .06))):
        colour = colour * (1 - part[..., None]) + np.array(to) * part[..., None]
    f = Film(H, W)
    f.lay(NIGHT, .55 * nd.gaussian_filter(nd.shift(body, (2 * K, .6 * K), order=1), 1.4 * K))
    return f.lay(lit(Z * K, colour, .06, 20), body).image()


def lever():
    """What a thumb flips in it. It stands out, and throws a shadow into the slot"""
    h, w = 20, 22
    x, y = (v / K for v in grid(h * K, w * K))
    form = np.zeros((h * K, w * K), np.float32)
    form[3 * K:-5 * K, 4 * K:-4 * K] = rounded(12 * K, 14 * K, 2.5 * K)
    e = depth(form) / K
    grooves = np.exp(-(((y - 9) % 3 - 1.5) / .5) ** 2) * smooth(1.5, 2.5, e)
    f = Film(h * K, w * K)
    f.lay((0, 0, 0), .75 * nd.gaussian_filter(nd.shift(form, (2.4 * K, .5 * K), order=1), 1.2 * K))
    return f.lay(lit((3 * (1 - np.exp(-e / 1.1)) - .7 * grooves) * K, np.ones((h * K, w * K, 3)) * (.13, .15, .22), .16, 16), form).image()


# MARK: paint

class Wall(Film):
    """Paint from a can: soft at the edge, with drops that flew"""
    seed = 11

    def mist(self, mask, colour, soft, cover, drops=True):
        self.seed += 1
        g = nd.gaussian_filter(mask.astype(np.float32), soft)
        q = g * cover
        if drops:
            hit = np.random.default_rng(self.seed).random(mask.shape) < g * (1 - mask) * .022
            q = np.maximum(q, nd.gaussian_filter(hit.astype(np.float32), 1.1) * 6)
        self.lay(colour, q)


def grow(mask, r):
    return smooth(-1.2, 1.2, r - nd.distance_transform_edt(mask <= .5)).astype(np.float32)


def curve(points, n=14):
    """A smooth line through the points"""
    p = np.array(points, float)
    if len(p) < 3: return p
    q, out = np.vstack([2 * p[0] - p[1], p, 2 * p[-1] - p[-2]]), []
    for i in range(1, len(q) - 2):
        a, b, c, d = q[i - 1:i + 3]
        out += [.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3) for t in np.linspace(0, 1, n, endpoint=False)]
    return np.array(out + [q[-2]])


def line(h, w, points, wide, k=3):
    im = Image.new('L', (w * k, h * k))
    d, p, r = ImageDraw.Draw(im), [(x * k, y * k) for x, y in points], wide * k / 2
    d.line(p, fill=255, width=max(1, round(wide * k)), joint='curve')
    for x, y in p: d.ellipse((x - r, y - r, x + r, y + r), fill=255)
    return np.asarray(im.resize((w, h), Image.LANCZOS)).astype(np.float32) / 255


def cat(k=2.05):
    """Our cat as a wall in the lanes would have it: head, chest and the red kerchief, in a dark line and a pale rim. `k`: pixels for each of the picture from the game"""
    top, room = 342, 58
    a = np.asarray(Image.open(HERE / 'pictures/cat_front.png').convert('RGBA').crop((40, 0, 400, top))).astype(np.float32) / 255
    a = np.stack([nd.median_filter(a[..., i], 5) for i in range(4)], -1)
    h, w = round(a.shape[0] * k), round(a.shape[1] * k)
    a = np.asarray(Image.fromarray((a * 255).astype(np.uint8), 'RGBA').resize((w, h), Image.BICUBIC)).astype(np.float32) / 255
    near = nd.distance_transform_edt(a[..., 3] < .6, return_indices=True)[1]     # the colours go on under the edge
    c = np.stack([nd.gaussian_filter(a[..., i][near[0], near[1]], k * 2.1) for i in range(3)], -1)
    body = smooth(.35, .65, nd.gaussian_filter(a[..., 3], k * 1.1))
    r, g, b, bright = c[..., 0], c[..., 1], c[..., 2], c @ np.array([.35, .55, .10])
    scarf = (r / (g + .02) > 2.7) & (r > .25) & (grid(h, w)[1] > 235 * k)
    cream = ((r - b) / (r + .01) < .56) & ~scarf
    tones = np.zeros((h, w, 3), np.float32)
    for where, steps in ((~cream & ~scarf, ((-1, (.50, .12, .07)), (.27, (.83, .29, .07)), (.375, (.985, .52, .11)), (.50, (1., .74, .27)))),
                         (cream, ((-1, (.62, .34, .20)), (.36, (.93, .72, .50)), (.50, (1., .90, .73)), (.63, (1., .985, .93)))),
                         (scarf, ((-1, (.36, .03, .09)), (.135, (.74, .07, .12)), (.20, (.96, .22, .20))))):
        for least, colour in steps: tones[where & (bright >= least)] = colour
    tones = np.stack([nd.gaussian_filter(tones[..., i], 1.) for i in range(3)], -1)

    m = round(room * k)                                                          # room for the whiskers and the mist
    H, W = h + m, w + 2 * m
    full = lambda q: np.pad(q, ((m, 0), (m, m)))
    x, y = grid(H, W)
    at = lambda px, py: (m + (px - 40) * k, m + py * k)
    body = full(body)
    foot = np.clip((H - y) / 1., 0, 1)                                           # the painting is cut straight below, where the clock covers it
    f = Wall(H, W)
    rim = grow(body, 8.5 * k)
    f.mist(rim, WHITE, 14, .40)
    f.lay(WHITE, nd.gaussian_filter(rim, .9))
    f.lay(INK, nd.gaussian_filter(grow(body, 3.4 * k), .9))
    f.lay(np.dstack([full(tones[..., i]) for i in range(3)]), nd.gaussian_filter(body, .8))

    def oval(cx, cy, rx, ry, turn=0.):
        X, Y = x - cx, y - cy
        X, Y = X * math.cos(turn) + Y * math.sin(turn), -X * math.sin(turn) + Y * math.cos(turn)
        return smooth(1 + 1.2 / min(rx, ry), 1 - 1.2 / min(rx, ry), np.sqrt((X / rx) ** 2 + (Y / ry) ** 2))
    for (ex, ey), turn in (((197, 145), .10), ((276, 155), .16)):
        cx, cy = at(ex, ey)
        eye = oval(cx, cy, 20 * k, 16.5 * k, turn)
        f.lay(INK, oval(cx, cy, 24.5 * k, 20.5 * k, turn))
        f.lay((.86, .90, .18), eye)
        f.lay((.99, .97, .45), oval(cx, cy + 5 * k, 18 * k, 10 * k, turn) * eye)
        f.lay(INK, oval(cx, cy, 5.6 * k, 14 * k, .04))
        f.lay((1, 1, 1), oval(cx - 6.5 * k, cy - 6.5 * k, 4.8 * k, 4.8 * k))
        f.lay((1, 1, 1), oval(cx + 6 * k, cy + 6 * k, 2.2 * k, 2.2 * k))
    nx, ny = at(233, 163)
    nose = Image.new('L', (W * 2, H * 2))
    ImageDraw.Draw(nose).polygon([((nx + a * k) * 2, (ny + b * k) * 2) for a, b in ((-11, -6), (0, -8), (11, -4), (2, 8), (-3, 8))], fill=255)
    f.lay((.93, .36, .40), np.asarray(nose.resize((W, H), Image.LANCZOS)).astype(np.float32) / 255)
    for mouth in ([(0, 8), (-1, 17), (-9, 24), (-21, 23), (-30, 16)], [(-1, 17), (7, 25), (19, 26), (29, 20)]):
        f.lay(INK, line(H, W, [(nx + a * k, ny + b * k) for a, b in curve(mouth)], 3.4 * k, 2))
    for way, wx, wy in ((-1, 203, 176), (1, 266, 182)):
        for j in range(3):
            hair = [at(wx + way * (4 + t * 104), wy + (j - 1) * (5 + t * 26) - 10 * t * (1 - t) + 16 * t * t) for t in np.linspace(0, 1, 14)]
            f.lay((1, .99, .95), nd.gaussian_filter(line(H, W, hair, 2.1 * k, 2), .7))
    f.a *= foot
    return f.image()


# Our own letters for a wall: a few strokes each, in a box of 100 by 100 with y down. Hebrew has no small letters, and the English name is written in capitals beside it
LETTERS = {
    'ח': [[(18, 96), (20, 50), (18, 14)], [(14, 15), (60, 12), (82, 18), (86, 40), (84, 96)]],
    'ת': [[(14, 14), (60, 12), (82, 18), (86, 40), (84, 96)], [(30, 16), (32, 60), (28, 86), (12, 92)]],
    'ו': [[(36, 14), (58, 14), (64, 30), (62, 94)]],
    'ל': [[(20, -26), (20, 8), (22, 16), (60, 14), (82, 20), (80, 42), (64, 68), (46, 94)]],
    'י': [[(38, 14), (58, 14), (64, 26), (60, 50)]],
    'ר': [[(12, 14), (56, 12), (78, 20), (82, 42), (80, 94)]],
    'ש': [[(12, 12), (18, 50), (26, 88), (60, 88), (84, 60), (90, 12)], [(50, 12), (50, 40), (28, 62)]],
    'מ': [[(12, 14), (22, 30), (28, 52), (18, 94)], [(24, 38), (44, 14), (66, 14), (82, 30), (84, 60), (82, 92), (50, 92)]],
    'J': [[(40, 12), (84, 11)], [(66, 12), (67, 62), (58, 88), (38, 95), (18, 84), (14, 66)]],
    'E': [[(80, 11), (24, 13), (22, 52), (24, 92), (82, 92)], [(24, 51), (70, 49)]],
    'R': [[(22, 95), (22, 13)], [(20, 13), (58, 10), (79, 24), (74, 46), (50, 55), (24, 55)], [(48, 56), (66, 74), (84, 95)]],
    'U': [[(18, 11), (18, 60), (28, 86), (50, 94), (72, 86), (81, 60), (82, 11)]],
    'S': [[(79, 24), (62, 11), (36, 11), (20, 25), (28, 42), (52, 51), (75, 62), (80, 79), (62, 94), (36, 95), (17, 82)]],
    'A': [[(12, 95), (32, 48), (50, 10)], [(50, 10), (68, 48), (88, 95)], [(29, 66), (71, 65)]],
    'L': [[(24, 10), (22, 52), (24, 92), (80, 91)]],
    'M': [[(12, 95), (16, 50), (22, 12)], [(22, 12), (36, 42), (50, 66)], [(50, 66), (64, 42), (78, 12)], [(78, 12), (84, 50), (88, 95)]],
    'C': [[(80, 25), (66, 12), (44, 10), (25, 24), (16, 52), (25, 80), (44, 95), (66, 93), (82, 80)]],
    'T': [[(10, 13), (90, 11)], [(50, 13), (51, 95)]]}
NARROW = {'י': .52, 'ו': .56, 'ר': .90, 'J': .84, 'E': .82, 'L': .78, 'S': .86, 'T': .88, 'M': 1.06}


def written(word, size, wide, gap, seed):
    """A word written with a fat can, each letter a little off its line"""
    r, k = np.random.default_rng(seed), 3
    word = word[::-1] if word[0] >= 'א' else word                               # drawn from left to right in both languages
    room, each = round(size * .6), [NARROW.get(c, 1.) * size * .92 + size * gap for c in word]
    H, W = round(size * 1.6 + 2 * room), round(sum(each) + 2 * room)
    im, x = Image.new('L', (W * k, H * k)), room
    d = ImageDraw.Draw(im)
    for c, step in zip(word, each):
        off, turn, t = r.normal(0, size * .022), r.normal(0, math.radians(2.2)), wide * k / 2
        for strokes in LETTERS[c]:
            p = (curve(strokes) - (50, 52)) / 100 * (NARROW.get(c, 1.) * size * .92, size)
            X, Y = p[:, 0] * math.cos(turn) - p[:, 1] * math.sin(turn) - .05 * p[:, 1], p[:, 0] * math.sin(turn) + p[:, 1] * math.cos(turn)
            p = [((x + step / 2 + a) * k, (room + size * .62 + b + off) * k) for a, b in zip(X, Y)]
            d.line(p, fill=255, width=round(wide * k), joint='curve')
            for a, b in p: d.ellipse((a - t, b - t, a + t, b + t), fill=255)
        x += step
    m = np.asarray(im.resize((W, H), Image.LANCZOS)).astype(np.float32) / 255
    ys, xs = np.where(m > .02)
    return m[ys.min():ys.max() + 1, xs.min():xs.max() + 1]


def name(word, wide, colours, seed, gap=.16, fat=.255, drips=()):
    """One word of the name, `wide` points across: colour that turns into another, a dark line with a thick side, a pale rim, a shine and a drip"""
    size = 100.
    for _ in range(3): size *= wide * K / written(word, size, size * fat, gap, seed).shape[1]
    w, m = size * fat, written(word, size, size * fat, gap, seed)
    room = round(w * 1.5)
    m = np.pad(m, ((room, room + round(w * 1.2)), (room, room)))
    H, W = m.shape
    dark, deep = grow(m, w * .17), np.zeros_like(m)
    for q in np.linspace(0, 1, 12): deep = np.maximum(deep, nd.shift(dark, (w * .36 * q, w * .31 * q), order=1))
    f = Wall(H, W)
    f.seed = seed * 10
    rim = np.maximum(grow(m, w * .34), grow(deep, w * .12))
    f.mist(rim, WHITE, w * .45, .42)
    f.lay(WHITE, nd.gaussian_filter(rim, 1.))
    f.lay(INK, np.maximum(deep, dark))
    _, y = grid(H, W)
    t = smooth(.30, .78, np.clip((y - room) / (H - 2 * room - w * 1.2), 0, 1) + noise(H, W, 40 * K, seed + 5, 3) * .05)[..., None]
    f.lay(np.array(colours[0]) * (1 - t) + np.array(colours[1]) * t, nd.gaussian_filter(m, .9))
    e = nd.distance_transform_edt(m > .5)
    soft = nd.gaussian_filter(m, w * .3)
    f.lay((1, .99, .95), .85 * np.clip(smooth(w * .10, w * .17, e) * smooth(w * .31, w * .24, e) * smooth(0, 1, soft - nd.shift(soft, (w * .30, w * .24), order=1) + .36) * smooth(.50, .34, np.clip((y - room) / (H - 2 * room), 0, 1)), 0, 1))
    for part, long_ in drips:
        inked = np.where((m > .5).any(0))[0]
        x = inked[abs(inked - (room + part * (W - 2 * room))).argmin()]
        low = np.where(m[:, x] > .5)[0].max()
        f.lay(colours[1], line(H, W, [(x, low - 3), (x, low + long_ * K)], 3 * K))
        f.lay(colours[1], line(H, W, [(x, low + long_ * K)] * 2, 4.4 * K))
    return f.image()


# MARK: into the catalog

def smaller(im, tiled):
    """The same for 2x. What is laid side by side is first continued over its edges, so that no seam shows"""
    m = 12
    if tiled: im = Image.fromarray(np.pad(np.asarray(im), ((m, m), (m, m), (0, 0)), mode='wrap'))
    im = im.resize((round(im.width * 2 / 3), round(im.height * 2 / 3)), Image.LANCZOS)
    return im.crop((m * 2 // 3, m * 2 // 3, im.width - m * 2 // 3, im.height - m * 2 // 3)) if tiled else im


def save(title, im):
    folder = ASSETS / f'{title}.imageset'
    folder.mkdir(parents=True, exist_ok=True)
    for scale, picture in ((2, smaller(im, title in TILED)), (3, im)): picture.save(folder / f'{title.lower()}{scale}.png', optimize=True)
    images = [{'filename': f'{title.lower()}{s}.png', 'idiom': 'universal', 'scale': f'{s}x'} for s in (2, 3)] + [{'idiom': 'universal', 'scale': '1x'}]
    (folder / 'Contents.json').write_text(json.dumps({'images': images, 'info': {'author': 'xcode', 'version': 1}}, indent=2))
    return sum(f.stat().st_size for f in folder.glob('*.png'))


TILED = ('Slats', 'Rail', 'ShutterBox', 'ShutterBar')
FIRE, DAWN = ((1., .93, .42), (1., .52, .14)), ((1., .97, .90), (.45, .86, .90))
PICTURES = {
    'Tin': tin, 'TinGlow': glow, 'StickRing': ring, 'StickKnob': knob,
    'Slats': slats, 'Rail': rail, 'ShutterBox': box, 'ShutterBar': bar, 'ShutterHandle': handle,
    'Breaker': breaker, 'BreakerLever': lever, 'CatSpray': cat,
    'NameOneHe': lambda: name('חתול', 290, FIRE, 3, drips=((.20, 12), (.72, 9))), 'NameTwoHe': lambda: name('ירושלמי', 336, DAWN, 5, fat=.245, drips=((.90, 9),)),
    'NameOneEn': lambda: name('JERUSALEM', 340, DAWN, 4, fat=.225, drips=((.12, 9),)), 'NameTwoEn': lambda: name('CAT', 232, FIRE, 7, drips=((.70, 10),))}


if __name__ == '__main__':
    ASSETS.mkdir(parents=True, exist_ok=True)
    (ASSETS / 'Contents.json').write_text(json.dumps({'info': {'author': 'xcode', 'version': 1}}, indent=2))
    only = [a for a in sys.argv[1:] if a in PICTURES]
    for title in only or PICTURES: print(f'{title:14} {save(title, PICTURES[title]()):8,}')
    whole = sum(f.stat().st_size for f in ASSETS.rglob('*.png'))
    print(f'{"together":14} {whole:8,}')
    sys.exit(f'more than {LIMIT:,} bytes' if whole > LIMIT else 0)
