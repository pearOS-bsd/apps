#!/bin/sh
# sh build.sh OUTDIR   (macOS) -> OUTDIR/DiskImageMounter.app.  VERSION/BUILD of the original go in with DM_VERSION/DM_BUILD.
set -e
H="$(cd "$(dirname "$0")" && pwd)"; A="$1/DiskImageMounter.app/Contents"; mkdir -p "$A/MacOS" "$A/Resources"
clang -arch "${ARCH:-$(uname -m)}" -mmacosx-version-min=14.0 -fobjc-arc -Wall -Wno-deprecated-declarations "$H/src/main.m" -o "$A/MacOS/DiskImageMounter" -framework Cocoa
sed -e "s/VERSION/${DM_VERSION:-1.0}/" -e "s/BUILD/${DM_BUILD:-1}/" "$H/Info.plist" > "$A/Info.plist"
