#!/bin/zsh
# The street of Nahlaot made again, from the mended one in tools/street to the one that the app opens. In a copy, about ten minutes.
#     PY=<python with numpy, Pillow, scipy, scikit-image, matplotlib, fast-simplification> zsh ios/tools/street.sh <work folder> [from step] [bring]
# Steps, in the only order that works: dress park green solids finish. What each of them left lies in <work folder>/steps, and a run can go on from there.
# It ends with 1 if a tool or its check failed. Only a whole street comes into ios/Data, and only with the word "bring".
set -u
root=${0:A:h:h:h}; w=${1:?a work folder}; shift; from=dress; bring=0; for a in $@; do [ $a = bring ] && bring=1 || from=$a; done; PY=${PY:-python3}
mkdir -p $w/ios/Data/Places $w/steps; w=${w:A}; cd $w; D=ios/Data; mesh=$D/Places/roaming.mesh; rules=$D/Nahlaot.json; failed=()
rsync -a --delete $root/ios/tools $root/ios/JerusalemCat ios/; for f in Life.json City.json ground_map.png leaves.png Places/roaming.jpg Places/loose.things; do [ -f $root/$D/$f ] && cp $root/$D/$f $D/$f; done
out=(Places/roaming.mesh Nahlaot.json ground_light.png Places/steps.things Places/lamps.mesh Places/mast.mesh ground_lamps.png)
keep() { cp $mesh steps/$1.mesh; cp $rules steps/$1.json; cp $D/ground_light.png steps/$1.png }
take() { cp $1.mesh $mesh; cp $1.json $rules; cp $1.png $D/ground_light.png }
run() { local t=$SECONDS; echo "== $*"; nice $PY ios/tools/$@ > steps/log.txt 2>&1; local code=$?; tail -5 steps/log.txt | cut -c1-240; echo "   exit $code, $((SECONDS - t)) s"; [ $code = 0 ] || failed+=("$1${2:+ }${@[-1]:#$1}") }
all=(dress park green solids finish); i=${all[(i)$from]}; [ $i -le 5 ] || { echo "no step $from"; exit 1 }
[ $i = 1 ] && take $root/ios/tools/street/start || take steps/$all[i-1]
if [ $i -le 1 ]; then run dress.py $mesh $D steps/dressed.mesh; mv steps/dressed.mesh $mesh; keep dress; fi
if [ $i -le 2 ]; then run park.py $D; run court.py $mesh $rules; run court.py $mesh $rules --check; run cars.py $mesh $rules; run cars.py $mesh $rules --check; keep park; fi
if [ $i -le 3 ]; then run green.py $mesh $rules; run green.py $mesh $rules --check; run roofs.py $mesh $rules; run roofs.py $mesh $rules --check; keep green; fi
if [ $i -le 4 ]; then run solids.py --mesh $mesh $D; run panes.py; run panes.py --check; run steps.py; cp $D/Places/steps.things steps/; keep solids; fi
cp steps/steps.things $D/Places/; run streets.py --check
[ -f ios/tools/finishes.py ] && { run finishes.py $mesh $rules; run finishes.py $mesh $rules --check } # houses of different stone: docs/lanes/stone.md
run lamps.py; run mast.py; run cells.py $mesh
[ $#failed = 0 ] || { echo "FAILED: ${(j:, :)failed}"; exit 1 }
ls -l $D/$^out | awk '{print $5, $9}'; [ $bring = 1 ] && for f in $out; do cp $D/$f $root/$D/$f; done && echo "brought into $root/$D"; exit 0
