# pigeons.py : the pigeons of the roofs -> Data/Places/pigeons.things
#   python3 ios/tools/pigeons.py
# A feral rock dove, 32 cm long, in three coats: blue-bar, dark, and red-bar. 0 is the hip, 13 cm over the ground, and they look to -z.
# For each coat: stand.<coat>, on its feet with folded wings; fly.<coat>; and flap.<coat>.<stage>, the right wing at each stage of a beat. The legs are one piece for all.
import numpy as np
from sculpt import Body, globe, tube, write
from plumage import Bird, mix, step

STAGES, SIZE = 10, 2                                                       # the app draws them at half their size, as it did the first ones
COATS = [dict(body=[.135, .160, .205], wing=[.300, .335, .395], bar=[.016, .017, .021], head=[.062, .076, .100], neck=([.030, .105, .070], [.105, .050, .110])),
         dict(body=[.050, .054, .064], wing=[.066, .069, .078], bar=[.012, .012, .015], head=[.030, .034, .044], neck=([.022, .070, .050], [.070, .034, .075])),
         dict(body=[.250, .185, .150], wing=[.430, .350, .290], bar=[.165, .060, .035], head=[.200, .110, .080], neck=([.110, .090, .055], [.150, .060, .070]))]
birds = Bird()

def head(b, at, down):                                                     # on its neck: a small round head with a thin bill and a white swelling over it
    x, y, z = at; b.ball(0, (x, y, z), (.0165, .0172, .0215), -.12, melt=.007); b.ball(0, (x, y + .004, z + .004), (.0145, .0150, .0175), melt=.005)
    b.cone(0, (x, y - .003, z - .016), (x, y - .006 - down * .4, z - .0285), .0062, .0035, 1.05, melt=.004); b.cone(0, (x, y - .006 - down * .4, z - .0285), (x, y - .0105 - down, z - .0385), .0030, .0013, 1.1, melt=.002)
    for s in (1, -1): b.ball(0, (x + s * .0028, y + .0018, z - .0235), (.0030, .0028, .0050), .35, melt=.0015); b.dent((x + s * .0178, y + .0035, z - .0062), (.0042, .0038, .0040), melt=.0015)
def eyes(at):
    x, y, z = at
    for s in (1, -1): birds.add(globe((x + s * .0128, y + .0035, z - .0062), (.0041, .0041, .0041), 14, 10), (.62, .16, .035), 0, .85); birds.add(globe((x + s * .0150, y + .0035, z - .0064), (.0023, .0021, .0021), 10, 8), (.003, .003, .003), 0, 1.0)

def body(k, coat, flying):
    c0, wing, bar, dark, (green, plum) = (np.array(coat[n]) for n in ('body', 'wing', 'bar', 'head', 'neck')); name = 'fly' if flying else 'stand'; birds.begin(f'plume.{name}.{k}'); b = Body(.010)
    # the line of the back: chest, rump, and the end of the tail
    chest, rump, end = [np.array(v) for v in (((0, .000, -.050), (0, .006, .055), (0, .012, .165)) if flying else ((0, .030, -.040), (0, -.008, .052), (0, -.046, .168)))]; along = (rump - chest) / np.linalg.norm(rump - chest); up = np.array([0, along[2], -along[1]])
    b.cone(0, chest, rump, .049, .030, 1.02, melt=.016); b.ball(0, chest + [0, -.010, -.008], (.047, .046, .050), melt=.014)
    top = np.array([0, .020, -.138]) if flying else np.array([0, .140, -.080]); mid = (chest + top) / 2 + ([0, .004, 0] if flying else [0, .006, -.010])
    b.cone(0, chest + [0, .008, -.012], mid, .040, .0240, melt=.014); b.cone(0, mid, top + [0, -.008, .006], .0240, .0160, melt=.010); head(b, top, .000 if flying else .001)
    if not flying:
        for s in (1, -1):                                                    # the folded wing, a shield on the side, and its long feathers that cross over the tail
            b.cone(0, chest + [s * .036, .006, .004], rump + [s * .026, .010, .000], .024, .0190, .52, melt=.0035); b.cone(0, rump + [s * .029, .010, -.010], end + [s * .008, .012, -.026], .0150, .0040, .60, melt=.003)
            b.cone(0, (s * .021, -.018, .006), (s * .0215, -.082, .011), .0190, .0052, melt=.010)     # feathered thighs
    neck = lambda p: (step(.0, 1.0, ((p - chest) @ ((top - chest) / np.linalg.norm(top - chest)) - .012) / .035))
    face = lambda p: 1 - step(.026, .040, np.linalg.norm(p - top, axis=1))
    bill = lambda p: step(-.0215, -.0240, p[:, 2] - top[2] + np.abs(p[:, 1] - top[1] + .003) * .3)
    def paint(p, n):
        q = p - chest; t, h = q @ along, q @ up; c = np.repeat(c0[None], len(p), 0); L = np.linalg.norm(rump - chest)
        if not flying:                                                       # the shield of the wing, its two bars, and the dark ends of the long feathers
            side = step(.020, .027, np.abs(p[:, 0]) + np.maximum(0, h) * .28) * step(-.016, -.009, h) * step(.000, .012, t); c = mix(c, wing, side)
            for at, wide in ((L * .70, .0075), (L * 1.03, .0085)): c = mix(c, bar, side * np.exp(-((t - at + h * .55) / wide) ** 6))
            c = mix(c, bar * 1.6, step(L * 1.22, L * 1.32, t) * step(-.008, .000, h + (t - L) * .03) * step(.0045, .008, np.abs(p[:, 0])))
        elif k == 0: c = mix(c, [.52, .52, .52], np.exp(-((t - L * .86) / .020) ** 4) * step(.010, .020, h))                          # the pale rump, seen only in flight
        shine = .5 + .5 * np.sin(p[:, 1] * 95 + p[:, 2] * 60 + np.abs(p[:, 0]) * 40); c = mix(c, mix(np.repeat(green[None], len(p), 0), plum, shine), neck(p)); c = mix(c, dark, face(p)); c = mix(c, [.035, .034, .036], bill(p))
        return mix(c, [.62, .60, .57], bill(p) * step(-.0010, .0008, p[:, 1] - top[1]) * step(-.031, -.028, p[:, 2] - top[2]))         # the white swelling
    low, high = (-.07, -.08, -.19), (.07, .19, .19); birds.skin(b, paint, low, high, .0026, 8200, .55, lambda p: np.maximum(bill(p) * .45, neck(p) * (1 - face(p)) * .38), .0095); eyes(top)
    # the tail: twelve feathers in a low roof, closed on the ground and open in the air, with a dark band before their ends
    for i in range(12):
        t = (i - 5.5) / 5.5; a = t * (.46 if flying else .10); root = rump + along * .012 + [t * .012, .004 - abs(t) * .004, 0]; L = np.linalg.norm(end - root) * (1 - .06 * abs(t)); way = np.array([np.sin(a), 0, 0]) + (end - rump) / np.linalg.norm(end - rump) * np.cos(a) - [0, .10 * abs(t) ** 2, 0]
        u = np.linspace(0, 1, 9); line = root + way * (L * u)[:, None] - np.array([0, .0007 * abs(i - 5.5), 0]); q = tube(line, lambda _: .0007, 6, wide=.0125 / .0007 * np.clip(np.sin(np.pi * np.clip(.10 + u * .87, 0, 1)), 0, 1) ** .4)
        K = np.append(np.repeat(u, 6), 1); c = mix(np.repeat((c0 * 1.12)[None], len(K), 0), bar, np.exp(-((K - .86) / .085) ** 4)); birds.add(q, c, .25, 0, .006)
    birds.end()

def wings(k, coat):                                                          # the right wing, spread, then bent at the shoulder and the wrist for each stage of a beat
    wing, bar, c0 = (np.array(coat[n]) for n in ('wing', 'bar', 'body')); long = .30; own = Bird()
    def paint(t, u, up):
        c = mix(np.repeat(wing[None], len(t), 0), [.55, .56, .58], (up < 0) * .7); c = mix(c, bar * 1.7, (t > .5) * step(.55, .8, u) * .9); return mix(c, bar, (t < .52) * np.maximum(np.exp(-((u - .80) / .10) ** 4), np.exp(-((u - .36) / .09) ** 4)) * (up > 0))
    own.wings('w', long, .078, paint); _, p, n, uv, e, c, f = own.pieces[0]
    turn = lambda v, a: np.stack([v[:, 0] * np.cos(a) - v[:, 1] * np.sin(a), v[:, 0] * np.sin(a) + v[:, 1] * np.cos(a), v[:, 2]], 1)
    for s in range(STAGES):
        ph = s / STAGES * 2 * np.pi; arm, hand = .16 + .98 * np.sin(ph), .62 * np.sin(ph - 1.15); fold = .40 * max(0, np.cos(ph))      # on its way up the hand bends down and back
        w = step(.34, .62, p[:, 0] / long); wrist = np.array([long * .46, 0, -.02]); q = p - wrist; q = turn(q, w * hand); C, S = np.cos(w * fold), np.sin(w * fold); q = np.stack([q[:, 0] * C - np.maximum(0, q[:, 2]) * 0 - q[:, 2] * S * .3, q[:, 1], q[:, 2] * C + q[:, 0] * S], 1) + wrist
        m = turn(turn(n, w * hand), np.full(len(n), arm)); birds.pieces.append((f'plume.flap.{k}.{s}', turn(q, np.full(len(q), arm)) + [.030, .016, -.030], m, uv, e, c, f))

def legs():
    birds.begin('plume.legs'); red = np.array([.36, .075, .060]); floor = -.1315
    for s in (1, -1):
        ankle = np.array([s * .0225, floor + .0045, .004]); birds.add(tube([(s * .0215, -.074, .011), (s * .022, -.095, .012), ankle], lambda t: .0033 - .0005 * t, 8), red, 0, .12, 1)
        for a, L in ((0, .031), (.55, .026), (-.55, .026), (np.pi, .017)):
            d = np.array([np.sin(a), 0, -np.cos(a)]); birds.add(tube([ankle, ankle + d * L * .45 + [0, .0010, 0], ankle + d * L * .85 + [0, -.0022, 0]], lambda t: .0027 - .0008 * t, 7), red, 0, .12, 1); birds.add(tube([ankle + d * L * .85 + [0, -.0020, 0], ankle + d * L + [0, -.0030, 0]], lambda t: .0014 * (1 - t * .8), 5), (.03, .028, .028), 0, .3, 1)
    birds.end()

if __name__ == '__main__':
    for k, coat in enumerate(COATS): body(k, coat, False); body(k, coat, True); wings(k, coat)
    legs(); pieces = [(a[0], a[1] * SIZE, *a[2:]) for a in birds.pieces]
    print(', '.join(f'{a[0]} {len(a[6])}' for a in pieces if a[0].count('.') < 3 or a[0].endswith('0.0')), 'faces', write(pieces, 'pigeons') // 1000, 'KB packed')
