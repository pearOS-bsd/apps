# Pafari

Our own Safari: `Pafari.app`, an Objective-C AppKit program with the window, menus, Settings and file formats of Safari 26 (bundle id `com.apple.Safari`, version 26.6.2 / 21624.5.1.11.3).  The page view is `WKWebView` (WebKit.framework).  Trademark rule: Safari is Pafari; the bundle id, the preference domain `com.apple.Safari`, URL schemes and file types stay Apple's, so Mac programs still find it.

    sh build.sh OUTDIR                  # macOS -> OUTDIR/Pafari.app
    APP_ID=com.pearos.pafari sh build.sh OUTDIR   # on a Mac: LaunchServices refuses Apple's ids for non-system apps (open: error -10664)
    Pafari --selftest

Measured on the Mac VM (Safari 26.6.2, macOS 26.7.2, vGPU, 2026-12-17/18); raw menu dumps are in `test/menus/` and `tools/menus2h.py` turns them into `src/Menus.h`.

| part | what we copy |
|---|---|
| Window | 1240 x 697, unified toolbar 52 pt: sidebar capsule (button + tab group menu), back/forward, Smart Search capsule ("Search or enter website name", host name when a page is shown, lock for https), Share, New Tab, Tab Overview (positions equal to the original within 1 pt on the right side) |
| Sidebar | standard `NSSplitViewController` sidebar item: AppKit draws the floating glass panel.  Rows: "N Tabs" group with the tabs, "Saved": Bookmarks, Reading List, Shared with You |
| Tabs | separate tab bar (32 pt) shown with more than one tab or with `AlwaysShowTabBar`; tab overview grid with "Search Tabs" and the + card |
| Start Page | the card "Start Page / Customize Start Page", Favorites (the profile's Favorites folder, letter tiles), Privacy Report (the "no trackers in the last thirty days" state), Edit.  Not drawn, as on a signed-out Mac: Suggestions (Siri), iCloud Tabs, Shared with You |
| Menus | every menu title, key and modifier of the original, read with System Events; Safari renamed Pafari; the items AppKit adds itself are not in the text |
| Settings | the 11 toolbar panes with the original's controls and positions; controls write `com.apple.Safari` keys (names checked against strings of the macOS 26.7.2 dyld cache) |
| Files | `Bookmarks.plist` (WebBookmarkTypeList tree: BookmarksBar = Favorites, BookmarksMenu, com.apple.ReadingList), `History.db` (the tables `sqlite3 .schema` shows on Safari 26), `LastSession.plist` (TabURL, TabTitle subset) |

## Folder decision (trademark rule)

The folder stays `~/Library/Safari`.  It is a path other programs read (Migration Assistant, backups, importers), like the bundle id and the preference domain: compatibility names are kept, text a person reads says Pafari.  `PAFARI_LIBRARY` overrides the folder (tests).  Safari 26 keeps its live bookmarks in a CloudKit `Bookmarks.db` that is not documented; `Bookmarks.plist` is the format it still imports and exports.

## No fakes

No iCloud Tabs, Siri Suggestions, Passwords sync, Apple Pay, Shared with You, extensions store: these are not shown or are shown disabled, as on a signed-out Mac.  Site icons are not copied (letter tiles until a page was visited).  The default Favorites are the names and addresses of the original's `BuiltInBookmarks_en` list (read, not copied as a file).

## What is not done / not verified

See the table in the final report of the work (docs/development/apps/PAFARI.md).  Short: Bookmarks / Reading List sidebar lists, Customize Start Page popover, content blockers, Websites and Extensions panes (shown, not functional), download list, Reader, translation, tab groups, profiles, find banner, printing, other languages; page rendering was only tried on the Mac's WebKit.  On pearOS the web view needs the WebKit port (docs/development/WEBKIT.md section "Pafari").

CI: `.github/workflows/pafari.yml` is build-only (waits for a hosted macOS runner); build and run were done on the Mac VM.
