# finder-cocoa

The Finder for Cocoa: one Objective-C source on the real AppKit, a Mach-O on pearOS (the Mac's AppKit from the shared cache) and on macOS, where it can run beside the real Finder and be compared with it
(`docs/development/FINDER-REPLACEMENT.md`).  It replaces the GNUstep Finder (`apps/finder`, removed).

| file | what |
|---|---|
| `main.m` | the application, the menu commands (File, Edit, View, Go), Dock and Spotlight notifications (`com.wsbsd.dock.reopen`, `com.wsbsd.finder.open`), Open With |
| `FCMenu.m` | the menu bar and the context menus: titles, order, key equivalents (with the accessibility API's modifier bits), alternate items, Fn shortcuts, glyphs and the tag colour row of the real Finder's menus (`~/.pear/finder-reference/real-06-menus.txt`, read with the accessibility API; the desktop context menu from `real-04`; icon and window-background context menus are NOT captured yet: unverified) |
| `FCDesktop.m` | the desktop (with Use Stacks / Group Stacks By, the desktop's View Options keys `DesktopViewSettings`): window at level -2147483603, 64 px icons on the Finder's grid, icon places in `~/Desktop/.DS_Store`, selection, rubber band, rename, drag and drop, sort / clean up, volumes, context menu, the accessibility tree (`AXScrollArea` > `AXGroup` > `AXImage` per item) |
| `FCBrowser.m`, `FCBrowserViews.m`, `FCListView.m`, `FCColumnView.m`, `FCGalleryView.m` | Finder windows: a full-size-content window with an `NSSplitViewController` (sidebar item + content), the toolbar of the real window (back/forward group, view modes group, Group By, Share, Edit Tags, Action, search item), the four views (icons: ours, list: `NSTableView`, columns: `NSBrowser` over the whole path, gallery), status bar (off by default, `ShowStatusBar`) with the icon-size slider, path bar (off by default, `ShowPathbar`), search; the view mode and the window's bounds are kept in the folder's `.DS_Store` (`vstl`, `bwsp`) |
| `FCSidebar.m` | the sidebar: an `NSOutlineView` (source list) with the real Finder's rows (Recents, Shared, Favorites, Locations, Tags), CoreGlyphs symbols; Finder Settings > Sidebar hides and shows items (`SidebarShow<Item>` in `com.apple.finder`) |
| `FCPreviewPane.m` | the preview pane of the column view and the inspector of the gallery view (preview, name, Kind - size, Information, More...) |
| `FCGetInfo.m` | Get Info: the inspector with the disclosure sections General, More Info, Name & Extension, Comments, Open with, Preview, Sharing & Permissions (open state in `FXInfoPanesExpanded`); the permissions table (`FCPermView`: privileges, ACL entries through getfacl / setfacl, the lock with a password panel, `sudo -S`) |
| `FCQuickLook.m` | Quick Look: Apple's QLPreviewPanel (QuickLookUI, loaded by name) with the Finder as data source and delegate; Space, Cmd-Y, Opt-Cmd-Y (`docs/development/QUICKLOOK.md`) |
| `FCPanels.m` | the plain Quick Look window (fallback without QuickLookUI), Finder Settings (an `NSTabViewController` with the toolbar tab style: General, Tags, Sidebar, Advanced) and the controls it draws itself (`FCSCheck`, `FCSPlainButton`, `FCSPopup`) |
| `FCViewOptions.m/.h` | View > Show View Options (Cmd-J): the per-view settings (`icvp`, `lsvp` + `lsvP`, `clvp`, `glvp` records of the folder's `.DS_Store`, `StandardViewSettings` for "Use as Defaults") and the floating panel that edits them; every view has `applyViewSettings:` (icon size, grid spacing, text size, label position, item info, list columns, groups, preview column, thumbnail size ...) |
| `FCVirtual.m/.h` | locations that are not folders, shown by the same views: Recents, tag lists, search results with their tokens (`fc:Recents`, `fc:Tag:Red`, `fc:Search:...`), saved searches (`fc:Saved:` + a `.savedSearch` file, `FCWriteSavedSearch`), AirDrop / Network / Shared (empty) |
| `FCGoTo.m` | Go to Folder and Connect to Server panels (own windows: NSAlert.runModal gives no answer on pearOS; the favorite and recent servers are the real `.sfl4` shared file lists), Recent Folders (`FXRecentFolders`) |
| `FCTags.m` | the Tags panel (File > Tags…, toolbar Edit Tags) |
| `FCEntry.m` | a file's model and its icon: IconServices as the Dock asks for it (`../dock-cocoa/DockIcons.m`), a picture's thumbnail from ImageIO |
| `FCWatch.m` | live update of a window's folder and of the desktop through an FSEvents stream (directory level, served by Apple's fseventsd or by ours); a vnode source stays beside it, because native FreeBSD programs make no FSEvents on pearOS |
| `FCFileOps.m` | names that do not collide, new folder, duplicate, alias (bookmark file), trash, rename, copy and move, kind and size strings, drop operations |
| `FCDSStore.m` | the `.DS_Store` reader and writer (kept from the GNUstep Finder: a real Finder opened what it wrote) |
| `compat/FCChrome.h` | the AppKit declarations of the window chrome (split view controller, outline view, toolbar item groups, search item) for the FreeBSD build |
| `compat/FCAppKit.h` | the AppKit (and a few Foundation / ImageIO) declarations the program uses, for the build on FreeBSD where no AppKit header tree is open; on a Mac the real headers are used |

Build: `sh build-bsd.sh OUTDIR` on FreeBSD (clang for x86_64-apple-macosx + ld64.lld, the open header tree of `dyld/tools/sdk`; the ISO build does it), `clang -fobjc-arc *.m ../dock-cocoa/DockIcons.m ../controlcenter-cocoa/CCSymbols.m -framework Cocoa -framework ImageIO` on a Mac.
Test aids (not for use): `/tmp/finder-open` holds a path (and a line with the view mode) to open a window; `/tmp/finder-do` holds commands for the front window, one per line (`select NAME`, `info NAME`, `settings`, `statusbar`, `pathbar`, `sidebar`, `mode N`, `size N`, and the parity aids: `vset`, `dset`, `pane`, `search`, `stoken`, `savesearch`, `infopath`, `infocollapse`, `infounlock`, `infoacl`: docs/development/FINDER-E2E.md); `FINDER_DESKTOP_DIR` points the desktop at another folder (TCC keeps a Mac program from `~/Desktop`); `/tmp/finder-debug` logs the layer tree, the grid, the click counts and the drag session (`FCDebug`); a fatal signal writes its call stack to `/tmp/finder-crash.txt` (FCCrash.m: the first fault stays even when the dump itself faults; `test/crash/run.sh`).

Drag and drop (`beginDraggingSessionWithItems:`) is Apple's real NSDraggingSession; what it needs from the system (HIToolbox's theme file, the pasteboard server `pboard`, the pointer buttons in the event scoreboard, a window server that lets events through the drag window) is in `docs/development/DRAG-AND-DROP.md`.

On the Mac VM (the real Finder's pictures, the replacement of the real Finder, the end-to-end scenarios against it): `test/ref/README.md`, `docs/development/FINDER-MAC-TEST.md`.

State and what is missing: see `docs/development/FINDER-REPLACEMENT.md`.
