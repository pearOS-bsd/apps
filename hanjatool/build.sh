#!/bin/sh
# sh build.sh OUTDIR   (macOS) -> OUTDIR/HanjaTool.app
set -e
H="$(cd "$(dirname "$0")" && pwd)"; A="$1/HanjaTool.app/Contents"; mkdir -p "$A/MacOS" "$A/Resources"
clang -arch "${ARCH:-$(uname -m)}" -mmacosx-version-min=14.0 -fobjc-arc -Wall -Wno-deprecated-declarations -I"$H/../common" "$H/src/main.m" -o "$A/MacOS/HanjaTool" -framework Cocoa -licucore
cp "$H/Info.plist" "$A/Info.plist"
python3 "$H/../common/appicon.py" book "$A/Resources/HanjaTool.icns" || true
