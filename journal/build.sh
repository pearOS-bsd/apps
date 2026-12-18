#!/bin/sh
# sh build.sh OUTDIR   (macOS) -> OUTDIR/Journal.app.  APP_VERSION / APP_BUILD put the original's numbers in.
set -e
H="$(cd "$(dirname "$0")" && pwd)"; A="$1/Journal.app/Contents"; mkdir -p "$A/MacOS" "$A/Resources"
clang -arch "${ARCH:-$(uname -m)}" -mmacosx-version-min=14.0 -fobjc-arc -Wall -Wno-deprecated-declarations -Wno-unused "$H/src/main.m" -o "$A/MacOS/Journal" -framework Cocoa
sed -e "s/APPID/${APP_ID:-com.apple.journal}/" -e "s/VERSION/${APP_VERSION:-2.0}/" -e "s/BUILD/${APP_BUILD:-49.120.2}/" "$H/Info.plist" > "$A/Info.plist"
python3 "$H/../common/appicon.py" book "$A/Resources/AppIcon.icns" || true
