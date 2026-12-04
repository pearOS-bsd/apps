# Finder on the Mac VM: reference images, replacement and end-to-end run

Tools to put the Cocoa Finder (`apps/finder-cocoa`) on the Mac VM (macOS 26.7.2, `reims-ctl start mac`, ssh port 2229, display 1280x800,
SIP off) as THE Finder, to photograph the REAL Finder for the pixel comparison with pearOS, and to run the end-to-end scenarios of
`../e2e/scenarios.sh` against it.  Results and differences: `docs/development/FINDER-MAC-TEST.md`.

| file | what |
|---|---|
| `cgev.m` | pointer and key events (CGEvent) from ssh: `cgev click X Y`, `dclick`, `rclick`, `cmdclick`, `drag X1 Y1 X2 Y2`, `key cmd+shift+n`, `type TEXT`; build on the Mac: `clang -fobjc-arc -o ~/ref/cgev cgev.m -framework Cocoa -framework CoreGraphics`; needs the Accessibility TCC row of `sshd-keygen-wrapper` (exists) |
| `capture-mac.sh [OUT] [TAG]` | the fixed scene and the reference pictures: desktop, a window in icon / list / column / gallery view, File / Edit / View / Go menus, the desktop's context menu, Get Info. TAG `real` drives the real Finder with AppleScript, TAG `cocoa` drives ours with its test aid `/tmp/finder-open` and clicks. `--fixture` only makes the files |
| `capture-pear.sh [OUT]` | the same scene on the pearOS GPU test VM (pear-NN-name.png); `FINDER_BIN=` / `NC_BIN=` put a built Finder / Notification Center in, `ONLY="02-window-icon"` takes some scenes; under `flock /tmp/glvm.lock`; then `python3 compare.py OUT real pear` |
| `compare.py DIR [A B] [--out D]` | per picture: share of differing pixels outside the masks (menu bar right, Dock, FPS overlay, tooltip), mean difference, largest regions; `D/heat-*.png`, `D/cmp-*.png`, `D/report.md` (default `DIR/diff`, laptop only); results: `docs/development/FINDER-PIXEL-DIFF.md` |
| `fcmac.sh` | copies the sources to the Mac, compiles with the real SDK (`clang -fobjc-arc ... -framework Cocoa`), makes `~/fc/Finder.app` (bundle identifier `com.apple.finder`) |
| `finder-switch.sh ours\|real\|status` | which Finder runs |
| `mac-e2e.sh [OUT] [TAG] [s01 ...]` | the 15 scenarios against the Mac; PASS / FAIL per scenario |

## The scene (what `capture-mac.sh` fixes)
* Wallpaper: `LaunchServices/desktop-pictures/dark-mode.jpg` (the picture pearOS shows by default: the Mac is in Dark appearance), set with `tell Finder to set desktop picture`; widgets hidden (`com.apple.WindowManager StandardHideWidgets`).
* `~/Desktop`: Alpha Folder (inside.txt), Beta.txt, Delta.png (the gradient of `../e2e/fixture-photo.png`), Epsilon.txt, Gamma.csv. Window folder `~/Documents/ftest`: Alpha.txt, Beta document.txt, Gamma.csv, A rather long file name that wraps.txt, pic.png, Folder1 (Sub, inner.txt), Folder2 (the same 7 items as the e2e folder).
* Window frame: AppleScript bounds `{180, 64, 1100, 584}` (920 x 520 outer: the frame in which the Cocoa Finder opens its first window), "Beta document.txt" selected, sidebar width 200.
* Screenshots: `screencapture -x` (no pointer), copied with scp. Banners of Notification Center must be closed before (a stuck "App Background Activity" banner for the `sitest` job covers the first icon: `launchctl bootout gui/501/com.pearos.t.sitest; killall NotificationCenter`, then click the banner's close button).

The images are Apple's UI: they stay out of the repositories (the `docs` repository is public).  They are kept in `~/.pear/finder-reference/` on the laptop (real-NN-name.png = the real Finder, cocoa-NN-name.png = ours, cmp-NN-name.png = comparison sheets).

## Replacing the Finder on the Mac without touching /System
The system volume is a sealed snapshot; `finder-switch.sh ours` does not modify it:
1. a copy of Apple's `Finder.app` is kept in `~/Finder.original.app`;
2. `~/fc/Finder.app` (built by `fcmac.sh`) is signed ad hoc with the real Finder's entitlements (`~/finder-ents.plist`; AMFI is relaxed on this VM);
3. TCC rows (csreq NULL) for `com.apple.finder`: Desktop / Documents / Downloads folders, full disk access, accessibility, input events;
4. Apple's launchd job `com.apple.Finder` is booted out and a job with the same label (plist in `/tmp/com.apple.Finder.ours.plist`, KeepAlive, `CFBundleIdentifier com.apple.finder`) runs our binary.  The Dock's Finder tile, Launch Services and Apple Events reach it by that identity.

### Restore (exact steps)
* Finder only: `sh finder-switch.sh real` (boots our job out, bootstraps `/System/Library/LaunchAgents/com.apple.Finder.plist`, kickstarts it). A reboot of the VM does the same: our job lives in `/tmp` and is gone after it.
* Whole VM disk (the snapshot was taken with the VM stopped, before anything was changed): `reims-ctl stop mac; qemu-img snapshot -a before-finder-replace-20261202 ~/.local/share/reims-ctl/vms/mac/disk.qcow2` (list: `qemu-img snapshot -l`; delete when no longer needed: `qemu-img snapshot -d before-finder-replace-20261202 ...`).  The OpenCore image was copied to `~/.pear/opencore.qcow2.before-finder` (not modified by this work).
* Left on the Mac by this work (harmless): `~/ref`, `~/fc`, `~/Finder.original.app`, `~/finder-ents.plist`, `~/Pictures/ref/wallpaper.jpg`, files on `~/Desktop` and `~/Documents/ftest`, the wallpaper (set to dark-mode.jpg), widgets hidden, TCC rows for `com.apple.finder` (csreq NULL), the login item job `com.pearos.t.sitest` booted out.
