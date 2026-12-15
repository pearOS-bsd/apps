#!/bin/sh
# sh build.sh OUTDIR   (macOS) -> OUTDIR/Calculator.app
set -e
H="$(cd "$(dirname "$0")" && pwd)"; A="$1/Calculator.app/Contents"; mkdir -p "$A/MacOS" "$A/Resources"
clang -arch "${ARCH:-$(uname -m)}" -mmacosx-version-min=14.0 -fobjc-arc -Wall -Wno-deprecated-declarations -Werror "$H/src/main.m" -o "$A/MacOS/Calculator" -framework Cocoa -framework QuartzCore
cp "$H/Info.plist" "$A/Info.plist"; python3 "$H/tools/mkicon.py" "$A/Resources/AppIcon.icns"
