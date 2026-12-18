#!/bin/sh
# sh build.sh OUTDIR   (macOS) -> OUTDIR/Accessibility Tutorial.app.  APP_ID, APP_VERSION, APP_BUILD override the original's values.
set -e
H="$(cd "$(dirname "$0")" && pwd)"; A="$1/Accessibility Tutorial.app/Contents"; mkdir -p "$A/MacOS" "$A/Resources"
clang -arch "${ARCH:-$(uname -m)}" -mmacosx-version-min=14.0 -fobjc-arc -Wall -Wno-deprecated-declarations -Wno-unused "$H/src/main.m" -o "$A/MacOS/Accessibility Tutorial" -framework Cocoa -framework QuartzCore
sed -e "s/APPID/${APP_ID:-com.apple.AccessibilityOnboarding}/" -e "s/VERSION/${APP_VERSION:-1.0}/" -e "s/BUILD/${APP_BUILD:-724}/" "$H/Info.plist" > "$A/Info.plist"
