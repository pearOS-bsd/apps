#!/bin/sh
# sh build.sh OUTDIR   (macOS) -> OUTDIR/UserNotificationCenter.app
set -e
H="$(cd "$(dirname "$0")" && pwd)"; A="$1/UserNotificationCenter.app/Contents"; mkdir -p "$A/MacOS" "$A/Resources"
clang -arch "${ARCH:-$(uname -m)}" -mmacosx-version-min=14.0 -fobjc-arc -Wall -Wno-deprecated-declarations "$H/src/main.m" -o "$A/MacOS/UserNotificationCenter" -framework Cocoa
cp "$H/Info.plist" "$A/Info.plist"
clang -arch "${ARCH:-$(uname -m)}" "$H/test/client.c" -o "$1/uncclient" -framework CoreFoundation
