#!/bin/sh
# sh build.sh OUTDIR   (macOS) -> OUTDIR/VoiceMemos.app.  VERSION/BUILD of the original go in with APP_VERSION/APP_BUILD.
set -e
H="$(cd "$(dirname "$0")" && pwd)"; A="$1/VoiceMemos.app/Contents"; mkdir -p "$A/MacOS" "$A/Resources"
clang -arch "${ARCH:-$(uname -m)}" -mmacosx-version-min=14.0 -fobjc-arc -Wall -Wno-deprecated-declarations "$H/src/main.m" -o "$A/MacOS/VoiceMemos" -framework Cocoa -framework QuartzCore -framework AVFoundation -framework CoreMedia -lsqlite3
sed -e "s/VERSION/${APP_VERSION:-3.0}/" -e "s/BUILD/${APP_BUILD:-1}/" "$H/Info.plist" > "$A/Info.plist"
