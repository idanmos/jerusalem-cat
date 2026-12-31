#!/bin/sh
# run.sh <work folder> : builds the test player. SWIFTC can be a compiler elsewhere, as in "chroot /root/sw swiftc" with the work folder inside it
set -e
here=$(cd "$(dirname "$0")" && pwd); w=$1; mkdir -p "$w/src"
cp "$here"/simd.swift "$here"/main.swift "$here"/../../JerusalemCat/Gameplay/*.swift "$here"/../../JerusalemCat/World/*.swift "$here"/../../JerusalemCat/Core/*.swift "$here"/../../JerusalemCat/Services/Save.swift "$w/src/"
cd "$w"; r=${ROOT:-}; p=${w#"$r"}
${SWIFTC:-swiftc} -O -parse-as-library -emit-module -emit-library -static -module-name simd -emit-module-path "$p/simd.swiftmodule" -o "$p/libsimd.a" "$p/src/simd.swift"
${SWIFTC:-swiftc} -O -I "$p" "$p"/libsimd.a -o "$p/play" $(ls src/*.swift | grep -v simd.swift | sed "s|^|$p/|") "$p/libsimd.a"
