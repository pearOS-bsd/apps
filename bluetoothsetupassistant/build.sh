#!/bin/sh
# sh build.sh OUTDIR   (macOS) -> OUTDIR/BluetoothSetupAssistant.app
set -e
H="$(cd "$(dirname "$0")" && pwd)"; A="$1/BluetoothSetupAssistant.app/Contents"; mkdir -p "$A/MacOS" "$A/Resources"
clang -arch "${ARCH:-$(uname -m)}" -mmacosx-version-min=14.0 -fobjc-arc -Wall -Wno-deprecated-declarations -I"$H/../common" "$H/src/main.m" -o "$A/MacOS/BluetoothSetupAssistant" -framework Cocoa
cp "$H/Info.plist" "$A/Info.plist"
