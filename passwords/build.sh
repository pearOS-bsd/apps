#!/bin/sh
# sh build.sh OUTDIR   (macOS) -> OUTDIR/Passwords.app.  APP_VERSION / APP_BUILD put the original's numbers in.
set -e
H="$(cd "$(dirname "$0")" && pwd)"; A="$1/Passwords.app/Contents"; mkdir -p "$A/MacOS" "$A/Resources"
clang -arch "${ARCH:-$(uname -m)}" -mmacosx-version-min=14.0 -fobjc-arc -Wall -Wno-deprecated-declarations -Wno-unused "$H/src/main.m" -o "$A/MacOS/Passwords" -framework Cocoa
sed -e "s/VERSION/${APP_VERSION:-2.6.2}/" -e "s/BUILD/${APP_BUILD:-21624.5.1.11.3}/" "$H/Info.plist" > "$A/Info.plist"
python3 "$H/../common/appicon.py" keys "$A/Resources/AppIcon.icns" || true
# the login item that puts the keys in the menu bar: Contents/Library/LoginItems/PasswordsMenuBarExtra.app
L="$A/Library/LoginItems/PasswordsMenuBarExtra.app/Contents"; mkdir -p "$L/MacOS"
clang -arch "${ARCH:-$(uname -m)}" -mmacosx-version-min=14.0 -fobjc-arc -Wall -Wno-deprecated-declarations -Wno-unused -I"$H/../common" "$H/menu/main.m" -o "$L/MacOS/PasswordsMenuBarExtra" -framework Cocoa
cp "$H/menu/Info.plist" "$L/Info.plist"
