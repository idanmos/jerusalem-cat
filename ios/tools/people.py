# people.py : the people of Nahlaot -> Data/Places/people.things
#   python3 ios/tools/people.py [number]
# Each is a body with its clothes on: head, hands, shirt, trousers or skirt, shoes and hair are skins of their own, so that a sleeve ends where a sleeve ends.
# Metres; a grown man is 1.75 high. They look to -z. uv0: side and height at rest; uv1: the kind of surface, and the bones as in gazelles.py; color: its colour, and how open the sky is.
import sys
import numpy as np
from sculpt import Body, tube, globe, outward, unit, write
TORSO, HEAD, LUP, LOW, RUP, ROW, LTHIGH, LSHANK, RTHIGH, RSHANK = range(10)     # left is -x, as in personLimbs
SKIN, CLOTH, HAIR, SHOE, EYE, KNIT, LIP = range(7)
def rgb(h): c = np.array([h >> 16, h >> 8 & 255, h & 255]) / 255; return np.where(c < .04045, c / 12.92, ((c + .055) / 1.055) ** 2.4)
def noise(p, s, seed=0):                                                         # soft bumps
    q = np.asarray(p) * s + seed; return (np.sin(q[..., 0] * 1.7 + 2.1 * np.sin(q[..., 1] * .9)) + np.sin(q[..., 1] * 1.3 + 1.7 * np.sin(q[..., 2] * 1.1 + 1)) + np.sin(q[..., 2] * 1.9 + 1.9 * np.sin(q[..., 0] * .8 + 2))) / 3

class Person:
    def __init__(self, seed, woman=False, child=False, wide=1.0, belly=0.0, skin=0xd9a27a, stoop=0.0):
        self.seed, self.woman, self.child, self.w, self.belly, self.tone, self.stoop, self.parts = seed, woman, child, wide, belly, rgb(skin), stoop, []
    def add(self, q, kind, color, bones, shade=1.0):
        p, n, f = q; A, B, k = (np.broadcast_to(np.asarray(v), len(p)) for v in bones); c = np.broadcast_to(color, (len(p), 3))
        self.parts.append((p, n, p[:, :2], np.stack([np.full(len(p), float(kind)), A + 32 * B + 1024 * np.round(k * 63)], 1), np.concatenate([np.sqrt(np.clip(c, 0, 1)), np.broadcast_to(shade, len(p))[:, None]], 1) * 255, f))
    def skin(self, b, kind, color, low, high, step, faces, soft=.02, paint=None, bones=None):
        p, n, f = b.skin(low, high, step, faces); self.add((p, n, f), kind, color if paint is None else paint(p, color), bones(p) if bones else b.bones(p, soft), b.shade(p, n, .12))

    def head(self, hair, style, beard=None, eyes=0x3a2414):
        w, old = self.woman, self.stoop > 0; b = Body(.012); H = HEAD
        b.ball(H, (0, 1.642, .014), (.069, .085, .089), melt=.016); b.ball(H, (0, 1.588, -.026), (.0535 if w else .057, .073, .062), melt=.014)
        b.ball(H, (0, 1.532, -.052), (.024 if w else .035, .021, .024), melt=.012); b.cone(H, (0, 1.545, .03), (0, 1.445, .035), .043 if w else .052, .045 if w else .056, melt=.014); b.cone(TORSO, (0, 1.455, .035), (0, 1.39, .03), .046, .050, 1.1, melt=.014)
        b.cone(H, (0, 1.624, -.092), (0, 1.585, -.108 if w else -.112), .0055, .0075 if w else .0095, melt=.007); b.ball(H, (0, 1.5795, -.101), (.0115 if w else .0145, .0068, .0095), melt=.005)                                           # nose
        b.ball(H, (0, 1.6405, -.076 if w else -.079), (.046, .008, .011), melt=.012)                                                                                                         # brows
        b.ball(H, (0, 1.5475, -.0835), (.0175, .0036, .0055), melt=.007); b.ball(H, (0, 1.5395, -.0820), (.0145, .0042, .0058), melt=.007); b.dent((0, 1.5437, -.0925), (.0175, .0009, .006), melt=.0014)                                           # lips
        for s in (1, -1):
            b.ball(H, (s * .041, 1.592, -.066), (.018, .016, .016), melt=.014); b.ball(H, (s * (.036 if w else .042), 1.549, -.018), (.014, .025, .032), .3, melt=.016)                                # cheekbone, jaw
            b.dent((s * .031, 1.6185, -.099), (.0185, .0115, .015), melt=.006); b.ball(H, (s * .0305, 1.6185, -.0795), (.0165, .0115, .0125), melt=.004)                              # the hollow of the eye, and its lids
            b.ball(H, (s * .0745, 1.603, .012), (.006, .028, .016), .18, s * .35, melt=.007); b.ball(H, (s * .080, 1.608, .017), (.0035, .029, .0175), .18, s * .55, melt=.002)            # ear
        tone = self.tone
        def paint(p, c):
            c = np.repeat(np.array(c)[None], len(p), 0); x, y, z = np.abs(p[:, 0]), p[:, 1], p[:, 2]
            blush = np.exp(-((x - .042) ** 2 + (y - 1.585) ** 2) / .0006) * (z < -.03); c = c * (1 + blush[:, None] * [.05, -.07, -.06])
            lip = np.clip(1.25 - ((x / .0185) ** 2 + ((y - 1.543) / .0105) ** 2), 0, 1) * (z < -.075); c = c + (c * [.82, .50, .50] - c) * np.clip(lip * 1.8, 0, 1)[:, None] * (.8 if w else .45)
            brow = np.exp(-(((x - .032) / .0165) ** 4 + ((y - 1.6435 + (x - .032) * .12) / (.0035 if w else .0048)) ** 2)) * (z < -.06); c = c + (rgb(hair) * .8 - c) * (brow * .85)[:, None]
            if beard: m = noise(p, 160, 3) * .004; B = np.clip(((1.569 + m - y) / .008), 0, 1) * np.clip((-.0 + .03 - z) / .02, 0, 1) * np.clip((y - 1.49) / .01, 0, 1) * (1 - np.clip(1.5 - ((x / .021) ** 2 + ((y - 1.543) / .0085) ** 2), 0, 1)); c = c + (rgb(beard) - c) * B[:, None] * .9
            return c
        self.skin(b, SKIN, tone, (-.13, 1.40, -.14), (.13, 1.76, .14), .0031, 7000, paint=paint)
        for s in (1, -1): self.add(globe((s * .0305, 1.6185, -.0815), (.0118, .0118, .0118), 14, 10), EYE, rgb(eyes), (H, H, 0))
        for s in (1, -1):                                                        # upper lid and lashes
            a = np.linspace(-1, 1, 9); line = np.stack([s * .0305 + a * .0145, 1.6185 + .0068 * (1 - a ** 2) - .0008, -.0925 + .0085 * a ** 2 + (a * s > 0) * a ** 2 * .003], 1); self.add(tube(line, lambda k: .0014, 5), LIP, rgb(hair) * .5, (H, H, 0))
        if beard:
            g = Body(.012, lambda p: noise(p, 95, 5) * .0028); long = .03 if self.seed != 7 else .055
            g.ball(H, (0, 1.527 - long * .4, -.055), (.038, .024 + long * .6, .031), melt=.014); g.ball(H, (0, 1.562, -.0905), (.026, .0055, .0085), melt=.006)
            for s in (1, -1): g.ball(H, (s * .043, 1.545, -.03), (.02, .032, .034), .3, melt=.014)
            g.dent((0, 1.543, -.103), (.0235, .0095, .017), melt=.003); self.skin(g, HAIR, rgb(beard), (-.1, 1.38, -.15), (.1, 1.62, .05), .005, 1500)
        # hair, scarf, cap
        m = {'short': .0022, 'curly': .007, 'long': .002, 'tail': .0016, 'grey': .005, 'scarf': 0, 'crop': .0016}[style]; fr = {'curly': 75, 'grey': 60}.get(style, 48)
        g = Body(.014, (lambda p: noise(p * [1, .35 if style in ('long', 'tail') else 1, 1], fr, 1) * m) if m else (lambda p: np.sin(p[..., 1] * 210 + p[..., 0] * 60 + 3 * np.sin(p[..., 2] * 25)) * .0016))
        up = {'curly': .024, 'grey': .016, 'scarf': .014}.get(style, .009)
        g.ball(H, (0, 1.652, .021), (.0705 + up, .083 + up, .087 + up), melt=.016)
        if style in ('long', 'tail', 'grey'): g.ball(H, (0, 1.60, .055), (.074, .085, .058), melt=.016)
        if style == 'long':
            for s in (1, -1): g.cone(H, (s * .068, 1.62, .025), (s * .078, 1.44, .035), .026, .03, melt=.018)
            g.cone(H, (0, 1.6, .07), (0, 1.36, .085), .06, .045, 1.5, melt=.02)
        if style == 'tail': g.cone(H, (0, 1.68, .1), (0, 1.62, .15), .022, .024, melt=.01); g.cone(H, (0, 1.62, .15), (0, 1.46, .13), .026, .012, melt=.012)
        if style == 'scarf': g.ball(H, (0, 1.66, .075), (.062, .06, .06), melt=.02); g.cone(H, (.0, 1.60, .11), (.03, 1.42, .12), .022, .03, 1.5, melt=.015); g.cone(H, (.0, 1.60, .11), (-.03, 1.46, .125), .02, .026, 1.5, melt=.015)
        front = {'scarf': 1.672, 'long': 1.690, 'tail': 1.692, 'curly': 1.682}.get(style, 1.688)
        g.dent((0, front - .125, -.115), (.058, .125, .088), melt=.01)
        if style not in ('long', 'scarf'): g.dent((0, 1.49, -.02), (.12, .105 if style != 'grey' else .085, .115), melt=.008); g.dent((0, 1.46, .09), (.12, .095 if style != 'grey' else .07, .12), melt=.008)
        if style != 'scarf' and style != 'long':
            for s in (1, -1): g.dent((s * .083, 1.60, .012), (.016, .028, .017), .15, melt=.004)
        self.skin(g, CLOTH if style == 'scarf' else HAIR, rgb(hair) if style != 'scarf' else self.scarf, (-.15, 1.3, -.13), (.15, 1.79, .2), .0052, 2600)

    def arms(self, b, r, short, k=1.0):                                          # shared by the skin of an arm and by its sleeve
        for s, up, low in ((-1, LUP, LOW), (1, RUP, ROW)):
            b.cone(up, (s * .142 * self.w, 1.366, .012), (s * .196, 1.13, .012), .044 * r * k, .036 * r * k, melt=.02)
            if not short: b.cone(low, (s * .196, 1.12, .012), (s * .211, .885, -.012), .035 * r * k, .027 * r * k, melt=.016)
    def hands(self, bare):
        r = .8 if self.woman else .95
        for s, low, up in ((-1, LOW, LUP), (1, ROW, RUP)):
            b = Body(.008); q = lambda x, y, z: (s * x, y, z)
            if bare: b.cone(up, q(.168, 1.25, .012), q(.196, 1.13, .012), .034 * r, .033 * r, melt=.014); b.cone(low, q(.196, 1.125, .012), q(.205, 1.02, .002), .035 * r, .032 * r, melt=.014)
            b.cone(low, q(.204, 1.03, .003), q(.212, .885, -.012), .032 * r, .022 * r, melt=.014); b.ball(low, q(.218, .835, -.02), (.0165 * r, .045, .038 * r), .12, melt=.01)
            for i in range(4):
                z = -.048 + i * .0185; L = (.07, .078, .073, .058)[i]; b.cone(low, q(.219, .805, z), q(.216, .805 - L * .55, z - .004), .0092 * r, .0085 * r, melt=.004); b.cone(low, q(.216, .805 - L * .55, z - .004), q(.207, .805 - L, z - .003), .0085 * r, .007 * r, melt=.004)
            b.cone(low, q(.213, .855, -.045), q(.200, .80, -.066), .0115 * r, .0085 * r, melt=.006)
            self.skin(b, SKIN, self.tone, (min(s * .15, s * .3), .69, -.12), (max(s * .15, s * .3), 1.28 if bare else 1.05, .08), .0052, 1500 if bare else 1100)
    def top(self, color, short=False, open_=False, long=.0, thick=1.0, collar=True, inner=False):
        w, r = self.w * (.88 if inner else 1), (.84 if self.woman else 1) * thick; seed = self.seed
        def folds(p):
            x, y, z = np.abs(p[..., 0]), p[..., 1], p[..., 2]; near = lambda c, d: np.exp(-((y - c) / d) ** 2)
            return .0035 * noise(p, 21, seed) + .0026 * np.sin(y * 130 + 60 * x + 30 * z + 4 * noise(p, 14)) * near(1.12, .05) * (x > .16) + .003 * np.sin(y * 75 + x * 70 * np.sign(p[..., 0]) + 3.5 * noise(p, 9, 2)) * near(1.0, .07) * (x < .17)
        b = Body(.022, folds); T = TORSO
        b.ball(T, (0, 1.275, .008), ((.128 if self.woman else .148) * w, .15, .092 * thick), .04, melt=.026); b.ball(T, (0, 1.08, .004 - self.belly * .4), ((.108 if self.woman else .124) * w, .14, .084 * thick + self.belly), melt=.026)
        for s in (1, -1): b.cone(T, (s * .03, 1.415, .022), (s * .126 * w, 1.372, .014), .034 * thick, .036 * thick, melt=.02)
        b.ball(T, (0, .965 - long * .5, .004), ((.134 if not self.woman else .142) * w, .072 + long * .6, .094 * thick + self.belly * .6), melt=.024)
        if self.woman and not self.child:
            for s in (1, -1): b.ball(T, (s * .062, 1.262, -.066), (.045, .045, .034), melt=.024)
        self.arms(b, r * 1.12, short)
        b.dent((0, 1.478, .0), (.060, .046, .070), melt=.006)
        if open_: b.dent((0, 1.18, -.19 - self.belly), (.034, .34, .15), melt=.006); b.dent((0, 1.40, -.12), (.055, .09, .10), melt=.006)
        base = rgb(color)
        def paint(p, c):
            c = np.repeat(np.array(c)[None], len(p), 0); x, y, z = p[:, 0], p[:, 1], p[:, 2]
            return c
        self.skin(b, KNIT if open_ and self.stoop else CLOTH, base, (-.34, .82 - long, -.24), (.34, 1.49, .22), .0085, 4200, .03, paint)
        if collar:                                                              # a standing collar and the row of buttons
            c = Body(.004); c.cone(T, (0, 1.425, .026), (0, 1.468, .032), .066 * w, .0565, melt=.006); c.dent((0, 1.46, .034), (.0525, .08, .0525), melt=.003); c.dent((0, 1.47, -.05), (.017, .05, .03), melt=.004)
            self.skin(c, CLOTH, base * .97, (-.09, 1.40, -.06), (.09, 1.49, .11), .0042, 700)
            if not open_:
                y = 1.37 - np.arange(6) * .072; z = np.array([next(-k for k in np.arange(.2, .03, -.001) if b.far(np.array([[0, h, -k]]))[0] < .0005) for h in y])
                for h, k in zip(y, z): self.add(globe((0, h, k), (.005, .005, .0025), 8, 5), SHOE, base * .5 + .02, (T, T, 0))
    def trousers(self, color, short=False, wide=1.0):
        seed = self.seed
        def folds(p):
            y = p[..., 1]; near = lambda c, d: np.exp(-((y - c) / d) ** 2)
            return .003 * noise(p, 23, seed + 4) + .0024 * np.sin(y * 95 + p[..., 2] * 60 + 5 * noise(p, 16, 1)) * (near(.48, .05) + near(.12, .06) * 1.5) + .003 * np.sin(y * 90 - np.abs(p[..., 0]) * 80) * near(.86, .06)
        b = Body(.018, folds); w = self.w; b.ball(TORSO, (0, .93, .006), (.142 * w, .085, .1 + self.belly * .5), melt=.03)
        for s, t, k in ((-1, LTHIGH, LSHANK), (1, RTHIGH, RSHANK)):
            b.ball(t, (s * .07, .885, .035), (.075, .08, .075), melt=.024)
            b.cone(t, (s * .086 * w, .87, .006), (s * .094, .52, .0), .070 * wide, .052 * wide, melt=.02)
            if not short: b.cone(k, (s * .094, .51, .0), (s * .094, .095, .018), .054 * wide, .046 * wide, melt=.018)
        self.skin(b, CLOTH, rgb(color), (-.24, .02, -.2), (.24, 1.03, .2), .0075, 3600, .03)
        if short: self.legs()
    def legs(self):
        for s, t, k in ((-1, LTHIGH, LSHANK), (1, RTHIGH, RSHANK)):
            b = Body(.012); r = .88 if self.woman else 1; b.cone(t, (s * .092, .62, .0), (s * .094, .52, .0), .055 * r, .048 * r, melt=.016); b.ball(t, (s * .094, .5, -.02), (.034, .038, .034), melt=.016); b.cone(k, (s * .094, .48, .004), (s * .094, .30, .018), .046 * r, .049 * r, melt=.016); b.cone(k, (s * .094, .30, .016), (s * .094, .09, .022), .046 * r, .029 * r, melt=.014)
            self.skin(b, SKIN, self.tone, (s * .094 - .09, .03, -.1), (s * .094 + .09, .64, .1), .0065, 1000)
    def skirt(self, color, hem=.17, flare=1.0, top=.98):
        def folds(p): a = np.arctan2(p[..., 0], p[..., 2]); d = np.clip((top - p[..., 1]) / (top - hem), 0, 1); return .013 * d * np.sin(a * 11 + 1.5 * np.sin(p[..., 1] * 5 + self.seed)) * flare + .002 * noise(p, 18, self.seed)
        b = Body(.03, folds); w = self.w; b.ball(TORSO, (0, .93, .008), (.148 * w, .09, .108), melt=.03); n = 7
        for i in range(n): t = i / (n - 1); y = .9 + (hem - .9) * t; b.ball(TORSO, (0, y, .006), ((.158 + .062 * t * flare) * w, .11, .118 + .06 * t * flare), melt=.03)
        b.dent((0, hem - .12, 0), (.5, .12, .5), melt=.004)
        def bones(p): d = np.clip((.86 - p[:, 1]) / .3, 0, 1); k = np.clip(.5 + p[:, 0] / .16, 0, 1); left = p[:, 0] < 0; near, far = np.where(left, LTHIGH, RTHIGH), np.where(left, RTHIGH, LTHIGH); other = np.where(left, k, 1 - k); return np.where(d < .5, TORSO, near), np.where(d < .5, near, far), np.where(d < .5, d, np.minimum(.5, other + (1 - d)))
        self.skin(b, CLOTH, rgb(color), (-.3, hem - .03, -.27), (.3, 1.03, .27), .0095, 3600, bones=bones)
        if hem > .1: self.legs()
    def shoes(self, color, sandal=False, high=0.0):
        for s, k in ((-1, LSHANK), (1, RSHANK)):
            b = Body(.012); x = s * .096; m = .86 if self.woman else 1
            b.ball(k, (x, .045, -.075), (.04 * m, .036, .088 * m), .06, melt=.014); b.ball(k, (x, .055, .02), (.034 * m, .05, .05), melt=.014); b.cone(k, (x, .06, .015), (x, .1 + high, .02), .036 * m, .034 * m, melt=.012); b.dent((x, -.06, -.03), (.2, .062, .4), melt=.002)
            self.skin(b, SKIN if sandal else SHOE, self.tone if sandal else rgb(color), (x - .07, -.01, -.19), (x + .07, .16 + high, .1), .0065, 900)
            sole = Body(.006); sole.ball(k, (x, .008, -.08), (.0405 * m, .0125, .088 * m), melt=.02); sole.ball(k, (x, .008, .02), (.0345 * m, .0125, .050), melt=.02); self.skin(sole, SHOE, rgb(0xe8e4da if color == 0xf0efea else 0x1c1714), (x - .07, -.012, -.2), (x + .07, .04, .1), .006, 400)
            if sandal:
                for z, y in ((-.095, .07), (-.02, .098)): a = np.linspace(.1, np.pi - .1, 11); self.add(tube(np.stack([x + np.cos(a) * .043, .012 + np.sin(a) * (y - .008), np.full(11, z)], 1), lambda t: .009, 6, wide=np.full(11, .35)), SHOE, rgb(color), (k, k, 0))
    def kippa(self, color):                                                      # a knitted cap that follows the head
        b = Body(.006); b.ball(HEAD, (0, 1.652, .021), (.0835, .0965, .1005)); b.dent((0, .727, -.12), (1, 1, 1), melt=.002); self.skin(b, KNIT, rgb(color), (-.11, 1.68, -.11), (.11, 1.77, .15), .0045, 900)
    def hat(self, color, brim=.055, high=.1, cap=False):
        b = Body(.008); y = 1.692; b.ball(HEAD, (0, y + .012, .014), (.088, high * .74, .104), melt=.01)
        if cap: b.ball(HEAD, (0, y - .012, -.092), (.058, .0085, .05), .25, melt=.01); b.dent((0, y - .128, .0), (.3, .12, .3), melt=.004)
        else: b.ball(HEAD, (0, y - .012, .010), (.096 + brim, .0125, .11 + brim), melt=.006); b.dent((0, y + high * .80, .01), (.016, .016, .07), melt=.014)
        self.skin(b, KNIT if cap else CLOTH, rgb(color), (-.2, 1.6, -.2), (.2, 1.85, .22), .0048, 1800)
    def backpack(self, color):
        b = Body(.016, lambda p: noise(p, 20, 9) * .003); b.ball(TORSO, (0, 1.23, .165), (.125, .19, .075), melt=.02); b.ball(TORSO, (0, 1.13, .235), (.085, .085, .035), melt=.014); self.skin(b, CLOTH, rgb(color), (-.18, 1.0, .06), (.18, 1.46, .3), .009, 1300)
        for s in (1, -1): t = np.linspace(0, 1, 14); self.add(tube(np.stack([s * (.105 + .02 * np.sin(t * np.pi)), 1.40 + .052 * np.sin(np.minimum(1, t * 1.7) * np.pi) * (t < .6) - np.clip(t - .45, 0, 1) * .5, .11 - .235 * np.clip(t * 1.9, 0, 1) + np.clip(t - .75, 0, 1) * .72], 1), lambda k: .021, 6, wide=np.full(14, .3)), CLOTH, rgb(color) * .7, (TORSO, TORSO, 0))
    def bag(self, color, side=-1):
        bone = LOW if side < 0 else ROW; b = Body(.016, lambda p: noise(p, 17, 8) * .005); x = side * .232; b.ball(bone, (x, .53, -.02), (.05, .14, .135), melt=.03); b.dent((x, .69, -.02), (.2, .05, .3), melt=.01); self.skin(b, CLOTH, rgb(color), (x - .1, .34, -.2), (x + .1, .7, .17), .01, 900)
        for d in (.018, -.018): t = np.linspace(0, np.pi, 11); self.add(tube(np.stack([np.full(11, x + d), .63 + np.sin(t) * .13, -.02 - np.cos(t) * .06], 1), lambda k: .005, 5), CLOTH, rgb(color) * .75, (bone, bone, 0))
    def done(self, name, tall):
        q = [np.concatenate([p[k] for p in self.parts]) for k in range(5)]; base = np.cumsum([0] + [len(p[0]) for p in self.parts]); f = np.concatenate([p[5] + o for p, o in zip(self.parts, base)])
        if self.stoop: y = np.clip(q[0][:, 1] - 1.0, 0, 1); q[0][:, 2] -= self.stoop * y ** 1.6; q[0][:, 1] -= self.stoop * .25 * y
        if self.child: q[3][:, 1] += 65536
        return ('person.' + name, *q[:4], q[4].round(), f)

def make(i):
    if i == 0: a = Person(0, True, skin=0xe2b08a); a.scarf = rgb(0x2f7c86); a.head(0x4a3222, 'scarf'); a.top(0xf0ebe0); a.hands(False); a.skirt(0x2c3a5e, .13, 1.0); a.shoes(0x2a211c); a.bag(0xd9c9a4)
    if i == 1: a = Person(1, wide=1.04, belly=.018, skin=0xd9a27a); a.head(0x2c1f18, 'crop', 0x33241b); a.top(0xeef0f2); a.hands(False); a.trousers(0x23262e); a.shoes(0x1a1614); a.kippa(0x31588c)
    if i == 2: a = Person(2, True, skin=0xc48a62); a.head(0x1c1310, 'long'); a.top(0xc4563c, short=True, collar=False); a.hands(True); a.trousers(0x3a5478, wide=.86); a.shoes(0xf0efea); a.bag(0xe6dcc4, 1)
    if i == 3: a = Person(3, belly=.03, skin=0xd3a07c, stoop=.09); a.head(0xb8b2aa, 'crop', 0xc9c4bc); a.top(0xcfd4ce, thick=.9, long=-.05, inner=True); a.top(0x6b5a45, open_=True, thick=1.10, long=.03, collar=False); a.hands(False); a.trousers(0x57534b); a.shoes(0x3a2a1e); a.hat(0x4d4a44, cap=True, high=.075)
    if i == 4: a = Person(4, wide=.97, skin=0xb57d56); a.head(0x241812, 'curly', 0x2a1c15); a.top(0x6f8f78, short=True, collar=False); a.hands(True); a.trousers(0x8a7a5c, short=True, wide=1.24); a.shoes(0x4a3322, sandal=True); a.backpack(0x37506e)
    if i == 5: a = Person(5, True, wide=1.12, belly=.03, skin=0xe0b28e, stoop=.05); a.head(0xc4beb6, 'grey'); a.top(0x8a4f6a, thick=1.05, long=.04, collar=False); a.hands(False); a.skirt(0x4a4550, .3, .7); a.shoes(0x2a2422); a.bag(0x3f7a52)
    if i == 6: a = Person(6, True, child=True, wide=.9, skin=0xd9a27a); a.head(0x3a2418, 'tail'); a.top(0xe3a83c, short=True, collar=False); a.hands(True); a.skirt(0x4f7fa8, .46, 1.1); a.shoes(0xf0efea)
    if i == 7: a = Person(7, wide=1.02, belly=.012, skin=0xe6bd9a); a.head(0x2a1d16, 'crop', 0x3a281e); a.top(0xf0f0ee, thick=.9, long=-.05, inner=True); a.top(0x15161a, open_=True, thick=1.10, long=.09, collar=False); a.hands(False); a.trousers(0x15161a); a.shoes(0x121010); a.hat(0x111114, brim=.05)
    n = a.done('body%d' % i, 1)
    if a.child: # a child: smaller, and the head less so
        p = n[1]; k = .72; head = p[:, 1] > 1.42; q = p * k; neck = np.array([0, 1.43, .03]); q[head] = neck * k + (p[head] - neck) * .93; n = (n[0], q, *n[2:])
    return n

if __name__ == '__main__':
    from multiprocessing import Pool
    with Pool(4) as pool: all = pool.map(make, range(8), 1)
    print(', '.join(f'{len(a[1])} points {len(a[6])} faces' for a in all), '|', write(all, 'people') // 1000, 'KB packed')
