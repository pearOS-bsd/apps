#!/bin/sh
# sh build.sh OUTDIR   (macOS) -> OUTDIR/Stickies.app
set -e
H="$(cd "$(dirname "$0")" && pwd)"; A="$1/Stickies.app/Contents"; mkdir -p "$A/MacOS" "$A/Resources"
clang -arch "${ARCH:-$(uname -m)}" -mmacosx-version-min=14.0 -fobjc-arc -Wall -Wno-deprecated-declarations -Wno-nonnull -Werror "$H/src/main.m" -o "$A/MacOS/Stickies" -framework Cocoa -framework UniformTypeIdentifiers
cp "$H/Info.plist" "$A/Info.plist"; python3 "$H/tools/mkicon.py" "$A/Resources/AppIcon.icns"
