# Pixel pass tools (glass/all, 2026-12-07)

Laptop-side tools of the Finder pixel pass (docs/development/FINDER-PIXEL-DIFF.md, section "glass/all pixel pass").  They read pictures of the Mac VM (macOS 26.7.2), which are NOT in the repository (Apple's UI): capture them with `maccap.sh` (the Mac VM, `reims-ctl start mac`; window {180,64,1100,584} on ~/Documents/ftest, Light and Dark, 4 views, status bar on and off) into `~/.pear/glass/pixel/mac/{light,dark}-sb{on,off}-{0..3}.png`.

* `session.sh TAG` (under `flock /tmp/glvm.lock`): deploys `bin/WindowServer.TAG` and `bin/Finder.TAG` on the GPU VM and shoots the four views in both appearances into `shots/TAG/`.  It kills the Finder again after the mount (a Finder that launchd starts between the umount and the mount keeps running the image's classic one) and checks the `nav` test aid's file to be sure its own build runs.
* `diff2.py DIR` prints the region table (mean absolute difference 0..255 against the Mac pictures); `gen-table.py DIR` the before/after markdown; `mk-final.py DIR` the side by side pictures with heat maps; `zoom.py` a zoomed crop.
