# Chess

Chess (bundle id com.apple.Chess): Apple's published front end (`upstream/Chess-570.1`, Apple Sample Code License) built with small patches from `port/`, plus Apple's ORIGINAL engine Sjeng (`upstream/Chess-570.1/sjeng`, GPL, unmodified). The front end starts the engine as the separate process `Resources/sjeng.ChessEngine` and talks to it over a pipe (the same text protocol as on the Mac).

    sh build.sh OUTDIR     # macOS only (FreeBSD: see bsd.manifest / build-bsd, if present)

## Licence

* Our own files in this directory (`build.sh`, `port/`, `Info.plist`, `test/`, `engine/`) are BSD-2-Clause.
* The front end in `upstream/` keeps the Apple Sample Code License (see its files).
* `upstream/Chess-570.1/sjeng/` is GPL (see `sjeng/COPYING`, copied into the bundle Resources). The engine binary `sjeng.ChessEngine` is therefore distributed under the GPL, with its source in this repository; the Chess.app bundle that contains it is distributed under the GPL for that binary. It is a separate executable: no code of it is linked into the front end.
* `engine/` is our earlier engine written from scratch (perft-checked). It is no longer part of the build; the directory stays in git for reference.

CI: `.github/workflows/chess.yml`. Details and what is not verified: `docs/development/apps/chess.md` in the docs repository.
