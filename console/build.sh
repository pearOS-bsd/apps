#!/bin/sh
# sh build.sh OUTDIR   (macOS) -> OUTDIR/Console.app.  CO_VERSION / CO_BUILD put the original's numbers in.
set -e
H="$(cd "$(dirname "$0")" && pwd)"; A="$1/Console.app/Contents"; mkdir -p "$A/MacOS" "$A/Resources"
clang -arch "${ARCH:-$(uname -m)}" -mmacosx-version-min=14.0 -fobjc-arc -Wall -Wno-deprecated-declarations -Wno-unused "$H/src/main.m" -o "$A/MacOS/Console" -framework Cocoa
sed -e "s/VERSION/${CO_VERSION:-1.1}/" -e "s/BUILD/${CO_BUILD:-1}/" "$H/Info.plist" > "$A/Info.plist"
[ -f "$H/tools/mkicon.py" ] && python3 "$H/tools/mkicon.py" "$A/Resources/AppIcon.icns" || true
