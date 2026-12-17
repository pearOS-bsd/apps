#!/bin/sh
# sh build.sh OUTDIR   (macOS) -> OUTDIR/Terminal.app (com.apple.Terminal, the generic name stays).  VERSION of the original goes in with TERM_VERSION.
set -e
H="$(cd "$(dirname "$0")" && pwd)"; A="$1/Terminal.app/Contents"; mkdir -p "$A/MacOS" "$A/Resources"
clang -arch "${ARCH:-$(uname -m)}" -mmacosx-version-min=14.0 -fno-objc-arc -Wall -Wno-deprecated-declarations -o "$A/MacOS/Terminal" \
  "$H"/src/vt.c "$H"/src/pty.c "$H"/src/TermView.m "$H"/src/TermWindow.m "$H"/src/TermProfile.m "$H"/src/TermSettings.m "$H"/src/TermInspector.m "$H"/src/main.m -framework Cocoa -lutil
cat > "$A/Info.plist" <<PL
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleIdentifier</key><string>com.apple.Terminal</string><key>CFBundleName</key><string>Terminal</string><key>CFBundleExecutable</key><string>Terminal</string>
<key>CFBundlePackageType</key><string>APPL</string><key>CFBundleShortVersionString</key><string>${TERM_VERSION:-2.15}</string><key>CFBundleVersion</key><string>${TERM_VERSION:-2.15}</string>
<key>LSApplicationCategoryType</key><string>public.app-category.developer-tools</string><key>NSPrincipalClass</key><string>NSApplication</string>
</dict></plist>
PL
