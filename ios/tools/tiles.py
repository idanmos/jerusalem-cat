"""The ceramic of the menus, as on the street signs of the Old City: a painted tile for the border, plain glazed ones for the middle, and the cat that looks over the top.

    python3 tools/tiles.py [picture to look at.png]

Idan chose this design on Dec 31. The pattern is our own. SwiftUI only lays the ready pictures side by side (`Ceramic` in App/Style.swift).
"""
import json, math, sys
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw

ASSETS = Path(__file__).parent.parent / 'JerusalemCat/Assets.xcassets'
COBALT, TURQUOISE, WHITE, RED = (24, 62, 140), (38, 150, 160), (247, 244, 234), (186, 62, 44)
SIDE, WAYS = 32, 4                       # points a tile is wide; plain tiles come four by four, so that no two neighbours are the same
rng = np.random.default_rng(4)


def painted(n):
    big = n * 4
    t = Image.new('RGB', (big, big), WHITE)
    d, c = ImageDraw.Draw(t), big / 2
    round_ = lambda x, y, r, color: d.ellipse((x - big * r, y - big * r, x + big * r, y + big * r), fill=color)
    for x in (0, big):                   # a quarter of a ring in every corner: four tiles make a whole one
        for y in (0, big):
            for r, color in ((.30, COBALT), (.20, WHITE), (.11, RED)): round_(x, y, r, color)
    for a in range(8):                   # a flower of eight petals
        long = .36 if a % 2 == 0 else .27
        petal = Image.new('L', (big, big))
        ImageDraw.Draw(petal).ellipse((c - big * .055, c - big * long, c + big * .055, c - big * .05), fill=255)
        t.paste(COBALT if a % 2 == 0 else TURQUOISE, (0, 0), petal.rotate(a * 45, Image.BICUBIC))
    round_(c, c, .08, RED); round_(c, c, .035, WHITE)
    return t.resize((n, n), Image.LANCZOS)


def glaze(im, n):
    """Light on the glass from the upper left, a tone of its own for each tile, and fine joints."""
    a = np.asarray(im).astype(float)
    y, x = np.mgrid[0:a.shape[0], 0:a.shape[1]]
    u, v, k = (x % n + .5) / n, (y % n + .5) / n, n / SIDE
    tone = rng.normal(0, .014, (a.shape[0] // n, a.shape[1] // n)).repeat(n, 0).repeat(n, 1)
    light = 1 + .05 * (1 - u - v) + tone
    edge = np.minimum(np.minimum(u, 1 - u), np.minimum(v, 1 - v)) * n
    light = np.where((edge > .5 * k) & (edge < 1.5 * k) & (u + v < 1), light * 1.05, light)
    light = np.where(edge < .5 * k, .74, light)
    return Image.fromarray(np.uint8(np.clip(a * light[..., None], 0, 255)))


def save(name, draw):
    folder = ASSETS / f'{name}.imageset'
    folder.mkdir(exist_ok=True)
    for scale in (1, 2, 3): draw(scale).save(folder / f'{name.lower()}{scale}.png', optimize=True)
    images = [{'filename': f'{name.lower()}{s}.png', 'idiom': 'universal', 'scale': f'{s}x'} for s in (1, 2, 3)]
    (folder / 'Contents.json').write_text(json.dumps({'images': images, 'info': {'author': 'xcode', 'version': 1}}, indent=2))


def peek(scale):
    im = Image.open(Path(__file__).parent / 'pictures/cat_face.png').convert('RGBA')
    im = im.crop((0, 0, im.width, int(im.height * .52)))
    return im.resize((round(im.width * 130 * scale / im.height), 130 * scale), Image.LANCZOS)


save('TilePainted', lambda s: glaze(painted(SIDE * s), SIDE * s))
save('TilePlain', lambda s: glaze(Image.new('RGB', (SIDE * s * WAYS,) * 2, WHITE), SIDE * s))
save('CatPeek', peek)

if len(sys.argv) > 1:
    s = SIDE * 2
    o = Image.new('RGB', (11 * s, 8 * s))
    plain, paint = (Image.open(ASSETS / f'{k}.imageset/{k.lower()}2.png') for k in ('TilePlain', 'TilePainted'))
    for x in range(0, o.width, plain.width):
        for y in range(0, o.height, plain.height): o.paste(plain, (x, y))
    for i in range(11):
        for j in range(8):
            if i in (0, 10) or j in (0, 7): o.paste(paint, (i * s, j * s))
    o.save(sys.argv[1])
