#!/bin/sh
# sh build.sh OUTDIR   (macOS) -> OUTDIR/Folder Actions Setup.app.  APP_VERSION / APP_BUILD put the original's numbers in.
set -e
H="$(cd "$(dirname "$0")" && pwd)"; A="$1/Folder Actions Setup.app/Contents"; mkdir -p "$A/MacOS" "$A/Resources"
clang -arch "${ARCH:-$(uname -m)}" -mmacosx-version-min=14.0 -fobjc-arc -Wall -Wno-deprecated-declarations -Wno-unused "$H/src/main.m" -o "$A/MacOS/Folder Actions Setup" -framework Cocoa 
sed -e "s/VERSION/${APP_VERSION:-1.2}/" -e "s/BUILD/${APP_BUILD:-39}/" "$H/Info.plist" > "$A/Info.plist"
python3 "$H/../common/appicon.py" book "$A/Resources/AppIcon.icns" || true
