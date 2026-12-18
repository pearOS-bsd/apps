#!/bin/sh
# sh build.sh OUTDIR   (macOS) -> OUTDIR/Screen Sharing.app.  APP_ID, APP_VERSION, APP_BUILD override the original's values.
set -e
H="$(cd "$(dirname "$0")" && pwd)"; A="$1/Screen Sharing.app/Contents"; mkdir -p "$A/MacOS" "$A/Resources"
clang -arch "${ARCH:-$(uname -m)}" -mmacosx-version-min=14.0 -fobjc-arc -Wall -Wno-deprecated-declarations -Wno-unused "$H/src/main.m" -o "$A/MacOS/Screen Sharing" -framework Cocoa -framework QuartzCore
sed -e "s/APPID/${APP_ID:-com.apple.ScreenSharing}/" -e "s/VERSION/${APP_VERSION:-6.1}/" -e "s/BUILD/${APP_BUILD:-764.2.105.1}/" "$H/Info.plist" > "$A/Info.plist"
