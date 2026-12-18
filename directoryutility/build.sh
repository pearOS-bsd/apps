#!/bin/sh
# sh build.sh OUTDIR   (macOS) -> OUTDIR/Directory Utility.app.  APP_VERSION / APP_BUILD put the original's numbers in.
set -e
H="$(cd "$(dirname "$0")" && pwd)"; A="$1/Directory Utility.app/Contents"; mkdir -p "$A/MacOS" "$A/Resources"
clang -arch "${ARCH:-$(uname -m)}" -mmacosx-version-min=14.0 -fobjc-arc -Wall -Wno-deprecated-declarations -Wno-unused "$H/src/main.m" -o "$A/MacOS/Directory Utility" -framework Cocoa -framework OpenDirectory -framework Security
sed -e "s/VERSION/${APP_VERSION:-7.0}/" -e "s/BUILD/${APP_BUILD:-464}/" "$H/Info.plist" > "$A/Info.plist"
python3 "$H/../common/appicon.py" wheel "$A/Resources/AppIcon.icns" || true
