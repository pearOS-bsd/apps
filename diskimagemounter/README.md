# DiskImageMounter

DiskImageMounter (`com.apple.DiskImageMounter`, 1.0 / 1, `LSUIElement`) as a program on the Mac's AppKit: an agent with no window or Dock tile that attaches the disk images it is asked to open (`dmg udif img toast dvdr cdr iso sparseimage sparsebundle asif smi dc42 dart`: the extensions of the original's Info.plist) with `hdiutil attach -autoopen` and shows an alert when an image cannot be opened.  It quits when the work is done.

    sh build.sh OUTDIR ; sh test/functional.sh PATH.app      # macOS

Compared with the original on the Mac VM (2026-12-16): `test/functional.sh` against both programs, a disk image with one file is mounted at `/Volumes/<name>` with its file.  Differences: no licence agreement sheet, no password prompt for encrypted images (hdiutil fails and the alert shows its message), no verification progress, the alert is ours (the original's text was not captured), no `diskimages-helper` XPC.

CI: the build-only workflow (`.github/workflows/diskimagemounter.yml`) waits for a hosted macOS runner; the build and the comparison were done on the Mac VM.
