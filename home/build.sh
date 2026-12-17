#!/bin/sh
# sh build.sh OUTDIR   (macOS) -> OUTDIR/Home.app.  VERSION/BUILD of the original go in with APP_VERSION/APP_BUILD.
set -e
H="$(cd "$(dirname "$0")" && pwd)"; A="$1/Home.app/Contents"; mkdir -p "$A/MacOS" "$A/Resources"
clang -arch "${ARCH:-$(uname -m)}" -mmacosx-version-min=14.0 -fobjc-arc -Wall -Wno-deprecated-declarations "$H/src/main.m" -o "$A/MacOS/Home" -framework Cocoa -framework QuartzCore
sed -e "s/VERSION/${APP_VERSION:-11.0}/" -e "s/BUILD/${APP_BUILD:-1}/" "$H/Info.plist" > "$A/Info.plist"
