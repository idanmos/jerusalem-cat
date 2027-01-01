"""Dresses the walls of the free roaming the way the lanes of Nahlaot are dressed, as real shapes.

    python3 tools/dress.py <in.mesh> <app data folder> <out.mesh>   (a packed place, before solids.py --mesh)
    python3 tools/dress.py --signs <app data folder>                (draws Places/roaming.jpg, on a Mac)

Doors and windows are found from what is drawn, never by number, so any version of the place will do, and the same place
gives the same bytes: every thing has dice of its own, thrown by where it stands. Nothing stands out more than 5 cm below
two metres except the sills, which were there and carry a cat. PLAIN=1 changes nothing: what comes out is what went in.
"""
import json, math, os, struct, sys, zlib
import numpy as np
from scipy.spatial import cKDTree

REACH, IN, BACK, PROUD, LIMIT = 47, .24, .05, .05, 120000     # how far the cat may go; how deep an opening is, and how far in its leaves shut, so that the sill still has room for a cat; how far things may stand out where it walks; new triangles
POINT = np.dtype([('p', '<f4', 3), ('n', 'i1', 4), ('t', 'i1', 4), ('b', 'i1', 4), ('uv', '<f4', 2), ('c', 'u1', 4), ('e', '<f4', 2)])   # as bake.cpp writes it

def read(path):
    raw = zlib.decompress(open(path, 'rb').read(), -15); n = struct.unpack_from('<I', raw, 4)[0]; at = 8 + 64 * n
    heads = [struct.unpack_from('<24s4I', raw, 8 + 64 * i) for i in range(n)]; end = at + 44 * sum(h[2] for h in heads)
    points, index = np.frombuffer(raw[at:end], POINT), np.frombuffer(raw[end:], '<u4')
    return {h[0].split(b'\0')[0].decode(): [points[h[1]:h[1] + h[2]], index[h[3]:h[3] + h[4]].reshape(-1, 3)] for h in heads}

def pack(mesh):
    heads, v0, i0 = [], 0, 0
    for name, (p, f) in mesh.items():
        heads.append(name.encode().ljust(24, b'\0') + np.array([v0, len(p), i0, f.size], '<u4').tobytes() + np.array([p['p'].min(0), p['p'].max(0)], '<f4').tobytes()); v0 += len(p); i0 += f.size
    z = zlib.compressobj(9, wbits=-15)
    return z.compress(b'CAT1' + np.uint32(len(heads)).tobytes() + b''.join(heads + [p.tobytes() for p, _ in mesh.values()] + [f.astype('<u4').tobytes() for _, f in mesh.values()])) + z.flush()

DRAW = r'''import AppKit
// 1024 x 1024 dots, drawn four times as large. Every line is fitted to its place, as a sign painter does
let k: CGFloat = 4, c = CGContext(data: nil, width: 4096, height: 4096, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
c.scaleBy(x: k, y: k); let white = CGColor(srgbRed: 0.93, green: 0.94, blue: 0.92, alpha: 1)
func fill(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ r: CGFloat, _ g: CGFloat, _ b: CGFloat) { c.setFillColor(CGColor(srgbRed: r, green: g, blue: b, alpha: 1)); c.fill(CGRect(x: x, y: 1024 - y - h, width: w, height: h)) }
/// `s` between x0 and x1, its letters `high` dots tall, standing on the line y (from the top)
func line(_ s: String, _ font: String, _ high: CGFloat, _ x0: CGFloat, _ x1: CGFloat, _ y: CGFloat, body: String = "") {
    let f = CTFontCreateWithName(font as CFString, 100, nil), l = CTLineCreateWithAttributedString(NSAttributedString(string: s, attributes: [.font: f, .foregroundColor: NSColor(cgColor: white)!, .writingDirection: [s.unicodeScalars.contains { $0.value > 0x58F && $0.value < 0x700 } ? 1 : 0]]))
    let whole = CTLineGetBoundsWithOptions(l, .useGlyphPathBounds), b = body.isEmpty ? whole : CTLineGetBoundsWithOptions(CTLineCreateWithAttributedString(NSAttributedString(string: body, attributes: [.font: f])), .useGlyphPathBounds)
    c.saveGState(); c.translateBy(x: x0, y: 1024 - y); c.scaleBy(x: (x1 - x0) / whole.width, y: high / b.height); c.textPosition = CGPoint(x: -whole.minX, y: -b.minY); CTLineDraw(l, c); c.restoreGState()
}
/// words in their own proportions, the middle of them all at x, standing on the line y
func row(_ x: CGFloat, _ y: CGFloat, _ words: (String, String, CGFloat)...) {
    let all = NSMutableAttributedString(); for (s, font, size) in words { all.append(NSAttributedString(string: s, attributes: [.font: CTFontCreateWithName(font as CFString, size, nil), .foregroundColor: NSColor(cgColor: white)!, .writingDirection: [words[0].0.unicodeScalars.contains { $0.value > 0x58F && $0.value < 0x700 } ? 1 : 0]])) }
    let l = CTLineCreateWithAttributedString(all), b = CTLineGetBoundsWithOptions(l, .useGlyphPathBounds); c.textPosition = CGPoint(x: x - b.midX, y: 1024 - y); CTLineDraw(l, c)
}
let he = "ArialHebrew-Bold", en = "DINAlternate-Bold", ar = "AlBayan-Bold"
// Einayim LaMishpat, as on the wall: commons P1060252
fill(0, 0, 512, 232, 0.10, 0.25, 0.42)
line("עֵינַיִם לַמִשְׁפַּט", he, 45, 48, 428, 68, body: "עינים"); line("רח'", he, 27, 436, 482, 68, body: "רח")
line("ע\"ש ספרו של הרב יצחק אריאלי (תרנ\"ו-תשל\"ד)", he, 14, 54, 484, 91, body: "ש")
line("شارع عنايم لمشپات", ar, 64, 10, 490, 166)
line("EINAYIM LA-MISHPAT", en, 37, 10, 428, 208); line("ST.", en, 25, 440, 484, 208)
// Sh. Y. Shirizli: commons P1060258
fill(512, 0, 512, 232, 0.07, 0.20, 0.30)
line("ש.י. שִׁירִיזְלִי", he, 40, 586, 920, 60, body: "ש"); line("רח'", he, 24, 940, 986, 60, body: "רח")
line("ע\"ש שלמה ישראל שיריזלי, עורך וסופר,", he, 14, 548, 968, 84, body: "ש"); line("(תרל\"ח-תרצ\"ח)", he, 14, 694, 870, 105, body: "ח")
line("شارع ش.ي. شيرزلي", ar, 62, 576, 972, 172)
line("SH.Y. SHIRIZLI", en, 36, 530, 880, 212); line("ST.", en, 24, 908, 968, 212)
// Rabbi Arye: commons P2080019
fill(0, 232, 512, 232, 0.11, 0.13, 0.30)
line("רַבִּי אַרְיֵה", he, 42, 26, 372, 290, body: "רי"); line("רחוב", he, 26, 396, 478, 290, body: "רח")
line("ע\"ש ר' אריה לוין, רבם של האסירים", he, 14, 34, 478, 316, body: "ש"); line("(תרמ\"ה-תשכ\"ט)", he, 14, 160, 344, 338, body: "ה")
line("شارع رابي اَريه", ar, 60, 56, 456, 404)
line("RABBI ARYE", en, 33, 34, 322, 446); line("STREET", en, 25, 352, 478, 446)
// HaNetziv: commons P1060302
fill(512, 232, 512, 232, 0.16, 0.14, 0.36)
line("רחוב הַנְּצִיב", he, 50, 552, 950, 336, body: "רח")
line("REHOV HANETZIV", en, 28, 538, 808, 406); line("رحوب هانصيب", ar, 32, 822, 964, 410)
// the numbers of the houses
for n in 1...32 { let x = CGFloat((n - 1) % 8 * 128), y = CGFloat(464 + (n - 1) / 8 * 88); fill(x, y, 128, 88, 0.07, 0.15, 0.40); let wide: CGFloat = n < 10 ? 32 : 68; line("\(n)", en, 54, x + 64 - (n == 1 ? 9 : wide / 2), x + 64 + (n == 1 ? 9 : wide / 2), y + 71, body: "8") }
// The city's new plate, since 2025: commons 151733, on a wall next door in Mahane Yehuda. The names are those of the old plates, the neighbourhood is spelled as on the map, and the city's own emblem is left out: a plain shield
let bold = "TimesNewRomanPS-BoldMT", thin = "TimesNewRomanPSMT", ink = "Charter-Bold", pen = "Charter-Roman"
fill(0, 816, 1024, 208, 0.135, 0.15, 0.37)
func new(_ x: CGFloat, _ hebrew: String, _ why: [String], _ arabic: String, _ latin: String, _ size: CGFloat) {
    row(x + 178, 864, ("רח' ", thin, 21), (hebrew, bold, 36)); for (i, s) in why.enumerated() { row(x + 178, 893 + CGFloat(i) * 15, (s, thin, 13.5)) }
    row(x + 178, 948, ("شارع ", "AlBayan", 21), (arabic, ar, 30)); row(x + 178, 986, (latin, ink, size), (" st.", pen, size))
    fill(x + 356, 829, 1.4, 176, 0.93, 0.94, 0.92); row(x + 405, 842, ("ירושלים", thin, 11)); c.setStrokeColor(white); c.setLineWidth(1.5)
    c.addLines(between: [(387, 847), (423, 847), (423, 873), (405, 885), (387, 873), (387, 847)].map { CGPoint(x: x + $0.0, y: 1024 - $0.1) }); c.closePath(); c.strokePath(); c.setLineWidth(0.8)
    for (i, y) in [853, 859, 865, 871].enumerated() { c.move(to: CGPoint(x: x + 388, y: 1024 - CGFloat(y))); c.addLine(to: CGPoint(x: x + 422, y: 1024 - CGFloat(y))); for k in [395, 407, 419] { let q = x + CGFloat(k - i % 2 * 6); c.move(to: CGPoint(x: q, y: 1024 - CGFloat(y))); c.addLine(to: CGPoint(x: q, y: 1030 - CGFloat(y))) } }; c.strokePath()
    row(x + 405, 919, ("נחלאות", thin, 14)); row(x + 405, 942, ("ناحلائوت", "AlBayan", 13)); row(x + 405, 964, ("Nahlaot", pen, 13))
}
new(0, "עֵינַיִם לַמִשְׁפַּט", ["ע\"ש ספרו של הרב יצחק אריאלי", "(תרנ\"ו-תשל\"ד)"], "عنايم لمشپات", "Einayim La-Mishpat", 27)
new(455, "רַבִּי אַרְיֵה", ["ע\"ש ר' אריה לוין, רבם של האסירים", "(תרמ\"ה-תשכ\"ט)"], "رابي اَريه", "Rabbi Arye", 30)
let out = CGImageDestinationCreateWithURL(URL(fileURLWithPath: CommandLine.arguments[1]) as CFURL, "public.png" as CFString, 1, nil)!; CGImageDestinationAddImage(out, c.makeImage()!, nil); CGImageDestinationFinalize(out)
'''
if sys.argv[1] == '--signs':                      # the texts are those of the real signs, read letter by letter from photographs; the drawing is our own
    import subprocess, tempfile
    from PIL import Image, ImageDraw, ImageFilter
    with tempfile.TemporaryDirectory() as box_:
        open(box_ + '/draw.swift', 'w').write(DRAW); subprocess.check_call(['swift', box_ + '/draw.swift', box_ + '/raw.png']); sheet = Image.open(box_ + '/raw.png').convert('RGB').resize((1024, 1024), Image.LANCZOS)
    r = np.random.default_rng(7); cloud = lambda n: np.asarray(Image.fromarray((r.random((n, n)) * 255).astype('u1')).resize((1024, 1024), Image.BICUBIC), float) / 255
    a = np.asarray(sheet, float) / 255; new = a[816:].copy(); a *= (.86 + .28 * cloud(24) * cloud(90) ** .5)[..., None]; a += (np.clip(cloud(60) - .78, 0, 1) * .5)[..., None] * [.8, .75, .62]; a[816:] = new   # faded, and worn in spots; the city's new plates are not
    wear, rust = Image.new('L', (1024, 1024)), Image.new('L', (1024, 1024)); dark, spot = ImageDraw.Draw(wear), ImageDraw.Draw(rust)
    for x, y, w, h in [(i * 512, j * 232, 512, 232) for i in (0, 1) for j in (0, 1)] + [(i * 128, 464 + j * 88, 128, 88) for i in range(8) for j in range(4)]:
        dark.rectangle((x, y, x + w - 1, y + h - 1), outline=255, width=3)
        for u, v in ([(9, 9), (w - 10, 9), (w // 2, 7), (9, h - 10), (w - 10, h - 10), (w // 2, h - 8)] if w > 200 else [(8, h // 2), (w - 9, h // 2)]): k = 5 if w > 200 else 3; spot.ellipse((x + u - k, y + v - k, x + u + k, y + v + k), fill=255)
    for mask, c, soft in ((wear, (.03, .04, .06), 1.6), (rust, (.27, .13, .06), 1.1)): m = np.asarray(mask.filter(ImageFilter.GaussianBlur(soft)), float)[..., None] / 255 * .85; a = a * (1 - m) + np.array(c) * m
    Image.fromarray((np.clip(a, 0, 1) * 255).round().astype('u1')).save(sys.argv[2] + '/Places/roaming.jpg', quality=90, subsampling=0); sys.exit()

source, data, out = sys.argv[1:4]
place, mesh = json.load(open(data + '/Nahlaot.json')), read(source)
before = {k: len(f) for k, (_, f) in mesh.items()}
if any(k.startswith('sign.') for k in mesh): sys.exit('this place is dressed already')
if os.environ.get('PLAIN'): open(out, 'wb').write(pack(mesh)); sys.exit()

g = place['ground']; HEIGHT = np.array(g['h']).reshape(g.get('m', g['n']), g['n']); STEP = g.get('step', 1)
def ground(x, z):
    u, v = min(max((x - g['x']) / STEP, 0), g['n'] - 1.001), min(max((z - g['z']) / STEP, 0), g.get('m', g['n']) - 1.001); i, j = int(u), int(v); a, b = u - i, v - j
    return float((HEIGHT[j, i] * (1 - a) + HEIGHT[j, i + 1] * a) * (1 - b) + (HEIGHT[j + 1, i] * (1 - a) + HEIGHT[j + 1, i + 1] * a) * b)
def dice(spot, salt=0): return np.random.default_rng([int(round(float(v) * 20)) + 100000 for v in spot] + [salt]).random
def twist(a, b): return a[..., 0] * b[..., 1] - a[..., 1] * b[..., 0]
def inside(p, x, z):
    answer, j = False, len(p) - 1
    for i in range(len(p)):
        if (p[i][1] > z) != (p[j][1] > z) and x < (p[j][0] - p[i][0]) * (z - p[i][1]) / (p[j][1] - p[i][1]) + p[i][0]: answer = not answer
        j = i
    return answer

# ---- what is drawn near, by surface, with a mark for what is taken away
MADE = ('wall', 'plaster', 'wood', 'glass', 'metal', 'plain', 'leaf', 'bark', 'prop')
gone = {k: np.zeros(len(f), bool) for k, (_, f) in mesh.items()}
for k in mesh:
    if k.startswith(('metal.near.', 'plain.near.')): mesh[k][0] = mesh[k][0].copy()                              # their light and the ends of their pipes change in place
old = {}
for kind in MADE:
    names = [k for k in mesh if k.startswith(kind + '.near.')]
    if names: old[kind] = (np.concatenate([mesh[k][0]['p'][mesh[k][1]] for k in names]).astype(float), np.concatenate([mesh[k][0]['n'][mesh[k][1][:, 0], :3] for k in names]) / 127, [(k, i) for k in names for i in range(len(mesh[k][1]))])

HOLY = [(29.8, 47.6), (52.9, 58.4), (-7.5, 72.5), (37.9, 77.9)]   # places of worship (OpenStreetMap, amenity=place_of_worship), in the metres of the game: nothing on them changes but signs

# ---- a wall and its own directions: u along it, y up, d out of it. Seen from the lane, u runs to the right
class Wall:
    def __init__(w, h, e):
        p = place['houses'][h]['p']; a, b = np.array(p[(e + 1) % len(p)], float), np.array(p[e], float)
        w.house, w.edge, w.a, w.len = h, e, a, float(np.hypot(*(b - a))); w.t = (b - a) / w.len; w.n = np.array([-w.t[1], w.t[0]]); w.top = place['houses'][h]['top']; w.out = []; w.holy = any(inside(p, *q) for q in HOLY)
        w.old = {}
        for kind, (P, N, _) in old.items():
            q = P - [a[0], 0, a[1]]; u, d = q[:, :, 0] * w.t[0] + q[:, :, 2] * w.t[1], q[:, :, 0] * w.n[0] + q[:, :, 2] * w.n[1]
            k = np.flatnonzero((u.min(1) < w.len + .6) & (u.max(1) > -.6) & (d.max(1) < 1.3) & (d.min(1) > -.3))
            w.old[kind] = (np.stack([u[k], P[k, :, 1], d[k]], 2), N[k] @ np.array([[w.t[0], 0, w.n[0]], [0, 1, 0], [w.t[1], 0, w.n[1]]]), k)
        # the light that was worked out for the wall serves what hangs on it
        spots = [mesh[k][0] for k in mesh if k.startswith(('wall.near.', 'plaster.near.'))]; near = []
        for v in spots:
            q = v['p'].astype(float) - [a[0], 0, a[1]]; u, d = q[:, 0] * w.t[0] + q[:, 2] * w.t[1], q[:, 0] * w.n[0] + q[:, 2] * w.n[1]
            k = (u > -.1) & (u < w.len + .1) & (np.abs(d - .035) < .045) & (v['n'][:, 0] * w.n[0] + v['n'][:, 2] * w.n[1] > 120) & (v['c'][:, 3] > 0)
            near.append(np.stack([u[k], v['p'][k, 1], v['c'][k, 3] / 255, v['e'][k, 0]], 1))
        w.light = np.concatenate(near); w.tree = cKDTree(w.light[:, :2]) if len(w.light) > 7 else None
    def world(w, P): return np.concatenate([w.a[:1] + P[..., :1] * w.t[0] + P[..., 2:] * w.n[0], P[..., 1:2], w.a[1:] + P[..., :1] * w.t[1] + P[..., 2:] * w.n[1]], -1)
    def at(w, u, d=.3): return w.a + w.t * u + w.n * d
    def land(w, u): return ground(*w.at(u))
    def covered(w, u, y):                         # another house stands before it
        x, z = w.at(u, .45); return any(o['top'] + o['rim'] > y - .8 and inside(o['p'], x, z) for i, o in enumerate(place['houses']) if i != w.house)
    def take(w, kinds, u0, u1, y0, y1, d0, d1):   # what lies wholly in a box goes
        for kind in kinds:
            if kind not in w.old: continue
            P, _, k = w.old[kind]; m = ((P > [u0, y0, d0]) & (P < [u1, y1, d1])).all((1, 2))
            for i in k[m]: name, f = old[kind][2][i]; gone[name][f] = True
            w.old[kind] = tuple(q[~m] for q in w.old[kind])
    def put(w, kind, T, tint, N=None, scale=.5, shift=(0, 0), dim=1., uv=None, glow=0.):   # triangles in (u, y, d)
        T = np.asarray(T, float); w.out.append((kind, T, N, np.broadcast_to(np.asarray(tint, float), (len(T), 3)), scale, shift, np.broadcast_to(np.asarray(dim, float), len(T)), uv, glow))

# ---- shapes, as triangles in (u, y, d) that look out of the wall
def quads(*q): return np.array(q, float).reshape(-1, 4, 3)[:, [0, 1, 2, 0, 2, 3]].reshape(-1, 3, 3)
def fan(p): return np.array([(p[0], p[i], p[i + 1]) for i in range(1, len(p) - 1)], float)
def flat(p, d): return fan([(u, y, d) for u, y in p])
def rim(p, d0, q, d1, skip=()): m = len(p); return quads(*[((*p[i], d0), (*p[(i + 1) % m], d0), (*q[(i + 1) % m], d1), (*q[i], d1)) for i in range(m) if i not in skip])
def inset(p, e):                                  # an outline, its corners drawn in by e
    p = np.asarray(p, float); a, b = p - np.roll(p, 1, 0), np.roll(p, -1, 0) - p; a, b = a / np.hypot(*a.T)[:, None], b / np.hypot(*b.T)[:, None]
    n = np.stack([-a[:, 1] - b[:, 1], a[:, 0] + b[:, 0]], 1); return p + n * (e / (1 + (a * b).sum(1)))[:, None]
def box(u0, u1, y0, y1, d0, d1, faces='flrtb'):
    a = {'f': ((u0, y0, d1), (u1, y0, d1), (u1, y1, d1), (u0, y1, d1)), 'l': ((u0, y0, d0), (u0, y0, d1), (u0, y1, d1), (u0, y1, d0)), 'r': ((u1, y0, d1), (u1, y0, d0), (u1, y1, d0), (u1, y1, d1)),
         't': ((u0, y1, d1), (u1, y1, d1), (u1, y1, d0), (u0, y1, d0)), 'b': ((u0, y0, d0), (u1, y0, d0), (u1, y0, d1), (u0, y0, d1))}
    return quads(*[a[f] for f in faces])
def tube(path, r, facets=4, wrap=(-.6, math.pi + .6)):   # the side of a pipe or a cable that one sees, from below (0) over the front to the top (pi), and its round normals
    unit = lambda v: v / np.linalg.norm(v, axis=1)[:, None]; p = np.asarray(path, float); way = unit(np.diff(p, axis=0)); t = unit(np.concatenate([way[:1], way[:-1] + way[1:], way[-1:]]))
    side = unit(np.cross(t, [0, 0, 1.])); face = np.cross(side, t); a = np.linspace(*wrap, facets + 1); side *= 1 / np.maximum((t * np.concatenate([way, way[-1:]])).sum(1), .6)[:, None]   # as wide at a bend as before it
    n = np.cos(a)[None, :, None] * side[:, None] + np.sin(a)[None, :, None] * face[:, None]; q = p[:, None] + n * r
    pick = [((j, i + 1), (j, i), (j + 1, i), (j + 1, i + 1)) for j in range(len(p) - 1) for i in range(facets)]; pick = [(c[a], c[b], c[d]) for c in pick for a, b, d in ((0, 1, 2), (0, 2, 3))]
    return np.array([[q[s] for s in c] for c in pick]), np.array([[n[s] for s in c] for c in pick])

# ---- doors and windows: the faces that lead from the frame into the wall, joined where they share an end
class Opening: pass
def openings(w):
    P, N, _ = w.old['plaster']; u, y, d = P[:, :, 0], P[:, :, 1], P[:, :, 2]; rim_ = np.abs(d - .03) < .004
    m = (np.abs(N[:, 2]) < .05) & (u > -.05).all(1) & (u < w.len + .05).all(1) & (rim_.sum(1) == 2) & ((np.abs(d + IN) < .004).sum(1) == 1); parts, up = [], {}
    key = lambda p: (round(p[0] * 50), round(p[1] * 50))
    def find(x):
        while up[x] != x: x = up[x]
        return x
    for i in np.flatnonzero(m):
        s = [tuple(q) for q in P[i][rim_[i], :2]]; parts.append(s)
        for q in s: up.setdefault(key(q), key(q))
        up[find(key(s[0]))] = find(key(s[1]))
    groups = {}
    for s in parts: groups.setdefault(find(key(s[0])), []).append(s)
    for s in groups.values():
        lean = sum(min(abs(a[0] - b[0]), abs(a[1] - b[1])) > .01 for a, b in s)               # pieces of an arch, however often the edge was split
        if len(s) < 4 or 0 < lean < 6: continue
        q = np.array([p for e in s for p in e]); o = Opening(); o.w = w; o.l, o.b = q.min(0); o.r, o.t = q.max(0); o.arched, o.rise, o.mid = lean > 0, .62, (o.l + o.r) / 2
        o.g = w.land(o.mid); o.door = o.t - o.b > 2 and o.b - o.g < .4; o.low = o.b - o.g < 2.6; o.deep = .036 if o.low else .016; o.shape(); yield o
def shape(o):                                     # its outline from the left corner of the sill, and where the arch begins
    o.half, o.mid = (o.r - o.l) / 2, (o.l + o.r) / 2; o.bow = o.half * o.rise if o.arched else 0; o.spring = o.t - o.bow
    o.line = np.array([(o.l, o.b), (o.r, o.b)] + ([(o.mid + o.half * math.cos(a), o.spring + o.bow * math.sin(a)) for a in np.linspace(0, math.pi, 11)] if o.arched else [(o.r, o.t), (o.l, o.t)]))
Opening.shape = shape

# ---- a wall laid anew round other openings
def ears(p, holes):                               # an outline with holes as triangles, without new points
    turn = lambda a, b, c: (b[0] - a[0]) * (c[1] - a[1]) - (b[1] - a[1]) * (c[0] - a[0]); p = [tuple(map(float, q)) for q in p]; holes = [[tuple(map(float, q)) for q in h][::-1] for h in holes]
    for h in sorted(holes, key=lambda h: -max(h)[0]):     # each hole is joined by its shortest free bridge
        edges = [(a, b) for r in [p] + holes for a, b in zip(r, r[1:] + r[:1])]
        for _, i, j in sorted((math.dist(a, b), i, j) for i, a in enumerate(p) for j, b in enumerate(h)):
            a, b = p[i], h[j]
            if not any(turn(a, b, c) * turn(a, b, d) < -1e-12 and turn(c, d, a) * turn(c, d, b) < -1e-12 for c, d in edges if a not in (c, d) and b not in (c, d)): break
        p = p[:i + 1] + h[j:] + h[:j + 1] + p[i:]
    done = []
    while len(p) > 3:
        best = None
        for i in range(len(p)):
            a, b, c = p[i - 1], p[i], p[(i + 1) % len(p)]; area = turn(a, b, c)
            if area < 1e-7 or any(turn(a, b, q) > -1e-9 and turn(b, c, q) > -1e-9 and turn(c, a, q) > -1e-9 for q in p if q not in (a, b, c)): continue
            good = area / max(math.dist(a, b), math.dist(b, c), math.dist(c, a)) ** 2
            if best is None or good > best[0]: best = (good, i, (a, b, c))
        if best is None: return None
        done.append(best[2]); p.pop(best[1])
    return done + [tuple(p)] if turn(*p) > -1e-9 else None
def carve(w, o, shapes):                          # True if the new openings fit into the wall round the old one
    P, N, k = w.old['wall']; m = np.flatnonzero((np.abs(P[:, :, 2]) < .004).all(1) & (N[:, 2] > .95)); T = P[m][:, :, :2]; T = np.where((twist(T[:, 1] - T[:, 0], T[:, 2] - T[:, 0]) > 0)[:, None, None], T, T[:, ::-1])
    def meets(t, s):                              # do a triangle and an outline share more than an edge
        for p in (t, s):
            e = np.roll(p, -1, 0) - p; n = np.stack([e[:, 1], -e[:, 0]], 1)
            if ((s if p is t else t) @ n.T >= (p * n).sum(1) - 1e-9).all(0).any(): return False
        return True
    wide = [inset(q, -.004) for q in shapes + [o.line]]; lo, hi = np.min([q.min(0) for q in wide], 0), np.max([q.max(0) for q in wide], 0)
    hit = [i for i in np.flatnonzero((T.max(1) > lo).all(1) & (T.min(1) < hi).all(1)) if any(meets(T[i], q) for q in wide)]
    if not hit: return False
    q = T[hit].reshape(-1, 2); near = cKDTree(q).query_ball_point(q, 1e-3); at = np.array([min(i) for i in near]).reshape(-1, 3)
    edges = {(a, b) for t in at for a, b in zip(t, np.roll(t, -1))}; free = [(a, b) for a, b in edges if (b, a) not in edges]; step = dict(free)
    if len(step) != len(free): return False       # two loops that touch
    loops = []
    while step:
        a, b = next(iter(sorted(step.items()))); r = [a]; del step[a]
        while b != a:
            r.append(b)
            if b not in step: return False
            b = step.pop(b)
        loops.append(q[r])
    area = lambda p: twist(p, np.roll(p, -1, 0)).sum() / 2; outer = [p for p in loops if area(p) > 0]; rest = [p for p in loops if area(p) < 0 and cKDTree(o.line).query(p)[0].max() > .01]
    if len(outer) != 1 or rest: return False
    far = lambda p, u, y: min(math.dist((u, y), c + (d - c) * min(max(((u, y) - c) @ (d - c) / ((d - c) @ (d - c)), 0), 1)) for c, d in zip(p, np.roll(p, -1, 0)))
    if any(not inside(outer[0], u, y) or far(outer[0], u, y) < .012 for p in shapes for u, y in p): return False
    new_ = ears(outer[0], shapes)
    if not new_: return False
    size = np.abs(twist(T[hit][:, 1] - T[hit][:, 0], T[hit][:, 2] - T[hit][:, 0])); name, f = old['wall'][2][k[m[hit[int(size.argmax())]]]]; v = mesh[name][0][mesh[name][1][f]]
    i = m[hit[int(size.argmax())]]; way = np.linalg.solve(np.c_[P[i][:, :2], np.ones(3)], np.stack([v['uv'][:, 0], 1 - v['uv'][:, 1]], 1).astype(float))   # the picture runs on over what is new
    t = np.array(new_); w.put('wall', np.concatenate([t, np.zeros((*t.shape[:2], 1))], 2), (v['c'][0, :3] / 255.) ** 2, uv=np.concatenate([t, np.ones((*t.shape[:2], 1))], 2) @ way)
    for i in hit: name, f = old['wall'][2][k[m[i]]]; gone[name][f] = True
    left = np.ones(len(k), bool); left[m[hit]] = False; w.old['wall'] = (P[left], N[left], k[left]); return True

# ---- separate stones: jambs of short and long ones in turn, wedges with a keystone over them, no two of one tone
def tone(base, r):
    c = np.asarray(base) * (.88 + .2 * r()) * [1 + .06 * (r() - .5), 1, 1 - .08 * (r() - .5)]; return c * [1.03, .88, .78] if r() < .07 else c   # now and then a red one
def stone(o, p, r, d=.036, skip=()): q = inset(p, .008); o.w.put('plaster', np.concatenate([flat(q, d), rim(p, 0, q, d, skip)]), tone(o.pale, r), scale=.8, shift=(3 * r(), 3 * r()))
def frame(o, r):
    w, J = o.w, .0045; bed = np.asarray(o.pale) * .34                                    # half a joint, and the mortar in it
    for s in (-1, 1):
        wide = o.jamb[s]
        if not wide: continue
        e = o.l if s < 0 else o.r; n = max(3, round((o.spring - o.b) / .29)); y = np.linspace(o.b, o.spring, n + 1); y[1:-1] += [.07 * (r() - .5) for _ in range(n - 1)]; first = r() < .5
        for i in range(n):
            far = wide if type(wide) is float else (.165 if (i % 2 > 0) == first else .3) + .03 * (r() - .5); a, b = sorted((e, e + s * far)); lo, hi = y[i] + (J if i else -.3 if o.door else 0), y[i + 1] - J
            stone(o, [(a, lo), (b, lo), (b, hi), (a, hi)], r, o.deep, () if o.fine else (0, 1, 2, 3))
        a, b = sorted((e, e + s * .15)); w.put('plaster', flat([(a, o.b), (b, o.b), (b, o.spring), (a, o.spring)], .006), bed)
    if o.arched:
        for k in range(5):
            grow = .22 if k == 2 else .165 + .015 * r(); a = np.linspace(math.pi * k / 5, math.pi * (k + 1) / 5, 3 if o.fine else 2); q = a + np.linspace(1, -1, len(a)) * J / o.half
            p = [(o.mid + (o.half + grow) * math.cos(c), o.spring + (o.bow + grow) * math.sin(c)) for c in q] + [(o.mid + o.half * math.cos(c), o.spring + o.bow * math.sin(c)) for c in q[::-1]]
            stone(o, [(min(max(u, o.from_), o.to), v) for u, v in p], r, o.deep + (.010 if k == 2 else 0), () if o.fine else (0, 1, 2, 3))
        a = np.linspace(0, math.pi, 11 if o.fine else 6); w.put('plaster', quads(*[[(min(max(o.mid + (o.half + m) * math.cos(c), o.from_), o.to), o.spring + (o.bow + m) * math.sin(c), .006) for m, c in ((.15, p), (.15, q), (0, q), (0, p))] for p, q in zip(a, a[1:])]), bed)
    else:                                         # a flat arch: its joints lean to the middle
        for k in range(5):
            high = .27 if k == 2 else .22; c = [(o.l + (o.r - o.l) * q + (J if q == k / 5 else -J), o.t) for q in (k / 5, (k + 1) / 5)] + [(o.l - .12 + (o.r - o.l + .24) * q + (J if q == k / 5 else -J), o.t + high) for q in ((k + 1) / 5, k / 5)]
            stone(o, c, r, o.deep + (.010 if k == 2 else 0), () if o.fine else (0, 1, 2, 3))
        w.put('plaster', flat([(o.l, o.t), (o.r, o.t), (o.r + .1, o.t + .2), (o.l - .1, o.t + .2)], .006), bed)
    shut = not o.door and o.state == 'shut'; w.put('plaster', rim(o.line, .002, o.line, -IN), np.asarray(o.pale) * .93)   # the thickness of the wall; it touches no stone, so every window of a pair has a recess of its own for solids.py
    if shut: w.put('plain', flat(inset(o.line, -.16), -.008 - BACK), np.asarray(o.paint) * .42, dim=.6); step(o, .002 - BACK, o.l, o.r)   # and one dark sheet for both shut leaves, wide enough for a look along the wall
    if o.sill: w.put('plaster', box(*o.sill, o.b - .09, o.b, -.02, .11), np.asarray(o.pale) * .97, shift=(r(), r()))

# ---- iron: shutters with two leaves, and bars
IRON = [(.022, .15, .19), (.022, .15, .19), (.035, .115, .080), (.10, .21, .155), (.19, .23, .25), (.29, .29, .27), (.09, .16, .25), (.50, .48, .42)]   # old paint: turquoise, green, grey, blue, cream
FOOT = .053                                       # so high over its sill a shut leaf ends: in the last 5 cm the sun's shadow map draws teeth, for there the sill is nearer to the sun
def step(o, d, l, r):                             # the low step of stone in the shade of the leaves: it looks down, so the sun never lights it and no teeth show on it
    T = flat([(l, o.b), (r, o.b), (r, o.b + FOOT - .008), (l, o.b + FOOT - .008)], d); o.w.put('plaster', T, np.asarray(o.pale) * .9, N=np.full(T.shape, (0., -1, 0)))
def leaf(wide, high, fine):                       # hinge at x = 0, its face to +z; what shows between two slats is the dark behind them
    m, rail, step = .045, high * .42, .068 if fine else .13; y = m + .012; slats = []
    bars_ = [(0, m, 0, high), (wide - m, wide, 0, high), (m, wide - m, 0, m), (m, wide - m, high - m, high)] + ([(m, wide - m, rail, rail + m)] if fine else [])
    while y + step < high - m:
        if not fine or y + step < rail or y > rail + m: low = .0065 if y < m + step or fine and 0 < y - rail - m < step else .013; slats.append(((m + .012, y, low), (wide - m - .012, y, low), (wide - m - .012, y + step * .84, .0055), (m + .012, y + step * .84, .0055)))   # the lowest closes on its rail
        y += step
    T = [quads(((0, 0, .005), (wide, 0, .005), (wide, high, .005), (0, high, .005))), quads(*[((a, c, .006), (b, c, .006), (b, d, .006), (a, d, .006)) for a, b, c, d in bars_]), quads(*slats)]
    return np.concatenate(T), np.concatenate([np.full(len(t), c) for t, c in zip(T, (.42, 1., 1.05))])
def hang(o, s, turn, d, color):                   # one leaf at the left (1) or the right (-1) side, turned so far out
    foot = .01 if turn else FOOT; wide, high = o.half - .012, o.spring - o.b - .01 - foot; T, c = leaf(wide, high, o.fine)
    if not o.door and o.state == 'shut': T, c = T[2:], c[2:]
    if turn: q = [(0, 0), (wide, 0), (wide, high), (0, high)]; T, c = np.concatenate([T, rim(q, 0, q, .006)]), np.append(c, np.full(8, .8))
    if turn: T, c = np.concatenate([T, quads(((wide, 0, 0), (0, 0, 0), (0, high, 0), (wide, high, 0)))]), np.append(c, [.85, .85])
    a = math.radians(turn); face = 1 if turn <= 90 else -1; x, y, z = T[..., 0], T[..., 1], T[..., 2] * face
    q = np.stack([(o.l + .008 if s > 0 else o.r - .008) + s * (x * math.cos(a) - z * math.sin(a)), o.b + foot + y, d + x * math.sin(a) + z * math.cos(a)], 2)
    o.w.put('plain', q if s * face > 0 else q[:, ::-1], np.asarray(color) * c[:, None])
def iron(o, r, color):                            # bars, behind a shut leaf
    high = lambda u: o.spring + o.bow * math.sqrt(max(0, 1 - ((u - o.mid) / o.half) ** 2)) if o.arched else o.t; n = round((o.r - o.l) / .115)
    o.w.put('metal', np.concatenate([box(u - .007, u + .007, o.b, high(u), -.09, -.076, 'flr') for u in o.l + (o.r - o.l) * np.arange(1, n) / n]), color)
    n = max(2, round((o.spring - o.b) / .42)); o.w.put('metal', np.concatenate([box(o.l, o.r, v - .009, v + .009, -.092, -.08, 'ftb') for v in np.linspace(o.b + .12, o.spring - .05, n)]), color)
def window(o, r, paint, frame_):                  # panes in a frame, behind bars or behind shutters
    w = o.w
    if o.state != 'shut':
        w.put('glass', flat(o.line, -.205), (.02, .025, .03)); m = o.spring if o.arched else o.t; c = [(o.l, o.l + .045, o.b, m), (o.r - .045, o.r, o.b, m), (o.l + .045, o.r - .045, o.b, o.b + .05), (o.mid - .02, o.mid + .02, o.b + .05, m), (o.l + .045, o.r - .045, m - .045, m)]
        w.put('wood', quads(*[((a, y, -.19), (b, y, -.19), (b, z, -.19), (a, z, -.19)) for a, b, y, z in c]), frame_, scale=.7)
        if r() < .45:                             # a curtain, drawn to one side, with its folds
            a, b = (o.l + .05, o.mid - .02) if r() < .5 else (o.mid + .02, o.r - .05); q = np.linspace(a, b, 7)
            w.put('plain', quads(*[((q[i], o.b + .06, -.203 + .009 * (i % 2)), (q[i + 1], o.b + .06, -.194 - .009 * (i % 2)), (q[i + 1], m - .05, -.194 - .009 * (i % 2)), (q[i], m - .05, -.203 + .009 * (i % 2))) for i in range(6)]), (.74, .70, .60))
        if o.barred: iron(o, r, o.iron)
    if o.state == 'bare': return
    if o.arched: p = inset(np.concatenate([o.line[2:], ]), .006); w.put('plain', flat(p, -.004 - BACK * (o.state == 'shut')), np.asarray(paint) * .95)   # the round part stays shut
    for s in (1, -1): hang(o, s, o.turn[s], -.012 - BACK if not o.turn[s] else -.012 if o.turn[s] < 90 else .036, paint)
    if o.state == 'open' and not min(o.turn.values()): step(o, .002 - BACK, *((o.l, o.mid) if not o.turn[1] else (o.mid, o.r)))   # one leaf shut beside an open one

# ---- what hangs on a wall
BLACK, GREY, WHITE = (.02, .02, .02), (.36, .37, .36), (.62, .61, .56)
SHEET = {'einayim': (0, 0), 'shirizli': (512, 0), 'arye': (0, 232), 'hanetziv': (512, 232), 'new einayim': (0, 816), 'new arye': (455, 816)}   # the signs of Places/roaming.jpg, 1024 dots wide: the old ones 512 x 232, below them the numbers 1 to 32, each 128 x 88, then the new ones, 455 x 208
def plate(w, u, y, wide, high, x, top, a, b, lean=0.):   # an enamel plate with a picture on it, middle at (u, y)
    c, s = math.cos(lean), math.sin(lean); p = np.array([(u + c * i * wide / 2 - s * j * high / 2, y + s * i * wide / 2 + c * j * high / 2) for i, j in ((-1, -1), (1, -1), (1, 1), (-1, 1))])
    v = np.array([(x, top + b), (x + a, top + b), (x + a, top), (x, top)]) / 1024; w.put('sign', flat(p, .009), (1, 1, 1), uv=v[[[0, 1, 2], [0, 2, 3]]]); w.put('metal', rim(p, 0, p, .009), (.05, .06, .10))
def new_plate(w, u, y, x, top):                   # the city's plate since 2025: round corners in a grey frame
    edge = lambda e: np.array([(i * .27 + (.06 - e) * math.cos(t), j * .0975 + (.06 - e) * math.sin(t)) for i, j, a in ((1, 1, 0), (-1, 1, 90), (-1, -1, 180), (1, -1, 270)) for t in np.radians([a, a + 30, a + 60, a + 90])])
    p, q = edge(0), edge(.012); v = np.stack([x + (q[:, 0] / .636 + .5) * 455, top + (.5 - q[:, 1] / .291) * 208], 1) / 1024; p, q = p + [u, y], q + [u, y]
    w.put('sign', flat(q, .016), (1, 1, 1), uv=fan(v)); w.put('metal', np.concatenate([rim(p, 0, p, .022), rim(p, .022, q, .022), rim(q, .022, q, .016)]), (.30, .31, .29))
def number(w, u, y, n): plate(w, u, y, .19, .13, (n - 1) % 8 * 128, 464 + (n - 1) // 8 * 88, 128, 88)
def paint_of(r, *c): return np.asarray(c[int(r() * len(c))]) * (.9 + .2 * r())
STEEL = ((.42, .43, .41), (.52, .49, .41), (.30, .32, .32), (.36, .27, .18))
def cabinet(w, u, y, r):                          # the meters of the house behind a steel door in the wall
    wide, high = .17 + .06 * r(), .26 + .07 * r(); p = np.array([(u - wide, y - high), (u + wide, y - high), (u + wide, y + high), (u - wide, y + high)]); c = paint_of(r, *STEEL); q = inset(p, .022)
    w.put('plain', np.concatenate([rim(p, 0, p, .036), rim(p, .036, q, .036), rim(q, .036, q, .047), flat(q, .047)]), c)
    w.put('plain', quads(*[((u + s - .05, y + z * high + k, .048), (u + s + .05, y + z * high + k, .048), (u + s + .05, y + z * high + k + .008, .048), (u + s - .05, y + z * high + k + .008, .048)) for s in (0,) for z in (.62, -.72) for k in (0, .022, .044)] + [((u + wide - .06, y - .02, .048), (u + wide - .04, y - .02, .048), (u + wide - .04, y + .03, .048), (u + wide - .06, y + .03, .048))]), (.03, .03, .03))
    return u - wide, u + wide, y - high, y + high
def letters(w, u, y, n, r):                       # letter boxes, each of its own year
    for i in range(n):
        x, z, c = u + .29 * i, y + .05 * (r() - .5), paint_of(r, (.66, .66, .62), (.66, .66, .62), (.40, .42, .43), (.56, .52, .42), (.30, .40, .50)); wide, high = .115 + .012 * r(), .16 + .03 * r()
        w.put('plain', np.concatenate([box(x - wide, x + wide, z - high, z + high, 0, .045), box(x - wide - .008, x + wide + .008, z + high, z + high + .014, 0, .049)]), c)
        w.put('plain', flat([(x - wide + .03, z + high - .062), (x + wide - .03, z + high - .062), (x + wide - .03, z + high - .046), (x - wide + .03, z + high - .046)], .0462), (.02, .02, .02))
        w.put('plain', np.concatenate([flat([(x - .05, z - .02), (x + .05, z - .02), (x + .05, z + .025), (x - .05, z + .025)], .0462)]), (.75, .73, .66) if r() < .7 else (.62, .16, .10))
def water(w, u, g_, r):                           # the water of a flat: a pipe up from the ground, its meter and a tap
    c, d = paint_of(r, (.12, .24, .42), (.40, .41, .40), (.12, .24, .42)), .018; y = g_ + .34 + .16 * r(); e = u + .20
    for path in ([(u, g_ - .1, d), (u, y, d)], [(u, y, d), (e, y, d)], [(e, y, d), (e, g_ - .1, d)]): T, N = tube(path, .012, 3); w.put('metal', T, c, N)
    a = np.linspace(0, 2 * math.pi, 9)[:-1]; p = np.stack([u + .1 + .045 * np.cos(a), y + .045 * np.sin(a)], 1); q = inset(p, .010); w.put('metal', np.concatenate([rim(p, 0, p, .036), rim(p, .036, q, .047), flat(q, .047)]), (.34, .24, .10)); w.put('plain', flat(inset(p, .018), .0475), (.60, .60, .56))
    w.put('plain', box(e - .03, e + .03, y - .10, y - .085, .02, .048), (.55, .05, .03))
def cooler(w, u, y, side, line, r):               # the outside half of an air conditioner, on two irons, and its hose in white lagging
    wide, high, d0, d1 = .39, .27, .06, .33; c = paint_of(r, (.62, .61, .56), (.55, .53, .46)); w.put('plain', np.concatenate([box(u - wide, u + wide, y - high, y + high, d0, d1), quads(((u + wide, y - high, d0), (u - wide, y - high, d0), (u - wide, y + high, d0), (u + wide, y + high, d0)))]), c)
    x, a = u - side * .10, np.linspace(0, 2 * math.pi, 15); disc = lambda k, d: [(x + k * math.cos(q), y + k * math.sin(q), d) for q in a]
    w.put('plain', flat([q[:2] for q in disc(.215, 0)[:-1]], d1 + .002), (.045, .045, .045))
    for k in (.21, .145, .08): A, B = disc(k + .008, d1 + .007), disc(k - .008, d1 + .007); w.put('plain', quads(*[(B[i], A[i], A[i + 1], B[i + 1]) for i in range(14)]), c * 1.1)
    w.put('plain', quads(*[tuple((x + math.cos(q) * i - math.sin(q) * j, y + math.sin(q) * i + math.cos(q) * j, d1 + .008) for i, j in ((-.215, -.005), (.215, -.005), (.215, .005), (-.215, .005))) for q in (.4, .4 + math.pi / 2)]), c * 1.1)
    w.put('metal', np.concatenate([box(u + s - .015, u + s + .015, y - high - .03, y - high, 0, d1 + .01, 'flrb') for s in (-.27, .27)] + [box(u + s - .015, u + s + .015, y - high - .20, y - high, 0, .02, 'flrb') for s in (-.27, .27)]), (.25, .25, .24))
    e = u + side * (wide + .06); T, N = tube([(u + side * (wide - .03), y - .12, .14), (e, y - .13, .11), (e + side * .03, y - .17, .05), (e + side * .03, (y - .17 + line) / 2, .025), (e + side * .03, line, .025), (e + side * .03, line - .06, -.03)], .024, 5, (0, 2 * math.pi)); w.put('plain', T, (.70, .69, .63), N)
def pipe(w, u, y0, y1, r, thick, c, clamps=True):
    d = 0 if thick > .03 else .049 - thick; T, N = tube([(u, y0, d), (u, y1, d)], thick - .001, 4); w.put('plain', T, c, N)
    if clamps: w.put('plain', np.concatenate([box(u - thick - .012, u + thick + .012, y - .012, y + .012, 0, .0495, 'flrtb') for y in np.arange(y0 + .5 + r(), y1 - .2, 1.7)] or [np.zeros((0, 3, 3))]), np.asarray(c) * .8)
def foot(w, u, y, s, thick, c):                   # the bend at the bottom, with a dark mouth
    p = np.array([(u, y + .20, 0), (u, y + .10, 0), (u + s * .05, y + .035, 0), (u + s * .17, y - .02, 0)]); T, N = tube(p, thick, 4); w.put('plain', T, c, N); a = np.linspace(0, math.pi, 6)
    w.put('plain', fan(p[3] - [s * .005, -.002, 0] + thick * (np.outer(np.cos(a), [.417, .909 * s, 0]) + np.outer(np.sin(a), [0, 0, 1]))), (.02, .02, .02))
def route(w, r, want, low, high):                 # spans between nails, each at the height nearest to `want` where nothing is crossed, with few steps
    u = [.12]
    while u[-1] < w.len - 2.4: u.append(u[-1] + 1.5 + 1.1 * r())
    u.append(w.len - .12); y = np.arange(low, high, .05); a = w.busy[(w.busy[:, 1] - w.busy[:, 0] > .12) & (w.busy[:, 3] - w.busy[:, 2] > .06)]; a = np.concatenate([a, np.array(w.frames + w.keep).reshape(-1, 4)]); best, back = np.zeros(len(y)), []
    for u0, u1 in zip(u, u[1:]):
        k = a[(a[:, 0] < u1 + .03) & (a[:, 1] > u0 - .03)]; shut = ((k[:, 2] < y[:, None] + .04) & (k[:, 3] > y[:, None] - .13)).any(1) if len(k) else np.zeros(len(y), bool)
        step = best[None] + 1.6 * np.abs(y[:, None] - y[None]); back.append(step.argmin(1)); best = step.min(1) + np.abs(y - want) * (u1 - u0) + 50 * shut
    j, way = int(best.argmin()), []
    for i in range(len(back) - 1, -1, -1): way.append((u[i], u[i + 1], float(y[j]))); j = back[i][j]
    solid = lambda u0, u1, v: ((a[:, 0] < u1 + .03) & (a[:, 1] > u0 - .03) & (a[:, 2] < v + .04) & (a[:, 3] > v - .13)).any()
    return [q for q in way[::-1] if not solid(*q)]
def bundle(w, r, way, n, c):                      # n cables on the same nails, each as slack as it was left, tied here and there
    slack = [.012 + .05 * r() ** 2 for _ in way]; turns = [k + 1 < len(way) and way[k + 1][0] == q[1] and way[k + 1][2] - q[2] for k, q in enumerate(way)]
    free = [bool(t) and clear(w, way[k][1] - .5, way[k][1] + .5, min(way[k][2], way[k][2] + t) - .05, max(way[k][2], way[k][2] + t) + .05) for k, t in enumerate(turns)]
    for i in range(n):                            # one line from the hole it comes out of to the hole it goes into: a strip for the lane and one for the roofs
        black, thick, off, d = np.asarray(c[i % len(c)]) * (.8 + .5 * r()), .009 + .010 * r(), .021 * (i % 4) + .014 * r() - .04, .014 + .014 * (i // 2); line = []
        for k, (u0, u1, y) in enumerate(way):
            joined, on = k and way[k - 1][1] == u0, k + 1 < len(way) and way[k + 1][0] == u1; sag = slack[k] + (.10 * r() if r() < .22 else .01 * r())
            a = u0 + (.4 * free[k - 1] or off) * bool(joined and turns[k - 1]); b = u1 + (-.4 * free[k] or off) * bool(turns[k])
            line += [(a - .07, y + off, -.02)] * (not joined) + [(a + (b - a) * t, y + off - 4 * sag * t * (1 - t), d) for t in (0, 1 / 3, 2 / 3, 1)][bool(joined and not turns[k - 1]):]
            if on: continue
            line.append((b + .07, y + off, -.02))
            for p, facets, wrap in ((line, 2, (0, math.pi)), (line[:3], 1, (math.pi, 2 * math.pi)), (line[-3:], 1, (math.pi, 2 * math.pi))): T, N = tube(p, thick, facets, wrap); w.put('plain', T, black, N)   # its ends are seen from round the corner too
            line = []
    for k, (u0, u1, y) in enumerate(way):
        if r() < .6: u = u0 + (u1 - u0) * (.3 + .4 * r()); y -= slack[k] * .9; w.put('plain', flat([(u, y - .055), (u + .012, y - .055), (u + .016, y + .05), (u + .004, y + .05)], .012 + .014 * ((n + 1) // 2) + .008), (.60, .59, .55))
def coil(w, u, y, r):                             # what was left over, rolled up on a nail
    for i in range(3):
        a = np.linspace(.5, 2 * math.pi + .5, 10); wide, high, lean = .09 + .04 * r(), .13 + .06 * r(), .3 * (r() - .5); q = np.stack([wide * np.cos(a), high * np.sin(a)], 1); path = np.stack([u + q[:, 0] * math.cos(lean) - (q[:, 1] - high) * math.sin(lean), y + q[:, 0] * math.sin(lean) + (q[:, 1] - high) * math.cos(lean), np.full(10, .02 + .014 * i)], 1)
        e = np.gradient(path[:, :2], axis=0); e = np.stack([-e[:, 1], e[:, 0]], 1) / np.hypot(*e.T)[:, None] * (.008 + .004 * r()); p = [np.c_[path[:, :2] + k * e, path[:, 2]] for k in (-1, 1)]
        w.put('plain', quads(*[(p[0][j], p[0][j + 1], p[1][j + 1], p[1][j]) for j in range(9)]), np.asarray(BLACK) * (1 + r()))
def across(w, a, b, sag, thick):                  # a line over the lane, three-sided, for it is seen from below and from the roofs
    t = np.linspace(0, 1, 8); p = np.asarray(a, float) * (1 - t[:, None]) + np.asarray(b, float) * t[:, None]; p[:, 1] -= 4 * sag * t * (1 - t); e = np.array([b[2] - a[2], 0, a[0] - b[0]]); e /= np.linalg.norm(e)
    rail = [p + e * thick + [0, thick * .6, 0], p - e * thick + [0, thick * .6, 0], p - [0, thick, 0]]; w.put('plain', np.concatenate([quads(*[(n[i], m[i], m[i + 1], n[i + 1]) for i in range(7)]) for m, n in ((rail[1], rail[0]), (rail[2], rail[1]), (rail[0], rail[2]))]), (.02, .02, .02))
def vent(w, u, y, r):                             # the mouth of a kitchen or a bath
    a = np.linspace(0, 2 * math.pi, 9)[:-1]; p = np.stack([u + .075 * np.cos(a), y + .075 * np.sin(a)], 1) if r() < .5 else np.array([(u - .1, y - .1), (u + .1, y - .1), (u + .1, y + .1), (u - .1, y + .1)]); q = inset(p, .012)
    w.put('plain', np.concatenate([rim(p, 0, q, .018), flat(q, .018)]), (.60, .59, .54)); lo, hi = q.min(0), q.max(0); w.put('plain', quads(*[((u - .045, v, .0195), (u + .045, v, .0195), (u + .045, v + .010, .0195), (u - .045, v + .010, .0195)) for v in np.linspace(lo[1] + .025, hi[1] - .035, 4)]), (.04, .04, .04))

# ---- the way down for the water of a gutter (the eaves themselves are mend.py's)
def rain(w, r):
    P, _, k = w.old.get('metal', (np.zeros((0, 3, 3)), 0, np.zeros(0, int))); lo, hi = P.min(1), P.max(1); m = (lo[:, 2] > .40) & (hi[:, 2] < .56) & (np.abs((lo[:, 1] + hi[:, 1]) / 2 - w.top + .25) < .06)
    if not m.any() or w.holy: return
    w.high = float(lo[m, 1].min()) - .06
    y, e = float(lo[m, 1].min()), float(lo[m, 2].min() + hi[m, 2].max()) / 2; zinc = np.array([.30, .31, .31]); old_ = (hi[:, 1] - lo[:, 1] > 1) & (hi[:, 0] - lo[:, 0] < .12) & (hi[:, 2] < .13) & (hi[:, 2] > .05) & (lo[:, 0] > -.1) & (hi[:, 0] < w.len + .1)
    if old_.any():                                # a pipe is there and only stops short of it
        v = float(lo[old_, 0].min()) + .045; top, d = float(hi[old_, 1].max()), .07; name, f = old['metal'][2][k[np.flatnonzero(old_)[0]]]; zinc = (mesh[name][0]['c'][mesh[name][1][f, 0], :3] / 255.) ** 2
        if ((np.abs((lo[:, 0] + hi[:, 0]) / 2 - v) < .12) & (lo[:, 2] > .13) & (hi[:, 2] < .54) & (hi[:, 1] < y) & (lo[:, 1] > y - .8)).any(): return
        for i in k[(lo[:, 0] > v - .07) & (hi[:, 0] < v + .07) & (hi[:, 2] < .13) & (hi[:, 1] > min(top, y - .40) - .02)]: name, f = old['metal'][2][i]; j = mesh[name][1][f]; mesh[name][0]['p'][j, 1] = np.minimum(mesh[name][0]['p'][j, 1], min(top, y - .40) - .02)   # it ends where the bend begins
    else:
        spots = [u for u in sorted(np.arange(.2, w.len - .2, .1), key=lambda u: min(u, w.len - u)) if bare(w, u, w.land(u) + .02, y - .5) and min(u, w.len - u) < 2]
        if not spots or not seen(w): return
        v, top, d = float(spots[0]), y - .5, 0; bent = bare(w, v, w.land(v) + .02, w.land(v) + .4, .3); zinc = np.array((.17, .23, .29)) if r() < .5 else zinc; pipe(w, v, w.land(v) + (.32 if bent else -.1), top, r, .049, zinc); w.frames.append((v - .25, v + .25, w.land(v), y))
        if bent: foot(w, v, w.land(v) + .13, 1 if v < w.len / 2 else -1, .048, zinc)
    T, N = tube([(v, y + .02, e), (v, y - .07, e), (v, y - .36, d + .05), (v, min(top, y - .40) - .06, d)], .043, 6, (0, 2 * math.pi)); w.put('metal', T, zinc, N); note('ways down', w, v, y - .3)

# ---- a door of sheet iron with barred panes, as most in these lanes are
def gate(o, r, paint):
    w, c = o.w, np.asarray(paint); w.take(['wood'], o.l - .01, o.r + .01, o.b - .02, o.t + .01, -.245, -.165); top = o.spring - .02 * o.arched; d = -.20
    w.put('plain', flat([(o.l, o.b), (o.r, o.b), (o.r, top), (o.l, top)], d), c)
    for s in (-1, 1):
        a, b = sorted((o.mid + s * .012, (o.l if s < 0 else o.r) - s * .012)); m = .07; low, pane = (o.b + .09, o.b + .86), (o.b + 1.02, top - .10)
        ring = lambda u0, u1, y0, y1, e, z: rim([(u0, y0), (u1, y0), (u1, y1), (u0, y1)], z, inset([(u0, y0), (u1, y0), (u1, y1), (u0, y1)], e), z)
        w.put('plain', np.concatenate([ring(a, b, o.b + .015, top, m, d + .016), box(a + m, b - m, low[1], pane[0], d, d + .016, 'f')]), c * 1.06)
        w.put('plain', np.concatenate([ring(a + m + .05, b - m - .05, low[0] + .05, low[1] - .05, .02, d + .006)]), c * .72)
        w.put('glass', flat([(a + m, pane[0]), (b - m, pane[0]), (b - m, top - m), (a + m, top - m)], d + .004), (.02, .025, .03))
        w.put('metal', np.concatenate([box(u - .006, u + .006, pane[0], top - m, d + .006, d + .014, 'flr') for u in np.linspace(a + m, b - m, 5)[1:-1]] + [box(a + m, b - m, v - .008, v + .008, d + .008, d + .016, 'f') for v in np.linspace(pane[0], top - m, 4)[1:-1]]), c * .9)
    w.put('plain', box(o.mid - .012, o.mid + .012, o.b + .015, top, d, d + .024, 'flr'), c * .9)
    if o.arched:                                  # glass and rays of iron over it
        w.put('glass', flat(np.concatenate([o.line[2:]]), d), (.02, .025, .03)); w.put('plain', np.concatenate([box(o.l, o.r, top - .02, top + .03, d - .01, d + .03, 'ftb'), rim(o.line[2:], d + .012, inset(o.line[2:], .04), d + .012, (10,))]), c)
        for k in (1, 2, 3, 4): e = math.pi * k / 5; p = np.array([math.cos(e) * o.half, math.sin(e) * o.bow]); n = np.array([-p[1], p[0]]) / np.hypot(*p) * .007; q0, q1 = np.array([o.mid, top + .02]) + p * .12, np.array([o.mid, top + .02]) + p * .97; w.put('metal', quads(*[tuple((*v, d + .010) for v in (q0 - n, q0 + n, q1 + n, q1 - n)[::-1])]), c * .9)

# ---- an old door of wood, as some are left in these lanes: two leaves of frame and panels, their iron, a slot for letters, and a pane with rays in the arch
OPENING = (-5.55, -36.2)                          # the door that the game opens on (OpeningShot.swift) is drawn with more care than the others
BOARDS = [(70, 700, 84, 125), (170, 795, 133, 182), (335, 790, 190, 240), (130, 755, 364, 404), (5, 490, 468, 511), (505, 1018, 468, 510), (110, 720, 626, 672), (495, 1018, 682, 724), (160, 788, 733, 775), (520, 1018, 785, 828), (132, 756, 892, 935), (460, 1018, 945, 987)]   # single boards of wood.jpg, in its dots: along the grain, across it
GLUED = [(170, 700, 84, 182), (112, 485, 626, 724), (165, 485, 682, 775), (495, 785, 682, 775), (520, 785, 733, 828), (460, 755, 892, 987)]   # and two that lie side by side
BRASS, DARK = (.40, .28, .11), (.026, .026, .028)
def grain(T, tall, r, two):                       # every piece is cut from a board of its own, the grain along it
    p = T[..., [1, 0]] if tall else T[..., :2]; p = p - p.min((0, 1)); long, wide = p.max((0, 1)); pick = GLUED if two else BOARDS; x0, x1, y0, y1 = pick[int(r() * len(pick))]
    s = (y1 - y0) * (.8 if two else 1) / wide; k = min(s, (x1 - x0) / long); return np.stack([y0 + (y1 - y0 - s * wide) * r() + p[..., 1] * s, 1024 - x0 - (x1 - x0 - k * long) * r() - p[..., 0] * k], -1) / 1024
def at_opening(o): return math.dist(o.w.at(o.mid, 0), OPENING) < 1
def panelled(o, r):
    w, b, F, near = o.w, o.b, -.17, at_opening(o); hole = (o.l - .01, o.r + .01, b - .02, o.t + .01, -.245, -.165); P, _, k = w.old['wood']; m = ((P > hole[::2]) & (P < hole[1::2])).all((1, 2))
    paint = np.mean([(mesh[name][0]['c'][mesh[name][1][f, 0], :3] / 255.) ** 2 for name, f in (old['wood'][2][i] for i in k[m])], 0); w.take(['wood'], *hole); w.take(['metal'], o.mid, o.r, b + .8, b + 1.3, -.245, -.08)   # the paint stays
    def wood(T, c, tall=True, two=False): w.put('wood', T, paint * np.reshape(c, (-1, 1)), uv=grain(T, tall, r, two))
    l, e, top, side = o.l + .045, o.r - .045, (o.spring if o.arched else o.t) - .05, lambda a, c, y0, y1, d=F: flat([(a, y0), (c, y0), (c, y1), (a, y1)], d)
    w.put('plain', side(l, e, b, top, F - .035), (.012, .012, .012), dim=.3); wood(box(o.l, l, b, top, F - .03, F + .022, 'fr'), .9); wood(box(e, o.r, b, top, F - .03, F + .022, 'fl'), .9); wood(box(o.l, o.r, top, top + .062 if o.arched else o.t, F - .03, F + .03, 'ftb' if o.arched else 'fb'), .92, False)
    for s in (-1, 1):
        a, c = (l, o.mid - .003) if s < 0 else (o.mid + .003, e); i, j, f = a + (.085 if s < 0 else .078), c - (.078 if s < 0 else .085), b + .02
        for q in ((a, i), (j, c)): wood(side(*q, f, top), .94 + .1 * r())
        for y0, y1, t in ((f, f + .15, .86), (b + .91, b + 1.09, .97), (top - .09, top, 1)): wood(side(i, j, y0, y1), t, False)
        wood(box(a, c, f, f + .05, F, F + .012, 'ft'), .66, False)                        # the board at the foot takes the rain
        for y0, y1 in ((f + .15, b + .91), (b + 1.09, top - .09)):                        # a panel: a groove, a slope, and its field
            p = [(i, y0), (j, y0), (j, y1), (i, y1)]; q, g = inset(p, .012), inset(p, .05); wood(np.concatenate([rim(p, F, q, F - .015), rim(q, F - .015, g, F), flat(g, F)]), np.repeat([.55, .97, 1.05], [8, 8, 2]), True, True)
        u = l if s < 0 else e
        for y in (b + .24, b + .95, top - .30) if near else (b + .24, top - .30): w.put('metal', box(u - .008, u + .008, y, y + .09, F, F + .032, 'flrtb' if near else 'f'), DARK)   # of a hinge one sees the barrel
    wood(box(o.mid + .003, o.mid + .031, b + .02, top, F, F + .011, 'flr'), .92)          # the strip that closes the line between the leaves
    u, v = o.mid + .057, (l + o.mid + .004) / 2; w.put('metal', np.concatenate([box(u - .021, u + .021, b + .912, b + 1.088, F, F + .006, 'flrtb' if near else 'f'), box(u - .012, u + .108, b + 1.03, b + 1.047, F + .034, F + .048), box(u - .008, u + .008, b + 1.03, b + 1.047, F + .006, F + .034, 'lrtb'), box(v - .125, v + .125, b + .968, b + 1.032, F, F + .006, 'flrtb' if near else 'f')]), BRASS)
    w.put('plain', np.concatenate([side(u - .004, u + .004, b + .942, b + .97, F + .0068), side(v - .105, v + .105, b + .984, b + .994, F + .0068)]), (.012, .012, .012), dim=.4)
    if not o.arched: return
    a = np.linspace(0, math.pi, 11); arc = lambda m, d, c=a: [(o.mid + o.half * m * math.cos(x), o.spring + .012 * (m < .9) + o.bow * m * math.sin(x), d) for x in c]; hoop = lambda m, m_, d, d_: quads(*[(p, q, q_, p_) for p, q, q_, p_ in zip(arc(m, d), arc(m, d)[1:], arc(m_, d_)[1:], arc(m_, d_))])
    T = hoop(1, .9, F + .022, F + .022); wood(np.concatenate([T, hoop(.9, .9, F + .022, F - .02)]) if near else T, [.9] * 20 + [.6] * 20 if near else .9, False, True); w.put('glass', flat(o.line[2:], F - .02), (.02, .025, .03)); bars = []
    for x in math.pi * np.arange(1, 7) / 7 if near else math.pi * np.arange(1, 5) / 5:    # rays of iron before the pane
        n = np.array([-math.sin(x) * o.bow, math.cos(x) * o.half, 0]); n *= .007 / np.hypot(*n[:2]); p, q = (np.array(arc(m, F + .004, [x])[0]) for m in (.2 if near else .05, .92)); bars.append((p + n, p - n, q - n, q + n))
    w.put('plain', np.concatenate([quads(*bars)] + ([hoop(.62, .56, F + .006, F + .006), fan(arc(.24, F + .008)[::2])] if near else [])), paint * .95)

def lantern(o):                                   # the light over a door. Its glass stays untouched, for tools/lamps.py finds it and lights the night from it: it gets an iron frame, a cap and an arm from the wall
    w, near = o.w, at_opening(o); P, _, k = w.old['plain']; m = ((P > [o.mid - .2, o.t + .05, .02]) & (P < [o.mid + .2, o.t + .35, .3])).all((1, 2))
    if m.sum() != 10 or w.climb and w.climb[0] - .5 < o.mid < w.climb[1] + .5: return                            # by the way up to the roof nothing changes
    (u0, y0, d0), (u1, y1, d1) = P[m].min((0, 1)), P[m].max((0, 1)); u, d, a = (u0 + u1) / 2, (d0 + d1) / 2, (u1 - u0) / 2; w.take(['metal'], u - .1, u + .1, y1 - .005, y1 + .08, -.01, .3)
    ring = lambda h, y: [(u - h, y, d + h), (u + h, y, d + h), (u + h, y, d - h), (u - h, y, d - h)]
    def skirt(h, y, g, z): p, q = ring(h, y), ring(g, z); return quads(*[(p[i], p[(i + 1) % 4], q[(i + 1) % 4], q[i]) for i in range(4)])
    def bar(ya, da, yb, db, h=.007): return quads(((u - h, yb + h, db), (u + h, yb + h, db), (u + h, ya + h, da), (u - h, ya + h, da)), ((u - h, ya - h, da), (u + h, ya - h, da), (u + h, yb - h, db), (u - h, yb - h, db)), ((u - h, ya - h, da), (u - h, yb - h, db), (u - h, yb + h, db), (u - h, ya + h, da)), ((u + h, yb - h, db), (u + h, ya - h, da), (u + h, ya + h, da), (u + h, yb + h, db)), ((u - h, yb - h, db), (u + h, yb - h, db), (u + h, yb + h, db), (u - h, yb + h, db)))
    T = [skirt(a + .034, y1 - .004, .016, y1 + .036), quads(ring(a + .034, y1 - .004)[::-1]), skirt(.6 * a, y0 - .024, a + .014, y0 + .004), quads(ring(.6 * a, y0 - .024)[::-1], ring(a + .014, y0 + .004))]; p, q = np.array(ring(a + .002, y0 - .008)), np.array(ring(a + .002, y1 + .006))
    for i in range(4) if near else (0, 1, 3): j = (i + 1) % 4; f = (p[j] - p[i]) * .012 / (2 * a); T.append(quads((p[i], p[i] + f, q[i] + f, q[i]), (p[j] - f, p[j], q[j], q[j] - f)))   # an iron at each corner of the glass
    if near: T += [box(u - .022, u + .022, y1 + .004, y1 + .074, 0, .009), bar(y1 + .03, .005, y1 + .06, .045), bar(y1 + .06, .045, y1 + .066, .11), bar(y1 + .066, .11, y1 + .05, d + .007), skirt(.007, y1 + .036, .007, y1 + .05), skirt(.001, y0 - .05, .011, y0 - .024)]
    else: T += [box(u - .02, u + .02, y1 + .012, y1 + .074, 0, .008, 'flr'), bar(y1 + .043, .004, y1 + .043, d + .007)]
    T = np.concatenate(T); w.put('metal', T, DARK); lit.append((o, cKDTree(P[m].reshape(-1, 3)).query(T.reshape(-1, 3))[0].min()))
lit = []

# ---- the light and the way of a face, as bake.cpp stores them
new = {}
def light(w, P, N):
    d, i = w.tree.query(P[:, :2], 6); k = 1 / (d + .04) ** 2; k /= k.sum(1)[:, None]; sky, back = (w.light[i, 2] * k).sum(1), (w.light[i, 3] * k).sum(1)
    up, deep = N[:, 1], np.clip(1 + 2.3 * np.minimum(P[:, 2], 0), .3, 1)                  # a recess sees less of the lane
    return sky * deep * np.where(up < 0, 1 + .75 * up, 1 + .15 * up), back * np.sqrt(deep) * np.where(up > 0, 1 - .5 * up, 1)
def relight(w):                                   # old rain pipes and lamps were baked as if they were inside of the wall, and were black by day
    for kind in ('metal', 'plain'):
        P, N, k = w.old.get(kind, (np.zeros((0, 3, 3)), np.zeros((0, 3)), [])); m = (P[:, :, 2].min(1) > -.01) & (P[:, :, 2].max(1) < .25)
        if w.holy or w.tree is None or not m.any(): continue
        for i, sky, back in zip(k[m], *(q.reshape(-1, 3) for q in light(w, P[m].reshape(-1, 3), np.repeat(N[m], 3, 0)))):
            name, f = old[kind][2][i]; v, j = mesh[name][0], mesh[name][1][f]; v['c'][j, 3], v['e'][j, 0] = np.maximum(v['c'][j, 3], np.round(255 * np.clip(sky, 0, 1))), np.maximum(v['e'][j, 0], back)
def finish(w):
    for kind, T, N, tint, scale, shift, dim, uv, glow in w.out:
        n = np.cross(T[:, 1] - T[:, 0], T[:, 2] - T[:, 0]); l = np.linalg.norm(n, axis=1); ok = l > 1e-9
        if not ok.any(): continue
        T, n, tint, dim = T[ok], n[ok] / l[ok, None], tint[ok], dim[ok]; N = np.repeat(n[:, None], 3, 1) if N is None else N[ok]
        if uv is None: a = np.abs(n); uv = np.where((a[:, 1] > .7)[:, None, None], T[..., [0, 2]], np.where((a[:, 0] > .7)[:, None, None], T[..., [2, 1]], T[..., :2])) * scale + shift
        else: uv = np.asarray(uv)[ok]
        P = w.world(T); turn = lambda v: np.stack([v[..., 0] * w.t[0] + v[..., 2] * w.n[0], v[..., 1], v[..., 0] * w.t[1] + v[..., 2] * w.n[1]], -1); W = turn(N)
        e, g_, a, b = P[:, 1] - P[:, 0], P[:, 2] - P[:, 0], uv[:, 1] - uv[:, 0], uv[:, 2] - uv[:, 0]; D = a[:, 0] * b[:, 1] - a[:, 1] * b[:, 0]; D = np.where(np.abs(D) > 1e-12, D, 1e9)
        along, rise = (e * b[:, 1:] - g_ * a[:, 1:]) / D[:, None], (g_ * a[:, :1] - e * b[:, :1]) / D[:, None]; x = along[:, None] - W * (along[:, None] * W).sum(2, keepdims=True); long = np.linalg.norm(x, axis=2, keepdims=True)
        spare = np.where(np.abs(W[..., 1:2]) < .9, np.cross([0., 1, 0], W), [1., 0, 0]); x = np.where((long > 1e-6) & (kind not in ('plain', 'metal', 'glass', 'sign')), x / np.maximum(long, 1e-9), spare / np.linalg.norm(spare, axis=2, keepdims=True))
        hand = np.where((np.cross(W, x) * rise[:, None]).sum(2) < 0, -1, 1); o = np.zeros((len(T), 3), POINT); byte = lambda v: np.round(255 * np.clip(v, 0, 1))
        sky, back = (q.reshape(-1, 3) for q in light(w, T.reshape(-1, 3), N.reshape(-1, 3)))
        o['p'], o['n'][..., :3], o['n'][..., 3], o['t'][..., :3], o['b'][..., :3] = P, np.round(W * 127), hand * 127, np.round(x * 127), np.round(np.cross(W, x) * hand[..., None] * 127)
        o['uv'] = (0, 1) if kind in ('plain', 'metal', 'glass') else uv if kind == 'sign' else np.stack([uv[..., 0], 1 - uv[..., 1]], -1)
        o['c'][..., :3], o['c'][..., 3], o['e'][..., 0], o['e'][..., 1] = byte(np.sqrt(np.clip(tint, 0, 1)))[:, None], byte(sky * dim[:, None]), back * dim[:, None], glow
        m = P.mean(1); q = (m[:, 0] > 0) + 2 * (m[:, 2] > 0)
        for k in np.unique(q): new.setdefault(f'{kind}.near.{k}', []).append(o[q == k])

walls = []
for h, house in enumerate(place['houses']):
    for e in range(len(house['p'])):
        a, b = np.array(house['p'][(e + 1) % len(house['p'])], float), np.array(house['p'][e], float); d = b - a; L = np.hypot(*d)
        if L > 2.2 and np.hypot(*(a + d * np.clip(-(a @ d) / L ** 2, 0, 1))) < REACH: walls.append(Wall(h, e))
found = [o for w in walls for o in openings(w) if np.hypot(*w.at(o.mid)) < REACH]
print(f'{len(walls)} walls, {sum(o.door for o in found)} doors, {sum(o.low and not o.door for o in found)} windows by the ground, {sum(not o.low for o in found)} above')

# ---- how each one looks: the houses choose their colours, every window its own state
def house_dice(w, salt=0): return dice(place['houses'][w.house]['p'][0], salt)
for o in found:
    w = o.w
    if w.holy: continue
    P, N, k = w.old['plaster']; near = (np.abs(P[:, :, 2] - .03) < .004).all(1) & (N[:, 2] > .9) & (np.abs(P[:, :, 0] - o.mid) < o.half + .2).all(1) & (np.abs(P[:, :, 1] - (o.b + o.t) / 2) < (o.t - o.b) / 2 + .2).all(1)
    kind, i = ('plaster', k[near][0]) if near.any() else ('wall', w.old['wall'][2][np.abs(w.old['wall'][0][:, :, :2] - (o.mid, o.b)).sum((1, 2)).argmin()])
    name, f = old[kind][2][i]; c = (mesh[name][0]['c'][mesh[name][1][f, 0], :3] / 255.) ** 2; o.pale = c if near.any() else np.minimum(1, c * 1.06 + .03)
    if o.door: w.take(['plaster'], o.l - .16, o.r + .16, o.b - .01, o.t + .16, -IN - .005, .031)
    else: w.take(['plaster', 'wood', 'glass', 'metal', 'plain'], o.l - .205, o.r + .205, o.b - .095, o.t + .16, -.26, .115)
CLEAR = [(place_, along, y) for place_, along, y in [((-5, -10), .3, (.7, 1.7)), ((-4.7, -11.4), .3, (1.7, 2.6))]]   # the jug and the lamp on their arms (Loose.roamingDressing)
CLIMB = ((8.1, 6), (7.45, -4.4))                                                                                # the steps to the roof (CourtyardLedges)
for w in walls:
    w.busy, w.soft = [np.concatenate([np.c_[P[:, :, 0].min(1), P[:, :, 0].max(1), P[:, :, 1].min(1), P[:, :, 1].max(1)][(P[:, :, 2].max(1) > .004)] for kind, (P, _, _) in w.old.items() if (kind in ('leaf', 'prop')) == soft and kind != 'wall'] + [np.zeros((0, 4))]) for soft in (False, True)]
    w.keep = []
    for (x, z), wide, (y0, y1) in CLEAR:
        u, d = (np.array([x, z]) - w.a) @ w.t, (np.array([x, z]) - w.a) @ w.n
        if 0 < u < w.len and 0 < d < 1.2: g_ = w.land(u); w.keep.append((u - wide, u + wide, g_ + y0, g_ + y1))
    (u0, d0), (u1, d1) = [((np.array(q) - w.a) @ w.t, (np.array(q) - w.a) @ w.n) for q in CLIMB]; w.climb = (min(u0, u1), max(u0, u1)) if max(abs(d0), abs(d1)) < .2 else None
    w.open = [o for o in found if o.w is w]; w.frames = []
def clear(w, u0, u1, y0, y1, soft=False):         # is a piece of wall bare
    for a in [w.busy] + ([w.soft] if soft else []) + [np.array(w.frames + w.keep).reshape(-1, 4)]:
        if ((a[:, 0] < u1) & (a[:, 1] > u0) & (a[:, 2] < y1) & (a[:, 3] > y0)).any(): return False
    return True
for w in walls:                                   # tall narrow windows, in pairs where the wall has room
    q = house_dice(w, 2); arch, rise, rows = q() < .72, .5 + .25 * q(), []
    for o in w.open:
        if o.door: w.frames.append((o.l - .33, o.r + .33, o.b - .1, o.t + .3))
    if w.holy: w.frames += [(o.l - .33, o.r + .33, o.b - .1, o.t + .3) for o in w.open]; continue
    todo = [o for o in w.open if not o.door]; done = [o for o in w.open if o.door]
    for o in todo:
        o.tone = .94 + .12 * dice((*w.at(o.mid, 0), o.b), 1)(); column = dice((*w.at(o.mid, 0), 0), 2); two = column() < .55; made = None
        others = [(p.l - .33, p.r + .33, p.b - .1, p.t + .3) for p in todo if p is not o and not hasattr(p, 'done')]
        if not (w.climb and w.climb[0] - .4 < o.mid < w.climb[1] + .4) and not os.environ.get('NOCUT'):
            for pair, more in ((True, .36), (True, .16), (False, .42), (False, .28), (False, .14)):
                if pair and not two: continue
                half = .395 + .03 * column(); t = o.b + max(o.t - o.b, 1.34) + more; mids = (o.mid - half - .12, o.mid + half + .12) if pair else (o.mid,); u0, u1 = mids[0] - half - .33, mids[-1] + half + .33
                if u0 < .12 or u1 > w.len - .12 or not clear(w, u0, u1, o.b + .2, t + .25) or any(a < u1 and b > u0 and c < t + .3 and d > o.b - .1 for a, b, c, d in others): continue
                new_ = []
                for m in mids: p = Opening(); p.__dict__.update(o.__dict__); p.l, p.r, p.t, p.arched, p.rise = m - half, m + half, t, arch, rise; p.shape(); new_.append(p)
                if carve(w, o, [p.line for p in new_]): made = new_; break
        o.done = True; made = made or [o]
        for i, p in enumerate(made): p.jamb = {-1: True if i == 0 else None, 1: True if i == len(made) - 1 else .24}; p.from_, p.to = -9 if i == 0 else o.mid + .004, 99 if i == len(made) - 1 else o.mid - .004; p.sill = (made[0].l - .2, made[-1].r + .2) if i == 0 else None; p.pair = len(made) > 1; done.append(p)
        w.frames.append((made[0].l - .33, made[-1].r + .33, o.b - .1, made[0].t + .27))
    w.open = done
for w in walls:
    if w.holy: continue
    q = house_dice(w, 1); irons, wooden, bars_ = [IRON[int(q() * len(IRON))] for _ in 'ab'], (.72, .70, .64) if q() < .7 else (.20, .12, .07), (.035, .035, .035) if q() < .6 else (.62, .61, .57)
    for o in w.open:
        r = dice((*w.at(o.mid, 0), o.b)); o.fine, o.iron = o.low, bars_
        if o.door:
            o.jamb, o.from_, o.to, o.sill = {-1: True, 1: True}, -9, 99, None; frame(o, r)
            how, c = r(), IRON[int(r() * len(IRON))] if r() < .5 else irons[0]
            if how < .45: gate(o, r, c)
            elif how < .68:                       # louvred leaves down to the ground
                c = np.asarray(c) * (.94 + .12 * r()); w.take(['wood', 'metal'], o.l - .01, o.r + .01, o.b - .02, o.t + .01, -.245, -.1); w.put('plain', flat(o.line, -.032), c * .42, dim=.6); step(o, -.016, o.l, o.r)
                for s in (1, -1): hang(o, s, 0, -.03, c)
                if o.arched: w.put('plain', flat(inset(o.line[2:], .006), -.024), c * .95)
            else: panelled(o, r)
            lantern(o); continue
        paint = irons[1] if r() < .2 else irons[0]; how = r(); o.turn = {1: 0, -1: 0}; o.state = 'shut' if how < .45 else 'open' if how < .88 else 'bare'; o.barred = o.low or r() < .3
        if o.state == 'open':
            for s in (1, -1): o.turn[s] = 180 if o.low else (180, 172, 120, 95, 60, 25)[int(r() * 6)]
            if r() < .35: o.turn[1 if r() < .5 else -1] = 0
            for s in (1, -1):                     # on the pier between two there is no room for a leaf, and by the ground none may stand out
                u0, u1 = (o.l - o.half - .02, o.l - .02) if s > 0 else (o.r + .02, o.r + o.half + .02)
                if w.climb and w.climb[0] - .9 < o.mid < w.climb[1] + .9 and o.turn[s]: o.turn[s] = 180   # flat on the wall by the way up
                if o.jamb[-s] is not True: o.turn[s] = 0 if o.low else min(o.turn[s], 95)
                elif u0 < .05 or u1 > w.len - .05 or not np.all([(w.busy[:, 0] > u1) | (w.busy[:, 1] < u0) | (w.busy[:, 2] > o.spring) | (w.busy[:, 3] < o.b + .2)]): o.turn[s] = 0
            if not max(o.turn.values()): o.state = 'shut'
        o.paint = paint = np.asarray(paint) * o.tone; frame(o, r); window(o, r, paint, wooden)

# ---- the numbers of the houses (OpenStreetMap, addr:housenumber, in the metres of the game) and the signs of the streets
RABBI_ARYE = [(50.1, 9.5, 1), (45.5, 10, 3), (41.7, 10.4, 5), (37.6, 10.8, 9), (33.4, 11.3, 11), (29.3, 11.7, 13), (25.7, 12.1, 15), (21.9, 12.5, 17), (18.4, 12.8, 19), (14.8, 13.2, 21), (5.2, 15.1, 23), (-7, 16.2, 25), (-18.9, 17.3, 27), (-38, 22.3, 29), (15.9, 5.5, 4)]
EINAYIM = [(-4.4, -65.7, 10), (-5.4, -43.2, 14), (-5.6, -35.8, 16), (-4.7, -20.2, 18), (-5.1, -14.3, 20), (-5.8, -6, 22), (-6.3, 1.1, 24)]
MAZKERET_MOSHE = [(-27.3, -38.9, 14), (-28.1, -30, 16), (-28.7, -24.5, 18), (-28.9, -9.7, 20), (-29.2, -4.2, 22), (-29.7, 2.9, 24), (-30, 7.4, 26), (-30.3, 13, 28), (-31.3, 30.1, 32)]
TAVOR = [(41.6, 38.1, 5), (34.4, 39, 7), (29.7, 39.5, 9), (21.2, 40.6, 11), (16, 41.2, 13), (8.5, 42.2, 15), (-10.9, 43.9, 17), (-26.5, 44.9, 19), (-36.9, 39.3, 24)]
SIGNS = [('new einayim', -6.9, 8.0), ('einayim', -4.4, -24.6), ('arye', -4.4, 15.7), ('new arye', 15.6, 13), ('arye', -28.2, 18.1), ('shirizli', 26.5, 6.9), ('hanetziv', 4.3, 44.2)]   # texts from photographs of the real ones; the city changes them since 2025, so here two are new and the others not yet
def nearest(x, z, far):                           # the wall a point of the map belongs to
    best = None
    for w in walls:
        q = np.array([x, z]) - w.a; u, d = q @ w.t, q @ w.n
        if -.8 < u < w.len + .8 and abs(d) < far and (best is None or abs(d) < best[0]): best = (abs(d), w, min(max(u, .3), w.len - .3))
    return best and best[1:]
for w in walls:
    for o in w.open:
        wide = o.half + .02; w.frames.append((o.l - (wide if o.turn[1] > 90 else 0) - .02, o.r + (wide if o.turn[-1] > 90 else 0) + .02, o.b, o.spring)) if not o.door and not w.holy else None
    w.doors = sorted((o for o in w.open if o.door), key=lambda o: o.mid)
    for o in w.doors: w.take(['plain'], o.r + .235, o.r + .425, o.b + 1.545, o.b + 1.675, -.001, .016)          # the plates without a number
    w.free = [(o.mid + a, o.mid + b, o.b - .8, o.b + 2.3) for o in w.doors if at_opening(o) for a, b in ((-2.6, -1.1), (.55, 2.95))]; w.frames += w.free   # here the signs of the opening hang, upright and wide, and nothing shows behind them
def room(w, u, y, wide, high, soft=True): return wide + .05 < u < w.len - wide - .05 and clear(w, u - wide, u + wide, y - high, y + high, soft) and not any(w.covered(u + s, y) for s in (-wide, wide)) and not (w.climb and w.climb[0] - .3 < u + wide and u - wide < w.climb[1] + .3)
def hold(w, u, y, wide, high): w.frames.append((u - wide, u + wide, y - high, y + high))
hung = []
for name, x, z in SIGNS:
    w, u = nearest(x, z, 1.5) or (None, 0); tries = sorted((abs(i) * .1 + 1.5 * abs(j) * .08, i * .1, 2.62 + j * .08) for i in range(-28, 29) for j in range(-2, 14)); spot = w and next(((u + i, w.land(u + i) + j) for _, i, j in tries if room(w, u + i, w.land(u + i) + j, .36, .2, False)), None)
    if not spot: print('no room for the sign', name, x, z); continue
    new_plate(w, *spot, *SHEET[name]) if name.startswith('new') else plate(w, *spot, .62, .281, *SHEET[name], 512, 232, .02 * (dice((x, z))() - .5)); hold(w, *spot, .40, .22); hung.append((name, w.house, w.edge, *np.round(w.at(spot[0]), 1)))
count = {}
for street in (RABBI_ARYE, EINAYIM, MAZKERET_MOSHE, TAVOR):
    by = {}
    for x, z, n in street:
        spot = nearest(x, z, 3)
        if spot: by.setdefault(id(spot[0]), (spot[0], []))[1].append((spot[1], n))
    for w, numbers in by.values():                # every number to the door it is nearest to, in the order of the lane
        pairs, left = [], list(numbers)
        while True:
            free = [(abs(o.mid - q[0]), i, q) for i, o in enumerate(w.doors) for q in left if all((o.mid - w.doors[j].mid) * (q[0] - k[0]) > 0 for j, k in pairs)]
            if not free or min(free)[0] > 7: break
            _, i, q = min(free); o = w.doors[i]; pairs.append((i, q)); left.remove(q)
            spot = next(((u, y) for u, y in ((o.r + .47, o.b + 1.72), (o.l - .47, o.b + 1.72), (o.r + .62, o.b + 1.72), (o.l - .62, o.b + 1.72), (o.mid, o.t + .44)) if room(w, u, y, .1, .07, False)), None)
            if spot: number(w, *spot, q[1]); hold(w, *spot, .12, .09); count[q[1]] = count.get(q[1], 0) + 1
        for u, n in left:                         # its door is not on this wall: the number hangs where the map has it
            y = next(((u + s, w.land(u) + v) for v in (1.9, 2.1, 2.3) for s in (0, .3, -.3, .6, -.6, 1, -1) if room(w, u + s, w.land(u) + v, .12, .1, False)), None)
            if y: number(w, *y, n); hold(w, *y, .12, .09); count[n] = count.get(n, 0) + 1
print('signs', hung); print('numbers', sorted(count.items()))

# ---- what the lanes carry on their walls
seen = lambda w: not w.holy and np.hypot(*w.at(w.len / 2)) < REACH - 4 and not w.covered(w.len / 2, w.land(w.len / 2) + 2) and w.len > 3
START = (-4, 6)
rich = lambda w: math.dist(w.at(np.clip((START - w.a) @ w.t, 0, w.len)), START) < 30     # the walls that are met first carry most
made = {}
def note(k, w, u, y): made.setdefault(k, []).append((*np.round(w.at(u, 0), 1).tolist(), round(float(y), 1), round(math.atan2(w.n[0], w.n[1]), 2)))   # x, z, height and the way one looks at it
def bare(w, u, y0, y1, wide=.08):                 # may a pipe run up here: it may cross cables, and nothing else
    return .1 < u < w.len - .1 and clear(w, u - wide, u + wide, y0, y1) and not (w.climb and w.climb[0] - .3 < u + wide and u - wide < w.climb[1] + .3) and not any(w.covered(u, y) for y in (y0 + 1, y1))
for w in walls:
    w.line, w.high = None, w.top + place['houses'][w.house]['rim'] - .25
    if not seen(w): continue
    r = dice((*w.at(0, 0), *w.at(w.len, 0)), 3); g_ = min(w.land(.3), w.land(w.len - .3)); roof = w.top + place['houses'][w.house]['rim']; P = w.old.get('metal', (np.zeros((0, 3, 3)),))[0]
    lo, hi = P.min(1), P.max(1); wire = (hi[:, 0] - lo[:, 0] > 1.2) & (hi[:, 1] - lo[:, 1] < .03) & (lo[:, 1] > g_ + 2) & (hi[:, 2] < .05); r_ = r()
    if roof - g_ > 3.4 and (r_ < .8 or rich(w)):
        way = route(w, r, g_ + 2.75 + .35 * r(), g_ + 2.5, min(g_ + 4.4, roof - .3)); climbs = w.climb and (w.climb[0] - .4, w.climb[1] + .4)
        way = [q for q in way if not (climbs and q[0] < climbs[1] and q[1] > climbs[0])]
        if way:
            if wire.any():                        # the single wire that was here, whatever it was cut into
                y = (lo[wire, 1].min() - .2, hi[wire, 1].max() + .2); thin = (hi[:, 1] - lo[:, 1] < .03) & (lo[:, 1] > y[0]) & (hi[:, 1] < y[1]) & (hi[:, 2] < .05) & (lo[:, 2] > -.01)
                for i in w.old['metal'][2][thin]: name, f = old['metal'][2][i]; gone[name][f] = True
                w.old['metal'] = tuple(q[~thin] for q in w.old['metal'])
            bundle(w, r, way, 3 + rich(w) + int(r() * 3), [BLACK, (.05, .042, .034), BLACK, BLACK, WHITE if r() < .5 else BLACK, (.16, .15, .14)]); w.line = way; note('cables', w, way[0][0], way[0][2])
            if r() < .5: q = way[int(r() * len(way))]; u = max(q[0] + .1, .7); coil(w, u, q[2], r); note('coils', w, u, q[2])   # not at the corner, one would look behind it
for w in walls: rain(w, dice((*w.at(0, 0), *w.at(w.len, 0)), 6))
def over(w, u): return next((q[2] for q in w.line or [] if q[0] <= u <= q[1]), None)
def held(w, u, y, wide, high): return room(w, u, y, wide, high) and not any(q[0] < u + wide and q[1] > u - wide and q[2] - .15 < y + high and q[2] + .06 > y - high for q in w.line or [])
for w in walls:
    if not seen(w): continue
    r = dice((*w.at(0, 0), *w.at(w.len, 0)), 4); roof = w.top + place['houses'][w.house]['rim']; low = lambda u: w.land(u)
    for o in w.doors:                             # by a door: boxes for letters, and the meters
        y, n = o.b + 1.45, 2 + int(r() * 3)
        for s in (1, -1) if r() < .5 else (-1, 1):
            mid = (o.r + .42 if s > 0 else o.l - .42) + s * .145 * n
            if roof - o.g > 4.5 and held(w, mid, y, .15 * n, .22): letters(w, mid - .145 * (n - 1), y, n, r); hold(w, mid, y, .15 * n + .03, .26); note('letter boxes', w, mid, y); break
    places = [o.mid + s * (o.half + .7 + .3 * k) for o in w.doors for k in range(6) for s in (1, -1)] + [w.len * k / 11 for k in range(1, 11)]
    for _ in range((r() < .7 or bool(w.doors)) + (rich(w) and r() < .6)):
        u = next((u for u in places if held(w, u, low(u) + 1.15, .27, .38)), None)
        if u is not None:
            y = low(u) + 1.05 + .2 * r(); u0, u1, y0, y1 = cabinet(w, u, y, r); hold(w, u, y, .27, .38); note('meters', w, u, y); top = over(w, u)
            for k in range(1 + int(r() * 3)):
                v = u + .05 * (k - 1); end = top or min(roof - .2, low(u) + 3)
                if bare(w, v, y1 + .12, end, .02): pipe(w, v, y1, end - .03, r, .012, (.40, .41, .40) if k else (.55, .54, .49), False)
    if r() < .75:                                 # water, low by the ground
        u = next((u for u in (places if r() < .7 else places[::-1]) if held(w, u + .1, low(u) + .35, .2, .28)), None)
        if u is not None: water(w, u, low(u), r); hold(w, u + .1, low(u) + .35, .2, .28); note('water', w, u, low(u) + .3)
    for k in range(int(r() * 2.4) + rich(w)):     # drains and rain pipes, sunk half into the wall
        spots = [u for u in np.arange(.15, w.len - .1, .1) if bare(w, u, low(u) + .02, w.high)]
        if not spots: continue
        u = spots[int(r() * len(spots))]; c = WHITE if r() < .4 else (.17, .23, .29) if r() < .45 else GREY if r() < .6 else (.30, .20, .13); bent = r() < .6 and bare(w, u, low(u) + .02, low(u) + .4, .3); pipe(w, u, low(u) + (.32 if bent else -.1), w.high + .05 if r() < .5 else roof - 1.1, r, .049, c); note('drains', w, u, low(u) + 1)
        if bent: foot(w, u, low(u) + .13, 1 if r() < .5 else -1, .048, c)
        w.frames.append((u - (.25 if bent else .07), u + (.25 if bent else .07), low(u), roof))
    if r() < (.8 if rich(w) else .45):            # a pair of thin pipes along the wall, that turns down at one end
        way = [q for q in route(w, r, w.land(1) + 2.4, w.land(1) + 2.2, min(w.land(1) + 3.6, roof - .4)) if not any(p[0] < q[1] and p[1] > q[0] and abs(p[2] - q[2] - .04) < .2 for p in w.line or []) and not (w.climb and q[0] < w.climb[1] + .4 and q[1] > w.climb[0] - .4)]; run = []
        for q in way: run = run + [q] if run and run[-1][1] == q[0] and run[-1][2] == q[2] else [q]
        if len(run) > 1 or run and run[0][1] - run[0][0] > 1:
            a, b, y = run[0][0], run[-1][1], run[0][2]; c = WHITE if r() < .6 else (.30, .36, .42); note('pipes along', w, a, y)
            for k in range(1 + int(r() * 2)): T, N = tube([(a, y + .05 * k, .026), (b, y + .05 * k, .026)], .016, 3); w.put('plain', T, c, N)
            for u in (a + .02, b - .02):
                if bare(w, u, low(u) + .05, y - .04, .03): pipe(w, u, low(u) + .02, y + .01, r, .017, c, False); break
            w.frames.append((a, b, y - .04, y + .10))
    for k in range(int(r() * (2.7 if rich(w) else 1.8))):   # coolers, over the heads of people
        u = next((u for u in [w.len * q for q in (r(), r(), r(), r(), r(), r(), r(), r())] for h in (2.75, 3.6, 4.4, 5.2, 6) if low(u) + h < roof - .5 and held(w, u, low(u) + h, .52, .34) and setattr(w, 'h', h) is None), None)
        if u is None: continue
        y, s = low(u) + w.h, 1 if r() < .5 else -1; line = over(w, u + s * .48); cooler(w, u, y, s, line if line and line < y - .2 else y - .7, r); hold(w, u, y, .52, .34); note('coolers', w, u, y)
    for k in range(int(r() * 2.4) + rich(w)):
        u, y = w.len * r(), 2.2 + .6 * r()
        if held(w, u, low(u) + y, .12, .12): vent(w, u, low(u) + y, r); hold(w, u, low(u) + y, .12, .12); note('vents', w, u, low(u) + y)
for w in walls:                                   # lines over the lane to the house across, high enough for the longest jump
    if not seen(w): continue
    r = dice((*w.at(0, 0), *w.at(w.len, 0)), 5)
    if r() > .45: continue
    u, y = w.len * (.2 + .6 * r()), w.land(w.len / 2) + 4.3 + 1.2 * r(); x = w.at(u, 0); best = None
    for v in walls:
        if v is w or v.n @ w.n > -.8 or not seen(v): continue
        d = ((v.a - x) @ v.n) / (w.n @ v.n); q = x + w.n * d; t = (q - v.a) @ v.t
        if 2 < d < 11 and .4 < t < v.len - .4 and (best is None or d < best[0]): best = (d, v)
    mid = x + w.n * (best[0] / 2 if best else 0)
    if not best or (3 < mid[0] < 10 and -6.5 < mid[1] < 8) or not bare(w, u, y - .1, y + .1) or y > min(w.top, best[1].top) - .2: continue
    for k in range(1 + int(r() * 3)): across(w, (u + .05 * k, y + .04 * k, .01), (u + .5 * (r() - .5), y + .5 * (r() - .5), best[0] - .01), .12 + .25 * r(), .008)
    note('lines over the lane', w, u, y)
print('on the walls', {k: len(v) for k, v in made.items()}, len(lit), 'lanterns')

for w in walls:
    relight(w)
    if w.out: finish(w)
for name in sorted(set(new) | {k for k in mesh if gone[k].any()}):
    p, f = mesh.get(name, [np.zeros(0, POINT), np.zeros((0, 3), '<u4')]); keep = f[~gone[name]] if name in gone else f; used = np.zeros(len(p), bool); used[keep] = True; place_ = np.cumsum(used) - 1
    p, f = p[used], place_[keep] if len(keep) else keep
    if name in new: o = np.concatenate(new[name]); one, i = np.unique(o.reshape(-1).view('V44'), return_inverse=True); p, f = np.concatenate([p, one.view(POINT)]), np.concatenate([f, i.reshape(-1, 3) + len(p)])
    mesh[name] = [p, f]
mesh = {k: mesh[k] for k in sorted(mesh)}
# ---- what must hold, or nothing is written
faults = []
for w in walls:
    if w.holy and {kind for kind, *_ in w.out} - {'sign', 'metal'}: faults.append(f'more than a sign on the place of worship, house {w.house}')
    for kind, T, *_ in w.out:
        low_ = T[:, :, 1].min(1) < np.array([w.land(min(max(u, 0), w.len)) for u in T[:, :, 0].mean(1)]) + 2; far = T[:, :, 2].max(1); m = low_ & (far > PROUD + .0005)
        for t in T[m]:
            u, y, d = t.mean(0)
            if not any(o.sill and o.sill[0] - .01 < u < o.sill[1] + .01 and o.b - .1 < y < o.b + .01 for o in w.open if not o.door): faults.append(f'{kind} stands out {t[:, 2].max():.3f} m at house {w.house} edge {w.edge}, u {u:.2f}, y {y:.2f}')
        for u0, u1, y0, y1 in w.keep:             # the arms of the jug and the lamp
            if ((T[:, :, 0].min(1) < u1) & (T[:, :, 0].max(1) > u0) & (T[:, :, 1].min(1) < y1) & (T[:, :, 1].max(1) > y0) & (far > (PROUD if kind == 'plaster' else .012))).any(): faults.append(f'{kind} at the jug or the lamp, house {w.house}')
        for u0, u1, y0, y1 in w.free:             # its stones and the wall itself may be there
            if kind not in ('plaster', 'wall') and ((T[:, :, 0].min(1) < u1) & (T[:, :, 0].max(1) > u0) & (T[:, :, 1].min(1) < y1) & (T[:, :, 1].max(1) > y0)).any(): faults.append(f'{kind} behind the plates of the opening, house {w.house}')
        if w.climb and kind != 'plaster' and ((T[:, :, 0].min(1) < w.climb[1]) & (T[:, :, 0].max(1) > w.climb[0]) & (far > PROUD)).any(): faults.append(f'{kind} on the climb, house {w.house}')   # plaster: the sills that were there
for o in found:                                   # no old door shows behind a new one
    if o.door and not o.w.holy and ((np.abs(o.w.old['wood'][0][:, :, 0] - o.mid) < o.half).all(1) & (np.abs(o.w.old['wood'][0][:, :, 1] - (o.b + o.t) / 2) < (o.t - o.b) / 2 + .01).all(1)).any(): faults.append(f'an old door behind the new one, house {o.w.house} edge {o.w.edge}')
for o, far in lit:                                # tools/lamps.py takes points within 5 mm for one body
    if far < .005: faults.append(f'iron touches the glass of a lantern, house {o.w.house} edge {o.w.edge}')
was, now = sum(before.values()), sum(len(f) for _, f in mesh.values())
if now - was > LIMIT: faults.append(f'{now - was} new triangles')
if faults: sys.exit('\n'.join(sorted(set(faults))[:20]) + f'\n{len(faults)} faults, nothing written')
print(f'{was} -> {now} triangles ({now - was:+}), {len(before)} -> {len(mesh)} pieces')
open(out, 'wb').write(pack(mesh))
if os.environ.get('WHERE'):
    for k, v in made.items(): print(k, *v)
