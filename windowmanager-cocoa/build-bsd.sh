#!/bin/sh
# Builds WindowManager.app (the Cocoa tiling agent) ON FreeBSD (pearOS), without a Mac, the way apps/notificationcenter-cocoa/build-bsd.sh builds NotificationCenter: clang for x86_64-apple-macosx + ld64.lld,
# the open header tree of dyld/tools/sdk (SDK_WORK), the compat headers of NotificationCenter / Finder, text stubs of the frameworks (the symbols bind at run time to the frameworks dyld finds).
# The Info.plist is also put into the program (__TEXT,__info_plist): BoardServices reads the BSServiceDomains of com.apple.windowmanager.server from it.
#   sh build-bsd.sh OUTDIR
set -e
OUT="${1:?output directory}"; H="$(cd "$(dirname "$0")" && pwd)"; P="$(dirname "$(dirname "$H")")"; W="${SDK_WORK:-/root/oss}"; I="$W/sdk/usr/include"
RES=$(ls -d /usr/local/llvm*/lib/clang/*/include 2>/dev/null | tail -1); LD=$(ls /usr/local/llvm*/bin/ld64.lld 2>/dev/null | tail -1)
mkdir -p "$OUT/o" "$OUT/fw"
[ -d "$OUT/ravyn" ] || { cp -R "$W/sdk/ravyn" "$OUT/ravyn"; grep -rl "typedef float CGFloat;" "$OUT/ravyn" | while read f; do sed -i.bak "s/typedef float CGFloat;/typedef double CGFloat;/" "$f"; rm -f "$f.bak"; done; }
sed -i.bak "s/typedef enum NSComparisonResult {/typedef enum NSComparisonResult : long {/" "$OUT/ravyn/Foundation/NSObject.h"; rm -f "$OUT/ravyn/Foundation/NSObject.h.bak"
T="--target=x86_64-apple-macosx14.0 -DXNU_PLATFORM_MacOSX -nostdinc -isystem $RES -isystem $I"
OBJC="$T -x objective-c -fobjc-runtime=macosx-14.0 -fobjc-arc -Wno-everything -Werror=implicit-function-declaration -Werror=int-conversion -O1 -DFC_OPEN_HEADERS -isystem $OUT/ravyn -isystem $W/sdk/stubs -isystem $P/SDK/include -I$P/QuartzCore/include -I$H/../controlcenter-cocoa/compat"
for c in NSGraphicsContext; do grep -q "@interface $c " "$H/../finder-cocoa/compat/FCAppKit.h" && OBJC="$OBJC -DNC_HAVE_$c"; done
for f in "$H"/*.m; do clang $OBJC -c "$f" -o "$OUT/o/$(basename "$f" .m).o" 2>&1 | grep -E "error" -A3 | head -${FC_ERRORS:-12}; done
for f in "$H"/*.c; do clang $T -x c -Wno-everything -O1 -c "$f" -o "$OUT/o/$(basename "$f" .c).o" 2>&1 | grep -E "error" -A3 | head -12; done
FW=""; for n in Foundation CoreFoundation CoreGraphics ApplicationServices AppKit; do V=A; [ $n = Foundation ] && V=C; [ $n = AppKit ] && V=C; mkdir -p "$OUT/fw/$n.framework"; printf -- "--- !tapi-tbd\ntbd-version:     4\ntargets:         [ x86_64-macos ]\ninstall-name:    '/System/Library/Frameworks/$n.framework/Versions/$V/$n'\ncurrent-version: 1\nexports:\n  - targets:         [ x86_64-macos ]\n    symbols:         []\n...\n" > "$OUT/fw/$n.framework/$n.tbd"; FW="$FW -framework $n"; done
$LD -arch x86_64 -platform_version macos 14.0 14.0 -undefined dynamic_lookup -F"$OUT/fw" -L"$P/darwinator/tests/macho-toolchain" -L"$P/darwinator/tests/macho-toolchain/objc" -lSystem -lobjc $FW -sectcreate __TEXT __info_plist "$H/Info.plist" -o "$OUT/WindowManager" "$OUT"/o/*.o
mkdir -p "$OUT/WindowManager.app/Contents/MacOS"; cp "$OUT/WindowManager" "$OUT/WindowManager.app/Contents/MacOS/WindowManager"; cp "$H/Info.plist" "$OUT/WindowManager.app/Contents/Info.plist"
file "$OUT/WindowManager" | cut -c1-120
