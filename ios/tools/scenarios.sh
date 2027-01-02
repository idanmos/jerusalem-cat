#!/bin/zsh
# The rules, played on this Mac without the app: builds the test player and runs its scenarios three at a time.
#     zsh ios/tools/scenarios.sh <work folder> [scenario ...]        without names: all of them, and sixteen random players
# The last lines of each are printed, the whole of it lies in <work folder>/<scenario>.txt. Ends with 1 if one of them failed.
set -u
here=${0:A:h}; root=${here:h:h}; out=${1:?a work folder}; shift; mkdir -p $out; app=$root/ios/JerusalemCat; data=$root/ios/Data/Nahlaot.json
all=(keys cape tree bench solid roofs courtyard loose objects kitten camera seam guide models layout home courts cars balconies feel)
what=($@); [ $# = 0 ] && what=($all)
xcrun --sdk macosx swiftc -swift-version 5 -O $app/Core/*.swift $app/Gameplay/*.swift $app/World/*.swift $app/Services/Save.swift $(ls $here/linux/*.swift | grep -v /simd.swift) -o $out/play 2> $out/build.txt || { grep error: $out/build.txt; exit 1 }
one() { mkdir -p $out/$1; nice $out/play $data $1 $out/$1 > $out/$1.txt 2>&1; echo $? > $out/$1.exit }
for s in $what; do while [ $(jobs -r | wc -l) -ge 3 ]; do sleep 0.3; done; one $s & done; wait
failed=0
for s in $what; do code=$(<$out/$s.exit); [ $code = 0 ] || failed=1; echo "== $s, exit $code"; tail -2 $out/$s.txt | cut -c1-240; done
if [ $# = 0 ]; then
    for k in {1..16}; do while [ $(jobs -r | wc -l) -ge 3 ]; do sleep 0.1; done; nice $out/play $data 60 $k > $out/player$k.txt 2>&1 & done; wait
    echo "== sixteen random players: $(cat $out/player*.txt | grep -c JOLT) jolts, $(grep -oh 'stuck [0-9]*' $out/player*.txt | awk '{s += $2} END {print s + 0}') stuck, $(grep -oh 'cameraInWall [0-9]*' $out/player*.txt | awk '{s += $2} END {print s + 0}') pictures with the eye in a wall"
fi
exit $failed
