#!/bin/sh
# sh build.sh OUTDIR   (macOS) -> OUTDIR/Script Editor.app.  VERSION/BUILD of the original go in with SE_VERSION/SE_BUILD.
set -e
H="$(cd "$(dirname "$0")" && pwd)"; A="$1/Script Editor.app/Contents"; mkdir -p "$A/MacOS" "$A/Resources"
clang -arch "${ARCH:-$(uname -m)}" -mmacosx-version-min=14.0 -fobjc-arc -Wall -Wno-deprecated-declarations -Wno-unused "$H/src/main.m" -o "$A/MacOS/Script Editor" -framework Cocoa -framework OSAKit
sed -e "s/VERSION/${SE_VERSION:-2.11}/" -e "s/BUILD/${SE_BUILD:-235}/" "$H/Info.plist" > "$A/Info.plist"
[ -f "$H/tools/mkicon.py" ] && python3 "$H/tools/mkicon.py" "$A/Resources/AppIcon.icns" || true
