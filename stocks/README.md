# Stocks

Our `/System/Applications/Stocks.app` (`com.apple.stocks`, 8.5): the 1024 x 698 window with the welcome page (positions from the original's accessibility tree) and, after Continue, the floating watchlist panel (search field, ellipsis menu, Business News row, one row for each symbol with name, price and change) and the news column (heading with the date, a section for each symbol), the original's menu bar titles (File: New Watchlist ...; View: Sort Watchlist By ...).

    sh build.sh OUTDIR     # macOS
    Stocks --selftest
    open Stocks.app --args -WelcomeShown YES

The original is a Mac Catalyst (UIKit) program; ours is plain AppKit.

Needs services we do not have: quotes, charts and news come from Apple's Stocks / News services (Yahoo Finance data): prices and changes show `-`, sections say "No quotes available" / "No news available". The watchlist is kept in our own preference key `WatchlistSymbols` (the original's iCloud store is not decoded).

Differences seen: price text is clipped on the right of the rows, no sparklines or coloured change pills, no symbol detail page with chart and range selector, the system's light scroll band under the title bar.

CI: `.github/workflows/stocks.yml` is build-only and waits for a hosted macOS runner.
