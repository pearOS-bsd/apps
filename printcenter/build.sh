#!/bin/sh
# sh build.sh OUTDIR   (macOS) -> OUTDIR/Print Center.app.  APP_ID, APP_VERSION, APP_BUILD override the original's values.
set -e
H="$(cd "$(dirname "$0")" && pwd)"; A="$1/Print Center.app/Contents"; mkdir -p "$A/MacOS" "$A/Resources"
clang -arch "${ARCH:-$(uname -m)}" -mmacosx-version-min=14.0 -fobjc-arc -Wall -Wno-deprecated-declarations -Wno-unused "$H/src/main.m" -o "$A/MacOS/Print Center" -framework Cocoa -framework AVFoundation -framework QuartzCore
sed -e "s/APPID/${APP_ID:-com.apple.printcenter}/" -e "s/VERSION/${APP_VERSION:-1.0}/" -e "s/BUILD/${APP_BUILD:-32.7}/" "$H/Info.plist" > "$A/Info.plist"
