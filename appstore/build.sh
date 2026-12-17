#!/bin/sh
# sh build.sh OUTDIR   (macOS) -> OUTDIR/Pear Store.app.  APP_VERSION / APP_BUILD put the original's numbers in.
set -e
H="$(cd "$(dirname "$0")" && pwd)"; A="$1/Pear Store.app/Contents"; mkdir -p "$A/MacOS" "$A/Resources"
clang -arch "${ARCH:-$(uname -m)}" -mmacosx-version-min=14.0 -fobjc-arc -Wall -Wno-deprecated-declarations -Wno-unused "$H/src/main.m" -o "$A/MacOS/Pear Store" -framework Cocoa
sed -e "s/VERSION/${APP_VERSION:-3.0}/" -e "s/BUILD/${APP_BUILD:-1011.6.3.1.1}/" "$H/Info.plist" > "$A/Info.plist"
python3 "$H/../common/appicon.py" store "$A/Resources/AppIcon.icns" || true
