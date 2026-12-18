#!/bin/sh
# sh build.sh OUTDIR   (macOS) -> OUTDIR/screencaptureui.app.  The program is started by `screencapture -U` (Command-Shift-5): PEAR_SCREENCAPTUREUI=OUTDIR/screencaptureui.app/Contents/MacOS/screencaptureui screencapture -iU
set -e
H="$(cd "$(dirname "$0")" && pwd)"; A="$1/screencaptureui.app/Contents"; mkdir -p "$A/MacOS" "$A/Resources"
clang -arch "${ARCH:-$(uname -m)}" -mmacosx-version-min=14.0 -fobjc-arc -Wall -Wno-deprecated-declarations -Wno-unused-function -Wno-arc-performSelector-leaks -Wno-undeclared-selector -I"$H/../common" "$H/src/main.m" -o "$A/MacOS/screencaptureui" -framework Cocoa -framework ImageIO
cp "$H/Info.plist" "$A/Info.plist"
if [ -d "$H/Resources" ]; then cp -R "$H/Resources/." "$A/Resources/"; fi   # OUR Localizable.strings (en)
