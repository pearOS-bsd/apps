#!/bin/sh
# cc-bsd.sh SRC OUT TARGET: one launcher, on FreeBSD (clang for x86_64-apple-macosx + ld64.lld, the open header tree; the way controlcenter-cocoa/build-bsd.sh does it)
set -e
H="$(cd "$(dirname "$0")/.." && pwd)"; P="$(dirname "$(dirname "$H")")"; W="${SDK_WORK:-/root/oss}"; I="$W/sdk/usr/include"; CC="$P/apps/controlcenter-cocoa"; [ -d "$CC" ] || CC="$H/../controlcenter-cocoa"
RES=$(ls -d /usr/local/llvm*/lib/clang/*/include 2>/dev/null | tail -1); LD=$(ls /usr/local/llvm*/bin/ld64.lld 2>/dev/null | tail -1)
T="--target=x86_64-apple-macosx14.0 -DXNU_PLATFORM_MacOSX -nostdinc -isystem $RES -isystem $I"
O="$2.o"; FWD="${BSD_WORK:?}/fw"; R="$BSD_WORK/ravyn"
L=c; case "$1" in *.m) L="objective-c -fobjc-runtime=macosx-14.0 -fobjc-arc -isystem $R -isystem $W/sdk/stubs -isystem $P/SDK/include -I$CC/compat -include $CC/compat/CCCompat.h" ;; *) L="c -isystem $W/sdk/stubs -isystem $P/SDK/include" ;; esac
clang $T -x $L -Wno-everything -Werror=implicit-function-declaration -Werror=int-conversion -O1 -DOPEN_HEADERS -DTARGET="\"$3\"" -I"$H/compat" -c "$1" -o "$O"
FW=""; case "$1" in *aboutthismac.m) A=AppKit ;; *) A= ;; esac
for n in Foundation CoreFoundation ApplicationServices CoreServices $A; do FW="$FW -framework $n"; done
$LD -arch x86_64 -platform_version macos 14.0 14.0 -undefined dynamic_lookup -F"$FWD" -L"$P/darwinator/tests/macho-toolchain" -L"$P/darwinator/tests/macho-toolchain/objc" -lSystem -lobjc $FW -o "$2" "$O"
rm "$O"
