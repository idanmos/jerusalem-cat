"""Takes out of the street what the game now puts there itself, and what stands in the cat's way by mistake.

    python3 ios/tools/cut.py <Places/roaming.mesh> <Nahlaot.json>        (after pack.py, before solids.py)

1. The web game's armchair by the drain pipe: its arms and rail touched nothing. A chair of tools/loose.py
   stands there now, so its five posts go too: a post without its chair is a seat of air.
2. An air conditioner of the house of the climb, with its duct: it came up through the second canopy.
A part is known by where it is and how large it is, not by its number, so another tool may run before this one.
Finds all of them or none; anything else stops it before a file is written.
"""
import json, math, struct, sys, zlib
import numpy as np
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components

mesh, rules = sys.argv[1:3]
DOT = np.dtype([('p', '<f4', 3), ('rest', 'V32')])
ALONG = np.array([-1.7, -27.1]) / np.hypot(1.7, 27.1); OUT = np.array([ALONG[1], -ALONG[0]])   # the wall of the climb, as in CourtyardLedges.swift
def wall(p): q = p[:, [0, 2]] - [8.1, 6]; return np.stack([q @ ALONG, p[:, 1], q @ OUT], 1)
CUTS = [('armchair', 'plain', lambda p: p, [-5.08, .15, -14.63], [-4.48, 1.13, -14.01], 15),
        ('air conditioner', 'metal', wall, [6.30, 5.14, -.01], [7.08, 5.73, .37], 10),
        ('its duct', 'plaster', wall, [6.34, 3.60, -.01], [6.44, 5.31, .06], 1)]
CHAIR = (-4.74, -14.32)

def read(raw):
    n = struct.unpack_from('<I', raw, 4)[0]; heads = [struct.unpack_from('<24s4I6f', raw, 8 + 64 * i) for i in range(n)]
    at = 8 + 64 * n; dots = np.frombuffer(raw, DOT, sum(h[2] for h in heads), at); index = np.frombuffer(raw, '<u4', sum(h[4] for h in heads), at + 44 * len(dots))
    return [[h[0], dots[h[1]:h[1] + h[2]], index[h[3]:h[3] + h[4]].reshape(-1, 3), h[5:]] for h in heads]
def write(pieces):
    heads, v, i = [], 0, 0
    for name, dots, faces, box in pieces: heads.append(struct.pack('<24s4I6f', name, v, len(dots), i, faces.size, *box)); v += len(dots); i += faces.size
    return b''.join([b'CAT1', struct.pack('<I', len(pieces)), *heads, *(p[1].tobytes() for p in pieces), *(p[2].astype('<u4').tobytes() for p in pieces)])
def parts(p, faces):                       # which faces hang together, by where their corners are
    f = np.unique(p.round(3), axis=0, return_inverse=True)[1].ravel()[faces]; n = f.max() + 1
    return connected_components(coo_matrix((np.ones(2 * len(f)), (f[:, :2].T.ravel(), f[:, 1:].T.ravel())), (n, n)), False)[1][f[:, 0]]

raw = zlib.decompress(open(mesh, 'rb').read(), -15); pieces = read(raw); assert write(pieces) == raw, 'this file would not survive'
found = dict.fromkeys((c[0] for c in CUTS), 0)
for piece in pieces:
    kind, ring = piece[0].decode().split('.')[:2]; p = piece[1]['p'].astype(float); faces = piece[2]
    if ring != 'near' or kind not in {c[1] for c in CUTS}: continue
    of = parts(p, faces); order = np.argsort(of, kind='stable'); starts = np.searchsorted(of[order], np.arange(of.max() + 1)); drop = np.zeros(of.max() + 1, bool)
    for what, material, frame, low, high, _ in CUTS:
        if material != kind: continue
        q = frame(p)[faces[order]]; inside = (np.minimum.reduceat(q.min(1), starts) > low).all(1) & (np.maximum.reduceat(q.max(1), starts) < high).all(1)
        found[what] += int(inside.sum()); drop |= inside
    if drop.any(): used, new = np.unique(faces[~drop[of]], return_inverse=True); piece[1], piece[2] = piece[1][used], new.reshape(-1, 3)
place = json.load(open(rules)); posts = [s for s in place['solids'] if math.hypot(s[0] - CHAIR[0], s[2] - CHAIR[1]) < .42]
print(found, len(posts), 'posts')
if not any(found.values()) and not posts: print('nothing left to take out'); sys.exit()
assert found == {c[0]: c[5] for c in CUTS} and len(posts) == 5, 'not exactly the armchair, the air conditioner and their posts: nothing written'
place['solids'] = [s for s in place['solids'] if s not in posts]
z = zlib.compressobj(9, zlib.DEFLATED, -15); packed = z.compress(write(pieces)) + z.flush()
open(mesh, 'wb').write(packed); json.dump(place, open(rules, 'w'), separators=(',', ':')); print(len(packed), 'bytes')
