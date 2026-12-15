#!/bin/sh
# compare.sh OURS_DIR [REFERENCE_DIR]   (macOS)
# Runs every launcher under test/trace.m and checks the calls against test/expected.txt (recorded from Apple's programs of macOS 26.7.2).  With REFERENCE_DIR=/ (a Mac) the originals are copied to
# a temporary folder, signed ad hoc there and traced too: the two traces must be equal.  Apple's files are only read and the copies are removed.
H="$(cd "$(dirname "$0")" && pwd)"; OURS="${1:?directory with our bundles (build.sh OUT apple)}"; REF="$2"; T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
clang -dynamiclib -fno-objc-arc -Wno-deprecated-declarations -arch "${ARCH:-$(uname -m)}" "$H/trace.m" -o "$T/trace.dylib" -framework Cocoa -framework ApplicationServices || exit 1
run() {	# DIR: one block of lines per launcher and argument
	python3 -I -c 'import sys; sys.path.insert(0, sys.argv[1]); from apps import APPS; [print(a["path"] + "/" + a["mac"] + ".app|" + a["mac"]) for a in APPS]' "$H/../tools" | while IFS='|' read -r app exe; do
		case "$app" in *"Mission Control"*) args="- 0 1 2 7" ;; *"Time Machine"*) args="- 0 1 2 3 4 9" ;; *) args="-" ;; esac
		src="$1/$app/Contents/MacOS/$exe"
		if [ -n "$2" ]; then rm -rf "$T/ref.app"; cp -R "$1/$app" "$T/ref.app"; codesign -f -s - "$T/ref.app" >/dev/null 2>&1 || { echo "== $exe: cannot sign the copy"; continue; }; src="$T/ref.app/Contents/MacOS/$exe"; fi
		for x in $args; do
			echo "== $exe $x"
			[ "$x" = - ] && x=
			DYLD_INSERT_LIBRARIES="$T/trace.dylib" perl -e 'alarm 20; exec { $ARGV[0] } @ARGV' "$src" $x 2>/dev/null; echo "exit $?"
		done
	done
}
run "$OURS" > "$T/ours.txt"
diff -u "$H/expected.txt" "$T/ours.txt" && echo "ours = expected ($(grep -c '^==' "$T/ours.txt") runs)" || exit 1
if [ -n "$REF" ]; then run "${REF%/}" sign > "$T/apple.txt"; diff -u "$T/apple.txt" "$T/ours.txt" && echo "ours = Apple's ($(grep -c '^==' "$T/apple.txt") runs)" || exit 1; fi
