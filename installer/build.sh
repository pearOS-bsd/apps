#!/bin/sh
# sh build.sh OUTDIR   (macOS) -> OUTDIR/Installer.app.  APP_VERSION / APP_BUILD put the original's numbers in.
set -e
H="$(cd "$(dirname "$0")" && pwd)"; A="$1/Installer.app/Contents"; mkdir -p "$A/MacOS" "$A/Resources"
clang -arch "${ARCH:-$(uname -m)}" -mmacosx-version-min=14.0 -fobjc-arc -Wall -Wno-deprecated-declarations -Wno-unused "$H/src/main.m" -o "$A/MacOS/Installer" -framework Cocoa -framework Security
sed -e "s/VERSION/${APP_VERSION:-6.2.0}/" -e "s/BUILD/${APP_BUILD:-1359.120.1.700.1}/" "$H/Info.plist" > "$A/Info.plist"
python3 "$H/../common/appicon.py" store "$A/Resources/AppIcon.icns" || true
