#!/bin/sh
# sh build.sh OUTDIR   (macOS) -> OUTDIR/Reminders.app.  VERSION/BUILD of the original go in with REM_VERSION/REM_BUILD.
set -e
H="$(cd "$(dirname "$0")" && pwd)"; A="$1/Reminders.app/Contents"; mkdir -p "$A/MacOS" "$A/Resources"
clang -arch "${ARCH:-$(uname -m)}" -mmacosx-version-min=14.0 -fobjc-arc -Wall -Wno-deprecated-declarations "$H/src/main.m" -o "$A/MacOS/Reminders" -framework Cocoa
sed -e "s/VERSION/${REM_VERSION:-7.0}/" -e "s/BUILD/${REM_BUILD:-3976.11}/" "$H/Info.plist" > "$A/Info.plist"
