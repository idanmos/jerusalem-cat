#!/bin/sh
# Run from any directory on a Mac with Xcode and its Metal toolchain installed.
set -eu
cd "$(dirname "$0")/../.."
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
failed=0
check() {
    if ! "$@"; then
        echo "FAILED $*" >&2
        failed=1
    fi
}
check python3 ios/tools/audit.py
check python3 ios/tools/check-fixtures.py
check python3 ios/tools/native-regressions.py --swift
app=ios/JerusalemCat
check xcrun --sdk iphoneos swiftc -frontend -parse -target arm64-apple-ios18.0 "$app"/*/*.swift "$app"/Features/*/*.swift
if xcrun --sdk macosx swiftc -swift-version 5 -O "$app"/Core/*.swift "$app"/Gameplay/*.swift \
    "$app"/World/*.swift "$app"/Services/Save.swift $(ls ios/tools/linux/*.swift | grep -v simd.swift) -o "$work/play"; then
    check "$work/play" ios/Data/Courses run ios/tools/linux/runs/*.json
    check "$work/play" ios/Data/Courses lesson ios/tools/linux/runs/*.json
    check "$work/play" ios/Data/City.json map "$work" lying
    for scenario in keys cape tree bench solid roofs courtyard loose objects kitten camera seam guide models layout home courts cars balconies feel; do
        check "$work/play" ios/Data/Nahlaot.json "$scenario" "$work"
    done
else
    failed=1
fi
check xcodebuild -project ios/JerusalemCat.xcodeproj -scheme JerusalemCat -configuration Debug \
    -destination 'generic/platform=iOS' -derivedDataPath "$work/build" CODE_SIGNING_ALLOWED=NO build
exit "$failed"
