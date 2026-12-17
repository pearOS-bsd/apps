# Summary Service

Our `/System/Library/Services/Summary Service.app` (`com.apple.SummaryService` 2.0): the Services item "Summarize" and the "Summary" window (text, Sentences / Paragraphs, Summary Size slider, Clear all, progress bar), the layout and menu titles measured on the Mac VM.  The summary is extractive and computed in `src/main.m` (word-frequency scoring), not Apple's algorithm.

    sh build.sh OUTDIR      # macOS
    SummaryService --selftest
    SummaryService --text-file FILE

Details and what was verified: `docs/development/apps/summaryservice.md` (docs repository).
CI: `.github/workflows/summaryservice.yml` is build-only.
