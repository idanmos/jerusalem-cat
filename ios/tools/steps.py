"""The steps of the climb, up the west wall of the kitten's house -> Data/Places/steps.things

    python3 ios/tools/steps.py [Places/roaming.mesh]        (needs what loose.py needs)

Where the cat stands comes from World/CourtyardLedges.swift and from nowhere else: every top here is drawn at
exactly that height and size, so run this again when a number there changes. The street's own mesh throws its
shade on the steps. Four structural finishes and one batch of wall decorations.
In this file x runs to the right as one looks at the wall, y up, z out of the wall.
Measured from, in cm: an outdoor unit of an air conditioner 78..83 x 54 x 26..33 (Tadiran). A stone slab on carved
consoles is how the houses of Jerusalem carry a small balcony (jerudesign.org, bracket supports). The canopy's
sheet, its iron frame and all the other sizes are judged, not measured.
"""
import re, sys
from types import SimpleNamespace
import numpy as np
from workshop import *

SWIFT = open(f'{HERE}/../JerusalemCat/World/CourtyardLedges.swift').read()
TOPS = [(k, *map(float, v.split(','))) for k, v in re.findall(r'Top\(\.(\w+),\s*([-\d., ]+)\)', SWIFT)]      # kind, along, height, depth, width, thickness
ORIGIN = np.array([*map(float, re.search(r'origin = V2\(([^)]*)\)', SWIFT)[1].split(','))]); ALONG = unit(np.array([*map(float, re.search(r'along = simd_normalize\(V2\(([^)]*)\)', SWIFT)[1].split(','))]))
OUT = np.array([ALONG[1], -ALONG[0]]); TURN = np.array([[-ALONG[0], 0, OUT[0]], [0, 1, 0], [-ALONG[1], 0, OUT[1]]]); PLACE = (TURN, np.array([ORIGIN[0], 0, ORIGIN[1]]))
STREET, PARAPET = -.10, .24                                # the paving at the foot of the wall; how thick the wall is at the roof
# along the wall: where a console finds solid stone, clear of the doors and the windows. The first slab sits over the doorway that court.py closes
CONSOLES = {2.00: [1.70, 2.30], 5.66: [5.385, 5.935], 8.26: [8.25, 8.67]}

def paint(r, g, b): c = np.array([r, g, b]); return np.where(c < .04045, c / 12.92, ((c + .055) / 1.055) ** 2.4)     # a colour as it is seen -> as light
DRESSED, HEWN = [.893, .849, .567], [.813, .772, .509]     # the tints of the window frames and of the wall itself
RUST, IRON = [.21, .085, .035], [.055, .052, .050]
stone = lambda seed=0: worn(DRESSED, grain=.16, size=5, dirt=.62, grime=(.20, .16, .10), edge=[1, .96, .72], edges_=.55, streak=.30, seed=seed)
iron = lambda seed=0: worn(IRON, grain=.3, size=16, dirt=.3, edge=RUST, edges_=.8, seed=seed)

def ringed(x0, x1, z, outline): return moulding([(x0, 0, 0), (x0, 0, z), (x1, 0, z), (x1, 0, 0), (x0, 0, 0)], outline, .07)
def level(x0, x1, z0, z1, y, up, cell=.07):
    x, z = (np.linspace(a, b, max(1, int(np.ceil((b - a) / cell))) + 1) for a, b in ((x0, x1), (z0, z1))); p = np.stack([np.tile(x[:, None], len(z)), np.full((len(x), len(z)), y), np.tile(z, (len(x), 1))], -1); e = np.zeros(p.shape[:2]); e[[0, -1]] = 1; e[:, -1] = 1; return grid(p, UP * up, e)
def bolts(t, spots, r=.007, seed=0):
    for p, way in spots: t.add('metal', pipe([np.asarray(p) - np.asarray(way) * .002, np.asarray(p) + np.asarray(way, float) * .005], r, 6), iron(seed))

def bench(t, x, y, depth, width, thick):
    """Three hewn stones and two dressed slabs. The one with the tile is cut flat."""
    low, top = STREET - .06, y - .11; cut = [x - width / 2 + .03, x - .215, x + .215, x + width / 2 - .03]
    for i, picture in enumerate([(.442, .488, .615, .618), (.328, .335, .485, .455), (.425, .028, .632, .152)]):
        a, b = cut[i] + .003 * (i > 0), cut[i + 1] - .003 * (i < 2); q = block(((a + b) / 2, (low + top) / 2, .40), (b - a, top - low, .80), .009, .045)
        if i != 1:                                         # split with a chisel: a drafted margin, and a belly in between
            u = np.minimum(np.minimum(q.p[..., 0] - a, b - q.p[..., 0]), np.minimum(top - q.p[..., 1], .5)); belly = soft(.022, .060, u) * (q.p[..., 2] > .79); q.p[..., 2] += belly * (.006 + .020 * noise(q.p * 13, 30 + i))
            n = np.cross(q.p[:, 1] - q.p[:, 0], q.p[:, 2] - q.p[:, 0]); n = unit(n)[:, None]; q.n = np.where((q.n[..., 2:] > .99) & (belly[..., None] > 0), unit(q.n * .35 + n), q.n)
        t.add('wall', q, worn(HEWN, grain=.10, dirt=.6, grime=(.20, .16, .10), edge=[1, .95, .72], edges_=.4, seed=i), about=picture)
    t.add('wall', block((x, (low + top) / 2, .385), (width - .08, top - low - .004, .77), .004), [.20, .17, .12], about=(.442, .488, .615, .618))      # what is seen in the joints
    for a, b, k in ((x - width / 2, x + .118, 1), (x + .122, x + width / 2, 2)): t.add('plaster', block(((a + b) / 2, y - .055, depth / 2), (b - a, .11, depth), .010, .07), stone(k), scale=.5, about=None)

def console(t, x, y, seed):
    curve = smooth([(.500, -.052), (.478, -.082), (.418, -.108), (.330, -.132), (.245, -.172), (.170, -.236), (.112, -.300), (.060, -.336), (.004, -.345)], 17); line = [(-.06, 0), (.505, 0), (.505, -.040), (.492, -.052), *curve, (-.06, -.345)]
    t.add('plaster', cutout(line, .125, .007, .032), stone(seed), scale=.5, m=np.array([[0, 0, -1.], [0, 1, 0], [1, 0, 0]]), at=(x, y, 0))
    t.add('plaster', block((x, y - .013, .262), (.155, .026, .530), .005, .06), stone(seed + 1), scale=.5)
def slab(t, x, y, depth, width, thick, along):
    """One dressed slab with a drip under its lip, on carved consoles."""
    under = [(-.075, -.222), (-.060, -.222), (-.052, -.214), (-.044, -.200), (-.030, -.190), (-.022, -.188), (-.022, -.178), (-.006, -.178), (0, -.172)]; rim_ = [(0, -.172), (0, -.120), (0, -.060), (0, -.009), (-.009, 0)]
    a, b = x - width / 2, x + width / 2; up = lambda q: q.moved((0, y, 0)); t.add('plaster', up(ringed(a, b, depth, [*under, *rim_[1:]])), stone(int(along * 9)), scale=.5)
    t.add('plaster', level(a + .009, b - .009, .009, depth - .009, y, 1), stone(int(along * 9)), scale=.5).add('plaster', level(a + .075, b - .075, .075, depth - .075, y - .222, -1), stone(3), scale=.5)
    for i, u in enumerate(CONSOLES[along]): console(t, -u, y - .222, 40 + i)

def sheet(x0, x1, z0, z1, y, seed, tint):
    """Ribbed tin: broad flats at the height the cat stands on, narrow grooves between them that lead the rain out."""
    n = round((x1 - x0) / .115); pitch = (x1 - x0) / n; line = [(x0, 0)]
    for i in range(n): c = x0 + (i + .5) * pitch; line += [(c - .017, 0), (c - .008, -.008), (c + .008, -.008), (c + .017, 0)]
    line = np.array([*line, (x1, 0)]); z = np.linspace(z0, z1, 15); parts = []; at = lambda p, dy: np.stack([np.full(len(z), p[0]), np.full(len(z), y + p[1] + dy), z], 1)
    for p, q, m, k in edges(line[::-1], sharp=60):
        for dy, s in ((0, 1), (-.003, -1)): parts.append(grid(np.stack([at(p, dy), at(q, dy)]), np.stack([np.broadcast_to([v[0] * s, v[1] * s, 0], (len(z), 3)) for v in (m, k)])))
        for w, s in ((z0, -1), (z1, 1)): parts.append(grid([[(p[0], y + p[1], w), (q[0], y + q[1], w)], [(p[0], y + p[1] - .003, w), (q[0], y + q[1] - .003, w)]], [0, 0, s], np.ones((2, 2))))
    for p, s in ((line[0], -1), (line[-1], 1)): parts.append(grid(np.stack([at(p, 0), at(p, -.003)]), [s, 0, 0], np.ones((2, len(z)))))
    paint_ = worn(tint, grain=.20, size=7, dirt=.35, grime=(.17, .13, .09), edge=RUST, edges_=.8, seed=seed); under = worn([.27, .25, .22], grain=.3, size=9, dirt=.45, grime=RUST, seed=seed + 1)
    def look(p, n, e, sky):
        c = paint_(p, n, e, sky); c = mix(c, [.62, .60, .52], .10 + .22 * noise(p * [6, 3, 1.6], seed + 2))                                # chalked by the sun
        c = mix(c, RUST, .85 * soft(.62, .80, noise(p * [21, 5, 4], seed + 3)) * soft(-.0005, -.006, p[..., 1] - y)); return np.where(n[..., 1:2] < -.3, under(p, n, e, sky), c)
    return join(parts), look
def valance(x0, x1, z, y, seed, tint):                     # a strip of tin along the front, cut in rounds as the old ones are
    n = round((x1 - x0) / .09); x = np.linspace(x0, x1, n * 5 + 1); k = np.arange(len(x)) % 5 / 5; low = -.182 - .034 * np.sqrt(np.clip(1 - (2 * k - 1) ** 2, 0, 1)); v = np.array([0, .25, .5, .75, .93, 1])[:, None]
    p = np.stack([np.tile(x, (6, 1)), y - .004 + (low + .004) * v, np.full((6, len(x)), z)], -1); e = np.zeros(p.shape[:2]); e[-1] = 1; back = p - [0, 0, .004]; ends = lambda i, s: grid(np.stack([p[:, i], back[:, i]]), [s, 0, 0]); d = np.gradient(p[-1], axis=0); m = unit(np.cross([0, 0, 1.], d)) * [-1, -1, 1]; m *= -np.sign(m[:, 1:2] + 1e-9)
    paint_ = worn(tint, grain=.16, size=8, dirt=.3, grime=(.17, .13, .09), edge=RUST, edges_=1.0, streak=.35, seed=seed)
    def look(p, n, e, sky): c = paint_(p, n, e, sky); return mix(c, [.62, .60, .52], .08 + .18 * noise(p * [7, 9, 1], seed + 2))
    return join([grid(p, [0, 0, 1.], e), grid(back, [0, 0, -1.], e), grid(np.stack([p[-1], back[-1]]), np.stack([m, m]), np.ones((2, len(x)))), grid(np.stack([p[0], back[0]]), UP), ends(0, -1), ends(-1, 1)]), look
def canopy(t, x, y, depth, width, thick, seed):
    tint = [paint(.20, .45, .47), paint(.47, .24, .17), paint(.25, .40, .30)][seed % 3]; a, b = x - width / 2, x + width / 2
    t.add('plain', *sheet(a, b, 0, depth, y, seed * 7, tint)).add('plain', *valance(a, b, depth + .0065, y, seed * 7 + 3, tint)).add('plain', block((x, y - .0135, depth - .010), (width - .004, .003, .028), .0005, .2), tint); rail = y - .012 - .0175      # the tin along the front is folded back over the frame
    for s in (a + .06, b - .06):
        t.add('metal', bar((s, rail, .004), (s, rail, depth - .006), .035, .035, cell=.2), iron(seed)); foot = np.array([s, y - .60, .014]); hand = np.array([s, rail - .012, depth * .72])
        t.add('metal', pipe([foot + [0, -.035, 0], foot, foot + [0, .012, .010], (foot + hand) / 2, hand - [0, .012, .014], hand, hand + [0, .001, .05]], [.013, .011, .011, .011, .011, .011, .012], 9), iron(seed + 1))
        t.add('metal', block((s, y - .605, .004), (.070, .150, .008), .002), iron(seed + 2)).add('metal', block((s, rail - .01, .004), (.075, .10, .008), .002), iron(seed + 2))
        bolts(t, [((s + dx, y - .605 + dy, .008), (0, 0, 1)) for dx in (-.022, .022) for dy in (-.052, .052)], seed=seed)
    for z in (.022, depth * .5, depth - .024): t.add('metal', bar((a + .012, rail, z), (b - .012, rail, z), .028, .028, cell=.25), iron(seed + 3))

def cooler(t, x, y, depth, width, thick):
    """An outdoor unit on two wall brackets, under a sheet that keeps the sun off. The cat stands on the sheet."""
    q = lambda *p: np.array([x + p[0], y + p[1], p[2]]); case = worn(paint(.84, .82, .74), grain=.08, size=9, dirt=.55, grime=(.20, .15, .10), edge=RUST, edges_=.35, streak=.45, seed=61); dark, zinc = [.020, .022, .024], worn([.40, .39, .36], grain=.2, size=14, dirt=.4, grime=RUST, edge=RUST, edges_=.8, streak=.3, seed=62)
    for s in (-1, 1):
        u = s * .475
        for a, b in ((q(u, -.585, .001), q(u, -.585, .836)), (q(u, -.57, .016), q(u, -.012, .016)), (q(u, -.57, .821), q(u, -.012, .821)), (q(u, -.020, .001), q(u, -.020, .836))): t.add('metal', bar(a, b, .030, .030, cell=.2, up=UP if abs((b - a)[1]) < .1 else np.array([0, 0, 1.])), zinc)
        t.add('metal', bar(q(u + s * .013, -.565, .79), q(u + s * .013, -.060, .03), .005, .025, up=np.array([0, 1., 0])), zinc); bolts(t, [(q(u, v, .031), (0, 0, 1)) for v in (-.50, -.29, -.09)], .008)
    for z in (.555, .765): t.add('metal', bar(q(-.475, -.556, z), q(.475, -.556, z), .032, .030, cell=.25), zinc)
    top = [block(q(0, -.0015, depth / 2), (width, .003, depth), .001, .07), block(q(0, -.0195, depth - .0015), (width, .036, .003), .001, .07)] + [block(q(s * (width / 2 - .0015), -.0195, depth / 2), (.003, .036, depth), .001, .07) for s in (-1, 1)]
    t.add('plain', join(top), worn(paint(.72, .70, .63), grain=.22, size=6, dirt=.4, grime=(.19, .13, .08), edge=RUST, edges_=.9, streak=.3, seed=63))
    t.add('plain', block(q(0, -.285, .658), (.84, .49, .36), .012, .06), case)
    for s, z in product((-1, 1), (.555, .765)): t.add('plain', block(q(s * .30, -.5355, z), (.10, .014, .05), .003), dark)
    face = np.array([[1., 0, 0], [0, 0, 1], [0, -1, 0]]).T; face = np.stack([[1., 0, 0], [0, 0, 1.], [0, -1., 0]], 1); mid = q(-.125, -.287, .838)      # a wheel's axis turned out of the wall
    t.add('plain', turned([(0, .0012), (.206, .0012), (.206, 0), (0, 0)], 36), dark, m=face, at=mid).add('plain', turned([(.203, 0), (.234, 0), (.2335, .010), (.228, .020), (.220, .0235), (.212, .021), (.206, .012), (.203, 0)], 44), case, m=face, at=mid)
    for i in range(3):
        a, r = np.linspace(0, 1.45, 8) + i * 2.0944, np.linspace(.040, .192, 6)[:, None]; w = np.linspace(-1, 1, 8); p = np.stack([r * np.cos(a + (r - .04) * 1.6), .0125 + .0075 * w * (1 - .3 * r / .19) + 0 * r, r * np.sin(a + (r - .04) * 1.6)], -1); n = np.cross(np.gradient(p, axis=1), np.gradient(p, axis=0)); n *= np.sign(n[..., 1:2]); t.add('plain', grid(p, n) + grid(p - [0, .0015, 0], -n), [.055, .058, .062], m=face, at=mid)
    t.add('plain', turned([(0, .004), (.043, .004), (.043, .018), (.036, .023), (.020, .026), (0, .0265)], 20), [.05, .052, .056], m=face, at=mid)
    guard = worn(paint(.74, .73, .67), grain=.1, dirt=.3, edge=RUST, seed=64)
    for r in (.052, .090, .128, .166): t.add('plain', ring(mid + [0, 0, .0300], [0, 0, 1], r, .0019, 30, 4), guard)
    for i in range(6): a = i * np.pi / 6 + .2; c = np.array([np.cos(a), np.sin(a), 0]); t.add('plain', pipe([mid - c * .219 + [0, 0, .021], mid - c * .205 + [0, 0, .0275], mid + c * .205 + [0, 0, .0275], mid + c * .219 + [0, 0, .021]], .0022, 5), guard)
    t.add('plain', block(q(.300, -.320, .8495), (.216, .232, .0265), .006, .05), case)                                                               # the cover of the taps and wires: the tile sits on it
    for a, b in (((.1555, -.285, .8382), (.003, .46, .0012)), ((.300, -.150, .8382), (.20, .003, .0012))): t.add('plain', block(q(*a), b, .0003), dark)
    t.add('plain', block(q(.300, -.098, .8388), (.105, .022, .002), .0006), paint(.16, .27, .42))
    for s, z0, z1 in ((-1, .505, .815),): t.add('plain', block(q(s * .4203, -.285, .66), (.002, .41, z1 - z0), .0005), dark); [t.add('plain', block(q(s * .4228, -.285, z), (.006, .415, .006), .001), case) for z in np.arange(z0 + .012, z1, .024)]
    t.add('plain', block(q(0, -.285, .4775), (.78, .42, .002), .0005), dark); [t.add('plain', block(q(0, v, .4745), (.785, .006, .006), .001), case) for v in np.arange(-.48, -.08, .032)]
    foam, copper = worn(paint(.80, .78, .72), grain=.25, size=20, dirt=.4, seed=65), [.50, .27, .13]
    for v, r, drop in ((-.405, .0165, 0), (-.455, .0125, -.012)):
        t.add('metal', pipe([q(.415, v, .655), q(.432, v, .655)], .010, 8), copper).add('plain', pipe(smooth([q(.430, v, .652), q(.445, v, .625), q(.447, v + .004, .52), (q(.446, v + .012, .34)), q(.440, -.385 + drop * 2, .12), q(.436, -.372 + drop * 2.2, .03), q(.436, -.372 + drop * 2.2, -.012)], 22), r, 9), foam)
    t.add('plain', turned([(0, 0), (.048, 0), (.046, .006), (.034, .010), (0, .010)], 20), foam, m=face, at=q(.436, -.384, 0)).add('plain', pipe(smooth([q(.405, -.27, .60), q(.440, -.30, .52), q(.444, -.34, .30), q(.420, -.25, .05), q(.415, -.24, -.01)], 16), .0042, 6), [.03, .03, .032])
    t.add('plain', pipe(smooth([q(.05, -.525, .60), q(.05, -.60, .585), q(.055, -.632, .47), q(.10, -.628, .20), q(.13, -.618, .03), q(.13, -.617, -.01)], 18), .0085, 8), worn(paint(.62, .61, .58), grain=.2, dirt=.3))

def tile(t, x, y, z, behind, inside=False):
    """A glazed tile with a paw, as the street signs of the city are made, 17 cm. behind: how far its middle is from what holds it; mortar fills the rest."""
    m = turn(UP, np.pi) if inside else np.eye(3); at = np.array([x, y, z]) + m @ [0, 0, max(0, .004 - behind)]; put = lambda q, c, g: t.add('plain', q, c, m=m, at=at, gain=g); white, blue = worn(paint(.98, .92, .78), grain=.05, size=30, dirt=.15), worn(paint(.025, .31, .34), grain=.16, size=24, dirt=.1)
    if behind > .007: put(block((0, 0, -.0055 - (behind - .006) / 2), (.156, .156, behind - .005), .001), [.42, .37, .28], 1.0)
    put(block((0, 0, 0), (.17, .17, .012), .0025), white, 1.55); s = np.array([(-1, -1), (1, -1), (1, 1), (-1, 1)]) * .0695; put(Part([[(*s[i], .0068) for i in k] for k in ((0, 1, 2), (0, 2, 3))], np.tile([0, 0, 1.], (2, 3, 1))), blue, 1.45); a = np.linspace(0, 2 * np.pi, 21)
    for u, v, w, h in ((-.51, .08, .16, .21), (-.2, .42, .16, .23), (.2, .42, .16, .23), (.51, .08, .16, .21), (0, -.32, .39, .3)):
        o = np.stack([.078 * (u + w * np.cos(a)), .078 * (v + h * np.sin(a)), np.full(21, .0076)], 1); c = np.array([.085 * u, .085 * v, .0076]); put(Part([[c, o[i], o[i + 1]] for i in range(20)], np.tile([0, 0, 1.], (20, 3, 1))), white, 1.55)
TILES = {k: re.sub(r'inside \? (\S+) : ([\d.]+)', r'(\1 if inside else \2)', place) for kinds, place in re.findall(r'case ((?:\.\w+(?:, )?)+): point\((.+?)\)(?=\n| //)', SWIFT) for k in re.findall(r'\w+', kinds)}
def tile_at(kind, along, height, depth, inside=False):     # CourtyardLedges.tile, read from there: along the wall, up, out
    u, z, y = eval(TILES[kind], {'t': SimpleNamespace(along=along, height=height, depth=depth), 'inside': inside}); return u, y, z

def lantern(t):
    """An original hexagonal iron lantern hanging from a scrolled wall bracket."""
    along, depth, height = map(float, re.search(r'let lantern = point\(([^)]*)\)', SWIFT)[1].split(','))
    at = np.array([-along, height, depth])
    frame = worn(paint(.20, .145, .085), edge=[.31, .19, .075], edges_=.55, seed=93)
    t.add('plain', block((-along, height + .16, .018), (.098, .215, .054), .01), frame)
    arm = [[0, .218, -depth], [0, .303, -.09], [0, .314, 0], [0, .262, .018], [0, .21, 0]]
    t.add('plain', pipe(smooth(at + arm, 18), .014, 7), frame)
    t.add('plain', turned([(0, -.158), (.115, -.137), (.118, -.118), (0, -.118)], 6), frame, at=at)
    t.add('plain', turned([(0, .105), (.145, .105), (.145, .126), (.039, .207), (.023, .229), (0, .229)], 6), frame, at=at)
    t.add('plain', turned([(0, -.121), (.094, -.121), (.117, .111), (0, .111)], 6),
          paint(.94, .79, .53), glow=1.1, at=at)
    for angle in np.arange(6) * np.pi / 3:
        ray = np.array([np.cos(angle), 0, np.sin(angle)])
        t.add('plain', pipe([at + ray * .094 - [0, .127, 0], at + ray * .118 + [0, .115, 0]], .011, 6), frame)

def trellis(t):
    """Dress the sealed arch under the first slab without changing the playable ledges."""
    rng = np.random.default_rng(481)
    enamel = worn(paint(.035, .39, .41), grain=.18, edge=[.15, .14, .06], edges_=.35, seed=23)
    center = np.array([-1.509, 1.60, .033])

    # A fixed, shuttered niche with a fanlight. The sill ends above the bench.
    # This is original courtyard set dressing, not a surveyed historic door.
    timber = paint(.045, .315, .34)
    patina = paint(.29, .54, .51)
    brass = worn(paint(.73, .51, .23), dirt=.23, grain=.25, seed=13)
    for i in range(10):
        x = (i - 4.5) * .076
        wood = worn(timber * (.78 + .28 * np.sin(i * 3.8)), grain=.44, size=18,
                    grime=(.016, .029, .031), edge=patina, edges_=.52, streak=.35, seed=62 + i)
        t.add('plain', block((center[0] + x, 1.083, .008), (.074, .988, .028), .004, .049), wood)
    rail = worn(timber * .72, grain=.3, grime=(.02, .04, .04), edge=patina, edges_=.52, seed=52)
    for x in (-.37, 0, .37):
        t.add('plain', block((center[0] + x, 1.077, .035), (.051, 1.053, .023), .004, .052), rail)
    for y in (.57, .71, 1.395):
        t.add('plain', block((center[0], y, .048), (.795, .053, .023), .006, .05), rail)
        for x in (-.365, -.18, 0, .18, .365):
            pin = np.array([center[0] + x, y, .057])
            t.add('plain', pipe([pin, pin + [0, 0, .009]], .008, 7), brass)
    for x in (-.19, .19):
        for side in (-1, 1):
            t.add('plain', block((center[0] + x + side * .132, 1.05, .024), (.016, .57, .016), .004, .06), rail)
            t.add('plain', block((center[0] + x, 1.05 + side * .285, .024), (.28, .016, .016), .004, .06), rail)

    def arc(angle, scale):
        return center + scale * np.array([.39 * np.cos(angle), .395 * np.sin(angle), 0])

    # Recessed, nearly black glass lets the fan read against sunlit limestone.
    fan = [arc(a, 1)[:2] for a in np.linspace(0, np.pi, 25)]
    t.add('plain', cutout(fan, .022, .002), paint(.045, .115, .136), at=(0, 0, .006))
    for scale in (1, .45):
        t.add('plain', pipe([arc(a, scale) for a in np.linspace(0, np.pi, 25)], .015, 7), enamel)
    for a in np.linspace(0, np.pi, 9):
        t.add('plain', pipe([arc(a, .45), arc(a, 1)], .011, 6), enamel)
    for y in (0, -.13):
        t.add('plain', pipe([center + [x, y, 0] for x in (-.39, .39)], .016, 7), enamel)
    for x in np.linspace(-.39, .39, 7):
        t.add('plain', pipe([center + [x, y, 0] for y in (-.13, 0)], .012, 6), enamel)

    def blade(base, angle, length, width, tint):
        """Fold a leaf or petal along its midrib, with the front facing the street."""
        u = np.array([np.cos(angle), np.sin(angle), .18])
        v = np.array([-u[1], u[0], 0])
        mid = base + u * length * .48
        tip = base + u * length
        faces = [[base, tip, mid + v * width - [0, 0, .009]],
                 [base, mid - v * width - [0, 0, .009], tip]]
        normals = [unit(np.cross(b - a, c - a)) for a, b, c in faces]
        # Model both sides of the thin blade so the underside catches bounced light.
        faces += [triangle[::-1] for triangle in faces]
        normals += [-n for n in normals]
        t.add('plain', Part(faces, np.repeat(np.array(normals)[:, None], 3, axis=1)), tint)

    # A shallow wall planter sits on the bench, clear of its landing edge.
    foot = np.array([center[0] + .39, dict((k, h) for k, _, h, *_ in TOPS)['bench'], .046])
    pot = turned([(0, 0), (.081, 0), (.107, .125), (.12, .13), (.12, .16),
                  (.112, .166), (.096, .164), (.094, .149), (0, .149)], 20)
    t.add('plain', pot, worn(paint(.66, .32, .19), grain=.3, seed=91),
          m=np.diag([1., 1., .55]), at=foot)
    t.add('plain', turned([(0, 0), (.093, 0), (.093, .002), (0, .002)], 20),
          paint(.18, .12, .07), at=foot + [0, .149, 0])
    stem = paint(.27, .30, .10)
    # Shorter stems spill out of the same planter, away from the jumping line.
    for a in np.linspace(-.85, 2.9, 12):
        top = foot + [.18 * np.cos(a), .25 + .15 * np.sin(a), .068]
        t.add('plain', pipe([foot + [0, .15, 0], top], .003, 4), stem)
        for _ in range(6):
            blade(top, a + rng.uniform(-1.8, 1.8), rng.uniform(.052, .129), .038,
                  paint(.32, .42, .14) * rng.uniform(.45, 1.25))
        if 0 < a < 2.7:
            for _ in range(7):
                bud = top + rng.uniform(-.039, .039, 3) + [0, .02, .04]
                t.add('plain', pipe([top, bud], .0025, 4), stem)
                for angle in np.arange(5) * np.pi * .4:
                    blade(bud, angle, .027, .015, paint(.87, .16, .11) * rng.uniform(.54, 1.12))
    for start, stop, offset in ((0, 1, 0), (.25, .61, -.16), (.47, .93, .15)):
        points = []
        # Start each side shoot on the parent vine.
        if start > 0:
            points.append(center + [.39 + .063 * np.sin(14 * start), 1.66 * start - 1.09, .038])
        for i, s in enumerate(np.linspace(start, stop, int(43 * (stop - start)))):
            x = .39 + .063 * np.sin(14 * s) + offset * (s - start) / (stop - start)
            x -= 2.65 * max(s - .71, 0)
            p = center + [x, 1.66 * s - 1.09, .038]
            points.append(p)
            for side in (0, np.pi):
                blade(p, side + rng.uniform(-1, 1), rng.uniform(.066, .135), .031,
                      paint(.29, .385, .16) * rng.uniform(.48, 1.5))
            if i % 14 == 9:
                for _ in range(6):
                    bud = p + rng.uniform(-.052, .052, 3) * [1, 1, .2] + [0, 0, .033]
                    t.add('plain', pipe([p, bud], .0025, 4), stem)
                    for a in np.arange(5) * np.pi * .4:
                        blade(bud, a, .032, .015, paint(.81, .21, .20) * rng.uniform(.62, 1.1))
        t.add('plain', pipe(points, .008, 5), stem)

def climb():
    t = Thing('steps'); n = 0
    for kind, along, h, depth, width, thick in TOPS:
        x = -along
        if kind == 'bench': bench(t, x, h, depth, width, thick)
        elif kind == 'sill': slab(t, x, h, depth, width, thick, along)
        elif kind == 'canopy': canopy(t, x, h, depth, width, thick, n); n += 1
        elif kind == 'condenser': cooler(t, x, h, depth, width, thick)
        for inside in (False, True)[:1 + (kind == 'roof')]: u, y, z = tile_at(kind, along, h, depth, inside); tile(t, -u, y, z, abs(z - {'bench': .80, 'sill': depth, 'canopy': depth + .0065, 'condenser': .8628, 'roof': 0}[kind]) if not inside else -PARAPET - z, inside)
    return t
def street(file):                                          # what stands round the climb and keeps the sky from it, in this file's own frame
    raw = zlib.decompress(open(file, 'rb').read(), -15); n = struct.unpack_from('<I', raw, 4)[0]; heads = [struct.unpack_from('<24s4I6f', raw, 8 + 64 * i) for i in range(n)]; at = 8 + 64 * n
    p = np.frombuffer(raw, DOT, sum(h[2] for h in heads), at)['p'].astype(float); index = np.frombuffer(raw, '<u4', sum(h[4] for h in heads), at + 44 * len(p)); tris = []
    for h in heads:
        if h[0].split(b'.')[0] in (b'leaf', b'grass', b'hill', b'glass'): continue
        q = (p[index[h[3]:h[3] + h[4]].reshape(-1, 3) + h[1]] - PLACE[1]) @ TURN; tris.append(q[(np.abs(q[..., 0].mean(1) + 5) < 30) & (np.abs(q[..., 2].mean(1)) < 26)])
    return np.concatenate(tris)

if __name__ == '__main__':
    t = climb()
    niche = Thing('niche')
    trellis(niche)
    lantern(niche)
    walls = street(sys.argv[1] if len(sys.argv) > 1 else f'{HERE}/../Data/Places/roaming.mesh')
    sky = t.sky(None, np.concatenate([walls] + [part.p for _, part, *_ in niche.parts]))
    shade = niche.sky(None, np.concatenate([walls] + [part.p for _, part, *_ in t.parts]))
    made = t.pieces(sky, 1.0, (.09, .05), PLACE) + niche.pieces(shade, 1.0, (.09, .05), PLACE)
    print(pack(made, 'steps'), 'bytes', *(f'{n} {len(f)}' for n, _, f in made)); s = np.concatenate([a.ravel() for a in [sky]]); print('sky seen', np.percentile(s, [10, 50, 90]).round(2))
