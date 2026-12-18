#!/bin/sh
# sh build.sh OUTDIR   (macOS) -> OUTDIR/Magnifier.app.  APP_ID, APP_VERSION, APP_BUILD override the original's values.
set -e
H="$(cd "$(dirname "$0")" && pwd)"; A="$1/Magnifier.app/Contents"; mkdir -p "$A/MacOS" "$A/Resources"
clang -arch "${ARCH:-$(uname -m)}" -mmacosx-version-min=14.0 -fobjc-arc -Wall -Wno-deprecated-declarations -Wno-unused "$H/src/main.m" -o "$A/MacOS/Magnifier" -framework Cocoa -framework AVFoundation -framework QuartzCore
sed -e "s/APPID/${APP_ID:-com.apple.Magnifier}/" -e "s/VERSION/${APP_VERSION:-1.0}/" -e "s/BUILD/${APP_BUILD:-1}/" "$H/Info.plist" > "$A/Info.plist"
