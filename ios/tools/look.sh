#!/bin/zsh
# Pictures of the game from any spot, in a simulator of your own, side by side in <out folder>/sheet.jpg (with ffmpeg; without it one file a spot).
#     SIM=<simulator id> zsh ios/tools/look.sh <out folder> x,y,z,yaw ...              the cat stands there, three seconds a spot
#     SIM=<simulator id> zsh ios/tools/look.sh <out folder> x,y,z,yaw,pitch,field ...  a camera without a cat
#     SIM=<simulator id> zsh ios/tools/look.sh <out folder> screen:settings:en ...     a screen: opening playing paused home map album settings look, he or en
# HOUR=10.5 the hour of the day, NOHUD=1 no buttons, BUILD=0 takes the last build, COLS and SIZE for the sheet. What else can be asked of the game: ios/README.md.
# One simulator at a time: four of them ran a Mac with 24 GB out of memory. Make one: xcrun simctl create cat-look "iPhone 17 Pro"
set -u
root=${0:A:h:h:h}; out=${1:?an out folder}; shift; : ${SIM:?the simulator: xcrun simctl list devices}; id=com.idanmoshe.jerusalemcat.look; mkdir -p $out/shots; rm -f $out/shots/*(N)
if [ ${BUILD:-1} = 1 ]; then
    (cd $root && nice xcodebuild -project ios/JerusalemCat.xcodeproj -scheme JerusalemCat -configuration Release -destination 'generic/platform=iOS Simulator' -derivedDataPath $out/build CODE_SIGNING_ALLOWED=NO ONLY_ACTIVE_ARCH=YES ARCHS=arm64 PRODUCT_BUNDLE_IDENTIFIER=$id build > $out/build.log 2>&1) || { grep error: $out/build.log; exit 1 }
fi
xcrun simctl bootstatus $SIM -b > /dev/null; xcrun simctl install $SIM $out/build/Build/Products/Release-iphonesimulator/JerusalemCat.app; xcrun simctl terminate $SIM $id > /dev/null 2>&1
ask=(SIMCTL_CHILD_CATHOUR=${HOUR:-10.5}); [ ${NOHUD:-0} = 1 ] && ask+=(SIMCTL_CHILD_NOHUD=1); n=0
shot() { xcrun simctl io $SIM screenshot --type=jpeg $out/shots/$(printf %03d $n).jpg > /dev/null 2>&1; n=$((n + 1)) }
if [[ $1 == screen:* ]]; then
    for s in $@; do a=(${(s/:/)s}); env $ask SIMCTL_CHILD_CATSCREEN=$a[2] xcrun simctl launch $SIM $id -AppleLanguages "(${a[3]:-he})" > /dev/null; sleep ${WAIT:-11}; shot; xcrun simctl terminate $SIM $id > /dev/null 2>&1; done
else
    spots=($1 $@) # the first one is over before the shutter has opened
    env $ask SIMCTL_CHILD_CATPOS="${(j:;:)spots}" xcrun simctl launch --console-pty $SIM $id 2>&1 | while read -r w i rest; do
        [ "$w" = TOUR ] || continue; i=${i%$'\r'}; sleep 1.6; [ $i = 0 ] || shot
        [ $((i + 1)) -ge $#spots ] && { xcrun simctl terminate $SIM $id > /dev/null 2>&1; break }
    done
fi
c=${COLS:-$(($# < 4 ? $# : 4))}; command -v ffmpeg > /dev/null && ffmpeg -v error -y -framerate 1 -i $out/shots/%03d.jpg -vf "scale=${SIZE:-420}:-1,tile=${c}x$(( ($# + c - 1) / c )):padding=4" -frames:v 1 -q:v 3 $out/sheet.jpg && echo $out/sheet.jpg
