#!/bin/sh
# sh build.sh OUTDIR   (macOS) -> OUTDIR/ColorPink Utility.app.  APP_VERSION / APP_BUILD put the original's numbers in.
set -e
H="$(cd "$(dirname "$0")" && pwd)"; A="$1/ColorPink Utility.app/Contents"; mkdir -p "$A/MacOS" "$A/Resources"
clang -arch "${ARCH:-$(uname -m)}" -mmacosx-version-min=14.0 -fobjc-arc -Wall -Wno-deprecated-declarations -Wno-unused "$H/src/main.m" -o "$A/MacOS/ColorPink Utility" -framework Cocoa -framework ApplicationServices
# The bundle id is Apple's (com.apple.ColorSyncUtility).  On macOS, LaunchServices refuses to open a bundle with that id (open: error -10664, no window, no
# crash; running the executable directly works), so for a run on a Mac build with APP_ID=com.pearos.colorpinkutility.
sed -e "s/BUNDLEID/${APP_ID:-com.apple.ColorSyncUtility}/" -e "s/VERSION/${APP_VERSION:-12.2}/" -e "s/BUILD/${APP_BUILD:-1}/" "$H/Info.plist" > "$A/Info.plist"
python3 "$H/../common/appicon.py" wheel "$A/Resources/AppIcon.icns" || true
