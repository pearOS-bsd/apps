#!/bin/sh
# sh build.sh OUTDIR   (macOS) -> OUTDIR/Tips.app.  VERSION/BUILD of the original go in with APP_VERSION/APP_BUILD.
set -e
H="$(cd "$(dirname "$0")" && pwd)"; A="$1/Tips.app/Contents"; mkdir -p "$A/MacOS" "$A/Resources"
clang -arch "${ARCH:-$(uname -m)}" -mmacosx-version-min=14.0 -fobjc-arc -Wall -Wno-deprecated-declarations "$H/src/main.m" -o "$A/MacOS/Tips" -framework Cocoa -framework QuartzCore
sed -e "s/VERSION/${APP_VERSION:-26.7}/" -e "s/BUILD/${APP_BUILD:-527.5.1}/" "$H/Info.plist" > "$A/Info.plist"
