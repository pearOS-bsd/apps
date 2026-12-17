# Boot Camp Assistant

Boot Camp Assistant (`com.apple.bootcampassistant`, 6.1.0 / 6345) as a program on the Mac's AppKit: the Introduction page of the assistant that installs Windows on an Intel Mac; Open Boot Camp Help opens the help, Continue is not wired (no partition is touched).  Artwork is ours (SF Symbols by name and drawn shapes); nothing of Apple's is in the repository.

    sh build.sh OUTDIR     # macOS

Compared with the original on the Mac VM (vGPU VM, 2026-12-17): window frame and screenshot side by side; built and run there. Differences are listed below.

CI: the build-only workflow waits for a hosted macOS runner.
