# Archive Utility

Archive Utility (`com.apple.archiveutility`, 10.15 / 176.6.1) as a program on the Mac's AppKit: handles the archives the Finder opens with it (zip, cpgz, tar, tar.gz / tar.bz2, cpio, gz, bz2, Z) by expanding them next to the archive with `ditto -x -k`, `ditto -x`, `tar -xf`, `gunzip`, `bunzip2` (one item at top level is put next to the archive, several go into a folder named after it, names that exist get " 2"), reveals the result in the Finder, and has the Settings window with the original's pop-up buttons and check boxes.  Preference keys are the original's (`dearchive-into-location`, `dearchive-move-after`, `dearchive-reveal-after`, `dearchive-recursively`, `archive-into-location`, `archive-format`, `archive-move-after`, `archive-reveal-after`; the `{Selection = UseSameFolder}` dictionaries are the original's form; the values for the move-after pop-ups are our guess, the original's were not seen).

    sh build.sh OUTDIR ; sh test/functional.sh PATH.app      # macOS

Compared with the original on the Mac VM (2026-12-16): the functional run (a zip and a tar.gz in a temp folder) leaves the same files in both (`d`, `d 2` with `a.txt`, `b.txt`); the Settings window has the same labels, pop-ups and check boxes at the same size.  Differences: the original does not expand a lone `.gz` through `open` in that run and ours does; no progress window or Cancel; creating archives (the lower half of the Settings window is stored but nothing uses it; the Finder's Compress does the work on macOS); Keep expanding is stored but nested archives are not expanded again; no Help book.

CI: the build-only workflow (`.github/workflows/archiveutility.yml`) waits for a hosted macOS runner; the build and the comparison were done on the Mac VM.
