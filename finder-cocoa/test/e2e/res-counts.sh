#!/bin/sh
# res-counts.sh: one line of resource counts of the window server, carender-stub and the Finder in the guest (rss, descriptors, mappings, kernel Mach allocations, windows, render contexts); stress-windows.sh copies it to /tmp/counts.sh
ws=$(pgrep -x WindowServer); cs=$(pgrep -x carender-stub); fi=$(pgrep -x Finder)
wr=$(ps -o rss= -p $ws); cr=$(ps -o rss= -p $cs); fr=$(ps -o rss= -p $fi)
wf=$(fstat -p $ws | wc -l); wv=$(procstat -v $ws | wc -l); cf=$(fstat -p $cs | wc -l); cv=$(procstat -v $cs | wc -l)
ff=$(fstat -p $fi | wc -l); fv=$(procstat -v $fi | wc -l)
ipc=$(vmstat -m | awk '$1=="darwin_ipc"{print $2" "$3}'); of=$(sysctl -n kern.openfiles)
nw=$(WS_SOCKET=/var/run/WindowServer.sock wswins 2>/dev/null | wc -l)
rc=$(grep -c "render context" /var/log/WindowServer.log)
rs=$(grep -c "resynchronised" /var/log/WindowServer.log)/$(grep -c "animation skipped" /var/log/WindowServer.log)/$(grep -c "failed at" /var/log/WindowServer.log); echo "resync=$rs ws rss=$wr fd=$wf vm=$wv | stub rss=$cr fd=$cf vm=$cv | fin rss=$fr fd=$ff vm=$fv | ipc=$ipc of=$of | wins=$nw rctx=$rc"
