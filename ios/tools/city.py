# city.py <work folder> <app data folder> : the whole city as a small model, for the map screen: Places/city.mesh, Places/city.jpg and City.json.
# The true hills, houses, streets and trees between the entrance to the city, the Old City, Ein Karem and the zoo (g/ of the web game).
# One unit is a hundred metres, heights half as much again. Its light never changes, so all of it is worked out here (city.cpp).
import base64, json, math, os, random, struct, subprocess, sys, zlib
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
work, out = sys.argv[1:3]
here = os.path.dirname(os.path.abspath(__file__)); G = os.path.join(here, '..', '..', 'g')
os.makedirs(work, exist_ok=True)
X0, X1, Z0, Z1, K, UP, BASE, CELL = -5800, 3700, -1800, 5250, .01, 1.5, 775, 30   # metres; the land is a net of 30 metres
PLACES, WIDE = range(11), 3200
city = json.load(open(f'{G}/all.json')); ints = lambda name: np.frombuffer(base64.b64decode(open(f'{G}/{name}').read()), '<i2').astype(np.float64)
place = [json.load(open(f'{G}/c{n}.json')) for n in PLACES]
rnd = random.Random(7)

# ---- heights
def net(h, box, x, z):
    cx, cz, half, n = box; u = np.clip((x - cx + half) / (2 * half) * (n - 1), 0, n - 1.001); v = np.clip((z - cz + half) / (2 * half) * (n - 1), 0, n - 1.001)
    i, j = u.astype(int), v.astype(int); a, b = u - i, v - j; at = lambda j, i: h[j * n + i]
    return ((at(j, i) * (1 - a) + at(j, i + 1) * a) * (1 - b) + (at(j + 1, i) * (1 - a) + at(j + 1, i + 1) * a) * b + 7000) / 10
dem = ints('dem.txt'); fine = city['near'][3] ** 2
layers = [(dem[:fine], city['near'], 300)] + [(np.array(p['hills']['h'], float), p['hills']['grid'], 120) for p in place if p.get('hills')]
def height(x, z):
    x, z = np.asarray(x, float), np.asarray(z, float); y = net(dem[fine:], city['far'], x, z)
    for h, g, soft in layers: k = np.clip((g[2] - np.maximum(abs(x - g[0]), abs(z - g[1]))) / soft, 0, 1); y = y + (net(h, g, x, z) - y) * k
    return y
nx, nz = (X1 - X0) // CELL + 1, (Z1 - Z0) // CELL + 1
land = height(*np.meshgrid(X0 + np.arange(nx) * CELL, Z0 + np.arange(nz) * CELL))
def ground(x, z):                                       # as the net has it, so that nothing floats
    u, v = min(max((x - X0) / CELL, 0), nx - 1.001), min(max((z - Z0) / CELL, 0), nz - 1.001); i, j = int(u), int(v); a, b = u - i, v - j; q = land
    return q[j, i] + (q[j, i + 1] - q[j, i]) * a + (q[j + 1, i + 1] - q[j, i + 1]) * b if a > b else q[j, i] + (q[j + 1, i + 1] - q[j + 1, i]) * a + (q[j + 1, i] - q[j, i]) * b

# ---- shapes: triangles of points (place, normal, colour, where its light is measured), in metres
soup = []
lin = lambda c: [(((c >> s & 255) / 255 + .055) / 1.055) ** 2.4 for s in (16, 8, 0)]
STONE = [lin(c) for c in (0xf3e4c6, 0xeedab6, 0xf6e9d0, 0xe9d3ac, 0xf0dfc2, 0xe4cfae)]; ROOF = [lin(c) for c in (0xe8dfcf, 0xdcd3c4, 0xefe7d8, 0xd2cabd)]; TILE = [lin(c) for c in (0xb8745a, 0xad6a52, 0xc07f64, 0xa56350)]
def face(pts, n, c, seen=None):
    for i in range(1, len(pts) - 1):
        for k in (0, i, i + 1): p = pts[k]; q = (seen or pts)[k]; soup.append((*p, *n, *c, q[0] + n[0], q[1] + n[1] + .4, q[2] + n[2]))
def slant(pts, c): a, b, d = (np.array(p) for p in pts[:3]); n = np.cross(b - a, d - a); n = n / (np.linalg.norm(n) or 1); face(pts, n if n[1] > 0 else -n, c)
area = lambda p: sum(p[i - 1][0] * p[i][1] - p[i][0] * p[i - 1][1] for i in range(len(p))) / 2
def ears(p):                                            # cuts a flat outline into triangles
    p = p[:] if area(p) > 0 else p[::-1]; done = []; tries = 0
    side = lambda a, b, c: (b[0] - a[0]) * (c[1] - a[1]) - (b[1] - a[1]) * (c[0] - a[0])
    while len(p) > 3 and tries < len(p):
        a, b, c = p[-1], p[0], p[1]
        if side(a, b, c) > 1e-6 and not any(q not in (a, b, c) and side(a, b, q) >= 0 and side(b, c, q) >= 0 and side(c, a, q) >= 0 for q in p): done.append((a, b, c)); p.pop(0); tries = 0
        else: p.append(p.pop(0)); tries += 1
    return done + [tuple(p)] if len(p) == 3 else done
def walls(p, low, top, c):
    p = p if area(p) > 0 else p[::-1]
    for i in range(len(p)):
        a, b = p[i - 1], p[i]; l = math.hypot(b[0] - a[0], b[1] - a[1])
        if l < .3: continue
        n = ((b[1] - a[1]) / l, 0, -(b[0] - a[0]) / l); g = [ground(*a), ground(*b)]; y = [min(low, g[0]) - 1, min(low, g[1]) - 1]
        face([(a[0], y[0], a[1]), (b[0], y[1], b[1]), (b[0], top, b[1]), (a[0], top, a[1])], n, c, [(a[0], g[0] + 2, a[1]), (b[0], g[1] + 2, b[1]), (b[0], top - .5, b[1]), (a[0], top - .5, a[1])])
def flat(p, top, c):
    for t in ears(p): face([(x, top, z) for x, z in t], (0, 1, 0), c)
def box(x, z, w, l, h, yaw, c, roof, low=None):
    s, k = math.sin(yaw), math.cos(yaw); p = [(x + a * w / 2 * k + b * l / 2 * s, z - a * w / 2 * s + b * l / 2 * k) for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
    g = ground(x, z); walls(p, g, g + h, c); flat(p, g + h, roof); return p, g + h
def turned(x, z, y, rings, c, n=14):                    # a round body: (radius, height) from below
    for (r0, h0), (r1, h1) in zip(rings, rings[1:]):
        for i in range(n):
            a, b = (2 * math.pi * k / n for k in (i, i + 1)); P = lambda t, r, h: (x + math.cos(t) * r, y + h, z + math.sin(t) * r); m = (a + b) / 2; l = math.hypot(h1 - h0, r0 - r1) or 1; q = (h1 - h0) / l
            face([P(a, r0, h0), P(b, r0, h0), P(b, r1, h1), P(a, r1, h1)], (math.cos(m) * q, (r0 - r1) / l, math.sin(m) * q), c)
dome = lambda x, z, y, r, c, n=12, high=1: turned(x, z, y, [(r * math.cos(a), r * high * math.sin(a)) for a in (math.pi / 2 * i / 4 for i in range(5))], c, n)
def ring(a): o = []; x = z = 0; [o.append((x := x + a[i], z := z + a[i + 1])) for i in range(0, len(a), 2)]; return [(x / 10, z / 10) for x, z in o]
def tidy(p):                                            # corners closer than two metres say nothing here
    o = []
    for q in p:
        if not o or math.hypot(q[0] - o[-1][0], q[1] - o[-1][1]) > 2.2: o.append(q)
    return o if len(o) > 2 else p

# houses with their true outlines around the places, plain blocks between them
taken, spots, fill = set(), {}, np.zeros((nz, nx))
def cover(x, z, a): i, j = int((x - X0) / CELL), int((z - Z0) / CELL); fill[min(max(j, 0), nz - 1), min(max(i, 0), nx - 1)] += a / CELL ** 2
inside = lambda x, z: X0 + 40 < x < X1 - 40 and Z0 + 40 < z < Z1 - 40
for d in place:
    for kind, h, seed, r, *hips in d['b']:
        p = ring(r); x, z = (sum(q[k] for q in p) / len(p) for k in (0, 1)); key = (round(x / 3), round(z / 3))
        if key in taken or not inside(x, z): continue
        taken.add(key); p = tidy(p); spots.setdefault((x // 40, z // 40), []).append((x, z, max(math.hypot(q[0] - x, q[1] - z) for q in p))); cover(x, z, abs(area(p)))
        g = [ground(*q) for q in p]; top = max(sum(g) / len(g), min(g) + .5) + h / 10; c = STONE[seed % 6]; c = [v * (.84 + .16 * rnd.random()) for v in c]; walls(p, min(g), top, c)
        if kind == 1 and hips:
            t = TILE[seed % 4]
            for z0, z1, o, *holes in hips:
                o = ring(o)
                if holes and len(holes) == 1 and len(ring(holes[0])) > 2:   # a step of the roof: its outer ring lies lower than its inner one
                    q = ring(holes[0]); m = lambda a: min(q, key=lambda b: math.hypot(a[0] - b[0], a[1] - b[1]))
                    for i in range(len(o)):
                        a, b = o[i - 1], o[i]; e, f = m(a), m(b); s = [(a[0], top + z0 / 10, a[1]), (b[0], top + z0 / 10, b[1]), (f[0], top + z1 / 10, f[1])]
                        if math.hypot(a[0] - b[0], a[1] - b[1]) > .2: slant(s, t)
                        if e != f: slant([s[0], s[2], (e[0], top + z1 / 10, e[1])], t)
                else:
                    x, z = (sum(q[k] for q in o) / len(o) for k in (0, 1))
                    for i in range(len(o)): slant([(o[i - 1][0], top + z0 / 10, o[i - 1][1]), (o[i][0], top + z0 / 10, o[i][1]), (x, top + z1 / 10, z)], t)
        else:
            flat(p, top, ROOF[seed % 4])
            if kind == 2: dome(x, z, top, min(4.2, max(1.8, math.sqrt(abs(area(p))) * .24)), lin(0xe6dcc6), 8)
near = lambda x, z, r: any(math.hypot(x - a, z - b) < c + r for i in (-1, 0, 1) for j in (-1, 0, 1) for a, b, c in spots.get((x // 40 + i, z // 40 + j), []))
whole = len(soup) // 3
for x, z, l, w, h, yaw in ints('far.txt').reshape(-1, 6):
    if not inside(x, z) or near(x, z, 2): continue
    n = int(abs(x * 7 + z * 3)); red = h < 13 and int(x * 13 + z * 7) % 3 == 0; w, l = max(9, w * .92), max(9, l * .92); yaw /= -100; cover(x, z, w * l)
    p, top = box(x, z, l, w, h, -yaw, [v * (.86 + .14 * rnd.random()) for v in STONE[n % 6]], ROOF[n % 4])
    if red: [slant([(*[p[i - 1][0]], top, p[i - 1][1]), (p[i][0], top, p[i][1]), (x, top + min(w, l) * .32, z)], TILE[n % 4]) for i in range(4)]
print('houses', len(taken), whole, 'triangles, blocks', len(soup) // 3 - whole)
for w in city['walls']:
    p = ring(w); p = [q for i, q in enumerate(p) if i == 0 or math.hypot(q[0] - p[i - 1][0], q[1] - p[i - 1][1]) > 1]
    for a, b in zip(p, p[1:]):
        if inside(*a): box((a[0] + b[0]) / 2, (a[1] + b[1]) / 2, 5, math.hypot(a[0] - b[0], a[1] - b[1]) + 3, 13, math.atan2(b[0] - a[0], b[1] - a[1]), lin(0xe3cb9b), lin(0xd8c090))
A = city['at']; at = lambda q: (*q, ground(*q)); stone, lead, gold = lin(0xeadbb9), lin(0x5f676b), [1.5, .82, .16]
turned(*at(A['rock']), [(30, -3), (30, 13), (26, 13), (13, 14), (12, 14), (12, 21)], lin(0x2f6f9a), 8); dome(*A['rock'], ground(*A['rock']) + 21, 12.5, gold, 18, 1.15)
turned(*at(A['hurva']), [(13, 0), (13, 20)], stone); dome(*A['hurva'], ground(*A['hurva']) + 20, 11, lin(0xf2efe8), 16, 1.1)
turned(*at(A['dormition']), [(15, 0), (15, 22), (15, 22), (1, 42)], lead); turned(*at(A['sepulchre']), [(14, 0), (14, 18)], stone); dome(*A['sepulchre'], ground(*A['sepulchre']) + 18, 13, lin(0x7f878a), 16)
dome(*A['aqsa'], ground(*A['aqsa']) + 12, 8, lin(0x6d7678), 14, 1.2)
for name, r, h in (('ymca', 5, 46), ('augusta', 5, 50), ('ascension', 4, 52), ('minaret', 3, 38)): turned(*at(A[name]), [(r, 0), (r, h), (r * 1.3, h), (0, h + r * 2)], stone, 8)
if city.get('bridge'):                                  # the bridge of strings: a bent white mast, and its strings to the track
    t = [q for q in ring(city['bridge'][0])]; m = t[len(t) // 2]; g = ground(*m); white = lin(0xf4f4f2)
    turned(m[0], m[1], g, [(3.4, 0), (3, 60), (1.2, 112)], white, 8)
    for q in t[::max(1, len(t) // 14)]: d = np.array([q[0] - m[0], ground(*q) + 6 - g - 104, q[1] - m[1]]); s = np.cross(d, (0, 1, 0)); s = s / (np.linalg.norm(s) or 1) * .7; o = np.array([m[0], g + 104, m[1]]); face([tuple(o - s), tuple(o + s), tuple(o + d + s), tuple(o + d - s)], (0, 1, 0), white)

# trees: the true ones around the places, and olives over the open hills
def tree(x, z, r, c):                                   # seven points, each with a light of its own
    y = ground(x, z); P = lambda n, w, h, k=1: ((x + n[0] * w, y + h, z + n[2] * w), n, [v * k for v in c]); R = [P((math.cos(a) * .9, .43, math.sin(a) * .9), r * 1.1, r * .9) for a in (i * 1.2566 + x for i in range(5))]; up, low = P((0, 1, 0), 0, r * 2.1), P((0, -.2, 0), 0, 0, .35)
    for i in range(5):
        for p, n, k in (R[i - 1], R[i], up, low, R[i], R[i - 1]): soup.append((*p, *n, *k, p[0] + n[0] * 1.5, p[1] + max(1, n[1] * 2), p[2] + n[2] * 1.5))
GREEN = [lin(c) for c in (0x5d6f3a, 0x6b7a45, 0x7c8a58, 0x4c6135, 0x586b3f)]; planted = 0; seen = set()
for d in place:
    t = d['trees']
    for i in range(0, len(t), 2):
        x, z = t[i] / 10, t[i + 1] / 10; key = (x // 6, z // 6)
        if key not in seen and inside(x, z): seen.add(key); tree(x, z, 2.6 + 1.7 * rnd.random(), rnd.choice(GREEN)); planted += 1
def blur(a, n=2):
    for _ in range(n): a = (np.pad(a, 1, 'edge')[:-2, 1:-1] + 2 * a + np.pad(a, 1, 'edge')[2:, 1:-1]) / 4; a = (np.pad(a, 1, 'edge')[1:-1, :-2] + 2 * a + np.pad(a, 1, 'edge')[1:-1, 2:]) / 4
    return a
town = np.clip(blur(fill, 5) * 5.5, 0, 1)               # 1 where houses stand close, 0 on the open hills
wood = blur(np.random.default_rng(3).random((nz, nx)), 12); wood = (wood - wood.mean()) / wood.std()
for _ in range(26000):
    x, z = rnd.uniform(X0 + 50, X1 - 50), rnd.uniform(Z0 + 50, Z1 - 50); i, j = int((x - X0) / CELL), int((z - Z0) / CELL)
    if town[j, i] < .3 and wood[j, i] > .1 + rnd.random() and not near(x, z, 6): tree(x, z, 3 + 2.4 * rnd.random(), rnd.choice(GREEN)); planted += 1
print('trees', planted, '| all', len(soup) // 3, 'triangles')

# ---- the land as a picture: painted streets around the places, stone and soil between the houses, green hills
H = round(WIDE * (Z1 - Z0) / (X1 - X0)); px = X0 + (np.arange(WIDE) + .5) * (X1 - X0) / WIDE; pz = Z0 + (np.arange(H) + .5) * (Z1 - Z0) / H
big = lambda a: np.asarray(Image.fromarray(a.astype(np.float32)).resize((WIDE, H), Image.BICUBIC)); g = np.random.default_rng(5)
speck = lambda n: np.asarray(Image.fromarray(g.random((H // n + 1, WIDE // n + 1)).astype(np.float32)).resize((WIDE, H), Image.BICUBIC))
rough = speck(3) * .4 + speck(9) * .35 + speck(40) * .25; T, W = big(town)[..., None], big(wood)[..., None]; mix = lambda a, b, k: a + (b - a) * np.clip(k, 0, 1)
L = lambda c: np.array(lin(c), np.float32)
hill = mix(mix(L(0xb9a77e), L(0x8f9560), rough[..., None] * 2.2 - .5), L(0x66753f), W * .5 + .2) * (.82 + .36 * rough[..., None])
soil = mix(L(0xb8ac98), L(0x9d9384), rough[..., None] * 1.6 - .3)
paint = mix(hill, soil, T * 1.5 - .2)
for n, d in enumerate(place):
    x, z, w = d['ground']; q = Image.open(f'{G}/gr{n}.webp').convert('RGB'); i = np.where((px > x) & (px < x + w))[0]; j = np.where((pz > z) & (pz < z + w))[0]
    if not len(i) or not len(j): continue
    k = np.asarray(q.resize((round(w / (X1 - X0) * WIDE), round(w / (Z1 - Z0) * H)), Image.LANCZOS), np.float32) / 255; a, b = min(len(j), k.shape[0]), min(len(i), k.shape[1]); i, j, k = i[:b], j[:a], k[:a, :b]
    k = k / np.maximum(k.sum(2, keepdims=True), .05); s = np.ix_(j, i); r = rough[s][..., None]
    own = L(0x77726e) * k[..., :1] * (.9 + .2 * r) + mix(hill[s], soil[s], T[s] * .6) * k[..., 1:2] + L(0xd9c5a2) * k[..., 2:3] * (.86 + .28 * r)
    edge = np.minimum(np.minimum.outer(pz[j] - z, px[i] - x), np.minimum.outer(z + w - pz[j], x + w - px[i]))[..., None]; paint[s] = mix(paint[s], own, edge / 70)
    for lake in d.get('water', []):
        m = Image.new('L', (WIDE, H)); ImageDraw.Draw(m).polygon([((a - X0) / (X1 - X0) * WIDE, (b - Z0) / (Z1 - Z0) * H) for a, b in ring(lake)], fill=255); m = m.filter(ImageFilter.GaussianBlur(1.2)); paint = mix(paint, L(0x3f6a72), np.asarray(m, np.float32)[..., None] / 255).astype(np.float32)

# ---- where the pins stand, and what the map says of each place
PINS = {0: (-60, -130), 1: (190, 340), 2: (1470, 1240), 3: (-1585, 2740), 4: (600, 262), 5: (1121, 1441), 6: (-4960, 2200), 7: (1812, 810), 8: (3030, -860), 9: (-470, 560), 10: (-3790, 4390), 11: (-360, 30)} # `at` in LEVELS of world.js
spot = lambda x, z: [round(x * K, 3), round(float((ground(x, z) - BASE) * K * UP), 3), round(z * K, 3)]
WORDS = {  # the keys of the texts: their Hebrew is in Localizable.xcstrings
    0: ["Mahane Yehuda", "Jump along the roof of the light rail", "A crate of oranges"],
    1: ["Nahlaot", "Slide down red roof tiles", "A key to a house in Nahlaot"],
    2: ["Ramparts Walk", "Run on the walls of the Old City", "A Jerusalem bagel"],
    3: ["Gazelle Valley", "Hop over the stones of the lake, beside the gazelles", "A mountain gazelle"],
    4: ["Jaffa Street", "Jump from tram to tram", "The light rail"],
    5: ["Yemin Moshe", "Over the red roofs, below the windmill", "The windmill"],
    6: ["Ein Karem", "From the golden domes to Mary’s Spring", "A jug of water from the spring"],
    7: ["Old City", "Over the roofs, from the Jewish Quarter to the Via Dolorosa", "A finjan of coffee"],
    8: ["Mount Scopus", "From the botanical garden to the view of the Old City", "A book from the library"],
    9: ["Sacher Park", "Slides, lawns and happy dogs", "A barbecue in Sacher Park"],
    10: ["Biblical Zoo", "Past the elephants and the giraffes, to Noah’s Ark", "Noah’s Ark"],
    11: ["Evening in Mahane Yehuda", "The market after the rain, among the lamps", "A lamp from the market"],
}
def pin(n): c = json.load(open(f'{out}/Courses/{n}.json')); return {'number': n, 'name': WORDS[n][0], 'hint': WORDS[n][1], 'find': WORDS[n][2], 'hard': c.get('hard') or 0, 'at': spot(*PINS[n])}
# the paw stands on the street where a visit begins, 31.7827 N 35.2137 E (OpenStreetMap)
json.dump({'courses': [pin(n) for n in PINS], 'roaming': spot(96, 238)}, open(out + '/City.json', 'w'), ensure_ascii=False, separators=(',', ':'))

np.asarray(soup, '<f4').tofile(work + '/soup.bin'); land.astype('<f4').tofile(work + '/land.bin'); paint.astype('<f4').tofile(work + '/paint.bin')
exe = work + '/city'
subprocess.check_call(['g++', '-O3', '-march=native', '-std=c++17', '-pthread', here + '/city.cpp', '-o', exe])
subprocess.check_call([exe, work, *map(str, (X0, Z0, CELL, nx, nz, WIDE, H, K, UP, BASE))])
z = zlib.compressobj(9, wbits=-15); packed = z.compress(open(work + '/city.mesh', 'rb').read()) + z.flush(); open(f'{out}/Places/city.mesh', 'wb').write(packed)
Image.open(work + '/city.ppm').save(f'{out}/Places/city.jpg', quality=86)
print(f'packed {len(packed) / 1e6:.1f} MB, picture {os.path.getsize(out + "/Places/city.jpg") / 1e6:.1f} MB')
subprocess.check_call([sys.executable, here + '/ways.py', work, out])  # the lines between the places
