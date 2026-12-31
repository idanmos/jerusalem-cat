#!/usr/bin/env python3
"""Check store screenshots before upload: sizes, no alpha, 1-10 per set.

Usage: python3 ios/tools/store.py <folder>
Files are named <device>-<lang>-<scene>.png|jpg, e.g. iphone-he-leap.png.
Sizes are the ones in docs/native-plan.md, "The store" (read Dec 31 from
guides to Apple's specifications; read Apple's own page again before
uploading). Renders from the previewer are composition checks only and
never go to the store: this tool cannot tell a render from a screenshot,
so the naming is the promise.
"""
import struct
import sys
from collections import defaultdict
from pathlib import Path

SIZES = {  # device: accepted (width, height), portrait or the pair reversed
    "iphone": {(1206, 2622), (1179, 2556), (1320, 2868), (1284, 2778), (1170, 2532)},
    "ipad": {(2064, 2752), (2048, 2732), (1668, 2420)},
    "mac": {(2880, 1800), (2560, 1600), (1440, 900), (1280, 800)},
    "tv": {(3840, 2160), (1920, 1080)},
}
SCENES = {"leap", "cape", "gazelle", "roaming", "evening", "map"}


def png_size_alpha(data):
    if data[:8] != b"\x89PNG\r\n\x1a\n":
        return None
    width, height = struct.unpack(">II", data[16:24])
    return (width, height), data[25] in (4, 6)  # colour type with alpha


def jpeg_size(data):
    i = 2
    while i < len(data) - 9:
        if data[i] != 0xFF:
            return None
        marker, length = data[i + 1], struct.unpack(">H", data[i + 2:i + 4])[0]
        if marker in (0xC0, 0xC1, 0xC2):
            height, width = struct.unpack(">HH", data[i + 5:i + 9])
            return (width, height), False
        i += 2 + length
    return None


def check(folder):
    problems, sets = [], defaultdict(list)
    for path in sorted(Path(folder).iterdir()):
        if path.suffix.lower() not in (".png", ".jpg", ".jpeg"):
            continue
        parts = path.stem.split("-")
        if len(parts) != 3 or parts[0] not in SIZES or parts[1] not in ("he", "en") or parts[2] not in SCENES:
            problems.append(f"{path.name}: name it <device>-<he|en>-<scene>, scenes {sorted(SCENES)}")
            continue
        data = path.read_bytes()
        found = png_size_alpha(data) or jpeg_size(data)
        if not found:
            problems.append(f"{path.name}: not a readable PNG or JPEG")
            continue
        (width, height), alpha = found
        if alpha:
            problems.append(f"{path.name}: has an alpha channel, the store refuses it")
        if (width, height) not in SIZES[parts[0]] and (height, width) not in SIZES[parts[0]]:
            problems.append(f"{path.name}: {width}x{height} is not an accepted {parts[0]} size")
        sets[(parts[0], parts[1])].append(parts[2])
    for key, scenes in sorted(sets.items()):
        if not 1 <= len(scenes) <= 10:
            problems.append(f"{key}: {len(scenes)} pictures, the store takes 1 to 10")
        if len(set(scenes)) != len(scenes):
            problems.append(f"{key}: a scene appears twice")
    return problems, sets


if __name__ == "__main__":
    if len(sys.argv) != 2:
        sys.exit(__doc__)
    problems, sets = check(sys.argv[1])
    for key, scenes in sorted(sets.items()):
        print(key, scenes)
    for problem in problems:
        print("PROBLEM:", problem)
    sys.exit(1 if problems else 0)
