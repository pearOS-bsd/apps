#!/bin/sh
# sh build.sh OUTDIR   (macOS) -> OUTDIR/Peeform.app.  APP_VERSION / APP_BUILD put the original's numbers in.
set -e
H="$(cd "$(dirname "$0")" && pwd)"; A="$1/Peeform.app/Contents"; mkdir -p "$A/MacOS" "$A/Resources"
clang -arch "${ARCH:-$(uname -m)}" -mmacosx-version-min=14.0 -fobjc-arc -Wall -Wno-deprecated-declarations -Wno-unused "$H/src/main.m" -o "$A/MacOS/Peeform" -framework Cocoa -framework QuartzCore
sed -e "s/VERSION/${APP_VERSION:-4.5}/" -e "s/BUILD/${APP_BUILD:-630.120.3}/" "$H/Info.plist" > "$A/Info.plist"
python3 "$H/../common/appicon.py" board "$A/Resources/AppIcon.icns" || true
