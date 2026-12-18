#!/bin/sh
# sh build.sh OUTDIR   (macOS) -> OUTDIR/Expansion Slot Utility.app
set -e
H="$(cd "$(dirname "$0")" && pwd)"; A="$1/Expansion Slot Utility.app/Contents"; mkdir -p "$A/MacOS" "$A/Resources"
clang -arch "${ARCH:-$(uname -m)}" -mmacosx-version-min=14.0 -fobjc-arc -Wall -Wno-deprecated-declarations -Werror "$H/src/main.m" -o "$A/MacOS/Expansion Slot Utility" -framework Cocoa
cp "$H/Info.plist" "$A/Info.plist"; python3 "$H/tools/mkicon.py" "$A/Resources/AppIcon.icns"
