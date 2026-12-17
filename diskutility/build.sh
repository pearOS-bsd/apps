#!/bin/sh
# sh build.sh OUTDIR   (macOS) -> OUTDIR/Disk Utility.app.  DU_VERSION / DU_BUILD: the version of the original.
set -e
H="$(cd "$(dirname "$0")" && pwd)"; A="$1/Disk Utility.app/Contents"; mkdir -p "$A/MacOS" "$A/Resources"
clang -arch "${ARCH:-$(uname -m)}" -mmacosx-version-min=14.0 -fobjc-arc -Wall -Wno-deprecated-declarations "$H/src/main.m" -o "$A/MacOS/Disk Utility" -framework Cocoa
sed -e "s/VERSION/${DU_VERSION:-22.1}/" -e "s/BUILD/${DU_BUILD:-1}/" "$H/Info.plist" > "$A/Info.plist"
