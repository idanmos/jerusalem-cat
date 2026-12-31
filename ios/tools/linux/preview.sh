#!/bin/sh
# preview.sh <work folder> [number of a course, or city] : builds the previewer and unpacks the pictures for it. Needs g++, libglm-dev and Pillow.
# A course is then drawn with PLACE=<number> and <work folder>/data for the data
set -e
here=$(cd "$(dirname "$0")" && pwd); app=$here/../../JerusalemCat; mkdir -p "$1/raw" "$1/h"
for n in Surfaces Fur; do perl -pe 's/(?<![0-9])\.([xyzw]{2,4}|[rgba]{2,4})\b(?!\()/.$1()/g unless /^\s*#/' "$app/$n.metal" > "$1/h/$n.h"; done
g++ -O3 -march=native -std=gnu++17 -fsingle-precision-constant -w -pthread -I"$1/h" -I"$here" -I"$here/.." "$here/preview.cpp" -o "$1/preview"
python3 - "$app/../Data" "$1/raw" "$1/data" $2 <<'P'
import sys, glob, os, struct, zlib, shutil
from PIL import Image
for f in glob.glob(sys.argv[1] + '/*.jpg') + glob.glob(sys.argv[1] + '/*.png'):
    im = Image.open(f).convert('RGBA'); open(sys.argv[2] + '/' + os.path.splitext(os.path.basename(f))[0] + '.raw', 'wb').write(struct.pack('2i', *im.size) + im.tobytes())
place = sys.argv[4] if len(sys.argv) > 4 else None
im = Image.open(f'{sys.argv[1]}/Places/{place}.jpg').convert('RGBA') if place else Image.new('RGBA', (2, 2)); open(sys.argv[2] + '/sheet.raw', 'wb').write(struct.pack('2i', *im.size) + im.tobytes())
if place and os.path.exists(f'{sys.argv[1]}/Places/{place}map.png'):
    im = Image.open(f'{sys.argv[1]}/Places/{place}map.png').convert('RGBA'); open(sys.argv[2] + '/ground_map.raw', 'wb').write(struct.pack('2i', *im.size) + im.tobytes())
for f in ('people', 'loose'): open(f'{sys.argv[2]}/{f}.things', 'wb').write(zlib.decompress(open(f'{sys.argv[1]}/Places/{f}.things', 'rb').read(), -15))
if not place: # the free roaming, and what is beside it
    os.makedirs(sys.argv[3], exist_ok=True); open(sys.argv[3] + '/Nahlaot.mesh', 'wb').write(zlib.decompress(open(sys.argv[1] + '/Places/roaming.mesh', 'rb').read(), -15)); [shutil.copy(sys.argv[1] + '/' + f, sys.argv[3]) for f in ('Things.mesh', 'cat.body', 'Nahlaot.json')]
if place:
    os.makedirs(sys.argv[3], exist_ok=True); shutil.copy(sys.argv[1] + '/cat.body', sys.argv[3])
    for f in (f'{place}.mesh', f'{place}.things', 'birds.things', 'pigeons.things', 'gazelles.things', 'beasts.things', 'waterbirds.things'):
        if os.path.exists(f'{sys.argv[1]}/Places/{f}'): open(f'{sys.argv[3]}/{f}', 'wb').write(zlib.decompress(open(f'{sys.argv[1]}/Places/{f}', 'rb').read(), -15))
P
