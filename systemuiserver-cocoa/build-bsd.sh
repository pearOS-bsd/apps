#!/bin/sh
# Builds the SystemUIServer agent ON FreeBSD (pearOS): sh build-bsd.sh OUTDIR     (SDK_WORK as for the other apps)
set -e
OUT="${1:?output directory}"; H="$(cd "$(dirname "$0")" && pwd)"; P="$(dirname "$(dirname "$H")")"; W="${SDK_WORK:-/root/oss}"; I="$W/sdk/usr/include"; CC="$H/../controlcenter-cocoa"
RES=$(ls -d /usr/local/llvm*/lib/clang/*/include 2>/dev/null | tail -1); LD=$(ls /usr/local/llvm*/bin/ld64.lld 2>/dev/null | tail -1)
mkdir -p "$OUT/o" "$OUT/fw"
[ -d "$OUT/ravyn" ] || { cp -R "$W/sdk/ravyn" "$OUT/ravyn"; grep -rl "typedef float CGFloat;" "$OUT/ravyn" | while read f; do sed -i.bak "s/typedef float CGFloat;/typedef double CGFloat;/" "$f"; rm -f "$f.bak"; done; }
T="--target=x86_64-apple-macosx14.0 -DXNU_PLATFORM_MacOSX -nostdinc -isystem $RES -isystem $I"
clang $T -x objective-c -fobjc-runtime=macosx-14.0 -fobjc-arc -Wno-everything -Werror=implicit-function-declaration -Werror=int-conversion -O1 -DOPEN_HEADERS -isystem "$OUT/ravyn" -isystem "$W/sdk/stubs" -isystem "$P/SDK/include" -I"$CC/compat" -include "$CC/compat/CCCompat.h" -I"$H" -c "$H/main.m" -o "$OUT/o/main.o"
FW=""; for n in Foundation CoreFoundation ApplicationServices AppKit SkyLight; do V=A; [ $n = Foundation ] && V=C; [ $n = AppKit ] && V=C; D=Frameworks; [ $n = SkyLight ] && D=PrivateFrameworks; mkdir -p "$OUT/fw/$n.framework"; printf -- "--- !tapi-tbd\ntbd-version:     4\ntargets:         [ x86_64-macos ]\ninstall-name:    '/System/Library/$D/$n.framework/Versions/$V/$n'\ncurrent-version: 1\nexports:\n  - targets:         [ x86_64-macos ]\n    symbols:         []\n...\n" > "$OUT/fw/$n.framework/$n.tbd"; FW="$FW -framework $n"; done
$LD -arch x86_64 -platform_version macos 14.0 14.0 -undefined dynamic_lookup -F"$OUT/fw" -L"$P/darwinator/tests/macho-toolchain" -L"$P/darwinator/tests/macho-toolchain/objc" -lSystem -lobjc $FW -o "$OUT/SystemUIServer" "$OUT/o/main.o"
mkdir -p "$OUT/SystemUIServer.app/Contents/MacOS"; cp "$OUT/SystemUIServer" "$OUT/SystemUIServer.app/Contents/MacOS/SystemUIServer"; cp "$H/Info.plist" "$OUT/SystemUIServer.app/Contents/Info.plist"
file "$OUT/SystemUIServer" | cut -c1-120
