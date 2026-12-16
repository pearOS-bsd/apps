#!/bin/sh
# sh build.sh OUTDIR   (macOS) -> OUTDIR/Migration Assistant.app
set -e
H="$(cd "$(dirname "$0")" && pwd)"; A="$1/Migration Assistant.app/Contents"; mkdir -p "$A/MacOS" "$A/Resources"
clang -arch "${ARCH:-$(uname -m)}" -mmacosx-version-min=14.0 -fobjc-arc -Wall -Wno-deprecated-declarations "$H/src/main.m" -o "$A/MacOS/Migration Assistant" -framework Cocoa
cp "$H/Info.plist" "$A/Info.plist"
