#!/bin/sh
# sh build.sh OUTDIR   (macOS) -> OUTDIR/Chess.app : Apple's published Chess 570.1 front end (upstream/, Apple Sample Code License) + patches from port/ + Apple's original Sjeng engine (GPL, separate process).
# Needs: clang, swiftc, lex; xcrun metal/ibtool when present (see the fallbacks below).  Apple's compiled nibs/metallib are used ONLY as a development fallback when ibtool/metal are missing.
set -e
H="$(cd "$(dirname "$0")" && pwd)"; U="$H/upstream/Chess-570.1"; OUT="$1"; W="$OUT/work"; APP="$OUT/Chess.app"; C="$APP/Contents"; R="$C/Resources"
ARCH="${ARCH:-$(uname -m)}"; MIN=14.0; VER="${CH_VERSION:-3.18}"; BLD="${CH_BUILD:-3.18}"
[ -n "$KEEP" ] || rm -rf "$W"; rm -rf "$APP"; mkdir -p "$W/obj" "$W/Sources" "$C/MacOS" "$R"
rsync -a --checksum "$U/Sources/" "$W/Sources/"; cp "$U"/MBChess-Bridging-Header.h "$U"/*.swift "$W/"
for p in "$H"/port/*.patch; do [ -f "$p" ] && patch -s -d "$W" -p1 < "$p"; done
lex -R -t "$W/Sources/MBCEngineCommands.l" > "$W/Sources/MBCEngineCommands.c"
ARC=$(grep 'COMPILER_FLAGS = "-fobjc-arc"' "$U/MBChess.xcodeproj/project.pbxproj" | sed 's/.*fileRef = [0-9A-F]* \/\* \([^ ]*\) \*\/.*/\1/' | sort -u)
CF="-arch $ARCH -mmacosx-version-min=$MIN -I$W/Sources -I$W -w -Wno-c++11-narrowing -g0 -O1"
# Swift (SharePlay) first: it makes MBChess-Swift.h that the Objective-C++ files import
#   NOSWIFT=1: no swiftc (FreeBSD/pearOS has none and no GroupActivities): bsd/ has the same Objective-C API as plain Objective-C, never connected
if [ -n "$NOSWIFT" ]; then cp "$H/bsd/Chess-Swift.h" "$H/bsd/MBCSharePlayStub.m" "$W/Sources/"; SWFW=""; SWRP=""
else swiftc -c -parse-as-library -module-name Chess -target $ARCH-apple-macos$MIN -import-objc-header "$W/MBChess-Bridging-Header.h" -Xcc -I"$W/Sources" -emit-objc-header -emit-objc-header-path "$W/Sources/Chess-Swift.h" "$W"/*.swift -o "$W/obj/swift.o" -wmo; SWFW="-framework GroupActivities -framework Combine"; SWRP="-Wl,-rpath,/usr/lib/swift"; fi
for f in "$W"/Sources/*.mm "$W"/Sources/*.m "$W"/Sources/*.c "$W"/Sources/MBCDebug.cp; do
  b=$(basename "$f"); o="$W/obj/$b.o"; [ -n "$KEEP" ] && [ -e "$o" ] && [ ! "$f" -nt "$o" ] && continue; fl="-fno-objc-arc"; echo "$ARC" | grep -qx "$b" && fl="-fobjc-arc"
  while [ "$(jobs -r | wc -l)" -ge 4 ]; do sleep 0.3; done
  case "$f" in *.mm) clang -x objective-c++ -std=gnu++17 $fl $CF -c "$f" -o "$o" ;; *.cp) clang -x c++ -std=gnu++17 $CF -c "$f" -o "$o" ;; *.m) clang -x objective-c $fl $CF -c "$f" -o "$o" ;; *.c) clang -x c $CF -c "$f" -o "$o" ;; esac &
done
wait
for f in "$W"/Sources/*.mm "$W"/Sources/*.m "$W"/Sources/*.c "$W"/Sources/MBCDebug.cp; do [ -e "$W/obj/$(basename "$f").o" ] || { echo "error: no object for $f"; exit 1; }; done
clang++ -arch $ARCH -mmacosx-version-min=$MIN "$W"/obj/*.o -o "$C/MacOS/Chess" $SWRP $SWFW -framework Cocoa -framework Metal -framework MetalKit -framework MetalPerformanceShaders -framework ScreenCaptureKit -framework GameKit -framework UserNotifications -framework UniformTypeIdentifiers -framework OpenGL -framework Carbon -framework CoreMedia -framework SystemConfiguration -framework QuartzCore -framework ModelIO -framework SceneKit -framework AVFoundation -framework CoreGraphics
# the engine: Apple's original Sjeng (GPL, upstream/Chess-570.1/sjeng, unmodified), a separate process the front end
# launches as Resources/sjeng.ChessEngine (MBCEngine.mm).  Same unity build Apple uses (sjeng/blob2.c includes every .c file).
# Our own engine (engine/) is no longer built.
cc -O2 -w -o "$R/sjeng.ChessEngine" "$U/sjeng/blob2.c" -lm
cp "$U/sjeng/sjeng.rc" "$U/sjeng/COPYING" "$R/"
# resources (not the icons, not the tuner); Chess.txt is the engine's licence note, kept
for f in "$U"/Resources/*; do case "$(basename "$f")" in Icons|ChessTuner-Info.plist|MBChess-Info.plist) ;; *) cp -R "$f" "$R/" ;; esac; done
cp -R "$U/Styles" "$R/Styles"; cp "$U"/Textures/* "$R/"
# Xcode flattens the MTL/Meshes groups into Resources: the code looks the files up by name
for d in "$U"/Resources/MTL/*; do cp "$d"/* "$R/" 2>/dev/null; done; cp "$U"/Resources/Meshes/* "$R/"
mkdir -p "$R/en.lproj" "$R/Base.lproj"; cp "$U"/en.lproj/Localizable.strings "$U"/en.lproj/Spoken.strings "$R/en.lproj/"
# nibs: ibtool when Xcode is there, else Apple's compiled ones from the system Chess.app (development fallback, never shipped)
if xcrun -f ibtool >/dev/null 2>&1; then for x in MainMenu Board About; do xcrun ibtool --compile "$R/Base.lproj/$x.nib" "$U/Base.lproj/$x.xib"; done
else S=/System/Applications/Chess.app/Contents/Resources; for x in MainMenu Board About; do [ -e "$S/Base.lproj/$x.nib" ] && cp -R "$S/Base.lproj/$x.nib" "$R/Base.lproj/" || cp -R "$S/$x.nib" "$R/Base.lproj/" 2>/dev/null || echo "no $x.nib"; done; fi
# metal shaders
if xcrun -f metal >/dev/null 2>&1; then for m in "$W"/Sources/*.metal; do xcrun metal -c -mmacosx-version-min=$MIN "$m" -o "$W/obj/$(basename "$m").air"; done; xcrun metallib "$W"/obj/*.air -o "$R/default.metallib"
else cp /System/Applications/Chess.app/Contents/Resources/default.metallib "$R/" 2>/dev/null || echo "no metallib"; fi
sed -e "s/\$(MARKETING_VERSION)/$VER/g; s/\$(CURRENT_PROJECT_VERSION)/$BLD/g; s/\$(PRODUCT_NAME)/Chess/g; s/\$(EXECUTABLE_NAME)/Chess/g; s/\$(MACOSX_DEPLOYMENT_TARGET)/$MIN/g; s/\$(PRODUCT_BUNDLE_IDENTIFIER)/com.apple.Chess/g" "$U/Resources/MBChess-Info.plist" > "$C/Info.plist"
echo built "$APP"
