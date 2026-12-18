#!/bin/sh
# sh build.sh OUTDIR   (macOS) -> OUTDIR/Preview.app.  APP_ID, APP_VERSION, APP_BUILD override the original's values.  (The BSD build is ../build-bsd.sh.)
set -e
H="$(cd "$(dirname "$0")" && pwd)"; A="$1/Preview.app/Contents"; mkdir -p "$A/MacOS" "$A/Resources"
clang -arch "${ARCH:-$(uname -m)}" -mmacosx-version-min=14.0 -fobjc-arc -Wall -Wno-deprecated-declarations -Wno-unused "$H/src/main.m" -o "$A/MacOS/Preview" -framework Cocoa -framework PDFKit -framework UniformTypeIdentifiers -framework QuartzCore
sed -e "s/APPID/${APP_ID:-com.apple.Preview}/" -e "s/VERSION/${APP_VERSION:-11.0}/" -e "s/BUILD/${APP_BUILD:-1113.5.3}/" "$H/Info.plist" > "$A/Info.plist"
