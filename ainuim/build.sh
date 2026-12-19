#!/bin/sh
# sh build.sh OUTDIR [pear]   (macOS) -> OUTDIR/AinuIM.app ; with "pear" the identifiers are com.pear.* so it can sit next to Apple's AinuIM on a Mac for tests
set -e
H="$(cd "$(dirname "$0")" && pwd)"; A="$1/AinuIM.app/Contents"; mkdir -p "$A/MacOS" "$A/Resources"
clang -arch "${ARCH:-$(uname -m)}" -mmacosx-version-min=14.0 -fobjc-arc -Wall -Wno-deprecated-declarations "$H/src/main.m" -o "$A/MacOS/AinuIM" -framework Cocoa -framework InputMethodKit
if [ "$2" = pear ]; then sed -e 's/com\.apple\.inputmethod/com.pear.inputmethod/g' -e 's/com\.apple\.AinuIM/com.pear.AinuIM/g' "$H/Info.plist" > "$A/Info.plist"; else cp "$H/Info.plist" "$A/Info.plist"; fi
"$A/MacOS/AinuIM" --make-icon "$A/Resources/Ainu.tiff"   # our own menu icon (a drawn glyph), the plist names it
