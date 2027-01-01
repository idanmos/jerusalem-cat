"""Measures a packed place for loading it in pieces around the cat (docs/market.md): how much each square of the ground holds,
and the most that stands near a cat anywhere on its streets.

    python3 tools/pieces.py <Places/roaming.mesh> <Nahlaot.json> [side of a square in metres, 32]
"""
import json, struct, sys, zlib
import numpy as np
data = zlib.decompress(open(sys.argv[1], 'rb').read(), -15); place = json.load(open(sys.argv[2])); SIDE = float(sys.argv[3]) if len(sys.argv) > 3 else 32
n = struct.unpack('<I', data[4:8])[0]; heads = [(data[8 + i * 64:32 + i * 64].split(b'\0')[0].decode(), *struct.unpack('<4I', data[32 + i * 64:48 + i * 64])) for i in range(n)]
off = 8 + n * 64; total = max(v + c for _, v, c, _, _ in heads); every = max(i + c for _, _, _, i, c in heads)
points = np.frombuffer(data[off:off + total * 44], np.dtype([('p', '<f4', 3), ('rest', 'V32')])); index = np.frombuffer(data[off + total * 44:off + total * 44 + every * 4], '<u4')
small = {}     # the same, of small things alone, which the eye needs only near the cat
SMALL = ('plain', 'wood', 'metal', 'prop', 'grass', 'glass')
squares = {}   # square -> [triangles, points, kinds], of what is drawn close by
far = 0
for name, v0, _, i0, ic in heads:
    t = index[i0:i0 + ic].reshape(-1, 3) + v0
    if '.far.' in name: far += len(t); continue
    key = np.floor(points['p'][t].mean(1)[:, [0, 2]] / SIDE).astype(int)
    for k in np.unique(key, axis=0):
        mine = t[(key == k).all(1)]; s = squares.setdefault(tuple(k), [0, 0, 0]); s[0] += len(mine); s[1] += len(np.unique(mine)); s[2] += 1
        if name.split('.')[0] in SMALL: q = small.setdefault(tuple(k), [0, 0, 0]); q[0] += len(mine); q[1] += len(np.unique(mine)); q[2] += 1
size = lambda s: (s[1] * 44 + s[0] * 12) / 1e6
all_ = sum(s[0] for s in squares.values()); print(f'{all_} triangles close by in {len(squares)} squares of {SIDE:.0f} m, {sum(map(size, squares.values())):.0f} MB unpacked; {far} triangles far off, always there')
big = sorted(squares.items(), key=lambda q: -q[1][0])[:5]; print('the heaviest:', ', '.join(f'({k[0] * SIDE:.0f},{k[1] * SIDE:.0f}) {s[0] // 1000}k triangles, {size(s):.1f} MB, {s[2]} meshes' for k, s in big))
for reach in (40, 60, 80, 110):
    worst = (0, 0, 0, 0, None)
    for x, z, *_ in place['streets']:
        near = [s for (i, j), s in squares.items() if np.hypot(max(i * SIDE - x, 0, x - (i + 1) * SIDE), max(j * SIDE - z, 0, z - (j + 1) * SIDE)) < reach]
        worst = max(worst, (sum(s[0] for s in near), sum(map(size, near)), len(near), sum(s[2] for s in near), (round(x), round(z))))
    print(f'within {reach} m: at most {worst[0] // 1000}k triangles, {worst[1]:.0f} MB, {worst[2]} squares, {worst[3]} meshes, at {worst[4]}')
def around(what, x, z, reach): return [s for (i, j), s in what.items() if np.hypot(max(i * SIDE - x, 0, x - (i + 1) * SIDE), max(j * SIDE - z, 0, z - (j + 1) * SIDE)) < reach]
for inner, outer in ((16, 60), (24, 80), (32, 110)):
    worst = (0,)
    for x, z, *_ in place['streets']:
        all_near, all_small, near_small = around(squares, x, z, outer), around(small, x, z, outer), around(small, x, z, inner)
        sums = [sum(s[k] for s in all_near) - sum(s[k] for s in all_small) + sum(s[k] for s in near_small) for k in range(3)]
        worst = max(worst, (sums[0], size(sums), sums[2], (round(x), round(z))))
    print(f'small things within {inner} m, walls, ground and trees within {outer} m: at most {worst[0] // 1000}k triangles, {worst[1]:.0f} MB, {worst[2]} meshes, at {worst[3]}')
