#!/bin/sh
# sh build.sh OUTDIR   (macOS) -> OUTDIR/Panel Editor.app.  APP_ID, APP_VERSION, APP_BUILD override the original's values.
set -e
H="$(cd "$(dirname "$0")" && pwd)"; A="$1/Panel Editor.app/Contents"; mkdir -p "$A/MacOS" "$A/Resources"
clang -arch "${ARCH:-$(uname -m)}" -mmacosx-version-min=14.0 -fobjc-arc -Wall -Wno-deprecated-declarations -Wno-unused "$H/src/main.m" -o "$A/MacOS/Panel Editor" -framework Cocoa -framework QuartzCore
sed -e "s/APPID/${APP_ID:-com.apple.AssistiveControl.editor}/" -e "s/VERSION/${APP_VERSION:-2.0}/" -e "s/BUILD/${APP_BUILD:-383}/" "$H/Info.plist" > "$A/Info.plist"
