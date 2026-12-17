# PickTime Player (QuickTime Player)

Our QuickTime Player (bundle id com.apple.QuickTimePlayerX, executable QuickTime Player): one window per movie or sound with AVKit's controller, Open File/Location/Recent, Trim, Export As. Recordings are stubs.

    sh build.sh OUTDIR     # macOS only

CI: the build-only workflow (`.github/workflows/quicktimeplayer.yml`) waits for a hosted macOS runner; the build, the run and the comparison with the original were done on the Mac VM. Details, differences and what is not verified: `docs/development/apps/quicktimeplayer.md` in the docs repository.
