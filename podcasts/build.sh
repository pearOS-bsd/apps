#!/bin/sh
# sh build.sh OUTDIR   (macOS) -> OUTDIR/Podcasts.app.  VERSION/BUILD of the original go in with APP_VERSION/APP_BUILD.
set -e
H="$(cd "$(dirname "$0")" && pwd)"; A="$1/Podcasts.app/Contents"; mkdir -p "$A/MacOS" "$A/Resources"
clang -arch "${ARCH:-$(uname -m)}" -mmacosx-version-min=14.0 -fobjc-arc -Wall -Wno-deprecated-declarations "$H/src/main.m" -o "$A/MacOS/Podcasts" -framework Cocoa -framework QuartzCore
sed -e "s/VERSION/${APP_VERSION:-1.1.0}/" -e "s/BUILD/${APP_BUILD:-4025.700.3}/" "$H/Info.plist" > "$A/Info.plist"
