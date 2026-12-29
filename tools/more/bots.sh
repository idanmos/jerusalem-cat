#!/bin/bash
# bots.sh out mode levels : the automatic player, mode 0 swipes, 1 joystick
cd ~/jc; echo $3 | tr ' ' '\n' | STICK=$( [ "$2" = 1 ] && echo 1 ) xargs -P4 -I{} sh -c 'timeout -k1 100 ./run.sh tools/bot.js 8123 {}, >bot{}.tmp 2>&1 </dev/null; grep -v KHR bot{}.tmp | sed "s/\"load\".*\"falls\"/\"falls\"/" | cut -c1-240 | sed "s/^/'$2' /"' >> $1; echo DONE $2 >> $1
