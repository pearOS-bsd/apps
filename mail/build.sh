#!/bin/sh
# sh build.sh OUTDIR   (macOS) -> OUTDIR/Mail.app.  VERSION/BUILD of the original go in with ML_VERSION/ML_BUILD.
set -e
H="$(cd "$(dirname "$0")" && pwd)"; A="$1/Mail.app/Contents"; mkdir -p "$A/MacOS" "$A/Resources"
clang -arch "${ARCH:-$(uname -m)}" -mmacosx-version-min=14.0 -fobjc-arc -Wall -Wno-deprecated-declarations "$H/src/main.m" -o "$A/MacOS/Mail" -framework Cocoa
sed -e "s/VERSION/${ML_VERSION:-16.0}/" -e "s/BUILD/${ML_BUILD:-3864.700.51.1.4}/" "$H/Info.plist" > "$A/Info.plist"
