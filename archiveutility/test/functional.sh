#!/bin/sh
# functional.sh APP.app: makes a zip, a tar.gz and a gz in a temp folder, opens each with the program, lists what was expanded.  macOS.
set -e
D=$(mktemp -d); cd "$D"; mkdir d; echo one > d/a.txt; echo two > d/b.txt; ditto -c -k --keepParent d d.zip; tar czf t.tar.gz d; echo gzfile > g.txt; gzip g.txt; rm -rf d
for f in d.zip t.tar.gz g.txt.gz; do open -a "$1" "$f"; sleep 4; done; pkill -x "Archive Utility" || true
ls -R "$D" | sed "s|$D||"; rm -rf "$D"
