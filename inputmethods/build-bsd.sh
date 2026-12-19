#!/bin/sh
# Builds the nine input method containers ON FreeBSD (pearOS), like build.sh does on a Mac:  sh build-bsd.sh OUTDIR
# One container program is made by common/build-bsd-generic.sh (bsd.manifest: the bundle KoreanIM), copied into every bundle of containers.txt, each with its own Info.plist.
set -e
H="$(cd "$(dirname "$0")" && pwd)"; OUT="${1:?output directory}"; mkdir -p "$OUT"; OUT="$(cd "$OUT" && pwd)"
sh "$H/../common/build-bsd-generic.sh" "$H" "$OUT"
B="$OUT/KoreanIM.app/Contents/MacOS/KoreanIM"; cp "$B" "$OUT/.im-container"
while IFS='|' read NAME ID VER BUILD TITLE HELP; do
	[ -n "$NAME" ] || continue
	A="$OUT/$NAME.app/Contents"; mkdir -p "$A/MacOS" "$A/Resources"; cp "$OUT/.im-container" "$A/MacOS/$NAME"
	{
		printf '<?xml version="1.0" encoding="UTF-8"?>\n<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">\n<plist version="1.0">\n<dict>\n'
		printf '\t<key>CFBundleIdentifier</key><string>%s</string>\n\t<key>CFBundleName</key><string>%s</string>\n\t<key>CFBundleExecutable</key><string>%s</string>\n' "$ID" "$NAME" "$NAME"
		printf '\t<key>CFBundlePackageType</key><string>APPL</string>\n\t<key>CFBundleSignature</key><string>????</string>\n\t<key>CFBundleShortVersionString</key><string>%s</string>\n\t<key>CFBundleVersion</key><string>%s</string>\n' "$VER" "$BUILD"
		printf '\t<key>LSMinimumSystemVersion</key><string>14.0</string>\n\t<key>NSPrincipalClass</key><string>NSApplication</string>\n\t<key>IMCContainerName</key><string>%s</string>\n' "$TITLE"
		[ -n "$HELP" ] && printf '\t<key>HPDHelpProjectIdentifier</key><string>%s</string>\n' "$HELP"
		printf '</dict>\n</plist>\n'
	} > "$A/Info.plist"
done < "$H/containers.txt"
rm -f "$OUT/.im-container"
ls -d "$OUT"/*.app | wc -l
