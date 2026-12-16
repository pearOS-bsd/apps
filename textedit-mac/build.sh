#!/bin/sh
# sh build.sh OUTDIR   (macOS) -> OUTDIR/TextEdit.app
set -e
H="$(cd "$(dirname "$0")" && pwd)"; A="$1/TextEdit.app/Contents"; mkdir -p "$A/MacOS" "$A/Resources"
clang -arch "${ARCH:-$(uname -m)}" -mmacosx-version-min=14.0 -fobjc-arc -Wall -Wno-deprecated-declarations -Wno-unused-function -Wno-nonnull -I"$H/src" -Werror "$H/src/main.m" -o "$A/MacOS/TextEdit" -framework Cocoa -framework UniformTypeIdentifiers
cp "$H/Info.plist" "$A/Info.plist"; python3 "$H/tools/mkicon.py" "$A/Resources/AppIcon.icns"
