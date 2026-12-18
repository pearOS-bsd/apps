#!/bin/sh
# sh build.sh OUTDIR   (macOS) -> OUTDIR/VoiceOver Quickstart.app
set -e
H="$(cd "$(dirname "$0")" && pwd)"; A="$1/VoiceOver Quickstart.app/Contents"; mkdir -p "$A/MacOS" "$A/Resources"
clang -arch "${ARCH:-$(uname -m)}" -mmacosx-version-min=14.0 -fobjc-arc -Wall -Wno-deprecated-declarations "$H/src/main.m" -o "$A/MacOS/VoiceOver Quickstart" -framework Cocoa
cp "$H/Info.plist" "$A/Info.plist"
python3 "$H/../common/appicon.py" voice "$A/Resources/AppIcon.icns" || true
