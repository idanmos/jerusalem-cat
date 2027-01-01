"""Cuts the street into pieces that the eye can leave out. What lies behind the player, or out of the sun's reach, is then not drawn at all.

    python3 ios/tools/cells.py <Places/roaming.mesh> [<triangles in a piece at the most>]       (needs numpy and scipy)
    python3 ios/tools/cells.py <Places/roaming.mesh> 0          joins them again. Do this before another tool of the street runs: some know their own faces by the piece

It runs last, after panes.py. The exporter and the tools after it put all that is near into four pieces of each material, one for each quarter of the place,
so that nearly the whole street was drawn from everywhere. Here each piece is halved across its longer side, where half of its triangles lie, until it is small enough.
What is sparse stays in few large pieces, since every piece costs a call. Equal points become one. No triangle comes, goes, or moves. Twice is the same as once.
"""
import sys
import numpy as np
from mend import Mesh, POINT

MOST, LEAST = 8000, 8.   # triangles in a piece; and a piece shorter than this many metres is not cut again


def halves(mid, rank, on, most):
    """The faces of one material in groups that lie together. `rank` settles what lies equally far, or a second run could cut elsewhere."""
    wide = np.ptp(mid[on], 0) if len(on) else np.zeros(2); k = int(wide.argmax())
    if len(on) <= most or wide[k] < LEAST: return [on]
    o = on[np.lexsort((rank[on], mid[on, k]))]; half = len(o) // 2
    return halves(mid, rank, o[:half], most) + halves(mid, rank, o[half:], most)


def cells(m, most=MOST):
    near, parts = {}, {}
    for name, (v, i) in m.parts.items():
        kind, *more = name.split('.')
        if more[0] != 'near': parts[name] = [v, i]; continue
        near.setdefault(f'{kind}.near.' + (more[1] + '.' if more[1].startswith('cars') else ''), []).append(v[i])     # cars.py and solids.py know theirs by this name
    for name, corners in near.items():
        corners = np.concatenate(corners); all_ = corners['p'].astype(float).reshape(len(corners), 9); rank = np.empty(len(corners), int); rank[np.lexsort(all_.T)] = np.arange(len(corners)); mid = all_.reshape(-1, 3, 3).mean(1)[:, [0, 2]]
        quarter = (mid[:, 0] > 0) + 2 * (mid[:, 1] > 0); cars = '.cars' in name
        for k, on in enumerate(halves(mid, rank, np.arange(len(corners)), most) if most else [np.arange(len(corners))] if cars else [np.flatnonzero(quarter == j) for j in range(4)]):
            if not len(on): continue
            q = corners[np.sort(on)].reshape(-1); raw = q.view(np.dtype((np.void, POINT.itemsize))); _, first, back = np.unique(raw, return_index=True, return_inverse=True)
            turn = np.argsort(first); place = np.empty(len(turn), int); place[turn] = np.arange(len(turn))           # the points in the order in which the faces ask for them
            parts[name[:-1] if cars and not most else f'{name}{k}'] = [q[first[turn]], place[back.reshape(-1)].reshape(-1, 3).astype('<u4')]
    return parts


if __name__ == '__main__':
    path, most = sys.argv[1], int(sys.argv[2]) if len(sys.argv) > 2 else MOST
    m = Mesh(path); faces = sum(len(i) for _, i in m.parts.values()); print(f'{len(m.parts)} pieces, {sum(len(v) for v, _ in m.parts.values())} points, {faces} triangles before')
    m.parts = cells(m, most); points, index, size = m.pack(); assert index == 3 * faces, 'a triangle was lost'
    print(f'{len(m.parts)} pieces, {points} points, {index // 3} triangles now, {size / 1e6:.1f} MB')
