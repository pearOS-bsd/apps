#!/bin/sh
# sh build.sh OUTDIR   (macOS) -> OUTDIR/Automator Application Stub.app
set -e
H="$(cd "$(dirname "$0")" && pwd)"; A="$1/Automator Application Stub.app/Contents"; mkdir -p "$A/MacOS" "$A/Resources"
clang -arch "${ARCH:-$(uname -m)}" -mmacosx-version-min=14.0 -fobjc-arc -Wall -Wno-deprecated-declarations -I"$H/../common" "$H/src/main.m" -o "$A/MacOS/Automator Application Stub" -framework Cocoa -framework QuartzCore
cp "$H/Info.plist" "$A/Info.plist"
