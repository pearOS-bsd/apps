#!/bin/sh
# sh build.sh OUTDIR   (macOS) -> OUTDIR/Pafari.app.  APP_VERSION / APP_BUILD put the original's numbers in (Safari 26.6.2, build 21624.5.1.11.3).
set -e
H="$(cd "$(dirname "$0")" && pwd)"; A="$1/Pafari.app/Contents"; mkdir -p "$A/MacOS" "$A/Resources"
clang -arch "${ARCH:-$(uname -m)}" -mmacosx-version-min=14.0 -fobjc-arc -Wall -Wno-deprecated-declarations -Wno-unused "$H"/src/*.m -o "$A/MacOS/Pafari" -framework Cocoa -framework WebKit -framework UniformTypeIdentifiers -lsqlite3
# The bundle id is Apple's (com.apple.Safari).  On macOS, LaunchServices refuses to open a bundle with that id (open: error -10664, no window, no
# crash; running the executable directly works), so for a run on a Mac build with APP_ID=com.pearos.pafari.  The preferences domain stays com.apple.Safari.
sed -e "s/BUNDLEID/${APP_ID:-com.apple.Safari}/" -e "s/VERSION/${APP_VERSION:-26.6.2}/" -e "s/BUILD/${APP_BUILD:-21624.5.1.11.3}/" "$H/Info.plist" > "$A/Info.plist"
python3 "$H/../common/appicon.py" compass "$A/Resources/AppIcon.icns" || true
