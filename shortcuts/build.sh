#!/bin/sh
# sh build.sh OUTDIR   (macOS) -> OUTDIR/Shortcuts.app.  APP_VERSION / APP_BUILD put the original's numbers in.
set -e
H="$(cd "$(dirname "$0")" && pwd)"; A="$1/Shortcuts.app/Contents"; mkdir -p "$A/MacOS" "$A/Resources"
clang -arch "${ARCH:-$(uname -m)}" -mmacosx-version-min=14.0 -fobjc-arc -Wall -Wno-deprecated-declarations -Wno-unused "$H/src/main.m" -o "$A/MacOS/Shortcuts" -framework Cocoa
sed -e "s/VERSION/${APP_VERSION:-7.0}/" -e "s/BUILD/${APP_BUILD:-4711.1.3}/" "$H/Info.plist" > "$A/Info.plist"
python3 "$H/../common/appicon.py" bolt "$A/Resources/AppIcon.icns" || true
