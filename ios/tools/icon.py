"""The app's icon, in every size that Xcode wants. Idan chose on Dec 31: one leap over Jerusalem, by day, and at sunset where the phone is dark.

    python3 tools/icon.py [picture to look at.jpg]

The cat is our own model in one pose, drawn by the previewer under a midday sun and under the game's own (`pictures/icon_cat_*.png`); sky and city are drawn here.
"""
import glob, random, sys
from pathlib import Path
from PIL import Image, ImageChops, ImageDraw, ImageEnhance, ImageFilter

HERE = Path(__file__).parent
ASSETS = HERE.parent / 'JerusalemCat/Assets.xcassets'
TV = ASSETS / 'App Icon & Top Shelf Image.brandassets'
N = 1024


DAY = [(30, 112, 200), (112, 192, 240), (214, 236, 244)]
EVENING = [(38, 28, 84), (214, 84, 60), (255, 190, 92)]


def sky(w, h, sun, stops=DAY, light=(255, 250, 225), strength=255):
    g = Image.new('RGB', (1, h))
    for y in range(h):
        t = y / h
        a, b, t = (stops[0], stops[1], t / .62) if t < .62 else (stops[1], stops[2], (t - .62) / .38)
        g.putpixel((0, y), tuple(int(a[k] + (b[k] - a[k]) * t) for k in range(3)))
    im = g.resize((w, h)).convert('RGBA')
    x, y, r = sun
    glow = Image.new('RGBA', (w, h), (*light, 0))
    ImageDraw.Draw(glow).ellipse((x - r, y - r, x + r, y + r), fill=(*light, strength))
    im.alpha_composite(glow.filter(ImageFilter.GaussianBlur(r * .4)))
    return im


def city(w, h, base, color, seed, scale, tower=None, dome=None, lit=None):
    """A line of roofs, domes and cypresses; `tower` is the Tower of David, `dome` a large dome: (x, scale). `lit`: the color of windows with a light in them."""
    r, S = random.Random(seed), 2
    im = Image.new('RGBA', (w * S, h * S), (*color, 0))
    d, fill = ImageDraw.Draw(im), (*color, 255)
    box = lambda *q: d.rectangle([v * S for v in q], fill=fill)
    half = lambda x, y, k: d.pieslice([(x - k) * S, (y - k) * S, (x + k) * S, (y + k) * S], 180, 360, fill=fill)
    x, windows = -20, []
    while x < w:
        a, b, k = r.randint(60, 120) * scale, r.randint(40, 120) * scale, 0
        box(x, base - b, x + a, h)
        k = r.random()
        if k < .34: half(x + a / 2, base - b, a * .31)
        elif k < .5: box(x + a * .2, base - b - 16 * scale, x + a * .42, base - b)
        elif k < .68:
            c = x + a / 2
            d.polygon([(c * S, (base - b - 95 * scale) * S), ((c + 13 * scale) * S, (base - b) * S), ((c - 13 * scale) * S, (base - b) * S)], fill=fill)
        if lit and b > 62 * scale and r.random() < .7: windows.append((x + a * r.uniform(.3, .6), base - b * .68))
        x += a * .93
    if tower:
        x, k = tower
        box(x - 85 * k, base - 170 * k, x + 85 * k, h)
        for i in range(6): box(x - 85 * k + i * 28.5 * k, base - 186 * k, x - 85 * k + (i * 28.5 + 16) * k, base - 168 * k)
        box(x - 22 * k, base - 330 * k, x + 22 * k, base - 160 * k)
        box(x - 30 * k, base - 292 * k, x + 30 * k, base - 280 * k)
        d.polygon([((x - 24 * k) * S, (base - 328 * k) * S), ((x + 24 * k) * S, (base - 328 * k) * S), (x * S, (base - 392 * k) * S)], fill=fill)
    if dome:
        x, k = dome
        box(x - 92 * k, base - 120 * k, x + 92 * k, h)
        box(x - 70 * k, base - 150 * k, x + 70 * k, base - 118 * k)
        half(x, base - 150 * k, 70 * k)
        box(x - 2.5 * k, base - 256 * k, x + 2.5 * k, base - 222 * k)
    fill = (*lit, 255) if lit else fill
    for x, y in windows: half(x, y, 5.5 * scale); box(x - 5.5 * scale, y, x + 5.5 * scale, y + 10 * scale)
    return im.resize((w, h), Image.LANCZOS)


def cat(w, h, width, x, y, picture, light, bright=1.06):
    """The cat alone on nothing, with a light edge towards the sun and a soft shadow."""
    c = Image.open(HERE / f'pictures/icon_cat_{picture}.png')
    c = c.resize((width, c.height * width // c.width), Image.LANCZOS)
    rgb = c.convert('RGB')
    for how, k in ((ImageEnhance.Brightness, bright), (ImageEnhance.Color, 1.18), (ImageEnhance.Contrast, 1.1)): rgb = how(rgb).enhance(k)
    full = Image.new('RGBA', (w, h))
    full.paste(Image.merge('RGBA', (*rgb.split(), c.getchannel('A'))), (int(x - c.width / 2), int(y - c.height / 2)))
    m = full.getchannel('A')
    out = Image.new('RGBA', (w, h), (10, 8, 30, 0))
    down = Image.new('L', (w, h)); down.paste(m, (0, 22))
    out.putalpha(down.filter(ImageFilter.GaussianBlur(26)).point(lambda v: v * 120 // 255))
    out.alpha_composite(full)
    edge = ImageChops.subtract(m, ImageChops.offset(m, 14, -10).filter(ImageFilter.GaussianBlur(5))).filter(ImageFilter.GaussianBlur(1.6))
    rim = Image.new('RGBA', (w, h), (*light, 0))
    rim.putalpha(ImageChops.multiply(edge, m).point(lambda v: int(v * .7)))
    out.alpha_composite(rim)
    return out


def rounded(im, k, radius):
    m = Image.new('L', (k * 4, k * 4), 0)
    ImageDraw.Draw(m).rounded_rectangle((0, 0, k * 4 - 1, k * 4 - 1), int(k * 4 * radius), fill=255)
    out = im.resize((k, k), Image.LANCZOS).convert('RGBA')
    out.putalpha(m.resize((k, k), Image.LANCZOS))
    return out


def roofs(w, h, far, near, day, tower=(180, .62), dome=(850, .8)):
    a, b, lit = ((232, 208, 168), (201, 160, 112), None) if day else ((176, 78, 72), (84, 34, 62), (255, 205, 110))
    im = city(w, h, far, a, 4, .62, tower=tower)
    im.alpha_composite(city(w, h, near, b, 11, .95, dome=dome, lit=lit))
    return im


def heaven(w, h, day, x, y, r):
    """The sky with the sun behind the cat."""
    im = sky(w, h, (x, y, r * 1.12), DAY if day else EVENING, (255, 250, 225) if day else (255, 214, 120), 190 if day else 150)
    color = (255, 246, 206) if day else (255, 222, 140)
    disc = Image.new('RGBA', (w, h), (*color, 0))
    ImageDraw.Draw(disc).ellipse((x - r, y - r, x + r, y + r), fill=(*color, 255))
    im.alpha_composite(disc.filter(ImageFilter.GaussianBlur(3)))
    return im


def picture(day):
    im = heaven(N, N, day, 560, 530, 268)
    im.alpha_composite(roofs(N, N, 930, 985, day))
    im.alpha_composite(cat(N, N, 1000, 540, 690, *leap(day)))
    return im.convert('RGB')


leap = lambda day: ('day', (255, 252, 236), 1.16) if day else ('sunset', (255, 220, 150))

# iPhone, iPad: the system rounds the corners itself, and takes the evening one where it is dark. Tinted: greys that the system colors
icon, evening = picture(True), picture(False)
grey = ImageEnhance.Contrast(evening.convert('L')).enhance(1.15).convert('RGB')
for name, one in (('icon', icon), ('dark', evening), ('tinted', grey)): one.save(ASSETS / f'AppIcon.appiconset/{name}.png', optimize=True)

# Mac: a rounded plate with room around it and a soft shadow
plate = Image.new('RGBA', (N, N), (0, 0, 0, 0))
shape = rounded(icon, 824, .225)
shade = Image.new('RGBA', (N, N), (0, 0, 0, 0))
shade.paste((0, 0, 0, 90), (100, 112), shape.getchannel('A'))
plate.alpha_composite(shade.filter(ImageFilter.GaussianBlur(12)))
plate.alpha_composite(shape, (100, 100))
for k in (16, 32, 64, 128, 256, 512, 1024):
    plate.resize((k, k), Image.LANCZOS).save(ASSETS / f'AppIcon.appiconset/mac{k}.png', optimize=True)

# Apple TV: three layers that move apart under the thumb, so the cat keeps away from the edges
W, H = 1280, 768
layers = {'Back': heaven(W, H, True, 660, 330, 215).convert('RGB'), 'Middle': roofs(W, H, 700, 750, True, (250, .7), (1060, .75)), 'Front': cat(W, H, 520, 650, 400, *leap(True))}
for name, layer in layers.items():
    for stack, sizes in (('App Icon', (400, 800)), ('App Icon - App Store', (1280,))):
        for scale, w in enumerate(sizes, 1):
            layer.resize((w, w * 3 // 5), Image.LANCZOS).save(TV / f'{stack}.imagestack/{name}.imagestacklayer/Content.imageset/{name.lower()}{scale}.png', optimize=True)

if len(sys.argv) > 1:  # a look at them: large, and at the sizes of a home screen
    o = Image.new('RGB', (1240, 800), (236, 238, 243))
    ImageDraw.Draw(o).rectangle((620, 0, 1240, 800), fill=(24, 25, 30))
    for x, one in ((0, icon), (620, evening)):
        big = rounded(one, 540, .225); o.paste(big, (x + 40, 40), big)
        x += 60
        for k in (120, 80, 58, 40): small = rounded(one, k, .225); o.paste(small, (x, 640 + (120 - k) // 2), small); x += k + 40
    o.save(sys.argv[1], quality=92)
    o = Image.new('RGB', (1000, 320), (236, 238, 243))
    t = rounded(grey, 280, .225); o.paste(t, (10, 20), t); m = plate.resize((320, 320), Image.LANCZOS); o.paste(m, (300, 0), m)
    tv = layers['Back'].convert('RGBA'); tv.alpha_composite(layers['Middle']); tv.alpha_composite(layers['Front']); o.paste(tv.resize((360, 216), Image.LANCZOS).convert('RGB'), (630, 50))
    o.save(sys.argv[1].replace('.jpg', ' 2.jpg'), quality=92)
