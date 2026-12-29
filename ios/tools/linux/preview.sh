#!/bin/sh
# preview.sh <work folder> : builds the previewer and unpacks the pictures for it. Needs g++, libglm-dev and Pillow
set -e
here=$(cd "$(dirname "$0")" && pwd); app=$here/../../JerusalemCat; mkdir -p "$1/raw" "$1/h"
for n in Surfaces Fur; do perl -pe 's/(?<![0-9])\.([xyzw]{2,4}|[rgba]{2,4})\b(?!\()/.$1()/g unless /^\s*#/' "$app/$n.metal" > "$1/h/$n.h"; done
g++ -O3 -march=native -std=gnu++17 -fsingle-precision-constant -w -pthread -I"$1/h" -I"$here" -I"$here/.." "$here/preview.cpp" -o "$1/preview"
python3 - "$app/../Data" "$1/raw" <<'P'
import sys, glob, os, struct
from PIL import Image
for f in glob.glob(sys.argv[1] + '/*.jpg') + glob.glob(sys.argv[1] + '/*.png'):
    im = Image.open(f).convert('RGBA'); open(sys.argv[2] + '/' + os.path.splitext(os.path.basename(f))[0] + '.raw', 'wb').write(struct.pack('2i', *im.size) + im.tobytes())
P
