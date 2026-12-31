"""Gives a solid shape to everything in the free roaming that a cat could walk into and that has none yet.

    python3 tools/solids.py <folder of export.js> <app data folder>        (after pack.py)

All that is drawn is cut at three heights of a cat's body. What is not covered there by a house or a solid gets round solids of its own.
"""
import json, sys
import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage

raw, out = sys.argv[1:3]
d, file = json.load(open(raw + '/raw.json')), out + '/Nahlaot.json'
place = json.load(open(file))
corner = np.array(list(map(float, open(raw + '/raw.parts').readline().split())))
points = np.fromfile(raw + '/raw.bin', '<f4')
CELL, SIDE, N = .1, 48, 960                       # a net of 10 cm; the cat stays within 46 m
SOFT = ('leaf', 'ground', 'grass', 'feather')     # what gives way, or is walked on

g = place['ground']
H = np.array(g['h']).reshape(g['n'], -1)
def ground(x, z):
    u, v = np.clip(x - g['x'], 0, g['n'] - 1.001), np.clip(z - g['z'], 0, g['n'] - 1.001)
    i, j = u.astype(int), v.astype(int)
    a, b = u - i, v - j
    return (H[j, i] * (1 - a) + H[j, i + 1] * a) * (1 - b) + (H[j + 1, i] * (1 - a) + H[j + 1, i + 1] * a) * b

seen = np.zeros((N, N), bool)
for name, first, count in d['parts']:
    if name in SOFT: continue
    t = (points[first // 4:first // 4 + count * 14].reshape(-1, 14)[:, :3] - corner).reshape(-1, 3, 3)
    t = t[(abs(t[:, :, 0]).max(1) < SIDE - 1) & (abs(t[:, :, 2]).max(1) < SIDE - 1)]
    for lift in (.12, .22, .32):                  # where each triangle meets that height
        y = t[:, :, 1] - ground(t[:, :, 0], t[:, :, 2]) - lift
        m = (y.min(1) < 0) & (y.max(1) > 0)
        ends = []
        for a, b in ((0, 1), (1, 2), (2, 0)):
            cut = y[m, a] * y[m, b] < 0
            k = np.where(cut, y[m, a] / np.where(cut, y[m, a] - y[m, b], 1), np.nan)
            ends.append(t[m, a] + (t[m, b] - t[m, a]) * k[:, None])
        for a, b in ((0, 1), (1, 2), (0, 2)):
            for s in np.linspace(0, 1, 60):
                q = ends[a] + (ends[b] - ends[a]) * s
                q = ((q[~np.isnan(q[:, 0])] + SIDE) / CELL).astype(int)
                seen[q[:, 2], q[:, 0]] = True

def bare():
    im = Image.new('L', (N, N))
    draw, at = ImageDraw.Draw(im), lambda x, z: ((x + SIDE) / CELL, (z + SIDE) / CELL)
    for h in place['houses']: draw.polygon([at(*q) for q in h['p']], fill=1); draw.line([at(*q) for q in h['p'] + h['p'][:1]], fill=1, width=5)
    for s in place['solids']: x, z = at(s[0], s[2]); r = (s[3] + .08) / CELL; draw.ellipse((x - r, z - r, x + r, z + r), fill=1)
    return seen & (np.asarray(im) == 0)

left = bare()
print(f'{seen.sum()} spots of 10 cm are drawn at the height of a cat, {left.sum()} of them without a solid')
added = 0
while left.any():                                 # the thickest rest first
    near = ndimage.uniform_filter(left.astype(np.float32), 3) * left
    j, i = np.unravel_index(near.argmax(), near.shape)
    js, is_ = np.where(left[max(0, j - 1):j + 2, max(0, i - 1):i + 2])
    x, z = (max(0, i - 1) + is_.mean() + .5) * CELL - SIDE, (max(0, j - 1) + js.mean() + .5) * CELL - SIDE
    place['solids'].append([round(x, 3), round(float(ground(x, z)), 3), round(z, 3), .11]); added += 1
    left = bare()
print(f'{added} solids added, {len(place["solids"])} in all')
json.dump(place, open(file, 'w'), separators=(',', ':'))
