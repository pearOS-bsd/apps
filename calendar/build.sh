#!/bin/sh
# sh build.sh OUTDIR   (macOS) -> OUTDIR/Calendar.app.  VERSION/BUILD of the original go in with CAL_VERSION/CAL_BUILD.
set -e
H="$(cd "$(dirname "$0")" && pwd)"; A="$1/Calendar.app/Contents"; mkdir -p "$A/MacOS" "$A/Resources"
clang -arch "${ARCH:-$(uname -m)}" -mmacosx-version-min=14.0 -fobjc-arc -Wall -Wno-deprecated-declarations "$H/src/main.m" -o "$A/MacOS/Calendar" -framework Cocoa -framework UniformTypeIdentifiers
sed -e "s/VERSION/${CAL_VERSION:-16.0}/" -e "s/BUILD/${CAL_BUILD:-3036.4.14}/" "$H/Info.plist" > "$A/Info.plist"
