# pack.py <raw folder> <app data folder> : raw.json -> the light, the meshes, the pictures and the place's own file;
# life.json and things.bin -> what lives in the place. ONLY=life leaves the place as it is
#   pack.py <raw folder> <app data folder> <number> : a course, into Places/<number>.mesh, .things, .jpg and map.png
import json, os, subprocess, sys, zlib
from PIL import Image
raw, out, course = sys.argv[1], sys.argv[2], sys.argv[3] if len(sys.argv) > 3 else None
here = os.path.dirname(os.path.abspath(__file__)); repo = os.path.join(here, '..', '..')
os.makedirs(out, exist_ok=True)
d = json.load(open(raw + '/raw.json')); way = d['way'] if course or d.get('bounds') else []   # a joined roaming place: the seam is its way
if course: cx = cy = cz = 0                              # a course keeps the numbers of the web game, as its rules do
else: g = d['ground']; cx, cz = d['centre']; n = g['n']; cy = d.get('cy', g['h'][n // 2 * n + n // 2])
with open(raw + '/raw.parts', 'w') as f:
    f.write(f"{cx} {cy} {cz}\n{' '.join(map(str, d['sun']))}\n{len(way)}\n")
    f.writelines(' '.join(map(str, p if len(p) > 2 else [*p, cy])) + '\n' for p in way); f.writelines(f'{k} {a} {c}\n' for k, a, c in d['parts'])

def squeeze(b): z = zlib.compressobj(9, wbits=-15); return z.compress(b) + z.flush() # as NSData.decompressed(using: .zlib) reads it
def things():                                           # the format of Nahlaot.mesh (bake.cpp), with nothing worked out ahead: all of the sky, no light from walls
    import numpy as np
    L = json.load(open(raw + '/life.json')); soup = np.fromfile(raw + '/things.bin', '<f4').reshape(-1, 14)
    point = np.dtype([('p', '<f4', 3), ('n', 'i1', 4), ('t', 'i1', 4), ('b', 'i1', 4), ('uv', '<f4', 2), ('c', 'u1', 4), ('e', '<f4', 2)])
    heads, points, index, v0, i0 = [], [], [], 0, 0
    for name, first, count in L['parts']:
        q = soup[first // 56:first // 56 + count]; o = np.zeros(count, point)
        o['p'] = q[:, 0:3]; o['n'][:, :3] = np.round(q[:, 3:6] * 127); o['n'][:, 3] = 127; o['uv'] = q[:, 6:8]; o['e'][:, 1] = q[:, 12]
        across = np.cross(np.where(np.abs(q[:, 4:5]) > .9, [[1., 0, 0]], [[0, 1., 0]]), q[:, 3:6]); across = across / np.maximum(np.linalg.norm(across, axis=1, keepdims=True), 1e-6); o['t'][:, :3] = np.round(across * 127); o['b'][:, :3] = np.round(np.cross(q[:, 3:6], across) * 127)
        o['c'][:, :3] = np.round(np.sqrt(np.clip(q[:, 8:11], 0, 1)) * 255); o['c'][:, 3] = 255
        one, ix = np.unique(o.view('V44').ravel(), return_inverse=True); one = one.view(point)
        heads.append(name.encode().ljust(24, b'\0') + np.array([v0, len(one), i0, count], '<u4').tobytes() + np.array([one['p'].min(0), one['p'].max(0)], '<f4').tobytes())
        points.append(one.tobytes()); index.append(ix.ravel().astype('<u4').tobytes()); v0 += len(one); i0 += count
    whole = b'CAT1' + np.uint32(len(heads)).tobytes() + b''.join(heads + points + index)
    if course: open(f'{out}/Places/{course}.things', 'wb').write(squeeze(whole)); return
    open(out + '/Things.mesh', 'wb').write(whole)
    # in the web game the things are as small as the cat was made; here they have their own size, and stand so far from the wall that a pot can fall behind them
    def spot(o): away = {'rug': .1, 'pot': .3, 'nap': .32}[o['kind']]; return {'kind': o['kind'], 'at': V([o['at'][0] + np.sin(o['yaw']) * away, o['at'][1], o['at'][2] + np.cos(o['yaw']) * away]), 'yaw': round(o['yaw'], 4), 'size': {'rug': .42, 'pot': .55, 'nap': .35}[o['kind']]}
    V = lambda p: [round(float(p[0]) - cx, 3), round(float(p[1]) - cy, 3), round(float(p[2]) - cz, 3)]
    json.dump({'start': V(L['start']), 'poms': [V(p) for p in L['poms']], 'kittens': [V(p) for p in L['kittens']], 'golden': V(L['golden']), 'people': [p['size'] for p in L['people']],
               'spots': [spot(o) for o in L['spots']]}, open(out + '/Life.json', 'w'), separators=(',', ':'))
    print('things', len(heads), v0, 'points')
if course: os.makedirs(out + '/Places', exist_ok=True)
things()
if d.get('herds') or d.get('ponds'): json.dump({'herds': d['herds'], 'ponds': d['ponds']}, open(f'{out}/Courses/{course}life.json', 'w'), separators=(',', ':'))
if os.environ.get('ONLY') == 'life': sys.exit()
exe = raw + '/bake'
subprocess.check_call(['g++', '-O3', '-march=native', '-std=c++17', '-pthread', here + '/bake.cpp', '-o', exe])
if d.get('lamps'): open(raw + '/lamps.txt', 'w').write('\n'.join(' '.join(map(str, q)) for q in d['lamps'])); os.environ['LAMPS'] = raw + '/lamps.txt' # an evening: no sun, but these
if d.get('lanterns'): open(raw + '/lanterns.txt', 'w').write('\n'.join(' '.join(map(str, q)) for q in d['lanterns'])); os.environ['LANTERNS'] = raw + '/lanterns.txt' # a place with a day and a night: their light is kept beside that of the day
if d.get('bounds'): # a place the cat roams in, joined to another: its way is the seam, and its light
    os.environ['ROAM'] = '1'; os.environ['REACH'] = '95'   # is worked out that far from the way, as in Nahlaot alone
    open(raw + '/streets.txt', 'w').write('\n'.join(f'{x - cx} {z - cz}' for x, z, *_ in d['streets'])); os.environ['STREETS'] = raw + '/streets.txt'
    os.environ['FRAME'] = f"{g['x'] - cx} {g['z'] - cz} {g['n'] - 1} {g['m'] - 1}" # and the light on its ground is one picture of the whole rectangle
subprocess.check_call([exe, raw + '/raw.bin', raw + '/raw.parts', raw, 'Course' if course else 'Nahlaot'])
if not course:                                          # its shapes packed, like those of a course; its light on the ground as it is
    os.replace(raw + '/ground_light.ppm', out + '/ground_light.ppm'); packed = squeeze(open(raw + '/Nahlaot.mesh', 'rb').read()); open(out + '/Places/roaming.mesh', 'wb').write(packed); print(f'packed {len(packed) / 1e6:.1f} MB')
if course:                                              # the pictures of its cloths and signs go on one sheet, four by eight
    import base64, io
    packed = squeeze(open(raw + '/Course.mesh', 'rb').read()); open(f'{out}/Places/{course}.mesh', 'wb').write(packed); print(f'packed {len(packed) / 1e6:.1f} MB')
    sheet = Image.new('RGB', (2048, 2048), (128, 120, 110))
    for i, p in enumerate(d['sheet']): sheet.paste(Image.open(io.BytesIO(base64.b64decode(p.split(',')[1]))).convert('RGB').resize((512, 256), Image.LANCZOS), (i % 4 * 512, i // 4 * 256))
    sheet.save(f'{out}/Places/{course}.jpg', quality=88)
    if course != '1': Image.open(f"{repo}/g/gr{d['map']}.webp").convert('RGB').save(f'{out}/Places/{course}map.png', optimize=True) # the painted map of its ground. Nahlaot shares that of the free roaming
    sys.exit()
R = lambda v: round(v, 3)
P = lambda p: [[R(x - cx), R(z - cz)] for x, z in p]
house = lambda h: {'p': P(h['p']), 'top': R(h['y'] - cy), 'rim': R(h['para']), 'tris': [[[R(a[0] - cx), R(a[1] - cy), R(a[2] - cz)] for a in t] for t in h['tris']]}
gx, gz, gw = d['guide']
place = {'ground': {'x': g['x'] - cx, 'z': g['z'] - cz, 'n': n, 'h': [R(h - cy) for h in g['h']]}, 'houses': [house(h) for h in d['houses'] + d['boxes']], 'solids': [[R(x - cx), R(y - cy), R(z - cz), r, *h] for x, y, z, r, *h in d['solids']], 'doors': [[R(x - cx), R(z - cz), round(a, 3)] for x, z, a in d.get('doors', [])], 'streets': [[R(x - cx), R(z - cz)] for x, z, _ in d['streets']]}
if d.get('lanterns'): place['lamps'] = [[R(x - cx), R(y - cy), R(z - cz), k] for x, y, z, k in d['lanterns']]
if d.get('slabs'): place['slabs'] = [[R(x - cx), R(z - cz), round(a, 4), round(b, 4), R(l), R(w), R(y0 - cy), R(y1 - cy)] for x, z, a, b, l, w, y0, y1 in d['slabs']]  # garden beds and planters
if g.get('m'): place['ground']['m'] = g['m']              # a rectangle of ground, when the place is two places joined
if g.get('step'): place['ground']['step'] = g['step']
if d.get('bounds'): place['bounds'] = [R(d['bounds'][0] - cx), R(d['bounds'][1] - cx), R(d['bounds'][2] - cz), R(d['bounds'][3] - cz)]  # west, east, north, south
json.dump(place, open(out + '/Nahlaot.json', 'w'), separators=(',', ':'))
if d.get('sheet'):                                       # the market's cloths and signs, on the roaming's own sheet
    import base64, io
    sheet = Image.new('RGB', (2048, 2048), (128, 120, 110))
    for i, p in enumerate(d['sheet']): sheet.paste(Image.open(io.BytesIO(base64.b64decode(p.split(',')[1]))).convert('RGB').resize((512, 256), Image.LANCZOS), (i % 4 * 512, i // 4 * 256))
    os.makedirs(out + '/Places', exist_ok=True); sheet.save(out + '/Places/roaming.jpg', quality=88)
print('the painted map of the ground starts at', gx - cx, gz - cz, 'and is', gw, 'wide')
pic = lambda src, name, **k: Image.open(src).convert(k.pop('mode', 'RGB')).save(f'{out}/{name}', **k)
pic(out + '/ground_light.ppm', 'ground_light.png'); os.remove(out + '/ground_light.ppm')
for name in ['block', 'rtile', 'roof', 'asph', 'pave', 'dirt', 'plaster', 'ashlar', 'wood', 'props']: pic(f'{repo}/a/{name}.webp', name + '.jpg', quality=90)
for name in ['block_n', 'rtile_n', 'pave_n', 'dirt_n', 'plaster_n', 'wood_n', 'roof_n']: pic(f'{repo}/a/{name}.webp', name + '.png')
pic(f'{repo}/ui/feathers.webp', 'feathers.png', mode='RGBA', optimize=True)
pic(f'{repo}/g/gr1.webp', 'ground_map.png')
