#!/bin/sh
# sh build.sh OUTDIR   (macOS) -> OUTDIR/Terminal.app (com.apple.Terminal, the generic name stays).  VERSION of the original goes in with TERM_VERSION.
set -e
H="$(cd "$(dirname "$0")" && pwd)"; A="$1/Terminal.app/Contents"; mkdir -p "$A/MacOS" "$A/Resources"
clang -arch "${ARCH:-$(uname -m)}" -mmacosx-version-min=14.0 -fno-objc-arc -Wall -Wno-deprecated-declarations -o "$A/MacOS/Terminal" \
  "$H"/src/vt.c "$H"/src/pty.c "$H"/src/TermView.m "$H"/src/TermWindow.m "$H"/src/TermProfile.m "$H"/src/TermSettings.m "$H"/src/TermInspector.m "$H"/src/main.m -framework Cocoa -lutil
cp "$H/Info.plist" "$A/Info.plist"; [ -z "$TERM_VERSION" ] || sed -i.bak "s|<string>2.15</string>|<string>$TERM_VERSION</string>|g" "$A/Info.plist" && rm -f "$A/Info.plist.bak"
