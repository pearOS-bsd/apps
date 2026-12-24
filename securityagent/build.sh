#!/bin/sh
# sh build.sh OUTDIR   (macOS) -> OUTDIR/SecurityAgent.app
set -e
H="$(cd "$(dirname "$0")" && pwd)"; A="$1/SecurityAgent.app/Contents"; mkdir -p "$A/MacOS"
clang -arch "${ARCH:-$(uname -m)}" -mmacosx-version-min=14.0 -fobjc-arc -Wall -Wno-deprecated-declarations "$H/src/main.m" -o "$A/MacOS/SecurityAgent" -framework Cocoa
cp "$H/Info.plist" "$A/Info.plist"
codesign -f -s - "$1/SecurityAgent.app"
