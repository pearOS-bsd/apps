#!/bin/sh
# Builds ONE application of apps/ on FreeBSD (pearOS), without a Mac:  sh build-bsd-generic.sh APPDIR OUTDIR     ->  OUTDIR/<NAME>.app
# Same sources, same flags and the same bundle as the application's build.sh (which needs a Mac and Apple's SDK), but compiled with clang for x86_64-apple-macosx + linked with ld64.lld
# against the open header tree (dyld/tools/sdk, ravynOS' Foundation and CoreGraphics headers) and the headers of our own repositories (SDK, QuartzCore); the frameworks are empty-symbol
# text stubs, the symbols bind at run time to the frameworks dyld finds.  The layout of the repositories is the one the other build-bsd.sh need: apps/ next to SDK/, QuartzCore/, darwinator/.
#   SDK_WORK    where dyld/tools/sdk was run (default /root/oss)
#   BSD_SHARED  directory of the shared header copy and stubs (default OUTDIR/.bsd-shared); the loop of iso/apps-loop.sh makes it once for all applications
#   APP_SDK     the SDK version recorded in the Mach-O (default 26.0, as the Finder: AppKit chooses the Tahoe look from it)
#
# bsd.manifest (a sh file in APPDIR, read with `.`):
#   NAME            bundle name without .app                    EXE            executable name (Contents/MacOS/EXE)
#   SRC             sources relative to APPDIR (globs allowed)   CFLAGS         extra compiler flags ($H = APPDIR, $COMMON = apps/common)
#   FRAMEWORKS      frameworks linked (-framework)               LIBS           libraries linked (-l), e.g. sqlite3
#   ARC             0 = -fno-objc-arc (default 1)
#   PLIST_SUBST     "APPID=x VERSION=y BUILD=z": sed placeholders in Info.plist (empty: Info.plist is copied as it is)
#   PLIST_GEN       1 = no Info.plist file: one is written from BUNDLE_ID, PLIST_VERSION and PLIST_CATEGORY
#   ICON            "glyph:NAME" (common/appicon.py), "mkicon" (tools/mkicon.py of the application) or empty    ICON_FILE   name in Contents/Resources
#   COPY_RESOURCES  1 = APPDIR/Resources goes to Contents/Resources     COPY_LAYOUT  1 = APPDIR/layout/*.json goes to Contents/Resources/layout
#   EXTRAn          "dest|exe|src|frameworks|cflags|plist|resources": a second bundle inside this one (login items), dest relative to the bundle
#   MACPATH MACNAME where the bundle stands on the Mac and its name there (used by iso/apps-loop.sh)    BUNDLE_ID   its CFBundleIdentifier    ROLE   app | agent
set -e
H="${1:?application directory}"; OUT="${2:?output directory}"
H="$(cd "$H" && pwd)"; mkdir -p "$OUT"; OUT="$(cd "$OUT" && pwd)"
COMMON="$(cd "$(dirname "$0")" && pwd)"; P="${BSD_ROOT:-$(dirname "$(dirname "$H")")}"; W="${SDK_WORK:-/root/oss}"; I="$W/sdk/usr/include"; CC="$COMMON/../controlcenter-cocoa"
SHARED="${BSD_SHARED:-$OUT/.bsd-shared}"
[ -f "$H/bsd.manifest" ] || { echo "ERROR: $H has no bsd.manifest"; exit 2; }
ARC=1; SRC=; CFLAGS=; FRAMEWORKS=; LIBS=; PLIST_SUBST=; PLIST_GEN=0; ICON=; ICON_FILE=AppIcon.icns; COPY_RESOURCES=0; COPY_LAYOUT=0; BUNDLE_ID=; PLIST_VERSION=1.0; PLIST_CATEGORY=
. "$H/bsd.manifest"
RES=$(ls -d /usr/local/llvm*/lib/clang/*/include 2>/dev/null | tail -1); LD=$(ls /usr/local/llvm*/bin/ld64.lld 2>/dev/null | tail -1)
[ -n "$RES" ] && [ -n "$LD" ] || { echo "ERROR: clang and ld64.lld (llvm) are needed"; exit 2; }
sh "$COMMON/build-bsd-prep.sh" "$SHARED" "$P"
STUBS="$SHARED/fw"; LIBD="$SHARED/lib"
T="--target=x86_64-apple-macosx14.0 -DXNU_PLATFORM_MacOSX -nostdinc -isystem $RES -isystem $I"
# the header roots, in this order: the Mach-O declarations of AppKit and the other frameworks that the open tree lacks (SDK/include-macho, ours), the open Foundation and CoreGraphics, the stubs of dyld/tools/sdk, the SDK of ours, QuartzCore
HDR="-isystem $P/SDK/include-macho -isystem $P/SDK/upstream/sqlite -isystem $SHARED/hdr -isystem $P/SDK/upstream/webkit -isystem $P/SDK/upstream/cups -isystem $P/SDK/upstream/libnotify -isystem $SHARED/extra -isystem $SHARED/ravyn -isystem $W/sdk/stubs -isystem $P/SDK/include -I$P/QuartzCore/include -isystem $CC/compat -include $P/SDK/include-macho/pearos/CFCompat.h -include $CC/compat/CCCompat.h"
fwver() {    # INSTALLNAME: "COMPAT CURRENT", the versions the Mac's own framework has (what a program built on a Mac records in LC_LOAD_DYLIB).  AppKit and Foundation decide behaviours from the
	# version of the library a program was linked against: with 1.0.0 stubs AppKit ran its "old program" paths (Grapher got an untitled NSDocument attempt: "No document could be created.", the Mac build did not)
	case "$1" in
	*/AppKit.framework/*) echo "45.0.0 2685.60.104" ;;
	*/Foundation.framework/*) echo "300.0.0 5026.5.4" ;;
	*/CoreFoundation.framework/*) echo "150.0.0 5026.5.4" ;;
	*/Cocoa.framework/*) echo "1.0.0 24.0.0" ;;
	*/QuartzCore.framework/*) echo "1.2.0 1195.14.4" ;;
	*/CoreGraphics.framework/*) echo "64.0.0 1965.5.1" ;;
	*/UniformTypeIdentifiers.framework/*) echo "1.0.0 709.0.0" ;;
	*/CoreMedia.framework/*) echo "1.0.0 3320.8.5" ;;
	*/Security.framework/*) echo "1.0.0 61901.120.67" ;;
	*/OSAKit.framework/*) echo "1.0.0 114.0.0" ;;
	*/CoreServices.framework/*) echo "1.0.0 1226.0.0" ;;
	*/CoreMIDI.framework/*) echo "1.0.0 69.0.0" ;;
	*/CoreImage.framework/*) echo "1.0.1 7.0.0" ;;
	*/ColorSync.framework/*) echo "1.0.0 3813.5.1" ;;
	*/ApplicationServices.framework/*) echo "1.0.0 66.0.0" ;;
	*/libsqlite3.dylib) echo "9.0.0 382.0.0" ;;
	*) echo "1.0.0 1.0.0" ;;
	esac
}
tbd() {    # NAME INSTALLNAME DIR: an empty-symbol text stub
	set -- "$1" "$2" "$3" $(fwver "$2")
	mkdir -p "$3"; printf -- "--- !tapi-tbd\ntbd-version:     4\ntargets:         [ x86_64-macos ]\ninstall-name:    '%s'\ncurrent-version: %s\ncompatibility-version: %s\nexports:\n  - targets:         [ x86_64-macos ]\n    symbols:         []\n...\n" "$2" "$5" "$4" > "$3/$1.tbd"
}
fwstub() {    # NAME: the framework stub, once
	[ -f "$STUBS/$1.framework/$1.tbd" ] && return 0
	V=A; case "$1" in Foundation|AppKit) V=C ;; esac
	tbd "$1" "/System/Library/Frameworks/$1.framework/Versions/$V/$1" "$STUBS/$1.framework"
}
libstub() {    # NAME: libNAME.tbd for -lNAME
	[ -f "$LIBD/lib$1.tbd" ] && return 0
	case "$1" in sqlite3) N=libsqlite3.dylib ;; cups) N=libcups.2.dylib ;; icucore) N=libicucore.A.dylib ;; *) N=lib$1.dylib ;; esac
	tbd "lib$1" "/usr/lib/$N" "$LIBD"
}
compile_link() {    # EXE_OUT "SOURCES" "FRAMEWORKS" "LIBS" "CFLAGS" : compile every source and link
	CO="$1"; CS="$2"; CF="$3"; CL="$4"; CX="$5"; OBJ="$OUT/.o-$$"; rm -rf "$OBJ"; mkdir -p "$OBJ"; OBJS=""
	for s in $(cd "$H" && ls -d $CS); do
		o="$OBJ/$(echo "$s" | tr / _).o"
		case "$s" in
		*.m) AR="-fobjc-arc"; [ "$ARC" = 0 ] && AR="-fno-objc-arc"; clang $T -x objective-c -fobjc-runtime=macosx-14.0 $AR -Wno-everything -Werror=implicit-function-declaration -Werror=int-conversion -O1 $HDR $CX -c "$H/$s" -o "$o" ;;
		*.mm) clang $T -x objective-c++ -fobjc-runtime=macosx-14.0 -fobjc-arc -Wno-everything -O1 $HDR $CX -c "$H/$s" -o "$o" ;;
		*) clang $T -x c -std=gnu11 -Wno-everything -Werror=implicit-function-declaration -O1 -isystem "$SHARED/hdr" -isystem "$SHARED/extra" -isystem "$W/sdk/stubs" -isystem "$P/SDK/include" $CX -c "$H/$s" -o "$o" ;;
		esac
		OBJS="$OBJS $o"
	done
	FWL=""; for fn in Foundation CoreFoundation CoreGraphics ApplicationServices AppKit $CF; do fwstub "$fn"; case " $FWL " in *" -framework $fn "*) ;; *) FWL="$FWL -framework $fn" ;; esac; done
	LL=""; for ln in $CL; do case "$ln" in util|m|c) continue ;; esac; libstub "$ln"; LL="$LL -l$ln"; done
	mkdir -p "$(dirname "$CO")"
	$LD -arch x86_64 -platform_version macos 14.0 "${APP_SDK:-26.0}" -undefined dynamic_lookup -F"$STUBS" -L"$LIBD" -L"$P/darwinator/tests/macho-toolchain" -L"$P/darwinator/tests/macho-toolchain/objc" -lSystem -lobjc $FWL $LL -o "$CO" $OBJS
	rm -rf "$OBJ"
}
write_plist() {    # SRC DEST
	PS="$1"; PD="$2"
	if [ -n "$PLIST_SUBST" ]; then
		set --; for kv in $PLIST_SUBST; do set -- "$@" -e "s/${kv%%=*}/${kv#*=}/"; done
		sed "$@" "$PS" > "$PD"
	else cp "$PS" "$PD"; fi
}
A="$OUT/$NAME.app/Contents"; rm -rf "$OUT/$NAME.app"; mkdir -p "$A/MacOS" "$A/Resources"
CFX=$(eval echo "$CFLAGS")
compile_link "$A/MacOS/$EXE" "$SRC" "$FRAMEWORKS" "$LIBS" "$CFX"
if [ -f "$H/Info.plist" ]; then write_plist "$H/Info.plist" "$A/Info.plist"
elif [ "$PLIST_GEN" = 1 ]; then
	printf '<?xml version="1.0" encoding="UTF-8"?>\n<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">\n<plist version="1.0"><dict>\n<key>CFBundleIdentifier</key><string>%s</string><key>CFBundleName</key><string>%s</string><key>CFBundleExecutable</key><string>%s</string>\n<key>CFBundlePackageType</key><string>APPL</string><key>CFBundleShortVersionString</key><string>%s</string><key>CFBundleVersion</key><string>%s</string>\n<key>LSApplicationCategoryType</key><string>%s</string><key>NSPrincipalClass</key><string>NSApplication</string>\n</dict></plist>\n' "$BUNDLE_ID" "$NAME" "$EXE" "$PLIST_VERSION" "$PLIST_VERSION" "$PLIST_CATEGORY" > "$A/Info.plist"
else echo "ERROR: $H has no Info.plist"; exit 1; fi
case "$ICON" in
glyph:*) python3 "$COMMON/appicon.py" "${ICON#glyph:}" "$A/Resources/$ICON_FILE" || echo "NOTE: no icon for $NAME" ;;
mkicon) python3 "$H/tools/mkicon.py" "$A/Resources/$ICON_FILE" || echo "NOTE: no icon for $NAME" ;;
esac
if [ "$COPY_LAYOUT" = 1 ] && [ -d "$H/layout" ]; then mkdir -p "$A/Resources/layout"; cp "$H/layout/"*.json "$A/Resources/layout/"; fi
if [ "$COPY_RESOURCES" = 1 ] && [ -d "$H/Resources" ]; then cp -R "$H/Resources/." "$A/Resources/"; fi
n=1
while :; do
	eval "X=\${EXTRA$n:-}"; [ -n "$X" ] || break
	OLDIFS="$IFS"; IFS='|'; set -- $X; IFS="$OLDIFS"
	XD="$OUT/$NAME.app/$1"; mkdir -p "$XD/Contents/MacOS"; XC=$(eval echo "$5")
	compile_link "$XD/Contents/MacOS/$2" "$3" "$4" "" "$XC"
	[ -n "$6" ] && cp "$H/$6" "$XD/Contents/Info.plist"
	[ -n "$7" ] && [ -d "$H/$7" ] && { mkdir -p "$XD/Contents/Resources"; cp -R "$H/$7/." "$XD/Contents/Resources/"; }
	n=$((n + 1))
done
file "$A/MacOS/$EXE" | cut -c1-120
