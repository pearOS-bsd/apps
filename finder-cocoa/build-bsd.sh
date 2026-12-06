#!/bin/sh
# Builds Finder.app (the Cocoa one) ON FreeBSD (pearOS), without a Mac, the way apps/controlcenter-cocoa/build-bsd.sh builds ControlCenter: clang for x86_64-apple-macosx + ld64.lld, the open header tree
# of dyld/tools/sdk (SDK_WORK), ControlCenter's compat headers, text stubs of the frameworks (the symbols bind at run time to the frameworks dyld finds; AppKit is loaded by the program).
#   sh build-bsd.sh OUTDIR       FC_SDK=26.0 (DEFAULT: the SDK the Finder is linked against, LC_BUILD_VERSION sdk; the glass path of AppKit, Liquid Glass, is chosen by it: dyld (build-dyld.sh, extended version map, on by default) turns the
#                                main program's SDK into a version set and AppKit builds the Tahoe tree when the set is "fall 2025" or later; on a dyld without the extended map an SDK 26 program still gets the set of 14.3, so the
#                                classic look: harmless).  FC_SDK=14.0 links the classic Finder (escape hatch, the pre-glass look on every dyld).
#                                FC_EXTRA_SRC="/path/FCStackProbe.m" adds source files (test/e2e/dbg/FCStackProbe.m: a stack sampler, os_log capture and AppKit probes, off unless its trigger files exist)
set -e
OUT="${1:?output directory}"; H="$(cd "$(dirname "$0")" && pwd)"; P="$(dirname "$(dirname "$H")")"; W="${SDK_WORK:-/root/oss}"; I="$W/sdk/usr/include"; CC="$H/../controlcenter-cocoa"
RES=$(ls -d /usr/local/llvm*/lib/clang/*/include 2>/dev/null | tail -1); LD=$(ls /usr/local/llvm*/bin/ld64.lld 2>/dev/null | tail -1)
mkdir -p "$OUT/o" "$OUT/fw"
[ -d "$OUT/ravyn" ] || { cp -R "$W/sdk/ravyn" "$OUT/ravyn"; grep -rl "typedef float CGFloat;" "$OUT/ravyn" | while read f; do sed -i.bak "s/typedef float CGFloat;/typedef double CGFloat;/" "$f"; rm -f "$f.bak"; done; }
# NSComparisonResult is an NSInteger enum on the Mac: a comparator block compiled against the int enum returns -1 as 0x00000000ffffffff and sortUsingComparator: runs backwards (dyld 078ce9d, docs/development/SCROLL-VIEWS.md)
sed -i.bak "s/typedef enum NSComparisonResult {/typedef enum NSComparisonResult : long {/" "$OUT/ravyn/Foundation/NSObject.h"; rm -f "$OUT/ravyn/Foundation/NSObject.h.bak"
T="--target=x86_64-apple-macosx14.0 -DXNU_PLATFORM_MacOSX -nostdinc -isystem $RES -isystem $I"
OBJC="$T -x objective-c -fobjc-runtime=macosx-14.0 -fobjc-arc -Wno-everything -Werror=implicit-function-declaration -Werror=int-conversion -O1 -isystem "$OUT/ravyn" -isystem "$W/sdk/stubs" -isystem "$P/SDK/include" -I"$P/QuartzCore/include" -I"$CC/compat" -include "$CC/compat/CCCompat.h" -I"$CC" -DFC_OPEN_HEADERS -I"$H""
for f in "$H"/*.m $FC_EXTRA_SRC; do clang $OBJC -c "$f" -o "$OUT/o/$(basename "$f" .m).o" 2>&1 | grep -E "error" -A3 | head -${FC_ERRORS:-12}; done
for f in "$H"/*.m; do [ -s "$OUT/o/$(basename "$f" .m).o" ] || { echo "ERROR: $f did not compile (a Finder without it starts and dies on an undefined symbol)"; exit 1; }; done
clang $T -x objective-c -fobjc-runtime=macosx-14.0 -fobjc-arc -Wno-everything -O1 -isystem "$OUT/ravyn" -isystem "$W/sdk/stubs" -isystem "$P/SDK/include" -I"$P/QuartzCore/include" -c "$H/../dock-cocoa/DockIcons.m" -o "$OUT/o/DockIcons.o"       # the Dock's IconServices calls, shared
clang $T -x objective-c -fobjc-runtime=macosx-14.0 -fobjc-arc -Wno-everything -O1 -isystem "$OUT/ravyn" -isystem "$W/sdk/stubs" -isystem "$P/SDK/include" -I"$P/QuartzCore/include" -c "$H/../controlcenter-cocoa/CCSymbols.m" -o "$OUT/o/CCSymbols.o"       # the Control Center's symbol renderer (CoreGlyphs through CoreUI), shared
FW=""; for n in Foundation CoreFoundation CoreGraphics ApplicationServices AppKit; do V=A; [ $n = Foundation ] && V=C; [ $n = AppKit ] && V=C; mkdir -p "$OUT/fw/$n.framework"; printf -- "--- !tapi-tbd\ntbd-version:     4\ntargets:         [ x86_64-macos ]\ninstall-name:    '/System/Library/Frameworks/$n.framework/Versions/$V/$n'\ncurrent-version: 1\nexports:\n  - targets:         [ x86_64-macos ]\n    symbols:         []\n...\n" > "$OUT/fw/$n.framework/$n.tbd"; FW="$FW -framework $n"; done
$LD -arch x86_64 -platform_version macos 14.0 ${FC_SDK:-26.0} -undefined dynamic_lookup -F"$OUT/fw" -L"$P/darwinator/tests/macho-toolchain" -L"$P/darwinator/tests/macho-toolchain/objc" -lSystem -lobjc $FW -o "$OUT/Finder" "$OUT"/o/*.o
mkdir -p "$OUT/Finder.app/Contents/MacOS"; cp "$OUT/Finder" "$OUT/Finder.app/Contents/MacOS/Finder"; cp "$H/Info.plist" "$OUT/Finder.app/Contents/Info.plist"
file "$OUT/Finder" | cut -c1-120
