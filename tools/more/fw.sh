#!/bin/bash
# fw.sh "level s" ... : fallwatch at several places
cd ~/jc; for a in "$@"; do set -- $a; (timeout -k1 45 ./run.sh fallwatch.js $1 $2 >fw$1-$2.txt 2>&1 </dev/null; echo "$1 $2: $(grep -c BL fw$1-$2.txt) blocked, $(grep -c FALL fw$1-$2.txt) falls, $(grep -c carry fw$1-$2.txt) carried, last $(grep -E '^[0-9]+ (ground|air|line|carry)' fw$1-$2.txt | tail -1)") & done; wait
