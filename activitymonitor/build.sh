#!/bin/sh
# sh build.sh OUTDIR   (macOS) -> OUTDIR/Activity Monitor.app.  VERSION/BUILD of the original go in with AM_VERSION/AM_BUILD.
set -e
H="$(cd "$(dirname "$0")" && pwd)"; A="$1/Activity Monitor.app/Contents"; mkdir -p "$A/MacOS" "$A/Resources"
clang -arch "${ARCH:-$(uname -m)}" -mmacosx-version-min=14.0 -fobjc-arc -Wall -Wno-deprecated-declarations -Wno-unused "$H/src/main.m" -o "$A/MacOS/Activity Monitor" -framework Cocoa
sed -e "s/VERSION/${AM_VERSION:-10.14}/" -e "s/BUILD/${AM_BUILD:-1040}/" "$H/Info.plist" > "$A/Info.plist"
[ -f "$H/tools/mkicon.py" ] && python3 "$H/tools/mkicon.py" "$A/Resources/AppIcon.icns" || true
