#!/bin/sh
# sh build.sh OUTDIR   (macOS) -> OUTDIR/<Name>.app for each container below.
# columns: bundle name | bundle id | short version | build | window title (container name) | help project
set -e
H="$(cd "$(dirname "$0")" && pwd)"; O="$1"; mkdir -p "$O"
ARCHF="${ARCH:-$(uname -m)}"
clang -arch "$ARCHF" -mmacosx-version-min=14.0 -fobjc-arc -Wall -Wno-deprecated-declarations "$H/src/main.m" -o "$O/.im-container" -framework Cocoa
while IFS='|' read NAME ID VER BUILD TITLE HELP; do
	[ -n "$NAME" ] || continue
	A="$O/$NAME.app/Contents"; mkdir -p "$A/MacOS" "$A/Resources"; cp "$O/.im-container" "$A/MacOS/$NAME"
	cat > "$A/Info.plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
	<key>CFBundleIdentifier</key><string>$ID</string>
	<key>CFBundleName</key><string>$NAME</string>
	<key>CFBundleExecutable</key><string>$NAME</string>
	<key>CFBundlePackageType</key><string>APPL</string>
	<key>CFBundleSignature</key><string>????</string>
	<key>CFBundleShortVersionString</key><string>$VER</string>
	<key>CFBundleVersion</key><string>$BUILD</string>
	<key>LSMinimumSystemVersion</key><string>14.0</string>
	<key>NSPrincipalClass</key><string>NSApplication</string>
	<key>IMCContainerName</key><string>$TITLE</string>
$( [ -n "$HELP" ] && echo "	<key>HPDHelpProjectIdentifier</key><string>$HELP</string>" )
</dict>
</plist>
EOF
done < "$H/containers.txt"
rm -f "$O/.im-container"
