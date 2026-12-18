#!/bin/sh
# sh build.sh OUTDIR   (macOS) -> OUTDIR/Phone Mirroring.app.  APP_ID, APP_VERSION, APP_BUILD override the original's values.
set -e
H="$(cd "$(dirname "$0")" && pwd)"; A="$1/Phone Mirroring.app/Contents"; mkdir -p "$A/MacOS" "$A/Resources"
clang -arch "${ARCH:-$(uname -m)}" -mmacosx-version-min=14.0 -fobjc-arc -Wall -Wno-deprecated-declarations -Wno-unused "$H/src/main.m" -o "$A/MacOS/iPhone Mirroring" -framework Cocoa -framework QuartzCore
sed -e "s/APPID/${APP_ID:-com.apple.ScreenContinuity}/" -e "s/VERSION/${APP_VERSION:-1.6}/" -e "s/BUILD/${APP_BUILD:-98.5}/" "$H/Info.plist" > "$A/Info.plist"
