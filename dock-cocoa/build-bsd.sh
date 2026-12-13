#!/bin/sh
# Builds Dock.app ON FreeBSD (pearOS), without a Mac, the same way as ../controlcenter-cocoa/build-bsd.sh (clang for x86_64-apple-macosx + ld64.lld, open headers, text-stub frameworks, -undefined dynamic_lookup).
# The compat headers (declarations none of the open header trees has) are shared with ControlCenter: ../controlcenter-cocoa/compat.
#   sh build-bsd.sh OUTDIR       SDK_WORK (default /root/oss) = where dyld/tools/sdk was run; the repositories next to apps/ (QuartzCore, SDK, CoreText, IOKit, darwinator, SkyLight)
set -e
OUT="${1:?output directory}"; H="$(cd "$(dirname "$0")" && pwd)"; P="$(dirname "$(dirname "$H")")"; W="${SDK_WORK:-/root/oss}"; I="$W/sdk/usr/include"; C="$H/../controlcenter-cocoa/compat"
RES=$(ls -d /usr/local/llvm*/lib/clang/*/include 2>/dev/null | tail -1); LD=$(ls /usr/local/llvm*/bin/ld64.lld 2>/dev/null | tail -1)
rm -rf "$OUT/ravyn"; mkdir -p "$OUT/o" "$OUT/hdr/IOKit/ps" "$OUT/hdr/CoreText" "$OUT/fw"
cp "$P/IOKit/upstream/IOKitUser/ps.subproj"/*.h "$OUT/hdr/IOKit/ps/"; cp "$P/CoreText/upstream/ravynos-CoreText"/*.h "$OUT/hdr/CoreText/"
# CGFloat is a double on 64 bits (Apple); ravynOS' headers say float, in the typedef and in the prototypes
cp -R "$W/sdk/ravyn" "$OUT/ravyn"; grep -rl "typedef float CGFloat;" "$OUT/ravyn" | while read f; do sed -i.bak "s/typedef float CGFloat;/typedef double CGFloat;/" "$f"; rm -f "$f.bak"; done
# NSComparisonResult is an NSInteger enum on the Mac: a comparator block compiled against the int enum returns -1 as 0x00000000ffffffff and sortUsingComparator: runs backwards (dyld 078ce9d, docs/development/SCROLL-VIEWS.md)
sed -i.bak "s/typedef enum NSComparisonResult {/typedef enum NSComparisonResult : long {/" "$OUT/ravyn/Foundation/NSObject.h"; rm -f "$OUT/ravyn/Foundation/NSObject.h.bak"
python3 - "$OUT/ravyn/CoreGraphics" <<'PY'
import re, sys, glob
for f in glob.glob(sys.argv[1] + "/*.h"):
    s = open(f, errors="replace").read()
    t = "\n".join(l if re.search(r"typedef (float|double) CGFloat;", l) else re.sub(r"\bfloat\b", "CGFloat", l) for l in s.split("\n"))
    if t != s: open(f, "w").write(t)
PY
T="--target=x86_64-apple-macosx14.0 -DXNU_PLATFORM_MacOSX -nostdinc -isystem $RES -isystem $I"
OBJC="$T -x objective-c -fobjc-runtime=macosx-14.0 -fobjc-arc -Wno-everything -Werror=implicit-function-declaration -Werror=int-conversion -O1 -isystem $OUT/ravyn -isystem $W/sdk/stubs -isystem $OUT/hdr -isystem $P/SDK/include -I$P/QuartzCore/include -I$C -include $C/CCCompat.h -include $H/compat/DockCompat.h -I$H"
ERR=0
for f in main DockPrefs DockServices DockServer DockAlea DockNotify DockWindow SkyLightAPI DockModel DockView DockIcons DockWallpaper DockController DockInput DockMenu DockActions DockMinimize DockFullScreen DockRunning DockHover DockMagnify DockBounce; do
	clang $OBJC -c "$H/$f.m" -o "$OUT/o/$f.o" 2>"$OUT/o/$f.err" || { ERR=1; echo "== $f"; grep error "$OUT/o/$f.err" | head -20; }
done
for f in dock_fit layout/dock_layout; do clang $T -std=gnu11 -Wno-everything -O1 -c "$H/$f.c" -o "$OUT/o/$(basename $f).o" || ERR=1; done
[ $ERR = 0 ] || { echo "compile errors"; exit 1; }
FW=""; for n in Foundation CoreFoundation CoreGraphics QuartzCore ImageIO CoreServices CoreText ApplicationServices; do
	V=A; [ $n = Foundation ] && V=C; mkdir -p "$OUT/fw/$n.framework"; printf -- "--- !tapi-tbd\ntbd-version:     4\ntargets:         [ x86_64-macos ]\ninstall-name:    '/System/Library/Frameworks/$n.framework/Versions/$V/$n'\ncurrent-version: 1\nexports:\n  - targets:         [ x86_64-macos ]\n    symbols:         []\n...\n" > "$OUT/fw/$n.framework/$n.tbd"; FW="$FW -framework $n"; done
$LD -arch x86_64 -platform_version macos 14.0 14.0 -undefined dynamic_lookup -F"$OUT/fw" -L"$P/darwinator/tests/macho-toolchain" -L"$P/darwinator/tests/macho-toolchain/objc" -lSystem -lobjc $FW -o "$OUT/Dock" "$OUT"/o/*.o
# the Dock must really check in its services: a header that stubs bootstrap_check_in (SDK <servers/bootstrap.h> did) leaves every application without a Dock (no minimize)
$(ls -d /usr/local/llvm*/bin/llvm-nm | tail -1) -u "$OUT/Dock" | grep -q '_bootstrap_check_in' || { echo "Dock does not call bootstrap_check_in (stubbed by a header?)"; exit 1; }
mkdir -p "$OUT/Dock.app/Contents/MacOS" "$OUT/Dock.app/Contents/Resources"; cp "$OUT/Dock" "$OUT/Dock.app/Contents/MacOS/Dock"; cp "$H/Info.plist" "$OUT/Dock.app/Contents/Info.plist"; cp -R "$H/Resources/en.lproj" "$H/Resources/default.plist" "$OUT/Dock.app/Contents/Resources/"
file "$OUT/Dock" | cut -c1-120
