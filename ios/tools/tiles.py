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

if len(sys.argv) > 1 and sys.argv[1] != '--sketch':
    s = SIDE * 2
    o = Image.new('RGB', (11 * s, 8 * s))
    plain, paint = (Image.open(ASSETS / f'{k}.imageset/{k.lower()}2.png') for k in ('TilePlain', 'TilePainted'))
    for x in range(0, o.width, plain.width):
        for y in range(0, o.height, plain.height): o.paste(plain, (x, y))
    for i in range(11):
        for j in range(8):
            if i in (0, 10) or j in (0, 7): o.paste(paint, (i * s, j * s))
    o.save(sys.argv[1])


def sketch(path):
    """Every screen on the ceramic, in Hebrew and English, upright and on its side, drawn from the ready pictures.
    A sketch to look at, not the app: the words are the catalog's, the sizes are a phone's (390x844, and on its side)."""
    from PIL import ImageFont
    he = json.loads((ASSETS.parent / 'Localizable.xcstrings').read_text())['strings']
    word = lambda en, lang: en if lang == 'en' else he[en]['localizations']['he']['stringUnit']['value']
    serif = lambda n, lang: ImageFont.truetype('/usr/share/fonts/truetype/noto/NotoSerifHebrew-Bold.ttf' if lang == 'he' else '/usr/share/fonts/truetype/dejavu/DejaVuSerif-Bold.ttf', n)
    plain2 = Image.open(ASSETS / 'TilePlain.imageset/tileplain2.png')
    paint2 = Image.open(ASSETS / 'TilePainted.imageset/tilepainted2.png')
    peek2 = Image.open(ASSETS / 'CatPeek.imageset/catpeek2.png')

    def card(w, h, side):
        """Ceramic as Style.swift lays it: whole tiles, a painted border, a cobalt line inside it."""
        o = Image.new('RGB', (w, h), (92, 79, 61))
        across, down = max(3, round((w - 8) / side)), max(3, round((h - 8) / side))
        tw, th = (w - 8) / across, (h - 8) / down
        for x in range(across):
            for y in range(down):
                box = (4 + round(x * tw), 4 + round(y * th), 4 + round((x + 1) * tw), 4 + round((y + 1) * th))
                if x in (0, across - 1) or y in (0, down - 1):
                    o.paste(paint2.resize((box[2] - box[0], box[3] - box[1])), box[:2])
                else:
                    block = plain2.crop(((x % 4) * 64, (y % 4) * 64, (x % 4 + 1) * 64, (y % 4 + 1) * 64))
                    o.paste(block.resize((box[2] - box[0], box[3] - box[1])), box[:2])
        ImageDraw.Draw(o).rectangle((4 + tw + 2, 4 + th + 2, w - 6 - tw, h - 6 - th), outline=COBALT, width=2)
        return o

    def text(o, xy, en, lang, size, color=COBALT, anchor='mm'):
        ImageDraw.Draw(o).text(xy, word(en, lang), font=serif(size, lang), fill=color, anchor=anchor, direction='rtl' if lang == 'he' else 'ltr')

    def button(o, box, en, lang, main):
        d = ImageDraw.Draw(o)
        d.rounded_rectangle(box, 14, fill=COBALT if main else (255, 255, 255), outline=TURQUOISE if main else COBALT, width=2)
        text(o, ((box[0] + box[2]) / 2, (box[1] + box[3]) / 2), en, lang, 30, WHITE if main else COBALT)

    def menu(lang, w=700, h=880, side=64, cat=True):
        o = Image.new('RGB', (w, h), (28, 40, 66))
        o.paste(card(w - 80, h - 160, side), (40, 110))
        if cat:
            c = peek2.resize((204, 148))
            o.paste(c, ((w - 204) // 2, 110 - 104), c)
        if w > h:  # on its side: two columns, as MenuView lays it
            text(o, (300, 240), 'Paused', lang, 52)
            for i, en in enumerate(('Stick', 'Swipes', 'Tilt')):
                x = 110 + i * 130
                button(o, (x, 330, x + 122, 410), en, lang, i == 0)
            button(o, (560, 190, w - 110, 270), 'Keep going', lang, True)
            button(o, (560, 300, w - 110, 375), 'From the start', lang, False)
            button(o, (560, 405, w - 110, 480), 'To the city map', lang, False)
            return o
        text(o, (w / 2, 250), 'Paused', lang, 56)
        button(o, (140, 330, w - 140, 420), 'Keep going', lang, True)
        button(o, (140, 450, w - 140, 530), 'From the start', lang, False)
        for i, en in enumerate(('Stick', 'Swipes', 'Tilt')):
            x = 140 + i * ((w - 280) // 3)
            button(o, (x + 4, 560, x + (w - 280) // 3 - 4, 640), en, lang, i == 0)
        button(o, (140, 670, w - 140, 750), 'To the city map', lang, False)
        return o

    def place(lang):
        o = Image.new('RGB', (700, 560), (150, 170, 190))
        sign = card(600, 200, 32); o.paste(sign, (20, 20))
        text(o, (320, 90), 'Jerusalem Cat', lang, 58)
        text(o, (320, 155), 'Where to today?', lang, 32, (92, 79, 61))
        o.paste(card(660, 300, 48), (20, 230))
        text(o, (350, 330), 'Free roaming', lang, 52)
        button(o, (170, 410, 530, 490), 'Off we go', lang, True)
        return o

    def loading(lang):
        o = Image.new('RGB', (700, 560), (168, 196, 214))
        o.paste(card(640, 170, 28), (30, 60))
        text(o, (350, 145), 'Jerusalem Cat', lang, 64)
        d = ImageDraw.Draw(o)
        d.rounded_rectangle((140, 400, 560, 470), 35, fill=WHITE, outline=COBALT, width=2)
        text(o, (350, 435), 'Jerusalem is waking up', lang, 32)
        return o

    def lesson(lang):
        o = Image.new('RGB', (700, 360), (150, 170, 190))
        o.paste(card(560, 220, 36), (70, 70))
        text(o, (350, 180), 'Push ahead to run', lang, 40)
        return o

    panels = [menu('en'), menu('he'), place('en'), place('he'), loading('en'), loading('he'), lesson('en'), lesson('he'),
              menu('en', 1100, 620, 40, cat=False), menu('he', 1100, 620, 40, cat=False)]
    sheet = Image.new('RGB', (2340, 2900), (240, 240, 240))
    spots = [(0, 0), (720, 0), (1440, 0), (1440, 580), (0, 900), (720, 900), (1440, 1160), (1440, 1540), (0, 2200), (1180, 2200)]
    for panel, at in zip(panels, spots):
        sheet.paste(panel, at)
    sheet.save(path)


if len(sys.argv) > 2 and sys.argv[1] == '--sketch':
    sketch(sys.argv[2])
