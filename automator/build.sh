#!/bin/sh
# sh build.sh OUTDIR   (macOS) -> OUTDIR/Automator.app.  APP_VERSION / APP_BUILD put the original's numbers in.
set -e
H="$(cd "$(dirname "$0")" && pwd)"; A="$1/Automator.app/Contents"; mkdir -p "$A/MacOS" "$A/Resources"
clang -arch "${ARCH:-$(uname -m)}" -mmacosx-version-min=14.0 -fobjc-arc -Wall -Wno-deprecated-declarations -Wno-unused "$H/src/main.m" -o "$A/MacOS/Automator" -framework Cocoa -framework Automator
sed -e "s/VERSION/${APP_VERSION:-2.10}/" -e "s/BUILD/${APP_BUILD:-534.1}/" "$H/Info.plist" > "$A/Info.plist"
python3 "$H/../common/appicon.py" pad "$A/Resources/AppIcon.icns" || true
