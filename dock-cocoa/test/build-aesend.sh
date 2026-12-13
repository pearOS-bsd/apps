#!/bin/sh
# Builds aesend (test/aesend.m) on FreeBSD like the Dock (build-bsd.sh): the Dock's build directory must exist (it holds the header copies).  sh build-aesend.sh DOCK-OUTDIR
set -e
OUT="${1:?output directory of the Dock (build-bsd.sh)}"; H="$(cd "$(dirname "$0")/.." && pwd)"; P="$(dirname "$(dirname "$H")")"; W="${SDK_WORK:-/root/oss}"; I="$W/sdk/usr/include"; C="$H/../controlcenter-cocoa/compat"
RES=$(ls -d /usr/local/llvm*/lib/clang/*/include 2>/dev/null | tail -1); LD=$(ls /usr/local/llvm*/bin/ld64.lld 2>/dev/null | tail -1)
T="--target=x86_64-apple-macosx14.0 -DXNU_PLATFORM_MacOSX -nostdinc -isystem $RES -isystem $I"
clang $T -x objective-c -fobjc-runtime=macosx-14.0 -fobjc-arc -Wno-everything -O1 -isystem "$OUT/ravyn" -isystem "$W/sdk/stubs" -isystem "$OUT/hdr" -isystem "$P/SDK/include" -I"$P/QuartzCore/include" -I"$C" -include "$C/CCCompat.h" -include "$H/compat/DockCompat.h" -c "$H/test/aesend.m" -o "$OUT/o/aesend.o"
$LD -arch x86_64 -platform_version macos 14.0 14.0 -undefined dynamic_lookup -F"$OUT/fw" -L"$P/darwinator/tests/macho-toolchain" -L"$P/darwinator/tests/macho-toolchain/objc" -lSystem -lobjc -framework Foundation -framework CoreFoundation -framework CoreServices -o "$OUT/aesend" "$OUT/o/aesend.o"
file "$OUT/aesend" | cut -c1-100
