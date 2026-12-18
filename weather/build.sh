#!/bin/sh
# sh build.sh OUTDIR   (macOS) -> OUTDIR/Weather.app.  VERSION/BUILD of the original go in with APP_VERSION/APP_BUILD.
set -e
H="$(cd "$(dirname "$0")" && pwd)"; A="$1/Weather.app/Contents"; mkdir -p "$A/MacOS" "$A/Resources"
clang -arch "${ARCH:-$(uname -m)}" -mmacosx-version-min=14.0 -fobjc-arc -Wall -Wno-deprecated-declarations "$H/src/main.m" -o "$A/MacOS/Weather" -framework Cocoa -framework QuartzCore
sed -e "s/VERSION/${APP_VERSION:-6.0}/" -e "s/BUILD/${APP_BUILD:-1318}/" "$H/Info.plist" > "$A/Info.plist"
# the login item that puts the temperature in the menu bar: Contents/Library/LoginItems/WeatherMenu.app
L="$A/Library/LoginItems/WeatherMenu.app/Contents"; mkdir -p "$L/MacOS"
clang -arch "${ARCH:-$(uname -m)}" -mmacosx-version-min=14.0 -fobjc-arc -Wall -Wno-deprecated-declarations -I"$H/../common" "$H/menu/main.m" -o "$L/MacOS/WeatherMenu" -framework Cocoa
cp "$H/menu/Info.plist" "$L/Info.plist"
if [ -d "$H/menu/Resources" ]; then mkdir -p "$L/Resources"; cp -R "$H/menu/Resources/." "$L/Resources/"; fi   # OUR Localizable.strings (en) of the login item
