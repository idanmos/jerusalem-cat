#!/bin/sh
# check.sh <work folder> [ios|mac|tv ...] : type-checks the whole app on Linux against stubs/, for each kind of device. SWIFTC and ROOT as in run.sh
set -e
here=$(cd "$(dirname "$0")" && pwd); python3 "$here/../texts.py"; w=$1; shift
r=${ROOT:-}; p=${w#"$r"}
for kind in ${*:-ios mac tv}; do
	rm -rf "$w/stubs" "$w/app"; mkdir -p "$w/stubs" "$w/app"
	cp "$here"/stubs/*.swift "$here"/simd.swift "$w/stubs/"; find "$here"/../../JerusalemCat -name "*.swift" -exec cp {} "$w/app/" \;
	# two things that only Apple's compiler accepts: #selector, and Swift's Data as Core Foundation's
	sed -i 's/#selector(refresh)/Selector("")/; s/@objc //; s/data as CFData/data.bridged/; s/url as CFURL/url as NSURL/; s/(data as NSData).decompressed(using: .zlib) as Data/data/' "$w"/app/*.swift
	sed -i '/var info = task_vm_info_data_t/,/^        return ok/c\        return 0' "$w/app/Pace.swift"
	sed -i '/sysctlbyname(key, nil/s/sys.*/size = key.count/; /sysctlbyname(key, \&text/s/sys.*/text[0] = 0/' "$w/app/Machine.swift"
	# the compiler here is Linux's own, so the kind of device is told to it by a name
	sed -i -E "s/^( *#(if|elseif) .*)os\(iOS\)/\1CHECK_ios/; s/^( *#(if|elseif) .*)os\(macOS\)/\1CHECK_mac/; s/^( *#(if|elseif) .*)os\(tvOS\)/\1CHECK_tv/" "$w"/app/*.swift
	kit=UIKit
	if [ $kind = mac ]; then kit="AppKit"; sed -i '/no Mac$/d; s/UIKit/AppKit/g; s/UIColor/NSColor/g; s/UIView/NSView/g' "$w"/stubs/SwiftUI.swift "$w"/stubs/RealityKit.swift; fi
	if [ $kind = tv ]; then sed -i -E '/no Mac$/d; s/(struct DragGesture|struct MagnifyGesture|struct Slider|func onLongPressGesture|func textSelection)/\1_not_there/' "$w"/stubs/SwiftUI.swift "$w"/stubs/UIKit.swift; sed -i -E "s/UIPasteboard/UIPasteboard_not_there/g; s/UIImpactFeedbackGenerator/UIImpactFeedbackGenerator_not_there/g" "$w"/stubs/UIKit.swift; cat "$here/stubs/TV.txt" >> "$w/stubs/SwiftUI.swift"; printf 'import UIKit\n@MainActor public final class GCEventViewController: UIViewController { public var controllerUserInteractionEnabled = true }\n' >> "$w/stubs/GameController.swift"; fi
	for m in simd Metal CoreGraphics ImageIO QuartzCore $kit CoreHaptics CoreMotion SwiftUI GameController RealityKit; do ${SWIFTC:-swiftc} -swift-version 5 -parse-as-library -emit-module -module-name $m -I "$p/stubs" -emit-module-path "$p/stubs/$m.swiftmodule" "$p/stubs/$m.swift"; done
	${SWIFTC:-swiftc} -swift-version 5 -typecheck -parse-as-library -D CHECK_$kind -I "$p/stubs" $(cd "$w" && ls app/*.swift | sed "s|^|$p/|")
	echo "the app type-checks: $kind"
done
