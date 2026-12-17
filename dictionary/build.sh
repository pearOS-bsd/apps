#!/bin/sh
# sh build.sh OUTDIR   (macOS) -> OUTDIR/Dictionary.app.  VERSION/BUILD of the original go in with DC_VERSION/DC_BUILD.
set -e
H="$(cd "$(dirname "$0")" && pwd)"; A="$1/Dictionary.app/Contents"; mkdir -p "$A/MacOS" "$A/Resources"
clang -arch "${ARCH:-$(uname -m)}" -mmacosx-version-min=14.0 -fobjc-arc -Wall -Wno-deprecated-declarations "$H/src/main.m" -o "$A/MacOS/Dictionary" -framework Cocoa
sed -e "s/VERSION/${DC_VERSION:-2.3.0}/" -e "s/BUILD/${DC_BUILD:-294}/" "$H/Info.plist" > "$A/Info.plist"
