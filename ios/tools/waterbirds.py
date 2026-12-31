# waterbirds.py : the birds of the lakes in Gazelle Valley -> Data/Places/waterbirds.things
#   python3 ios/tools/waterbirds.py
# Ferruginous duck, drake and hen (about 40 cm), and coot (37 cm). Metres; 0 is the water, and they look to -z. Each is a body that floats, a head that turns on its neck, and a left and a right wing for flight.
# Painted in plumageSurface: color, uv0 the place in rows of feathers, uv1 how clear the feathers are, and how wet it shines.
import numpy as np
from sculpt import Body, tube, globe, unit, write
from plumage import Bird, WHITE, mix, step

birds = Bird()
def duck(name, coat, head, eye, dull):
    coat, head, back = map(np.array, (coat, head, [.050, .033, .024])); birds.begin('plume.' + name); B = lambda *a, **k: b.ball(0, *a, **k)
    # softer than a hull: a rounder breast that meets the water, a back that falls to the tail, folded wings lying on it with a step of their own
    b = Body(.012); B((0, .018, -.02), (.074, .052, .142), .03, melt=.018); B((0, .026, -.108), (.058, .050, .052), melt=.022); B((0, .032, .10), (.048, .038, .072), -.12, melt=.018); b.cone(0, (0, .044, .145), (0, .060, .208), .018, .006, 2.4, melt=.01)
    for s in (1, -1): B((s * .048, .048, .002), (.025, .034, .104), .07, s * -.05, melt=.0035); b.cone(0, (s * .034, .066, .072), (s * .011, .070, .174), .012, .0032, 1.5, melt=.004)
    def paint(p, n):
        x, y, z = np.abs(p[:, 0]), p[:, 1], p[:, 2]; top = step(.034, .052, y + x * .10 - np.maximum(0, z) * .12) * step(-.115, -.055, z); c = mix(np.repeat(coat[None], len(p), 0), back, top); c = mix(c, coat * .72, (1 - step(-.004, .012, y)) * dull)
        c = mix(c, WHITE, step(.108, .122, z) * (1 - step(.030, .042, y - (z - .12) * .24))); c = mix(c, back * .8, step(.17, .185, z) * step(.044, .052, y))
        wing = np.exp(-(((z - .01) / .105) ** 2 + ((y - .040 - .10 * np.maximum(0, z)) / .013) ** 2)) * step(.030, .052, x)   # the lower edge of the folded wing, where it lies over the flank
        mottle = .5 + .5 * np.sin(p[:, 0] * 210 + np.sin(z * 160) * 2.2) * np.sin(y * 260 + z * 90)                              # no two feathers quite the same chestnut
        return c * (1 - .30 * wing)[:, None] * (.94 + .10 * mottle)[:, None]
    birds.skin(b, paint, (-.11, -.06, -.19), (.11, .11, .24), .0036, 5200, .85, 0.0, .011); birds.end()
    birds.begin(f'plume.{name}.head'); b = Body(.009)
    # the ferruginous duck's peaked crown and steep forehead, on a neck slimmer than the breast it rises from
    b.cone(0, (0, -.05, .03), (0, .0, .010), .050, .029, melt=.02); b.cone(0, (0, -.01, .012), (0, .040, -.002), .029, .022, melt=.014); B((0, .072, -.010), (.0225, .024, .032), .12, melt=.01); B((0, .092, .002), (.015, .017, .019), .25, melt=.008)
    for s in (1, -1): B((s * .0125, .066, -.018), (.0135, .0165, .021), melt=.007); b.dent((s * .0295, .0815, -.0275), (.0085, .0050, .0062), melt=.0016)
    b.cone(0, (0, .0695, -.038), (0, .0585, -.079), .0105, .0066, 1.35, melt=.006); B((0, .0555, -.090), (.0118, .0048, .0125), .1, melt=.005); b.dent((0, .0825, -.071), (.03, .0155, .024), melt=.006)
    bill = lambda p: step(-.0395, -.0425, p[:, 2] + np.abs(p[:, 1] - .066) * .25)
    def paint(p, n): x, y, z = p.T; c = np.repeat(head[None], len(p), 0); c = mix(c, head * .35, np.exp(-((y - .012) / .008) ** 2) * .55); c = mix(c, [.10, .118, .14], bill(p)); c = mix(c, [.02, .02, .022], step(-.094, -.097, z) * (np.abs(x) < .0045)); return mix(c, [.03, .032, .036], bill(p) * np.exp(-((y - .0535 - (z + .09) * -.12) / .0012) ** 2) * .8)
    birds.skin(b, paint, (-.05, -.10, -.115), (.05, .125, .07), .0021, 4200, .30, lambda p: bill(p) * .55, .006)
    for s in (1, -1): birds.add(globe((s * .0178, .0815, -.0277), (.0056, .0056, .0058), 14, 10), eye, 0, .6); birds.add(globe((s * .0206, .0815, -.0281), (.0033, .0030, .0032), 10, 8), (.004, .004, .004), 0, 1.0)
    birds.end(); birds.wings(f'plume.{name}.wing', .27, .088, lambda t, k, up: np.where(((k > .25) & (k < .82) & (t < .93) & (k > 0) | (up < 0) & (t < .75))[:, None], WHITE, back))   # a broad white bar
def coot():
    slate, black = np.array([.030, .031, .036]), np.array([.011, .011, .013]); birds.begin('plume.coot'); b = Body(.012); B = lambda *a, **k: b.ball(0, *a, **k)
    B((0, .018, -.01), (.077, .06, .128), .02, melt=.016); B((0, .032, -.095), (.058, .054, .048), melt=.02); B((0, .026, .10), (.045, .04, .06), .08, melt=.016); b.cone(0, (0, .026, .135), (0, .018, .172), .016, .006, 1.7, melt=.009)
    for s in (1, -1): B((s * .049, .050, .008), (.027, .036, .098), .10, s * -.05, melt=.0045); b.cone(0, (s * .034, .062, .075), (s * .014, .052, .145), .012, .004, 1.4, melt=.005)
    birds.skin(b, lambda p, n: mix(np.repeat(slate[None], len(p), 0), slate * [1.5, 1.35, 1.2], step(.03, .06, p[:, 1])) * (.95 + .08 * np.sin(p[:, 0] * 200 + np.sin(p[:, 2] * 150) * 2) * np.sin(p[:, 1] * 240))[:, None], (-.11, -.06, -.17), (.11, .11, .2), .0036, 5000, .8, 0.0, .011); birds.end()
    birds.begin('plume.coot.head'); b = Body(.008); b.cone(0, (0, -.05, .03), (0, .0, .010), .050, .028, melt=.02); b.cone(0, (0, -.01, .012), (0, .04, .0), .028, .0205, melt=.014); B((0, .070, -.005), (.0195, .0215, .0265), .1, melt=.009)
    for s in (1, -1): B((s * .010, .063, -.012), (.0115, .0145, .016), melt=.006); b.dent((s * .0245, .0765, -.0175), (.007, .0042, .005), melt=.0014)
    b.cone(0, (0, .0665, -.028), (0, .0595, -.058), .0105, .0032, .74, melt=.004); B((0, .082, -.023), (.0095, .0135, .006), -.35, melt=.004)                  # the white bill goes up over the forehead
    white = lambda p: np.maximum(step(-.0295, -.0325, p[:, 2] + np.abs(p[:, 1] - .064) * .2), step(-.0225, -.0255, p[:, 2] + (p[:, 1] - .085) * -.45) * (p[:, 1] > .068) * (np.abs(p[:, 0]) < .0088))
    birds.skin(b, lambda p, n: mix(np.repeat(black[None], len(p), 0), [.80, .76, .69], white(p)), (-.045, -.10, -.08), (.045, .115, .07), .0021, 3800, .08, lambda p: white(p) * .4, .0075)
    for s in (1, -1): birds.add(globe((s * .0148, .0765, -.0177), (.0048, .0048, .005), 14, 10), (.30, .018, .010), 0, .6); birds.add(globe((s * .0174, .0765, -.0181), (.0026, .0026, .0026), 10, 8), (.004, .004, .004), 0, 1.0)
    birds.end(); birds.wings('plume.coot.wing', .30, .095, lambda t, k, up: np.where(((k > .9) & (t < .55))[:, None], WHITE, slate))                                  # a thin white edge
if __name__ == '__main__':
    duck('drake', [.108, .029, .012], [.092, .021, .010], (.70, .68, .58), 0.35); duck('hen', [.074, .033, .019], [.066, .028, .016], (.06, .032, .02), .6); coot()
    print(', '.join(f'{a[0]} {len(a[6])}' for a in birds.pieces), 'faces', write(birds.pieces, 'waterbirds') // 1000, 'KB packed')
