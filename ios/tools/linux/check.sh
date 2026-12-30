#!/bin/sh
# check.sh <work folder> : type-checks the whole app on Linux against stubs/. SWIFTC and ROOT as in run.sh
set -e
here=$(cd "$(dirname "$0")" && pwd); python3 "$here/../texts.py"; w=$1; rm -rf "$w/stubs" "$w/app"; mkdir -p "$w/stubs" "$w/app"
cp "$here"/stubs/*.swift "$here"/simd.swift "$w/stubs/"; cp "$here"/../../JerusalemCat/*/*.swift "$w/app/"
# two things that only Apple's compiler accepts: #selector, and Swift's Data as Core Foundation's
sed -i 's/#selector(refresh)/Selector("")/; s/@objc //; s/data as CFData/data.bridged/; s/(data as NSData).decompressed(using: .zlib) as Data/data/' "$w"/app/*.swift
sed -i '/var info = task_vm_info_data_t/,/^        return ok/c\        return 0' "$w/app/Pace.swift"
r=${ROOT:-}; p=${w#"$r"}
for m in simd Metal CoreGraphics QuartzCore UIKit CoreHaptics GameController CoreMotion SwiftUI RealityKit; do ${SWIFTC:-swiftc} -swift-version 5 -parse-as-library -emit-module -module-name $m -I "$p/stubs" -emit-module-path "$p/stubs/$m.swiftmodule" "$p/stubs/$m.swift"; done
${SWIFTC:-swiftc} -swift-version 5 -typecheck -parse-as-library -I "$p/stubs" $(cd "$w" && ls app/*.swift | sed "s|^|$p/|")
echo "the app type-checks"
