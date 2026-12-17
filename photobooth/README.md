# Photo Pooth (Photo Booth)

Our Photo Booth (bundle id com.apple.PhotoBooth, executable Photo Booth): the 720 x 572 window, shutter with the 3-2-1 count and flash, effects page, picture strip, library folder. No camera on the VM: a generated test picture stands in.

    sh build.sh OUTDIR     # macOS only

CI: the build-only workflow (`.github/workflows/photobooth.yml`) waits for a hosted macOS runner; the build, the run and the comparison with the original were done on the Mac VM. Details, differences and what is not verified: `docs/development/apps/photobooth.md` in the docs repository.
