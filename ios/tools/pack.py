# pack.py <raw folder> <app data folder> : raw.json -> the light, the meshes, the pictures and the place's own file
import json, os, subprocess, sys
from PIL import Image
raw, out = sys.argv[1], sys.argv[2]
here = os.path.dirname(os.path.abspath(__file__)); repo = os.path.join(here, '..', '..')
os.makedirs(out, exist_ok=True)
d = json.load(open(raw + '/raw.json')); g = d['ground']; cx, cz = d['centre']
n = g['n']; cy = g['h'][n // 2 * n + n // 2]
with open(raw + '/raw.parts', 'w') as f:
    f.write(f"{cx} {cy} {cz}\n{' '.join(map(str, d['sun']))}\n"); f.writelines(f'{k} {a} {c}\n' for k, a, c in d['parts'])
exe = raw + '/bake'
subprocess.check_call(['g++', '-O3', '-march=native', '-std=c++17', '-pthread', here + '/bake.cpp', '-o', exe])
subprocess.check_call([exe, raw + '/raw.bin', raw + '/raw.parts', out])
R = lambda v: round(v, 3)
P = lambda p: [[R(x - cx), R(z - cz)] for x, z in p]
house = lambda h: {'p': P(h['p']), 'top': R(h['y'] - cy), 'rim': R(h['para']), 'tris': [[[R(a[0] - cx), R(a[1] - cy), R(a[2] - cz)] for a in t] for t in h['tris']]}
gx, gz, gw = d['guide']
json.dump({'ground': {'x': g['x'] - cx, 'z': g['z'] - cz, 'n': n, 'h': [R(h - cy) for h in g['h']]}, 'houses': [house(h) for h in d['houses'] + d['boxes']], 'solids': [[R(x - cx), R(y - cy), R(z - cz), r] for x, y, z, r in d['solids']], 'streets': [[R(x - cx), R(z - cz)] for x, z, _ in d['streets']]}, open(out + '/Nahlaot.json', 'w'), separators=(',', ':'))
print('the painted map of the ground starts at', gx - cx, gz - cz, 'and is', gw, 'wide')
pic = lambda src, name, **k: Image.open(src).convert(k.pop('mode', 'RGB')).save(f'{out}/{name}', **k)
pic(out + '/ground_light.ppm', 'ground_light.png'); os.remove(out + '/ground_light.ppm')
for name in ['block', 'rtile', 'roof', 'asph', 'pave', 'dirt', 'plaster', 'ashlar', 'wood', 'props']: pic(f'{repo}/a/{name}.webp', name + '.jpg', quality=90)
for name in ['block_n', 'rtile_n', 'pave_n', 'dirt_n', 'plaster_n', 'wood_n', 'roof_n']: pic(f'{repo}/a/{name}.webp', name + '.png')
pic(f'{repo}/a/leaves.webp', 'leaves.png', mode='RGBA')
pic(f'{repo}/g/gr1.webp', 'ground_map.png')
