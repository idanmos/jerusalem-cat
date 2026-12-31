# waterbirds.py : the birds of the lakes in Gazelle Valley -> Data/Places/waterbirds.things
#   python3 ios/tools/waterbirds.py
# Ferruginous duck, drake and hen (about 40 cm), and coot (37 cm). Metres; 0 is the water, and they look to -z. Each is a body that floats, a head that turns on its neck, and a left and a right wing for flight.
# Painted in plumageSurface: color, uv0 the place in rows of feathers, uv1 how clear the feathers are, and how wet it shines.
import numpy as np
from sculpt import Body, tube, globe, unit, write
def step(a, b, v): t = np.clip((v - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)
def mix(a, b, k): return a + (np.asarray(b) - a) * np.asarray(k)[..., None]
class Bird:
    def __init__(self): self.pieces = []
    def begin(self, name): self.name, self.parts = name, []
    def add(self, q, color, clear=0.0, wet=0.0, size=.013, shade=1.0):
        p, n, f = q; N = len(p); around = np.arctan2(p[:, 0], p[:, 1] - .01) * .055                    # rows go back along the body, feathers side by side around it
        c = np.sqrt(np.clip(np.broadcast_to(color, (N, 3)), 0, 1)); self.parts.append((p, n, np.stack([p[:, 2] / size, around / size], 1), np.stack([np.broadcast_to(clear, N), np.broadcast_to(wet, N)], 1), np.concatenate([c, np.broadcast_to(shade, N)[:, None]], 1) * 255, f))
    def skin(self, b, paint, low, high, step_, faces, clear=1.0, wet=0.0, size=.013): p, n, f = b.skin(low, high, step_, faces); w = wet(p) if callable(wet) else wet; self.add((p, n, f), paint(p, n), clear * (1 - np.minimum(1, w)), w, size, b.shade(p, n, .05))
    def end(self):
        q = [np.concatenate([p[k] for p in self.parts]) for k in range(5)]; base = np.cumsum([0] + [len(p[0]) for p in self.parts]); self.pieces.append((self.name, *q[:4], q[4].round(), np.concatenate([p[5] + o for p, o in zip(self.parts, base)])))
    def wings(self, name, long, wide, paint):                              # an open wing, feather by feather: the arm with its small feathers, ten at the hand, twelve along the arm
        for side, end in ((1, '.right'), (-1, '.left')):
            self.begin(name + end); b = Body(.008); at = lambda x, y, z: (side * x, y, z)
            b.cone(0, at(0, 0, -.02), at(long * .42, .008, -.045), .012, .010, melt=.01); b.cone(0, at(long * .42, .008, -.045), at(long * .72, .004, -.012), .009, .005, melt=.01); b.ball(0, at(long * .22, .002, .004), (long * .26, .0055, .036), 0, melt=.008); b.ball(0, at(long * .52, .002, .0), (long * .18, .0045, .028), 0, melt=.008)
            self.skin(b, lambda p, n: paint(np.abs(p[:, 0]) / long, np.zeros(len(p)), n[:, 1]), np.minimum(at(-.02, -.03, -.08), at(long * .8, .03, .06)), np.maximum(at(-.02, -.03, -.08), at(long * .8, .03, .06)), .0032, 700, .7)
            for i in range(22):
                t = i / 21; hand = t > .5; root = np.array(at(long * (.04 + .62 * t), .003, -.012 - .022 * np.sin(t * 3))); a = 0.02 + 1.28 * max(0, (t - .42) / .58) ** 1.25; L = wide * (.92 + .55 * np.sin(max(0, t - .38) / .62 * 2.2)); way = np.array(at(np.sin(a), -.02, np.cos(a))); k = np.linspace(0, 1, 7)
                line = root + way * (L * k)[:, None] + np.array([0, .001 * (i % 2), 0]); q = tube(line, lambda u: .0009, 6, wide=(.0125 if hand else .0165) / .0009 * np.sin(np.pi * np.clip(.12 + k * .86, 0, 1)) ** .5); K = np.repeat(k, 6); K = np.append(K, 1); self.add(q, paint(np.full(len(q[0]), t), K, q[1][:, 1]), .25, 0, .006)
            self.end()

WHITE = np.array([.78, .76, .72]); birds = Bird()
def duck(name, coat, head, eye, dull):
    coat, head, back = map(np.array, (coat, head, [.050, .033, .024])); birds.begin('plume.' + name); B = lambda *a, **k: b.ball(0, *a, **k)
    b = Body(.012); B((0, .016, -.02), (.076, .054, .145), .03, melt=.016); B((0, .03, -.115), (.060, .052, .054), melt=.02); B((0, .03, .105), (.05, .04, .075), -.12, melt=.016); b.cone(0, (0, .044, .15), (0, .062, .212), .019, .0065, 2.4, melt=.01)
    for s in (1, -1): B((s * .05, .046, .0), (.026, .036, .108), .07, s * -.05, melt=.0045); b.cone(0, (s * .036, .066, .075), (s * .012, .071, .178), .0125, .0035, 1.5, melt=.005)
    def paint(p, n):
        x, y, z = np.abs(p[:, 0]), p[:, 1], p[:, 2]; top = step(.034, .052, y + x * .10 - np.maximum(0, z) * .12) * step(-.115, -.055, z); c = mix(np.repeat(coat[None], len(p), 0), back, top); c = mix(c, coat * .72, (1 - step(-.004, .012, y)) * dull)
        c = mix(c, WHITE, step(.108, .122, z) * (1 - step(.030, .042, y - (z - .12) * .24))); return mix(c, back * .8, step(.17, .185, z) * step(.044, .052, y))
    birds.skin(b, paint, (-.11, -.06, -.19), (.11, .11, .24), .0036, 5200, .55, 0.0, .013); birds.end()
    birds.begin(f'plume.{name}.head'); b = Body(.009)
    b.cone(0, (0, -.05, .03), (0, .0, .010), .052, .031, melt=.02); b.cone(0, (0, -.01, .012), (0, .042, -.004), .031, .0235, melt=.014); B((0, .073, -.012), (.0232, .0245, .0335), .12, melt=.01); B((0, .089, -.004), (.0165, .0165, .0205), .2, melt=.009)
    for s in (1, -1): B((s * .0125, .066, -.018), (.0135, .0165, .021), melt=.007); b.dent((s * .0295, .0815, -.0275), (.0085, .0050, .0062), melt=.0016)
    b.cone(0, (0, .0695, -.038), (0, .0585, -.079), .0105, .0066, 1.35, melt=.006); B((0, .0555, -.090), (.0118, .0048, .0125), .1, melt=.005); b.dent((0, .0825, -.071), (.03, .0155, .024), melt=.006)
    bill = lambda p: step(-.0395, -.0425, p[:, 2] + np.abs(p[:, 1] - .066) * .25)
    def paint(p, n): x, y, z = p.T; c = np.repeat(head[None], len(p), 0); c = mix(c, head * .35, np.exp(-((y - .012) / .008) ** 2) * .55); c = mix(c, [.10, .118, .14], bill(p)); c = mix(c, [.02, .02, .022], step(-.094, -.097, z) * (np.abs(x) < .0045)); return mix(c, [.03, .032, .036], bill(p) * np.exp(-((y - .0535 - (z + .09) * -.12) / .0012) ** 2) * .8)
    birds.skin(b, paint, (-.05, -.10, -.115), (.05, .125, .07), .0021, 4200, .08, lambda p: bill(p) * .55, .0075)
    for s in (1, -1): birds.add(globe((s * .0178, .0815, -.0277), (.0056, .0056, .0058), 14, 10), eye, 0, .6); birds.add(globe((s * .0206, .0815, -.0281), (.0033, .0030, .0032), 10, 8), (.004, .004, .004), 0, 1.0)
    birds.end(); birds.wings(f'plume.{name}.wing', .27, .088, lambda t, k, up: np.where(((k > .25) & (k < .82) & (t < .93) & (k > 0) | (up < 0) & (t < .75))[:, None], WHITE, back))   # a broad white bar
def coot():
    slate, black = np.array([.030, .031, .036]), np.array([.011, .011, .013]); birds.begin('plume.coot'); b = Body(.012); B = lambda *a, **k: b.ball(0, *a, **k)
    B((0, .018, -.01), (.077, .06, .128), .02, melt=.016); B((0, .032, -.095), (.058, .054, .048), melt=.02); B((0, .026, .10), (.045, .04, .06), .08, melt=.016); b.cone(0, (0, .026, .135), (0, .018, .172), .016, .006, 1.7, melt=.009)
    for s in (1, -1): B((s * .049, .050, .008), (.027, .036, .098), .10, s * -.05, melt=.0045); b.cone(0, (s * .034, .062, .075), (s * .014, .052, .145), .012, .004, 1.4, melt=.005)
    birds.skin(b, lambda p, n: mix(np.repeat(slate[None], len(p), 0), slate * [1.5, 1.35, 1.2], step(.03, .06, p[:, 1])), (-.11, -.06, -.17), (.11, .11, .2), .0036, 5000, .5, 0.0, .013); birds.end()
    birds.begin('plume.coot.head'); b = Body(.008); b.cone(0, (0, -.05, .03), (0, .0, .010), .050, .028, melt=.02); b.cone(0, (0, -.01, .012), (0, .04, .0), .028, .0205, melt=.014); B((0, .070, -.005), (.0195, .0215, .0265), .1, melt=.009)
    for s in (1, -1): B((s * .010, .063, -.012), (.0115, .0145, .016), melt=.006); b.dent((s * .0245, .0765, -.0175), (.007, .0042, .005), melt=.0014)
    b.cone(0, (0, .0665, -.028), (0, .0595, -.059), .0100, .0030, .74, melt=.004); B((0, .0835, -.0245), (.0082, .0125, .0055), -.5, melt=.003)                  # the white bill goes up over the forehead
    white = lambda p: np.maximum(step(-.0295, -.0325, p[:, 2] + np.abs(p[:, 1] - .064) * .2), step(-.0225, -.0255, p[:, 2] + (p[:, 1] - .085) * -.45) * (p[:, 1] > .068) * (np.abs(p[:, 0]) < .0088))
    birds.skin(b, lambda p, n: mix(np.repeat(black[None], len(p), 0), [.80, .76, .69], white(p)), (-.045, -.10, -.08), (.045, .115, .07), .0021, 3800, .08, lambda p: white(p) * .4, .0075)
    for s in (1, -1): birds.add(globe((s * .0148, .0765, -.0177), (.0048, .0048, .005), 14, 10), (.30, .018, .010), 0, .6); birds.add(globe((s * .0174, .0765, -.0181), (.0026, .0026, .0026), 10, 8), (.004, .004, .004), 0, 1.0)
    birds.end(); birds.wings('plume.coot.wing', .30, .095, lambda t, k, up: np.where(((k > .9) & (t < .55))[:, None], WHITE, slate))                                  # a thin white edge
if __name__ == '__main__':
    duck('drake', [.108, .029, .012], [.092, .021, .010], (.70, .68, .58), 0.35); duck('hen', [.074, .033, .019], [.066, .028, .016], (.06, .032, .02), .6); coot()
    print(', '.join(f'{a[0]} {len(a[6])}' for a in birds.pieces), 'faces', write(birds.pieces, 'waterbirds') // 1000, 'KB packed')
