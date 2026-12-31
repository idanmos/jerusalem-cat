# beasts.py : the big animals of the Biblical Zoo -> Data/Places/beasts.things. python3 ios/tools/beasts.py
# Metres, grown animals: Asian elephant 2.5 m at the shoulder, giraffe 4.6 m to the horns, plains zebra 1.3 m, white rhino 1.7 m, greater flamingo 1.35 m. They look to -z.
# Bones as in gazelles.py: TRUNK HIPS NECK NAPE HEAD TAIL, four for each leg (6 fore left, 10 fore right, 14 hind left, 18 hind right), and 22-24 the trunk of the elephant.
# The coats are painted in beastSurface. uv0: z and height, uv1: side and bones, color: which part * 40, which kind * 40, 0, how open the sky is.
import numpy as np
from sculpt import Body, tube, globe, write
TRUNK, HIPS, NECK, NAPE, HEAD, TAIL = range(6)
COAT, EYE, DARK, PALE = range(4)
KINDS = ['elephant', 'giraffe', 'zebra', 'rhino', 'flamingo']
def leg(b, o, s, x, rows, melt):                                            # rows: height, z, radius at each joint from the top; four bones
    for i in range(4): (y, z, r), (Y, Z, R) = rows[i], rows[i + 1]; b.cone(o + i, (s * x[i], y, z), (s * x[i + 1], Y, Z), r, R, melt=melt * (1 if i == 0 else .5))

def elephant():
    b = Body(.10); extra = []
    b.ball(TRUNK, (0, 1.62, -.05), (.60, .70, 1.0)); b.ball(TRUNK, (0, 1.98, .05), (.42, .48, .85), .04); b.ball(TRUNK, (0, 1.35, .25), (.56, .52, .75)); b.ball(HIPS, (0, 1.6, .75), (.52, .66, .50), .1); b.ball(HIPS, (0, 1.85, .85), (.30, .38, .38), .5)
    b.cone(NECK, (0, 1.80, -.80), (0, 1.92, -1.25), .52, .42); b.ball(HEAD, (0, 2.02, -1.50), (.35, .46, .40)); b.cone(HEAD, (0, 1.75, -1.62), (0, 1.46, -1.70), .20, .08, melt=.06)
    for s in (1, -1):
        b.ball(HEAD, (s * .15, 2.42, -1.46), (.17, .15, .22), .3, melt=.07); b.ball(HEAD, (s * .22, 1.85, -1.60), (.17, .28, .26), melt=.08); b.ball(HEAD, (s * .16, 1.68, -1.82), (.10, .16, .13), .4, melt=.05)
        b.ball(HEAD, (s * .52, 1.84, -1.22), (.032, .40, .30), .12, s * -.45, melt=.035); b.ball(HEAD, (s * .50, 1.52, -1.20), (.026, .20, .17), .3, s * -.45, melt=.04)                # the ear, small and with a hanging lobe
        b.dent((s * .345, 2.02, -1.745), (.05, .032, .045), 0, s * -.3, melt=.012)
        leg(b, 6 if s > 0 else 10, s, (.32, .36, .36, .36, .36), [(1.55, -.60, .33), (1.02, -.62, .215), (.56, -.60, .165), (.16, -.61, .165), (.09, -.62, .175)], .09)
        leg(b, 14 if s > 0 else 18, s, (.30, .34, .34, .34, .34), [(1.45, .78, .36), (.98, .72, .23), (.52, .92, .15), (.16, .90, .155), (.09, .88, .17)], .09)
        extra.append((globe((s * .335, 2.02, -1.742), (.03, .03, .032), 14, 10), EYE, HEAD)); line = [(s * (.17 + .05 * t), 1.60 - .34 * t + .10 * t * t, -1.88 - .46 * t) for t in np.linspace(0, 1, 12)]; extra.append((tube(line, lambda k: .044 * (1 - k ** 2.2) + .004, 12), PALE, HEAD))
        for o, z in ((6 if s > 0 else 10, -.62), (14 if s > 0 else 18, .88)):
            for a in (-.75, 0, .75): extra.append((globe((s * (.36 if z < 0 else .34) + np.sin(a) * .165, .045, z - np.cos(a) * .165), (.045, .042, .025), 10, 6), PALE, o + 3))
    b.cone(HEAD, (0, 2.02, -1.72), (0, 1.75, -1.92), .22, .19, melt=.07); b.cone(22, (0, 1.75, -1.92), (0, 1.22, -2.05), .185, .135, melt=.03); b.cone(23, (0, 1.22, -2.05), (0, .70, -2.07), .135, .095, melt=.02); b.cone(24, (0, .70, -2.07), (0, .24, -1.96), .095, .058, melt=.02)
    b.cone(TAIL, (0, 1.80, 1.26), (0, .95, 1.40), .06, .022, melt=.03); b.ball(TAIL, (0, .82, 1.41), (.022, .15, .045), melt=.02)
    return b, extra, ((-.8, -.02, -2.3), (.8, 2.7, 1.6)), .030, 11000, .06, .5
def giraffe():
    b = Body(.05); extra = []
    b.ball(TRUNK, (0, 2.18, -.28), (.31, .52, .58), .12); b.ball(TRUNK, (0, 2.10, .15), (.33, .44, .60), .10); b.ball(TRUNK, (0, 2.66, -.46), (.13, .24, .34), .25); b.ball(HIPS, (0, 2.12, .55), (.29, .38, .36), .35)
    b.cone(NECK, (0, 2.42, -.66), (0, 3.45, -1.12), .30, .165, .72); b.cone(NAPE, (0, 3.45, -1.12), (0, 4.16, -1.40), .165, .115, .75); b.cone(NECK, (0, 2.85, -.62), (0, 3.55, -1.00), .07, .05, .4, melt=.03); b.cone(NAPE, (0, 3.55, -1.00), (0, 4.28, -1.32), .05, .04, .4, melt=.03)
    b.ball(HEAD, (0, 4.27, -1.50), (.105, .125, .17), .3, melt=.03); b.cone(HEAD, (0, 4.24, -1.60), (0, 4.03, -1.93), .092, .056, .9, melt=.03); b.ball(HEAD, (0, 3.995, -1.965), (.055, .048, .055), melt=.015); b.ball(HEAD, (0, 4.33, -1.62), (.05, .05, .07), .5, melt=.03)
    for s in (1, -1):
        b.cone(HEAD, (s * .052, 4.36, -1.44), (s * .068, 4.53, -1.38), .026, .021, melt=.018); b.ball(HEAD, (s * .070, 4.535, -1.378), (.027, .026, .027), melt=.008); b.ball(HEAD, (s * .175, 4.31, -1.38), (.105, .020, .042), 0, s * .5, melt=.014)
        b.ball(HEAD, (s * .092, 4.285, -1.575), (.030, .036, .045), .5, melt=.015); extra.append((globe((s * .1105, 4.285, -1.590), (.020, .024, .027), 14, 10), EYE, HEAD)); b.dent((s * .034, 4.02, -2.005), (.008, .010, .016), .5, melt=.004)
        o = 6 if s > 0 else 10; b.ball(TRUNK, (s * .19, 2.25, -.50), (.12, .42, .25), .15, melt=.07)
        leg(b, o, s, (.20, .20, .19, .185, .185), [(1.95, -.50, .155), (1.62, -.53, .105), (1.02, -.54, .066), (.26, -.54, .046), (.09, -.58, .060)], .06); b.ball(o + 2, (s * .19, 1.03, -.555), (.072, .10, .075), melt=.02); b.ball(o + 2, (s * .185, .27, -.54), (.056, .066, .062), melt=.015)
        extra.append((globe((s * .185, .05, -.60), (.072, .055, .095), 14, 8), DARK, o + 3))
        o = 14 if s > 0 else 18; b.ball(o, (s * .19, 1.92, .60), (.125, .36, .27), -.15, melt=.07)
        leg(b, o, s, (.19, .19, .18, .18, .18), [(1.80, .60, .165), (1.50, .58, .115), (.98, .82, .056), (.26, .76, .046), (.09, .71, .060)], .06); b.ball(o + 2, (s * .18, .98, .835), (.05, .095, .075), -.2, melt=.02); b.ball(o + 2, (s * .18, .27, .76), (.056, .066, .062), melt=.015)
        extra.append((globe((s * .18, .05, .69), (.072, .055, .095), 14, 8), DARK, o + 3))
    b.cone(TAIL, (0, 2.32, .87), (0, 1.62, .98), .035, .014, melt=.03); extra.append((globe((0, 1.42, .985), (.035, .24, .035), 10, 10), DARK, TAIL))
    return b, extra, ((-.42, .0, -2.1), (.42, 4.65, 1.15)), .024, 12000, .035, .22
def zebra():
    b = Body(.03); extra = []
    b.ball(TRUNK, (0, .93, -.18), (.205, .275, .42)); b.ball(TRUNK, (0, .92, .14), (.235, .265, .42)); b.ball(TRUNK, (0, 1.14, -.33), (.09, .13, .24), .1); b.ball(HIPS, (0, 1.0, .44), (.215, .245, .28), .1); b.ball(HIPS, (0, 1.12, .42), (.14, .14, .24), .1); b.cone(TRUNK, (0, 1.12, -.35), (0, 1.115, .42), .10, .11, melt=.05)
    b.cone(NECK, (0, 1.02, -.50), (0, 1.34, -.76), .20, .135, .62); b.cone(NAPE, (0, 1.34, -.76), (0, 1.52, -.90), .135, .105, .66); b.ball(HEAD, (0, 1.505, -.985), (.082, .115, .125), .4, melt=.02); b.cone(HEAD, (0, 1.485, -1.03), (0, 1.235, -1.32), .085, .056, .86, melt=.02); b.ball(HEAD, (0, 1.205, -1.345), (.055, .058, .058), melt=.014)
    b.cone(NECK, (0, 1.20, -.46), (0, 1.52, -.70), .055, .075, .24, melt=.012); b.cone(NAPE, (0, 1.52, -.70), (0, 1.68, -.90), .075, .05, .26, melt=.012)                               # the mane stands
    for s in (1, -1):
        b.ball(HEAD, (s * .062, 1.70, -.915), (.026, .085, .022), -.1, s * .3, melt=.010); b.ball(HEAD, (s * .062, 1.505, -1.07), (.022, .026, .034), .6, melt=.010); extra.append((globe((s * .0765, 1.508, -1.078), (.013, .016, .018), 14, 10), EYE, HEAD)); b.dent((s * .034, 1.225, -1.385), (.008, .013, .014), .4, melt=.003)
        o = 6 if s > 0 else 10; b.ball(TRUNK, (s * .125, .93, -.42), (.075, .22, .13), .25, melt=.035); b.ball(o, (s * .135, .80, -.42), (.062, .12, .095), melt=.03)
        leg(b, o, s, (.135, .14, .13, .125, .125), [(.80, -.42, .085), (.68, -.40, .068), (.42, -.41, .040), (.135, -.405, .030), (.065, -.44, .036)], .03); b.ball(o + 2, (s * .13, .415, -.417), (.043, .052, .046), melt=.012); b.ball(o + 2, (s * .125, .135, -.402), (.036, .040, .040), melt=.010)
        extra.append((globe((s * .125, .034, -.462), (.047, .038, .055), 14, 8), DARK, o + 3))
        o = 14 if s > 0 else 18; b.ball(o, (s * .13, .90, .47), (.088, .235, .18), .05, melt=.04); b.ball(o, (s * .135, .74, .42), (.070, .12, .12), -.3, melt=.03)
        leg(b, o, s, (.13, .14, .125, .12, .12), [(.78, .46, .10), (.68, .44, .080), (.47, .60, .040), (.135, .545, .031), (.065, .51, .036)], .03); b.ball(o + 2, (s * .125, .475, .612), (.034, .062, .050), -.3, melt=.012); b.ball(o + 2, (s * .12, .135, .547), (.036, .040, .040), melt=.010)
        extra.append((globe((s * .12, .034, .488), (.047, .038, .055), 14, 8), DARK, o + 3))
    b.cone(TAIL, (0, 1.12, .69), (0, .78, .77), .028, .015, melt=.02); extra.append((globe((0, .63, .775), (.026, .18, .028), 10, 10), DARK, TAIL))
    return b, extra, ((-.3, .0, -1.45), (.3, 1.85, .85)), .0125, 12000, .022, .12
def rhino():
    b = Body(.07); extra = []
    b.ball(TRUNK, (0, 1.05, -.15), (.47, .50, .78)); b.ball(TRUNK, (0, .95, .20), (.50, .46, .70)); b.ball(TRUNK, (0, 1.45, -.72), (.24, .24, .34), .2); b.ball(HIPS, (0, 1.08, .72), (.44, .50, .44)); b.ball(HIPS, (0, 1.32, .68), (.26, .26, .34)); b.cone(TRUNK, (0, 1.34, -.6), (0, 1.33, .6), .22, .24, melt=.10)
    b.cone(NECK, (0, 1.20, -.80), (0, 1.04, -1.22), .44, .31); b.cone(HEAD, (0, 1.05, -1.25), (0, .70, -1.80), .275, .185, .86, melt=.05); b.ball(HEAD, (0, .59, -1.88), (.165, .115, .125), melt=.05); b.ball(HEAD, (0, .82, -1.80), (.10, .10, .13), .6, melt=.05)
    for s in (1, -1):
        b.ball(HEAD, (s * .17, 1.36, -1.20), (.050, .125, .030), -.2, s * .5, melt=.022); b.ball(HEAD, (s * .175, .90, -1.55), (.035, .04, .05), melt=.03); extra.append((globe((s * .200, .905, -1.565), (.017, .019, .022), 12, 9), EYE, HEAD)); b.dent((s * .10, .70, -1.985), (.025, .03, .035), melt=.01)
        o = 6 if s > 0 else 10; b.ball(TRUNK, (s * .30, 1.05, -.60), (.16, .38, .26), melt=.07); leg(b, o, s, (.30, .32, .32, .32, .32), [(.95, -.60, .235), (.64, -.60, .175), (.37, -.58, .125), (.14, -.59, .125), (.075, -.62, .145)], .06)
        q = 14 if s > 0 else 18; b.ball(q, (s * .29, 1.0, .72), (.17, .36, .30), melt=.07); leg(b, q, s, (.28, .30, .30, .30, .30), [(.90, .72, .25), (.66, .68, .185), (.42, .84, .110), (.14, .80, .120), (.075, .78, .140)], .06)
        for k, z in ((o, -.62), (q, .78)):
            for a in (-.8, 0, .8): extra.append((globe((s * (.32 if z < 0 else .30) + np.sin(a) * .13, .045, z - np.cos(a) * .135), (.045, .045, .030), 10, 6), DARK, k + 3))
    for at, long, thick, lean in (((0, .84, -1.88), .62, .085, .34), ((0, 1.00, -1.62), .28, .080, .12)): extra.append((tube([(0, at[1] + long * t, at[2] - lean * np.sin(t * 1.4) * long) for t in np.linspace(0, 1, 14)], lambda k: thick * (1 - k) ** .75 + .004, 14), DARK, HEAD))
    b.cone(TAIL, (0, 1.30, 1.13), (0, .80, 1.20), .045, .020, melt=.03); b.ball(TAIL, (0, .74, 1.205), (.018, .08, .03), melt=.015)
    return b, extra, ((-.7, .0, -2.1), (.7, 1.75, 1.35)), .022, 9500, .045, .3
def flamingo():
    b = Body(.014); extra = []
    b.ball(TRUNK, (0, .87, .02), (.088, .105, .185), -.18); b.ball(HIPS, (0, .90, .17), (.055, .055, .14), -.25)
    way = np.array([(.90, -.10), (.945, -.20), (1.02, -.262), (1.11, -.262), (1.20, -.215), (1.29, -.172), (1.365, -.172), (1.397, -.215)]); t = np.linspace(0, 7, 29); q = np.arange(8)   # the neck, bent like an S
    from scipy.interpolate import CubicSpline
    y, z = CubicSpline(q, way)(t).T
    for i in range(28): b.cone(NECK if y[i] < 1.24 else NAPE, (0, y[i], z[i]), (0, y[i + 1], z[i + 1]), *(.0165 + .028 * np.exp(-t[i + o] * 1.6) for o in (0, 1)), melt=.004)
    b.ball(HEAD, (0, 1.395, -.235), (.025, .028, .042), .25, melt=.007); b.cone(HEAD, (0, 1.385, -.265), (0, 1.350, -.325), .0175, .0165, .85, melt=.006); extra.append((tube([(0, 1.352 - .062 * t, -.322 - .020 * np.sin(t * 2.2)) for t in np.linspace(0, 1, 9)], lambda k: .0165 * (1 - k ** 2) + .003, 10), DARK, HEAD))
    for s in (1, -1):
        o = 6 if s > 0 else 10; leg(b, o, s, (.032, .033, .033, .033, .033), [(.80, .03, .030), (.70, .03, .012), (.42, .055, .0088), (.045, .035, .0078), (.018, .030, .010)], .010); b.ball(o + 1, (s * .033, .42, .055), (.014, .022, .014), melt=.005); b.ball(o + 3, (s * .033, .008, -.008), (.030, .0055, .040), melt=.004)
        extra.append((globe((s * .0232, 1.404, -.238), (.0045, .0052, .0056), 8, 6), EYE, HEAD)); b.ball(TRUNK, (s * .060, .885, .06), (.036, .080, .165), -.2, s * .1, melt=.010)
    return b, extra, ((-.13, -.01, -.40), (.13, 1.46, .36)), .0058, 5200, .012, .05

def animal(k):
    b, extra, box, step, faces, soft, reach = [elephant, giraffe, zebra, rhino, flamingo][k](); parts = []
    def add(p, n, f, part, A, B, w, shade): parts.append((p, n, np.stack([p[:, 2], p[:, 1]], 1), np.stack([p[:, 0], A + 32 * B + 1024 * np.round(w * 63)], 1), np.stack([np.full(len(p), part * 40), np.full(len(p), k * 40), np.zeros(len(p)), np.broadcast_to(shade, len(p)) * 255], 1).round(), f))
    p, n, f = b.skin(*box, step, faces); A, B, w = b.bones(p, soft); add(p, n, f, COAT, A, B, w, b.shade(p, n, reach))
    for (p, n, f), part, bone in extra: add(p, n, f, part, np.full(len(p), bone), np.full(len(p), bone), np.zeros(len(p)), .9)
    base = np.cumsum([0] + [len(q[0]) for q in parts]); return ('beast.' + KINDS[k], *[np.concatenate([q[i] for q in parts]) for i in range(5)], np.concatenate([q[5] + o for q, o in zip(parts, base)]))

if __name__ == '__main__':
    from multiprocessing import Pool
    with Pool(3) as pool: all = pool.map(animal, range(5), 1)
    print(', '.join(f'{a[0]} {len(a[6])} faces, {a[1].min(0).round(2)} {a[1].max(0).round(2)}' for a in all), write(all, 'beasts') // 1000, 'KB packed')
