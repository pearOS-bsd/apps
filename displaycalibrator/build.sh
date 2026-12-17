#!/bin/sh
# sh build.sh OUTDIR   (macOS) -> OUTDIR/Display Calibrator.app
set -e
H="$(cd "$(dirname "$0")" && pwd)"; A="$1/Display Calibrator.app/Contents"; mkdir -p "$A/MacOS" "$A/Resources"
clang -arch "${ARCH:-$(uname -m)}" -mmacosx-version-min=14.0 -fobjc-arc -Wall -Wno-deprecated-declarations "$H/src/main.m" -o "$A/MacOS/Display Calibrator" -framework Cocoa
cp "$H/Info.plist" "$A/Info.plist"
