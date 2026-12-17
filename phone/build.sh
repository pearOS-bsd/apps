#!/bin/sh
# sh build.sh OUTDIR   (macOS) -> OUTDIR/Phone.app.  APP_VERSION / APP_BUILD put the original's numbers in.
set -e
H="$(cd "$(dirname "$0")" && pwd)"; A="$1/Phone.app/Contents"; mkdir -p "$A/MacOS" "$A/Resources"
clang -arch "${ARCH:-$(uname -m)}" -mmacosx-version-min=14.0 -fobjc-arc -Wall -Wno-deprecated-declarations -Wno-unused "$H/src/main.m" -o "$A/MacOS/Phone" -framework Cocoa
sed -e "s/VERSION/${APP_VERSION:-1.0}/" -e "s/BUILD/${APP_BUILD:-1}/" "$H/Info.plist" > "$A/Info.plist"
python3 "$H/../common/appicon.py" handset "$A/Resources/AppIcon.icns" || true
