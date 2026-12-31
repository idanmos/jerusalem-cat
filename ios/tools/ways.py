"""The lines of the map screen, added to City.json: `path`, the true way of each course, and `road`, the way from its pin to the next one.

    python3 tools/ways.py <work folder of city.py> <app data folder>        (city.py runs it at its end)

A road takes the shortest way along the streets that are painted around the places (g/gr*.webp: red asphalt, blue alleys and paths).
Farther out there is no picture of the streets. There it goes along the slopes and between the houses of the model, as streets do here,
but these are not the true streets.
"""
import json, math, sys
from pathlib import Path
import numpy as np
from PIL import Image
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import dijkstra

work, out = map(Path, sys.argv[1:3])
G = Path(__file__).parent.parent.parent / 'g'
X0, X1, Z0, Z1, K, UP, BASE, CELL = -5800, 3700, -1800, 5250, .01, 1.5, 775, 30  # as in city.py
STEP = 10                                                                        # metres between the points of the search
ORDER = [4, 0, 1, 9, 2, 7, 5, 8, 3, 10, 6, 11]                                    # Save.order

land = np.fromfile(work / 'land.bin', '<f4').reshape((Z1 - Z0) // CELL + 1, -1)
W, H = (X1 - X0) // STEP, (Z1 - Z0) // STEP
height = np.asarray(Image.fromarray(land).resize((W, H), Image.BICUBIC))
cost = np.full((H, W), 5, np.float32)
soup = np.fromfile(work / 'soup.bin', '<f4').reshape(-1, 12)[:, :3]                # the corners of all that stands on the land
i, j = ((soup[:, 0] - X0) / STEP).astype(int), ((soup[:, 2] - Z0) / STEP).astype(int)
ok = (i >= 0) & (i < W) & (j >= 0) & (j < H)
i, j, up = i[ok], j[ok], soup[ok, 1]
cost[j[up > height[j, i] + 2.5], i[up > height[j, i] + 2.5]] = 14                  # a house
unknown = np.ones((H, W), bool)
for f in sorted(G.glob('gr*.webp')):
    x, z, wide = json.load(open(G / f'c{f.stem[2:]}.json'))['ground']
    q = np.asarray(Image.open(f).convert('RGB').resize((int(wide / 2.5),) * 2, Image.LANCZOS))
    street = np.where(q[..., 0] > 110, 1., np.where(q[..., 2] > 175, 1.5, 9.))
    for j in range(math.ceil((z - Z0) / STEP), int((z + wide - Z0) / STEP)):
        for i in range(math.ceil((x - X0) / STEP), int((x + wide - X0) / STEP)):
            if 0 <= i < W and 0 <= j < H:
                a, b = int((X0 + i * STEP - x) / 2.5), int((Z0 + j * STEP - z) / 2.5)
                c = street[b:b + 4, a:a + 4].min()
                cost[j, i] = c if unknown[j, i] else min(cost[j, i], c)
                unknown[j, i] = False

at = np.arange(W * H).reshape(H, W)
edges = []
for dx, dz in ((1, 0), (0, 1), (1, 1), (-1, 1)):
    a = np.s_[:H - dz, max(0, -dx):W - max(0, dx)]
    b = np.s_[dz:, max(0, dx):W - max(0, -dx)]
    l = math.hypot(dx, dz)
    edges.append((at[a].ravel(), at[b].ravel(), (l * ((cost[a] + cost[b]) / 2 + abs(height[a] - height[b]) / l * np.where(unknown[a], 9, .5))).ravel()))
net = coo_matrix((np.concatenate([e[2] for e in edges]), (np.concatenate([e[0] for e in edges]), np.concatenate([e[1] for e in edges]))), (W * H,) * 2).tocsr()


def thin(p, far):
    """Leaves out the points that the line passes within `far` metres of anyway."""
    if len(p) < 3: return p
    a, b = np.array(p[0]), np.array(p[-1])
    l = np.linalg.norm(b - a) or 1
    d = [abs((b[0] - a[0]) * (q[1] - a[1]) - (b[1] - a[1]) * (q[0] - a[0])) / l if l > 1 else math.dist(q, a) for q in p]
    k = int(np.argmax(d))
    return [p[0], p[-1]] if d[k] < far else thin(p[:k + 1], far)[:-1] + thin(p[k:], far)


def soft(p, times=2):
    for _ in range(times): p = [p[0], *[tuple((a + 2 * b + c) / 4 for a, b, c in zip(*q)) for q in zip(p, p[1:], p[2:])], p[-1]]
    return p


def spot(x, z):
    u, v = min(max((x - X0) / CELL, 0), land.shape[1] - 1.001), min(max((z - Z0) / CELL, 0), land.shape[0] - 1.001)
    i, j = int(u), int(v)
    a, b = u - i, v - j
    y = (land[j, i] * (1 - a) + land[j, i + 1] * a) * (1 - b) + (land[j + 1, i] * (1 - a) + land[j + 1, i + 1] * a) * b
    return [round(x * K, 2), round(float((y - BASE) * K * UP), 2), round(z * K, 2)]


city = json.load(open(out / 'City.json'))
pins = {p['number']: p for p in city['courses']}
for n, p in pins.items():
    way = [(q[0], q[2]) for q in json.load(open(out / f'Courses/{n}.json'))['way']]
    p['path'] = [spot(*q) for q in thin(soft(way), 3)]
    here = (p['at'][0] / K, p['at'][2] / K)
    if n != 11: p['at'] = spot(*min(way, key=lambda q: math.dist(q, here)))  # the pin stands on its course; the evening keeps aside, since it shares the market's
cell = lambda n: at[int((pins[n]['at'][2] / K - Z0) / STEP), int((pins[n]['at'][0] / K - X0) / STEP)]
for a, b in zip(ORDER, ORDER[1:]):
    back = dijkstra(net, False, cell(b), return_predecessors=True)[1]
    k, road = cell(a), []
    while k >= 0: road.append((float(X0 + k % W * STEP), float(Z0 + k // W * STEP))); k = back[k]
    true = np.mean([cost[int((z - Z0) / STEP), int((x - X0) / STEP)] < 2 for x, z in road])
    pins[a]['road'] = [pins[a]['at'], *[spot(*q) for q in thin(soft(road, 4), 4)][1:-1], pins[b]['at']]
    print(f'{a} to {b}: {len(road) * STEP / 1000:.1f} km, {true:.0%} on real streets, {len(pins[a]["road"])} points')
print('paths', {n: len(p['path']) for n, p in pins.items()})
json.dump(city, open(out / 'City.json', 'w'), ensure_ascii=False, separators=(',', ':'))
