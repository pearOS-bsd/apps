# Finder end-to-end tests

Black-box tests of the Cocoa Finder (`apps/finder-cocoa`) on the pearOS ISO running in the GPU test VM (QEMU, virgl,
VNC `127.0.0.1:5909` = 1280x800, ssh `-p 2224`).  Input goes in through the VNC server (pointer and keys like a user),
the result is read from screenshots (OCR, pixel counts) and from the guest file system (ssh).

    ./run-all.sh              # all 18 scenarios, PASS / FAIL per scenario, screenshots in out/<time>/
    ./run-all.sh 02 06        # some scenarios
    ./run-all.sh -k 04        # keep the fixture (do not put the original Desktop files back)
    ./one.sh s06              # one scenario without the bookkeeping (debug)

    flock /tmp/glvm.lock ./open-close-cycles.sh 30   # 30 window opens and closes: the Finder keeps its pid (regression test of FINDER-CRASH.md)

`run-all.sh` takes `flock /tmp/glvm.lock` (the VM is shared with other work), stops the Notification Center widgets
(they sit over the icon column), puts a fixture on `~/Desktop` and `~/Documents/e2e`, and restores the Desktop at the end.

Files: `vncctl.py` (RFB client: click, double click, right click, drag, scroll, keys with modifiers, typing, screenshots),
`lib.sh` (helpers: `try` repeats an action until its condition holds, `PILLS`, `OCRHAS`, `GWAIT`, VM health check),
`scenarios.sh` (the scenarios), `imgtool.py` (OCR / pixel tools, needs `tesseract` and Pillow), `vmboot.sh` (reboots the
VM when its window server is wedged), `mon.py` / `ser.py` (QEMU monitor and serial console helpers).

Window geometry (the chrome of `FCBrowser.m` since 2026-12-02: full-height sidebar, toolbar with the view popup, collapsed search magnifier): the constants `W_*` in `lib.sh` are offsets from the red close button
of the window (found by `winfind`), measured on the ISO.  The view popup (`as Icons / as List / as Columns / as Gallery`) opens its menu with the *current* item over the popup, so the harness keeps `VIEW_CUR`.
Layouts: `E2E_LAYOUT=glass` (default; the SDK 26 Finder on the dyld with the extended version map = the Tahoe / Liquid Glass tree: floating sidebar 8,8 200 x 504 with radius 26, window radius 26, one view popup, content under the sidebar) or `E2E_LAYOUT=classic` (`FC_SDK=14.0` Finder).  The red button stays at window (26,26) and the sidebar rows keep their offsets (both measured on the Mac, `~/.pear/cmp3/mac-finder-light.png`), so only the toolbar offsets (`W_BACK` 200, `W_FWD` 236, `W_SEARCH` 867), the content box (`W_CONT_X` 188, `W_CONT_W`) and `view_mode` (Cmd-1..4 instead of a click on the segment) differ; see `lib.sh`.  Deploying the glass binaries on a VM whose ISO does not have them yet: `docs/development/FINDER-E2E.md` ('Glass layout').
The status bar and the path bar are off by default and their state is kept in the preferences: `set_status` / `set_pathbar` press the shortcut only when the bar is not in the wanted state.
For ten minutes after a boot the guest copies its reports onto the Desktop every 5 s (`/etc/rc.d/macdesktop`), which takes slots of the desktop fixture: `run-all.sh` waits (`wait_boot_reports`).
A kill -9 restart of the Finder can wedge the window server of the VM: put a new Finder in with `vmboot.sh` (`FINDER=/path/to/Finder`, `ISO=` defaults to the newest `d?.iso`).

Things learned about the VM (they shape the client):

* Command is the keysym `Super_L`.
* The VM draws 9-20 frames per second: a click needs the button held for 0.45 s and a key 0.16 s, otherwise the press is lost.
  A double click is two presses of 0.22 s with 0.05 s between them: the window server counts clicks (same button, same window, within 0.5 s, press to press), so the 0.45 s + 0.12 s of a single click is too slow for the second press to continue the series.
* The guest handles input late (up to several seconds) unless pointer events keep arriving: every action is followed by a
  one-pixel pointer wiggle (`settle`), and every screenshot is preceded by one.
* Even so some events are lost or late, so checks poll and actions are repeated (`try`); every repeat is written to
  `lost-input.txt` in the output directory.
* After a popup menu, a Finder crash or a Finder restart the window server of the VM may stop showing new windows;
  `vm_ok` / `vm_recover` (`vmboot.sh`) detect and fix it (about 5 minutes).

Known state before every scenario (`recover_ui`, run by `reset`): popup closed, no Finder window, the Finder the active application, a window built and its title found (`probe_window`); a Finder that builds no window is restarted once (SIGTERM), a degraded window server gets the VM rebooted (`reboot_vm`).  Never kill Preview or the Dock (SIGTERM stays pending, SIGKILL / a Dock restart wedge the VM); `winfind` ignores Preview's window (`E2E_FOREIGN_WIN`).  `run-all.sh` runs s03 (opens Preview) and s12 (drag) last.

Results and the bug list: `docs/development/FINDER-E2E.md`.
