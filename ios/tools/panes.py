#!/usr/bin/env python3
"""Numbers the windows of the roaming, so that the shader can light a whole window in the evening and hang a curtain in it. Before, light was given
by cubes of the world, and their edges cut through most windows: one half was lit and the other dark.
    python3 ios/tools/panes.py [mesh]            write (ios/Data/Places/roaming.mesh)
    python3 ios/tools/panes.py [mesh] --check    only look whether every window has one number
Run it last, after every tool that adds glass. Twice is the same as once. uv0 of a pane becomes (number + how far across, how far up); (0, 1) is a pane without a number."""
import os, struct, sys, zlib
import numpy as np

GAP, FLAT = 0.28, 0.12       # metres: panes nearer than this, in one plane give or take that, are one window; the wood between them is thinner
POINT = np.dtype([('p', '<f4', 3), ('n', 'i1', 4), ('t', 'i1', 4), ('b', 'i1', 4), ('uv', '<f4', 2), ('c', 'u1', 4), ('e', '<f4', 2)])


def load(path):
    raw = bytearray(zlib.decompress(open(path, 'rb').read(), -15))
    n = struct.unpack_from('<I', raw, 4)[0]
    parts = [(bytes(raw[8 + k * 64:32 + k * 64]).split(b'\0')[0].decode(), *struct.unpack_from('<4I', raw, 32 + k * 64)) for k in range(n)]
    total = max(v + c for _, v, c, _, _ in parts); body = 8 + n * 64
    points = np.frombuffer(raw, POINT, total, body)
    index = np.frombuffer(raw, '<u4', max(i + c for _, _, _, i, c in parts), body + total * POINT.itemsize)
    return raw, parts, points, index


def windows(parts, points, index):
    """The panes that stand upright, and which window each belongs to: a list of (points, number of the group)."""
    flat = np.concatenate([index[i:i + c].reshape(-1, 3) + v for name, v, _, i, c in parts if name.split('.')[0] == 'glass'])
    where = np.round(points['p'][flat.ravel()], 3); _, same = np.unique(where, axis=0, return_inverse=True); same = same.reshape(-1, 3)
    head = np.arange(same.max() + 1)

    def top(a):
        while head[a] != a: head[a] = head[head[a]]; a = head[a]
        return a
    for a, b, c in same: head[top(a)] = head[top(b)] = top(c)
    group = np.array([top(a) for a in same[:, 0]]); panes = []
    for g in np.unique(group):
        ids = np.unique(flat[group == g]); n = points['n'][ids][:, :3].astype(float).mean(0) / 127; p = points['p'][ids].astype(float)
        if abs(n[1]) > 0.05 or np.hypot(n[0], n[2]) < 0.9: continue                       # a roof light, a car, a jar
        n /= np.hypot(n[0], n[2]); u = p[:, 0] * n[2] - p[:, 2] * n[0]
        panes.append([ids, n[0], n[2], p[:, 0] @ np.full(len(p), n[0] / len(p)) + p[:, 2] @ np.full(len(p), n[2] / len(p)), u.min(), u.max(), p[:, 1].min(), p[:, 1].max()])
    q = np.array([a[1:] for a in panes]); head = np.arange(len(q))
    for i in range(len(q)):
        near = (np.abs(q[:, 0] - q[i, 0]) < 0.05) & (np.abs(q[:, 1] - q[i, 1]) < 0.05) & (np.abs(q[:, 2] - q[i, 2]) < FLAT) & (q[:, 3] < q[i, 4] + GAP) & (q[:, 4] > q[i, 3] - GAP) & (q[:, 5] < q[i, 6] + GAP) & (q[:, 6] > q[i, 5] - GAP)
        for j in np.where(near)[0]: head[top(i)] = top(j)
    whole = {}
    for i in range(len(q)): whole.setdefault(top(i), []).append(i)
    return [(np.concatenate([panes[i][0] for i in w]), q[w][:, 3].min(), q[w][:, 4].max(), q[w][:, 5].min(), q[w][:, 6].max(), q[w[0]][:2]) for w in whole.values()]


def check(points, found):
    """Every window has one number, and its middle is its own. It cannot prove that the light looks right: for that, look at a picture at hour 21."""
    wrong = []
    for ids, a, b, c, d, n in found:
        uv = points['uv'][ids]; number = np.unique(np.floor(uv[:, 0])); at = points['p'][ids].mean(0).round(1)
        if len(number) != 1 or number[0] < 1: wrong.append(f'the window at {at} has the numbers {number}')
        elif np.ptp(uv[:, 0]) < 0.9 or np.ptp(uv[:, 1]) < 0.9: wrong.append(f'the window at {at} is not measured from side to side')
    return wrong


if __name__ == '__main__':
    args = [a for a in sys.argv[1:] if a != '--check']
    path = args[0] if args else os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'Data', 'Places', 'roaming.mesh')
    raw, parts, points, index = load(path); found = windows(parts, points, index)
    if '--check' not in sys.argv:
        for ids, a, b, c, d, n in found:
            p = points['p'][ids].astype(float); u = p[:, 0] * n[1] - p[:, 2] * n[0]
            number = 1 + zlib.crc32(np.round(p.mean(0), 1).astype('<f4').tobytes()) % 4000   # from its place, so that a new window elsewhere leaves it alone
            points['uv'][ids] = np.c_[number + 0.01 + 0.98 * (u - a) / (b - a), (p[:, 1] - c) / (d - c)]
        z = zlib.compressobj(9, wbits=-15); open(path, 'wb').write(z.compress(bytes(raw)) + z.flush())
    wrong = check(points, found)
    print('\n'.join(wrong[:20]) or f'{len(found)} windows, each with one number')
    sys.exit(bool(wrong))
