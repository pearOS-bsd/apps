# Photos

Our Photos (bundle id com.apple.Photos): library package with Apple's table names, source list, grid by day, viewer, albums, favourites, Recently Deleted, import. No iCloud, faces, places or memories.

    sh build.sh OUTDIR     # macOS only

CI: the build-only workflow (`.github/workflows/photos.yml`) waits for a hosted macOS runner; the build, the run and the comparison with the original were done on the Mac VM. Details, differences and what is not verified: `docs/development/apps/photos.md` in the docs repository.
