# Chess

Our Chess (bundle id com.apple.Chess): board window with the title and menus of the original, pieces drawn as paths, a rules engine of our own in C (src/engine.c, perft-checked, no GPL code), game files as property lists. The board is flat, not 3D.

    sh build.sh OUTDIR     # macOS only

CI: the build-only workflow (`.github/workflows/chess.yml`) waits for a hosted macOS runner; the build, the run and the comparison with the original were done on the Mac VM. Details, differences and what is not verified: `docs/development/apps/chess.md` in the docs repository.
