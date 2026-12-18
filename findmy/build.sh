#!/bin/sh
# sh build.sh OUTDIR   (macOS) -> OUTDIR/FindIt.app.  APP_VERSION / APP_BUILD put the original's numbers in.
set -e
H="$(cd "$(dirname "$0")" && pwd)"; A="$1/FindIt.app/Contents"; mkdir -p "$A/MacOS" "$A/Resources"
clang -arch "${ARCH:-$(uname -m)}" -mmacosx-version-min=14.0 -fobjc-arc -Wall -Wno-deprecated-declarations -Wno-unused "$H/src/main.m" -o "$A/MacOS/FindIt" -framework Cocoa -framework MapKit -framework CoreLocation
sed -e "s/APPID/${APP_ID:-com.apple.findmy}/" -e "s/VERSION/${APP_VERSION:-4.0}/" -e "s/BUILD/${APP_BUILD:-442.26.4.19.1}/" "$H/Info.plist" > "$A/Info.plist"
python3 "$H/../common/appicon.py" radar "$A/Resources/AppIcon.icns" || true
