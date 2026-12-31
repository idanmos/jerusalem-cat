# gazelles.py : the mountain gazelle (Gazella gazella), male, female and young -> Data/Places/gazelles.things
#   python3 ios/tools/gazelles.py
# One skin over bones and muscles. Metres, for a male whose withers are 68 cm high; Herds.swift gives each animal its size. It looks to -z.
# The coat is painted dot by dot in gazelleSurface, by the place on the resting body: uv0 is z and height, uv1.x the side; uv1.y holds the bones; color: which part, and how open the sky is.
import numpy as np
from sculpt import Body, tube, globe, outward, unit, write
TRUNK, HIPS, NECK, NAPE, HEAD, TAIL = range(6)                             # then four for each leg: 6 fore left, 10 fore right, 14 hind left, 18 hind right (left is +x)
COAT, EYE, HOOF, RINGED, SMOOTH, EAR = range(6)

def body(young, male):
    b = Body(.011); thick = .86 if young else 1; w = thick * (1 if male else .95); neck = (.072 if male else .058) * thick
    # the trunk: a deep narrow chest, a belly that rises to the loins, a round croup
    b.ball(TRUNK, (0, .553, -.115), (.078 * w, .122, .205), .05, melt=.02); b.ball(TRUNK, (0, .584, .08), (.074 * w, .092, .2), -.04, melt=.02)
    b.cone(TRUNK, (0, .645, -.215), (0, .632, .1), .026, .03, 1.1, melt=.02); b.ball(TRUNK, (0, .535, -.268), (.046 * w, .078, .058), .45, melt=.02)
    b.ball(HIPS, (0, .597, .255), (.072 * w, .08, .15), .12, melt=.02); b.ball(HIPS, (0, .628, .3), (.05, .042, .09), .3, melt=.018)
    # neck and head
    b.cone(NECK, (0, .585, -.262), (0, .735, -.345), neck, .046 * thick, .84, melt=.022); b.cone(NAPE, (0, .735, -.345), (0, .875, -.412), .046 * thick, .034, .86, melt=.016); b.cone(NECK, (0, .66, -.225), (0, .77, -.33), .03, .026, .7, melt=.02)
    b.ball(HEAD, (0, .912, -.448), (.0395, .04, .058), .5, melt=.007); b.cone(HEAD, (0, .912, -.478), (0, .874, -.586), .029, .0165, .92, melt=.008); b.cone(HEAD, (0, .884, -.452), (0, .856, -.572), .025, .0115, .82, melt=.008)
    b.ball(HEAD, (0, .8675, -.596), (.0155, .0125, .013), melt=.004)        # the nose
    for s in (1, -1):
        b.ball(HEAD, (s * .0225, .886, -.462), (.0165, .026, .034), .35, melt=.007)                                                     # cheeks
        b.ball(HEAD, (s * .0315, .9215, -.494), (.0105, .0135, .0195), .45, s * -.18, melt=.005)                                            # the rim of the eye
        b.ball(HEAD, (s * .019, .946, -.452), (.0135, .016, .0145), melt=.005)                                                                # where a horn stands
        o = 6 if s > 0 else 10; x = s * .058
        b.ball(TRUNK, (s * .054 * w, .572, -.222), (.031, .098, .06), .42, melt=.016); b.ball(o, (s * .061 * w, .507, -.238), (.027, .058, .04), .35, melt=.014)   # shoulder blade, arm
        b.cone(o + 1, (s * .062, .462, -.215), (x, .275, -.24), .0265, .0125, melt=.01); b.ball(o + 1, (s * .063, .405, -.219), (.0185, .06, .0225), melt=.01)      # forearm
        b.ball(o + 2, (x, .252, -.242), (.0125, .021, .0145), melt=.006); b.cone(o + 2, (x, .235, -.24), (s * .056, .09, -.238), .0098, .0084, melt=.006); b.ball(o + 2, (s * .056, .078, -.237), (.0112, .0145, .013), melt=.005)
        b.cone(o + 3, (s * .056, .068, -.239), (s * .056, .026, -.257), .0094, .0098, melt=.005)
        o = 14 if s > 0 else 18; x = s * .056
        b.ball(o, (s * .052 * w, .548, .305), (.0385, .112, .083), .1, melt=.018); b.ball(o, (s * .056 * w, .475, .268), (.031, .06, .05), -.5, melt=.014); b.ball(HIPS, (s * .04, .585, .345), (.034, .07, .05), .2, melt=.016)   # thigh
        b.cone(o + 1, (s * .062, .44, .262), (x, .315, .385), .034, .0125, .82, melt=.012); b.cone(o + 1, (s * .058, .41, .335), (x, .318, .408), .016, .0065, .8, melt=.008)                                     # shank, and the sinew to the hock
        b.ball(o + 2, (x, .297, .398), (.0125, .023, .0165), -.3, melt=.006); b.cone(o + 2, (x, .275, .394), (s * .054, .09, .372), .0108, .0088, melt=.006); b.ball(o + 2, (s * .054, .078, .371), (.0114, .0145, .0132), melt=.005)
        b.cone(o + 3, (s * .054, .068, .368), (s * .054, .026, .348), .0096, .0098, melt=.005)
    b.cone(TAIL, (0, .628, .383), (0, .555, .42), .0135, .0125, .85, melt=.009); b.cone(TAIL, (0, .555, .42), (0, .485, .424), .0135, .0045, .85, melt=.006)
    return b

def animal(name, male, young):
    b = body(young, male); parts = []
    def add(p, n, f, kind, bones, shade=1.0):                              # bones: first, second, weight of the second
        A, B, k = (np.broadcast_to(np.asarray(v), len(p)) for v in bones); tag = A + 32 * B + 1024 * np.round(k * 63)
        parts.append((p, n, np.stack([p[:, 2], p[:, 1]], 1), np.stack([p[:, 0], tag], 1), np.stack([np.full(len(p), kind * 40), np.zeros(len(p)), np.zeros(len(p)), np.broadcast_to(shade, len(p)) * 255], 1).round(), f))
    p, n, f = b.skin((-.14, -.0, -.65), (.14, 1.0, .46), .0045, 11000); add(p, n, f, COAT, b.bones(p, .012), b.shade(p, n))
    for s in (1, -1):
        add(*globe((s * .0318, .9205, -.4965), (.0086, .0102, .0124)), EYE, (HEAD, HEAD, 0))
        # an ear: a leaf, folded along its middle, thick at its root
        root, way, out = np.array([s * .027, .936, -.425]), unit(np.array([s * .62, .74, .26])), unit(np.array([s * .55, -.12, -.83])); side = np.cross(way, out); L, W = (.12, .029); q, m = [], []
        for face in (1, -1):
            for i in range(11):
                t = i / 10; half = W * np.sin(np.pi * min(1, .1 + t * .92) ** .8) ** .8 * (1 - .15 * t) if i < 10 else .0005
                for j in range(9): u = j / 4 - 1; a = u * 1.05; q.append(root + way * L * t + side * half * np.sin(a) * 1.05 + out * (half * (1 - np.cos(a)) * 1.5 + face * .0011)); m.append(unit(face * (out * np.cos(a) - side * np.sin(a) * .8)))
        g = np.array([(o + i * 9 + j, o + i * 9 + j + 1, o + i * 9 + j + 9) for o in (0, 99) for i in range(10) for j in range(8)] + [(o + i * 9 + j + 1, o + i * 9 + j + 10, o + i * 9 + j + 9) for o in (0, 99) for i in range(10) for j in range(8)]); add(*outward(np.array(q), np.array(m), g), EAR, (HEAD, HEAD, 0))
        # horns of both sexes: a male's long, ringed and bent like an S, a female's short, thin and smooth
        if not young:
            n_, long, thick = (56, .25, .0125) if male else (14, .105, .0062); t = np.linspace(0, 1, n_); ahead = -.03 * np.sin(np.pi * t) * -1
            line = np.stack([s * (.019 + long * (.13 * t + .1 * np.sin(np.pi * t) - (.1 * t ** 3 if male else 0))), .952 + long * .93 * t, -.45 + long * ((.42 * t - .3 * t ** 3) if male else .22 * t)], 1)
            ring = 1 + .09 * np.sin(t * long / .0125 * 2 * np.pi) * np.clip((.78 - t) * 8, 0, 1) if male else None
            add(*tube(line, lambda k: thick * (1 - k) ** .62 + .0012, 12 if male else 8, ring), RINGED if male else SMOOTH, (HEAD, HEAD, 0))
        # hooves: two narrow pointed toes
        for o, x, z in ((6 if s > 0 else 10, .056, -.262), (14 if s > 0 else 18, .054, .343)):
            for toe in (.0062, -.0062): add(*tube([(s * x + toe * .8, .034, z + .009), (s * x + toe, .018, z), (s * x + toe, .002, z - .009)], lambda k: .0078 + .0034 * k, 8, wide=(.72, .7, .62)), HOOF, (o + 3, o + 3, 0))
    base = np.cumsum([0] + [len(q[0]) for q in parts]); joined = [np.concatenate([q[k] for q in parts]) for k in range(5)]; return ('gazelle.' + name, *joined, np.concatenate([q[5] + o for q, o in zip(parts, base)]))

if __name__ == '__main__':
    all = [animal('male', True, False), animal('female', False, False), animal('young', False, True)]
    print(', '.join(f'{a[0]} {len(a[1])} points {len(a[6])} faces' for a in all), write(all, 'gazelles') // 1000, 'KB packed')
