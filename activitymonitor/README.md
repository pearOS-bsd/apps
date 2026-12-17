# Activity Monitor

Activity Monitor (`com.apple.ActivityMonitor`, 10.14 / 1040) as a program on the Mac's AppKit: unified toolbar (stop, inspect, action menu, CPU / Memory / Energy / Disk / Network tabs, search), the process table with the columns of each tab, and the load panel (System / User / Idle, CPU LOAD graph, Threads, Processes).  Data come from libproc (`proc_listpids`, `proc_pidinfo(PROC_PIDTASKALLINFO)`, `proc_pid_rusage`) and `host_statistics(HOST_CPU_LOAD_INFO)`; the table refreshes every 5 s as the original does.

    sh build.sh OUTDIR ; sh test/shot.sh "Activity Monitor"|PATH out.png     # macOS

Compared with the original on the Mac VM (2026-12-16): same window size and toolbar layout, same CPU columns in the same order, same sort (% CPU descending), same load panel text.  Differences: processes of other users (root) are not listed because `proc_pidinfo` refuses them without privileges (the original uses private calls), so the process count is lower; the load panel's boxes and the graph's style are plainer; the Memory/Energy/Disk/Network tabs have fewer columns; no Inspect panel, Quit Process dialog (Stop sends SIGTERM), Sample Process, or View menu filters; GPU columns are 0.

CI: the build-only workflow (`.github/workflows/activitymonitor.yml`) waits for a hosted macOS runner; the build and the comparison were done on the Mac VM.
