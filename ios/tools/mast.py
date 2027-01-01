#!/usr/bin/env python3
"""The head and the mast of the Clal Center, the tall pale block in the north. One sees them from the park and from the roofs.
    python3 ios/tools/mast.py            writes Data/Places/mast.mesh
    python3 ios/tools/mast.py --check    only looks whether they stand on the roof
Real: over the roofs of Nahlaot the tower has a blank head, about three floors higher than its wings, and on it a thin pole in red and white with two long white
antennas low on its side. https://commons.wikimedia.org/wiki/File:Klal22.jpg (2008), https://commons.wikimedia.org/wiki/File:Mercaz_Clal_exterior2.jpg (2016).
There the pole shows for 3 to 4 1/2 floors, so it is about 16 m high. Not known: the exact heights, and where on the roof the head stands. It is put where the two wings meet."""
import os, sys
import numpy as np
from lamps import MESH, POINT, faces, load, write

OWN = os.path.dirname(os.path.abspath(__file__)) + '/../Data/Places/mast.mesh'
FOOT, WING, HEAD, HIGH = np.array([86., -193.]), np.array([.59, -.81]), 10., 16.   # x and z, the way the long wing goes, and how high the head and the mast are
RED, WHITE, STONE = (.50, .06, .04), (.74, .73, .70), (.66, .62, .54)


def roof(T):
    """The height of the block there: the top of the walls around it."""
    return float(T[np.hypot(T[..., 0] - FOOT[0], T[..., 2] - FOOT[1]).min(1) < 22][..., 1].max())
def work():
    _, parts, points, index = load(MESH); top = roof(np.concatenate([points['p'][f] for _, f in faces(parts, points, index, {'facade'})]).astype(float)); made, order = [], []
    def box(x, y, z, wide, deep, colour):                    # along the wing, up, across it; `wide` and `deep` at its foot and at its top
        q = np.array([[x[0] + a * w, h, x[1] + b * d] for h, w, d in zip(y, wide, deep) for a, b in ((-.5, -.5), (.5, -.5), (.5, .5), (-.5, .5))]); w = np.array([[WING[0], 0, WING[1]], [0, 1, 0], [-WING[1], 0, WING[0]]]); q = q @ w + [FOOT[0], top + HEAD, FOOT[1]]
        for f in ((0, 4, 5, 1), (1, 5, 6, 2), (2, 6, 7, 3), (3, 7, 4, 0), (4, 7, 6, 5)):
            p = q[list(f)]; n = np.cross(p[1] - p[0], p[2] - p[0]); n /= np.linalg.norm(n); t = p[1] - p[0]; t /= np.linalg.norm(t); o = np.zeros(4, POINT)
            o['p'] = p; o['n'][:, :3] = np.round(n * 127); o['n'][:, 3] = 127; o['t'][:, :3] = np.round(t * 127); o['b'][:, :3] = np.round(np.cross(n, t) * 127); o['uv'] = (0, 1); o['c'] = [*np.round(255 * np.sqrt(colour)), 242]; o['e'] = (.05, 0)
            order.append(np.array([0, 1, 2, 0, 2, 3]) + 4 * len(made)); made.append(o)
    way = lambda h: .44 - .18 * h / HIGH; step = (HIGH - 2.4) / 6
    for k in range(6): box((0, 0), (k * step, (k + 1) * step), 0, (way(k * step), way((k + 1) * step)), (way(k * step), way((k + 1) * step)), (RED, WHITE)[k % 2])
    box((0, 0), (HIGH - 2.4, HIGH), 0, (.10, .07), (.10, .07), WHITE)
    for low in (3.2, 5.9): box((-.48, 0), (low, low + 2.2), 0, (.16, .16), (.32, .32), WHITE); box((-.28, 0), (low + 1, low + 1.1), 0, (.36, .36), (.08, .08), WHITE)
    box((0, 0), (-HEAD - .3, 0), 0, (13, 13), (13, 13), STONE); box((0, 0), (0, 1), 0, (11.6, 11.6), (11.6, 11.6), STONE); write(OWN, 'plain.far.mast', np.concatenate(made), np.concatenate(order))


def check():
    """It cannot prove that the real one stands there or is as high: that rests on the photographs."""
    _, parts, points, index = load(MESH); top = roof(np.concatenate([points['p'][f] for _, f in faces(parts, points, index, {'facade'})]).astype(float)); _, _, P, I = load(OWN); wrong = []; B = P['p'].reshape(-1, 20, 3).astype(float)   # every box is 20 points
    if abs(P['p'][:, 1].max() - top - HEAD - HIGH) > .1: wrong.append(f'the mast ends {P["p"][:, 1].max() - top:.1f} m over the roof, not {HEAD + HIGH}')
    if P['p'][:, 1].min() > top: wrong.append('the head hangs in the air')
    A = P['p'][I.reshape(-1, 3)].astype(float); out = np.cross(A[:, 1] - A[:, 0], A[:, 2] - A[:, 0]); mid = B.mean(1)[I[::3] // 20]
    if ((out * (A.mean(1) - mid)).sum(1) <= 0).any(): wrong.append('a face looks inwards')
    return wrong


if __name__ == '__main__':
    if '--check' not in sys.argv: work()
    wrong = check(); print('\n'.join(wrong) or 'the head and the mast stand on the roof'); sys.exit(bool(wrong))
