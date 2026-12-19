#!/bin/sh
# Builds System Settings.app ON FreeBSD (pearOS), without a Mac, the way apps/finder-cocoa/build-bsd.sh builds the Finder: clang for x86_64-apple-macosx + ld64.lld, the open header tree
# of dyld/tools/sdk (SDK_WORK), ControlCenter's compat headers, text stubs of the frameworks (symbols bind at run time to the frameworks dyld finds).
#   sh build-bsd.sh OUTDIR       LS_SETTINGS=<LaunchServices>/settings (default ../../LaunchServices/settings)
set -e
OUT="${1:?output directory}"; H="$(cd "$(dirname "$0")" && pwd)"; P="$(dirname "$(dirname "$H")")"; W="${SDK_WORK:-/root/oss}"; I="$W/sdk/usr/include"; CC="$H/../controlcenter-cocoa"; R="${LS_SETTINGS:-$P/LaunchServices/settings}"
RES=$(ls -d /usr/local/llvm*/lib/clang/*/include 2>/dev/null | tail -1); LD=$(ls /usr/local/llvm*/bin/ld64.lld 2>/dev/null | tail -1)
mkdir -p "$OUT/o" "$OUT/fw"
[ -d "$OUT/ravyn" ] || { cp -R "$W/sdk/ravyn" "$OUT/ravyn"; grep -rl "typedef float CGFloat;" "$OUT/ravyn" | while read f; do sed -i.bak "s/typedef float CGFloat;/typedef double CGFloat;/" "$f"; rm -f "$f.bak"; done; }
sed -i.bak "s/typedef enum NSComparisonResult {/typedef enum NSComparisonResult : long {/" "$OUT/ravyn/Foundation/NSObject.h"; rm -f "$OUT/ravyn/Foundation/NSObject.h.bak"
T="--target=x86_64-apple-macosx14.0 -DXNU_PLATFORM_MacOSX -nostdinc -isystem $RES -isystem $I"
OBJC="$T -x objective-c -fobjc-runtime=macosx-14.0 -fobjc-arc -Wno-everything -Werror=implicit-function-declaration -Werror=int-conversion -O1 -isystem $P/SDK/include-macho -isystem $OUT/ravyn -isystem $W/sdk/stubs -isystem $P/SDK/include -I$P/QuartzCore/include -I$CC/compat -include $CC/compat/CCCompat.h -I$CC -DSS_OPEN_HEADERS -DFC_OPEN_HEADERS -I$H/../finder-cocoa -I$H -I$R"
for f in "$H/main.m" "$H/SSUI.m" "$H/SSPanes.m" "$H/../dock-cocoa/DockIcons.m" "$R/SPRegistry.m"; do clang $OBJC -c "$f" -o "$OUT/o/$(basename "$f" .m).o" 2>&1 | grep -E "error" -A3 | head -${SS_ERRORS:-12}; [ -s "$OUT/o/$(basename "$f" .m).o" ] || { echo "ERROR: $f did not compile"; exit 1; }; done
FW=""; for n in Foundation CoreFoundation CoreGraphics ApplicationServices AppKit CoreAudio; do V=A; [ $n = Foundation ] && V=C; [ $n = AppKit ] && V=C; mkdir -p "$OUT/fw/$n.framework"; printf -- "--- !tapi-tbd\ntbd-version:     4\ntargets:         [ x86_64-macos ]\ninstall-name:    '/System/Library/Frameworks/$n.framework/Versions/$V/$n'\ncurrent-version: 1\nexports:\n  - targets:         [ x86_64-macos ]\n    symbols:         []\n...\n" > "$OUT/fw/$n.framework/$n.tbd"; FW="$FW -framework $n"; done
$LD -arch x86_64 -platform_version macos 14.0 ${SS_SDK:-26.0} -undefined dynamic_lookup -F"$OUT/fw" -L"$P/darwinator/tests/macho-toolchain" -L"$P/darwinator/tests/macho-toolchain/objc" -lSystem -lobjc $FW -o "$OUT/System Settings" "$OUT"/o/*.o
mkdir -p "$OUT/System Settings.app/Contents/MacOS"; cp "$OUT/System Settings" "$OUT/System Settings.app/Contents/MacOS/System Settings"; cp "$H/Info.plist" "$OUT/System Settings.app/Contents/Info.plist"
mkdir -p "$OUT/System Settings.app/Contents/Resources"; cp "$H"/assets/*.png "$OUT/System Settings.app/Contents/Resources/"
file "$OUT/System Settings" | cut -c1-120
