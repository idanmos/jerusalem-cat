#!/bin/zsh
# Builds this folder for a phone, with the signing that Xcode has here, and installs it. It never opens the game.
#     PHONE=<device, as xcrun devicectl list devices names it> zsh ios/tools/phone.sh <work folder>
set -u
root=${0:A:h:h:h}; out=${1:?a work folder}; : ${PHONE:?the device}; mkdir -p $out; cd $root
echo "source: $(git log -1 --format='%h %s')"; git status --short -- ios | sed 's/^/not committed, but built: /'
xcodebuild -project ios/JerusalemCat.xcodeproj -scheme JerusalemCat -configuration Release -destination 'generic/platform=iOS' -derivedDataPath $out/phone build > $out/phone.log 2>&1; code=$?
grep -E 'error:|BUILD (SUCC|FAIL)' $out/phone.log | tail -4; [ $code = 0 ] || exit $code
app=$out/phone/Build/Products/Release-iphoneos/JerusalemCat.app
cmp $root/ios/Data/Places/roaming.mesh $app/Data/Places/roaming.mesh && echo "the street in the app is the one of this folder"
xcrun devicectl device install app --device $PHONE $app > $out/install.log 2>&1; code=$?; echo "install exit $code"; grep -i error $out/install.log | head -3; exit $code
