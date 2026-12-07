#!/bin/bash
# open-close-cycles.sh [N]: N cycles of "open a Finder window on ~/Documents/ftest, wait, close it" through the test aids (/tmp/finder-open, /tmp/finder-do closewin) and a check after each:
# the Finder keeps its pid and wrote no /tmp/finder-crash.txt.  Regression test of docs/development/FINDER-CRASH.md: the glass Finder aborted in AttributeGraph ("attribute failed to set an
# initial value") on every second window until darwinator made mach_vm_remap(copy FALSE) share the pages and stopped turning the Mac's madvise advice 7/8 into FreeBSD's NOCORE.  The AttributeGraph
# node table state after each window ("agstate" aid) shows the cycle where the table grew from 1 MB to 4 MB (it did not crash any more).  Needs the lib.sh environment and the fixture folder
# (fixture in lib.sh).  Exit status 1 when a cycle crashed.  Take /tmp/glvm.lock for the whole run.
cd "$(dirname "$0")"; . ./lib.sh
N=${1:-30}; WAITSEC=${WAITSEC:-4}; crashes=0
g 'touch /tmp/finder-debug; chmod 666 /tmp/finder-debug'
for i in $(seq 1 "$N"); do
	p0=$(g 'pgrep -x Finder | head -1'); g 'rm -f /tmp/finder-crash.txt'
	g "printf '/Users/alex/Documents/ftest\n1' > /tmp/finder-open.tmp; chown alex /tmp/finder-open.tmp; mv /tmp/finder-open.tmp /tmp/finder-open"; sleep "$WAITSEC"
	p1=$(g 'pgrep -x Finder | head -1')
	if [ "$p0" != "$p1" ] || [ -n "$(g 'ls /tmp/finder-crash.txt 2>/dev/null')" ]; then
		crashes=$((crashes + 1)); echo "cycle $i: CRASH (Finder $p0 -> $p1)"; g 'grep -a "precondition failure" /tmp/finder-crash.txt | head -2'; sleep 10
	else
		g "printf 'agstate\n' > /tmp/finder-do.tmp; chown alex /tmp/finder-do.tmp; mv /tmp/finder-do.tmp /tmp/finder-do"; sleep 2
		echo "cycle $i: ok (Finder $p1) $(g 'grep "ag: table" /tmp/Finder.log | tail -1' | sed 's/.*ag: table/ag: table/')"
	fi
	g "printf 'closewin\n' > /tmp/finder-do.tmp; chown alex /tmp/finder-do.tmp; mv /tmp/finder-do.tmp /tmp/finder-do"; sleep 2
done
echo "$N cycles, $crashes crashed"; [ "$crashes" -eq 0 ]
