#!/usr/bin/env python3
"""Contrast of the words on their ground, from DesignSystem/Style.swift and Street.swift.

Every pair that carries words must reach 4.5 (WCAG AA for normal text).
Painted things (turquoise, pomegranate signs) are listed for the record
and carry no words. Run after any colour change: python3 ios/tools/contrast.py
"""
import re
import sys
from pathlib import Path

LOOK = [Path(__file__).parent.parent / "JerusalemCat/DesignSystem" / name for name in ("Style.swift", "Street.swift")]


def colours():
    found = {}
    pattern = r"(\w+) = Color\(red: ([\d. /]+), green: ([\d. /]+), blue: ([\d. /]+)\)"
    for name, r, g, b in re.findall(pattern, ''.join(f.read_text() for f in LOOK)):
        found[name] = tuple(eval(x) for x in (r, g, b))  # numbers and n/255 only, from our own file
    return found


def ratio(a, b):
    def lum(c):
        f = lambda x: x / 12.92 if x <= 0.03928 else ((x + 0.055) / 1.055) ** 2.4
        r, g, bl = (f(x) for x in c)
        return 0.2126 * r + 0.7152 * g + 0.0722 * bl
    hi, lo = sorted((lum(a), lum(b)), reverse=True)
    return (hi + 0.05) / (lo + 0.05)


WORDS = [("cobalt", "glazed"), ("clay", "glazed"), ("brick", "glazed"),
         ("glazed", "cobalt"), ("stone", "night"), ("lamp", "night"),
         ("night", "amberTin"), ("glazed", "cobaltTin"), ("glazed", "turquoiseTin"), ("glazed", "redTin"),
         ("night", "whiteTin"), ("glazed", "greyTin"), ("stone", "patch")]
# The signs of the opening in a low sun, in the shade and under the lamp of the door, where their colours are multiplied by these (Lit in OpeningView.swift)
DOOR = [("night", "amberTin"), ("glazed", "cobaltTin"), ("glazed", "turquoiseTin"), ("glazed", "redTin")]
LIGHTS = re.findall(r"(sun|shade|lamp) = V3\(([\d.]+), ([\d.]+), ([\d.]+)\)", (LOOK[0].parent.parent / "Features/Opening/OpeningView.swift").read_text())
PAINT = [("pomegranate", "glazed"), ("turquoise", "glazed")]

if __name__ == "__main__":
    c = colours()
    bad = 0
    for a, b in WORDS:
        r = ratio(c[a], c[b])
        print(f"words {a} on {b}: {r:.2f}", "OK" if r >= 4.5 else "TOO LOW")
        bad += r < 4.5
    bad += len(LIGHTS) != 3
    for light, *by in LIGHTS:
        for a, b in DOOR:
            r = ratio(*([x * float(y) for x, y in zip(c[name], by)] for name in (a, b)))
            print(f"words {a} on {b}, {light}: {r:.2f}", "OK" if r >= 4.5 else "TOO LOW")
            bad += r < 4.5
    for a, b in PAINT:
        print(f"paint {a} on {b}: {ratio(c[a], c[b]):.2f} (no words, for the record)")
    sys.exit(1 if bad else 0)
