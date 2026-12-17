#!/bin/sh
# sh build.sh OUTDIR   (macOS) -> OUTDIR/Audio MIDI Setup.app.  The version of the original goes in with AMS_VERSION.
set -e
H="$(cd "$(dirname "$0")" && pwd)"; A="$1/Audio MIDI Setup.app/Contents"; mkdir -p "$A/MacOS" "$A/Resources"
clang -arch "${ARCH:-$(uname -m)}" -mmacosx-version-min=14.0 -fobjc-arc -Wall -Wno-deprecated-declarations "$H/src/main.m" -o "$A/MacOS/Audio MIDI Setup" -framework Cocoa -framework CoreAudio -framework CoreMIDI
sed -e "s/VERSION/${AMS_VERSION:-3.8}/g" "$H/Info.plist" > "$A/Info.plist"
