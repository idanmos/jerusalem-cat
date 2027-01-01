#!/usr/bin/env python3
"""Checks the daylight of the roaming by the numbers in Surfaces.metal and Look.swift: python3 ios/tools/light.py
A wall that sees all the sky a wall can see, half of it, has to get all of its light: it was halved twice, and every wall in the shade was nearly black.
In the sun a level street has to be 3 to 5.5 times as light as in open shade. On a photograph of a lane here, on a morning in May, it is about 4:
https://commons.wikimedia.org/wiki/File:Jerusalem_Nahlaot_pergola_P1060264.JPG
The asphalt has the warm tone of its dust on that photograph, (205,195,180) in the sun.
It cannot prove that a picture looks right, nor what the light of a wall across the way gives back."""
import math, os, re, sys
import numpy as np
from PIL import Image

here = os.path.dirname(os.path.abspath(__file__)); app = here + '/../JerusalemCat/'
metal, look = open(app + 'Surfaces.metal').read(), open(app + 'Rendering/Look.swift').read(); wrong = []
half, rest, power = map(float, re.search(r's\.sky = pow\(saturate\(s\.sky / \(([\d.]+) \+ ([\d.]+) \* max\(n\.y, 0\.0\)\)\), ([\d.]+)\)', metal).groups())
full, less = map(float, re.search(r'day = V3\(repeating: ([\d.]+) - ([\d.]+) \*', look).groups())
strong = float(re.search(r'live \? ([\d.]+) \* sunStrength', look).group(1)); lux = float(re.search(r'return ([\d.]+) \* 2145\.7', look).group(1))
seen = lambda share, up: min(1, share / (half + rest * up)) ** power                     # what inShade makes of the share of the sky a point sees
smooth = lambda a, b, x: (lambda t: t * t * (3 - 2 * t))(max(0, min(1, (x - a) / (b - a))))

sky = np.minimum(np.fromfile(here + '/../Data/Sky.floats', '<f4').reshape(256, 512, 4)[..., :3], 3) @ [.2126, .7152, .0722]
high = math.pi / 2 - (np.arange(256) + .5) / 256 * math.pi; floor = float((sky.mean(1) * np.clip(np.sin(high), 0, None) * np.cos(high)).sum() * (math.pi / 256) * 2)   # its light on a level white floor
if seen(.5, 0) < .99: wrong.append(f'a wall that sees half of the sky gets {seen(.5, 0):.2f} of its light')
if seen(.035, 0) < .18: wrong.append(f'the foot of a wall in a lane gets {seen(.035, 0):.2f} of the light of an open one')
tilt = -23.44 * math.cos(2 * math.pi / 365 * 10); place = math.radians(31.7767)            # the shortest day
for hour in (10, 12, 14):
    up = math.sin(place) * math.sin(math.radians(tilt)) + math.cos(place) * math.cos(math.radians(tilt)) * math.cos(math.radians(15 * (hour - 12)))
    sun = lux * strong * smooth(-.02, .09, up) * min(1.18, .55 + .99 * up) * up; shade = floor * (full - less * smooth(.1, .5, up)) * seen(.6, 1)
    print(f'hour {hour}: the street in the sun is {(sun + shade) / shade:.1f} times as light as in open shade')
    if not 3 <= (sun + shade) / shade <= 5.5: wrong.append(f'at {hour} that is not 3 to 5.5')
lin = lambda c: ((np.asarray(c, float) / 255 + .055) / 1.055) ** 2.4
tint = np.array([float(v) for v in re.search(r'q \* 0\.31, gradient2d\(gx \* 0\.31, gy \* 0\.31\)\)\.rgb\) \* float3\(([^)]+)\)', metal).group(1).split(',')])
dust = lin(Image.open(here + '/../Data/asph.jpg').convert('RGB')).mean((0, 1)) * tint; real = lin((205, 195, 180)); off = dust / dust[0] / (real / real[0]) - 1
print('asphalt gives back', dust.round(2), 'of the light')
if abs(off).max() > .1 or not .3 < dust[1] < .45: wrong.append('the asphalt is not pale with dust, or not of its tone')
print('\n'.join(wrong) or 'the daylight is as it should be'); sys.exit(bool(wrong))
