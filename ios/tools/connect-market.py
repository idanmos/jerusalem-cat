"""Combine the finished courtyard with the Agrippas export in the same metre grid.

Pass the original street data, packed market data, market collision data and output
directory. Use --physics for a route check before the lighting bake is ready.
"""
import json
import math
import sys
from pathlib import Path

import numpy as np
from PIL import Image
from mend import Mesh

home, town, contacts, out = map(Path, sys.argv[1:5])
(out / 'Places').mkdir(parents=True, exist_ok=True)
local = json.loads((home / 'Nahlaot.json').read_text())
city = json.loads((contacts / 'Nahlaot.json').read_text())
assert 'bounds' not in local and city['bounds'] == [-158, 50, -290, 48]


def courtyard(x, z):
    """Keep the dressed streets and the full park north of the old play radius."""
    return ((x*x + z*z < 54**2) | ((x > -2) & (x < 20) & (z > -65) & (z < -21)))


# Preserve house numbers used by niches, ledges and the courtyard route.
outlines = {str(h['p']) for h in local['houses']}
for h in city['houses']:
    if str(h['p']) in outlines or courtyard(*np.mean(h['p'], axis=0)):
        continue
    if h['rim'] or h['tris']:
        local['houses'].append(h)
    else:
        local['blocks'].append([h['top'], 0, 0, 0, 1, *np.ravel(h['p']).tolist()])

# The current solver uses block polygons. Keep the original contact radii
# and distinguish low supports from narrow posts.
angles = np.arange(8) * math.pi / 4
ring = np.column_stack((np.cos(angles), np.sin(angles)))
for x, y, z, radius, *height in city['solids']:
    if courtyard(x, z):
        continue
    points = np.round([x, z] + radius * ring, 4)
    carries = int(bool(height) and radius > .12)
    local['blocks'].append([round(y + (height[0] if height else 1.3), 3), 0, 0, 0, carries, *points.flatten().tolist()])

for x, z, dx, dz, length, width, start, end in city['slabs']:
    if courtyard(x, z):
        continue
    axis = np.array([dx, dz])
    points = [[x, z] + a * length * axis + b * width * np.array([-dz, dx])
              for a, b in ((1, 1), (-1, 1), (-1, -1), (1, -1))]
    slope = axis * (end - start) / (2 * length)
    local['blocks'].append([(start + end) / 2, 0, *slope.tolist(), 1, *np.round(points, 4).flatten().tolist()])

g = city['ground']
assert (g['x'], g['z'], g['n'], g['m']) == (-166, -298, 225, 355)
heights = np.array(g['h']).reshape(g['m'], g['n'])
heights[239:260, 167:180] = np.array(local["ground"]["h"]).reshape(129, 129)[5:26, 65:78]
g['h'] = heights.flatten().tolist()
local.update(ground=g, bounds=city['bounds'])
local['streets'].extend(p for p in city['streets'] if not courtyard(*p))
(out / 'Nahlaot.json').write_text(json.dumps(local, separators=(',', ':')))
if '--physics' in sys.argv:
    sys.exit()

# One continuous triangulation. Match the flattened pitch from park.py.
street = Mesh(home / 'Places/roaming.mesh')
market = Mesh(town / 'Places/roaming.mesh')
pieces = {}
for original, mesh in ((True, street), (False, market)):
    for name, (vertices, indices) in mesh.parts.items():
        kind, layer, number = name.split('.', 2)
        positions = vertices['p']
        centres = positions[indices].mean(axis=1)
        x, z = centres[:, 0], centres[:, 2]
        if kind == 'ground':
            if original:
                continue
            px, pz = positions[:, 0], positions[:, 2]
            pitch = (px >= 1) & (px <= 13) & (pz >= -59) & (pz <= -39)
            positions[pitch, 1] = np.minimum(positions[pitch, 1], .44)
        elif kind == 'hill':
            if original:
                continue
        else:
            keep = courtyard(x, z) == original
            indices, x, z = indices[keep], x[keep], z[keep]
        if not len(indices):
            continue
        if original:
            pieces[name] = vertices, indices
            continue
        # Split dense market pieces by location. Structural surfaces stay visible.
        detail = kind in ('metal', 'plain', 'wood', 'prop', 'glass', 'leaf', 'grass', 'bark')
        cells = np.floor(x / 32) + 100 * np.floor(z / 32) if detail and layer == 'near' else np.zeros(len(x))
        for cell in np.unique(cells):
            faces = indices[cells == cell]
            label = 'shop' if detail and layer == 'near' and cell < -400 else 'city'
            key = f'{kind}.{layer}.{label}{len(pieces)}'
            assert len(key) < 24 and key not in pieces
            pieces[key] = vertices, faces
street.parts = pieces
street.path = out / 'Places/roaming.mesh'
print(len(pieces), 'pieces including', sum('.near.shop' in k for k in pieces), 'shop cells')
print(street.pack())

# Retain the local contact lighting and feather its edge into the wider bake.
light = Image.open(town / 'ground_light.png').convert('RGB')
assert light.size == (896, 1416)
detail = Image.open(home / 'ground_light.png').convert('RGB').resize((496, 496), Image.Resampling.LANCZOS)
z, x = np.mgrid[-248:248, -248:248] / 4
mask = Image.fromarray(np.uint8(255 * np.clip((56 - np.hypot(x, z)) / 5, 0, 1)))
light.paste(detail, (416, 944), mask)
light.save(out / 'ground_light.png')
