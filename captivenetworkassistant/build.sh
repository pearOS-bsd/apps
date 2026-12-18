#!/bin/sh
# sh build.sh OUTDIR   (macOS) -> OUTDIR/Captive Network Assistant.app
set -e
H="$(cd "$(dirname "$0")" && pwd)"; A="$1/Captive Network Assistant.app/Contents"; mkdir -p "$A/MacOS" "$A/Resources"
clang -arch "${ARCH:-$(uname -m)}" -mmacosx-version-min=14.0 -fobjc-arc -Wall -Wno-deprecated-declarations -I"$H/../common" "$H/src/main.m" -o "$A/MacOS/Captive Network Assistant" -framework Cocoa -framework WebKit
cp "$H/Info.plist" "$A/Info.plist"
if [ -d "$H/layout" ]; then mkdir -p "$A/Resources/layout"; cp "$H/layout/"*.json "$A/Resources/layout/"; fi   # OUR layout files (common/PearLayout.h)
if [ -d "$H/Resources" ]; then cp -R "$H/Resources/." "$A/Resources/"; fi                                   # OUR Localizable.strings (en)
