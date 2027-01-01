#!/usr/bin/env python3
"""Checks the five courses that Surfaces.metal cuts out of block.jpg for the walls of the roaming: python3 ios/tools/stones.py
They have to begin and end at a joint of the picture, meet at an upright joint, look equally pale, and be as high as on real houses, 27 to 29 cm.
It cannot prove that the wall looks right, nor the height itself: that was counted on one photograph, eight courses beside a door of about 2.05 m,
https://commons.wikimedia.org/wiki/File:Israeli_House_(17250887152).jpg"""
import os, re, sys
import numpy as np
from PIL import Image

here = os.path.dirname(os.path.abspath(__file__))
code = open(here + '/../JerusalemCat/Surfaces.metal').read()
high, run = map(float, re.search(r'COURSE = ([\d.]+), RUN = ([\d.]+)', code).groups())
rows = [list(map(float, r)) for r in re.findall(r'float4\(([\d.]+), ([\d.]+), ([\d.]+), ([\d.]+)\)', re.search(r'COURSES\[5\] = \{(.*?)\};', code, re.S).group(1))]
a = np.asarray(Image.open(here + '/../Data/block.jpg').convert('RGB')) / 255.0
light = np.where(a <= 0.04045, a / 12.92, ((a + 0.055) / 1.055) ** 2.4).mean(2); n = len(light); wrong = []


def dark(line, at, reach=0.012):                             # how much darker than its surroundings the darkest line near this place is
    k, r = int(round(at * n)), int(reach * n)
    return min(line[(k + d) % n] for d in range(-r, r + 1)) / np.median(line[[(k + d) % n for d in range(-6 * r, 6 * r)]])


if len(rows) != 5: wrong.append(f'{len(rows)} courses, not 5')
if not 0.27 <= high <= 0.29: wrong.append(f'a course is {high * 100:.0f} cm high, not 27 to 29')
tones = []
for top, tall, joint, tone in rows:
    whole = light[int(top * n):int((top + tall) * n)]
    for at in (top, top + tall):
        if dark(light.mean(1), at) > 0.9: wrong.append(f'no joint in the picture at {at:.3f} of its height')
    if dark(whole.mean(0), joint) > 0.75: wrong.append(f'no upright joint at {joint:.3f} in the course at {top:.3f}')
    tones.append(whole.mean() * tone)
if np.ptp(tones) / np.mean(tones) > 0.06: wrong.append(f'the courses are not equally pale: {np.round(tones, 3)}')
print('\n'.join(wrong) or f'five courses of {high * 100:.0f} cm, each from joint to joint, equally pale within {100 * np.ptp(tones) / np.mean(tones):.0f} %; a stone run is {run:.2f} m')
sys.exit(bool(wrong))
