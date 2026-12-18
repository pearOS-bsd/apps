#!/bin/sh
# sh build.sh OUTDIR   (macOS) -> OUTDIR/WorkoutAlert-Mac.app
set -e
H="$(cd "$(dirname "$0")" && pwd)"; A="$1/WorkoutAlert-Mac.app/Contents"; mkdir -p "$A/MacOS" "$A/Resources"
clang -arch "${ARCH:-$(uname -m)}" -mmacosx-version-min=14.0 -fobjc-arc -Wall -Wno-deprecated-declarations -I"$H/../common" "$H/src/main.m" -o "$A/MacOS/WorkoutAlert-Mac" -framework Cocoa -framework QuartzCore
cp "$H/Info.plist" "$A/Info.plist"
if [ -d "$H/Resources" ]; then cp -R "$H/Resources/." "$A/Resources/"; fi   # OUR Localizable.strings (en)
