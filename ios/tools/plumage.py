# plumage.py : what every bird is made with: skins of feathers and open wings. Painted in plumageSurface: color, uv0 the place in rows of feathers, uv1 how clear the feathers are, and how wet it shines
import numpy as np
from sculpt import Body, tube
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

WHITE = np.array([.78, .76, .72])
