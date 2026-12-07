/* The Finder's menu bar: titles, order, key equivalents, alternates and submenus of the real Finder's menus on macOS 26.7.2 (read with the accessibility API on the Mac VM, 2026-12-01:
 * ~/.pear/finder-reference/real-06-menus.txt, and the pictures real-03-menu-*.png of the open menus).  The numbers after a key are the accessibility API's modifier bits (the same as in that
 * file): 1 Shift, 2 Option, 4 Control, 8 no Command, 16 Fn/Globe; the Command key is part of a shortcut unless bit 8 is set.  ALT marks an alternate item (shown instead of the one above it
 * while its modifiers are held).  An item whose command the controller does not implement has no action, so AppKit shows it disabled.  The Apple menu is the system's (the menu bar draws it). */
#import "FCCommon.h"
#include <dlfcn.h>

enum { S1 = 1, O2 = 2, K4 = 4, N8 = 8, F16 = 16, ALT = 0x100 };
static NSString *Fn(unichar c) { return [NSString stringWithCharacters: &c length: 1]; }
static NSArray *I(NSString *t, NSString *s, NSString *k, int m) { return @[ t, s ?: [NSNull null], k ?: @"", @(m) ]; }
static NSArray *S(NSString *t, NSArray *rows) { return @[ t, rows ]; }
#define SEP @[]


/* the glyphs in front of the items (macOS 26 menus have them, real-03-menu-*.png and real-04-desktop-contextmenu.png).  The names are SF Symbols read from the system's catalogs (FCSymbol); a name the
 * catalog does not have just gives no icon.  The pairing of titles and symbols was made by eye from those pictures (unverified: the exact symbol names). */
NSImage *FCSymbol(NSString *name, CGFloat size, CGFloat grey); extern void FCMarkTemplate(NSImage *im); extern BOOL FCDarkAppearance(void); extern NSImage *FCSymbolForAppearance(NSString *name, CGFloat size, CGFloat grey, BOOL dk);
/* a menu is drawn with the SYSTEM appearance on pearOS (measured: SLSSetAppearanceThemeLegacy dark gives the dark material and white text, the application's own appearance does not reach the menu): its glyphs take the ink of that theme */
static BOOL MenuDark(void)
{
	static int (*get)(void); static BOOL tried; if (!tried) { tried = YES; void *sl = dlopen("/System/Library/PrivateFrameworks/SkyLight.framework/SkyLight", RTLD_LAZY); if (sl) get = dlsym(sl, "SLSGetAppearanceThemeLegacy"); }
	return get ? get() != 0 : FCDarkAppearance();
}
static NSImage *MenuIcon(NSString *title)
{
	static NSDictionary *names; static NSMutableDictionary *cache;
	if (!names) { cache = [NSMutableDictionary dictionary]; names = @{
		@"New Finder Window": @"macwindow.badge.plus", @"New Folder": @"folder.badge.plus", @"New Smart Folder": @"gearshape", @"New Tab": @"plus.square.on.square", @"Open": @"arrow.up.forward.app", @"Close Window": @"xmark",
		@"Get Info": @"info.circle", @"Rename": @"pencil", @"Compress": @"doc.zipper", @"Duplicate": @"plus.square.on.square", @"Make Alias": @"arrow.turn.up.right", @"Quick Look": @"eye", @"Print": @"printer",
		@"Share…": @"square.and.arrow.up", @"Manage Shared File…": @"person.crop.circle.badge.checkmark", @"Show Original": @"arrow.turn.up.left", @"Add to Sidebar": @"star", @"Move to Trash": @"trash", @"Eject": @"eject",
		@"Tags…": @"tag", @"Find": @"magnifyingglass", @"Undo": @"arrow.uturn.backward", @"Redo": @"arrow.uturn.forward", @"Cut": @"scissors", @"Copy": @"doc.on.doc", @"Paste": @"doc.on.clipboard",
		@"Select All": @"checkmark.circle", @"Show Clipboard": @"doc.on.clipboard", @"AutoFill": @"rectangle.and.pencil.and.ellipsis", @"Start Dictation…": @"mic", @"Emoji & Symbols": @"face.smiling",
		@"as Icons": @"square.grid.2x2", @"as List": @"list.bullet", @"as Columns": @"rectangle.split.3x1", @"as Gallery": @"rectangle.grid.1x2", @"Use Stacks": @"square.grid.3x3", @"Use Groups": @"square.grid.3x3",
		@"Sort By": @"arrow.up.arrow.down", @"Group Stacks By": @"arrow.up.arrow.down", @"Clean Up": @"square.grid.3x3", @"Hide Sidebar": @"sidebar.left", @"Show Sidebar": @"sidebar.left", @"Hide Preview": @"sidebar.right", @"Customize Toolbar…": @"wrench", @"Show View Options": @"gearshape",
		@"Back": @"chevron.left", @"Forward": @"chevron.right", @"Enclosing Folder": @"folder", @"Recents": @"clock", @"Documents": @"doc", @"Desktop": @"menubar.dock.rectangle", @"Downloads": @"arrow.down.circle", @"Home": @"house",
		@"Computer": @"desktopcomputer", @"AirDrop": @"airdrop", @"Network": @"network", @"iCloud Drive": @"icloud", @"Shared": @"folder.badge.person.crop", @"Applications": @"app", @"Utilities": @"wrench.and.screwdriver",
		@"Recent Folders": @"clock", @"Go to Folder…": @"folder.badge.gearshape", @"Connect to Server…": @"display" }; }
	NSString *key = title; if ([title hasPrefix: @"Copy “"] || [title isEqualToString: @"Copy"]) key = @"Copy"; if ([title hasPrefix: @"Compress"]) key = @"Compress"; if ([title hasPrefix: @"Quick Look"]) key = @"Quick Look"; if ([title hasPrefix: @"Paste"]) key = @"Paste";
	NSString *n = names[key]; if (!n) return nil; BOOL dk = MenuDark(); NSString *ck = dk ? [@"d:" stringByAppendingString: n] : n; id c = cache[ck]; if (c) return c;
	NSImage *im = FCSymbolForAppearance(n, 16, 60, dk); [im setTemplate: !dk]; cache[ck] = im ?: (id)NSNull.null; return im;
}
/* the glyphs follow the system theme, which can change after the menus were built (Control Center's Dark Mode): called when a menu opens */
void FCRefreshMenuIcons(NSMenu *m) { for (NSMenuItem *it in m.itemArray) { if (it.alternate) continue; id im = MenuIcon(it.title); if ([im isKindOfClass: [NSImage class]] && it.image != im) it.image = im; } }

NSView *FCTagsRowView(void);
static NSMenu *Build(NSString *title, NSArray *rows, id target)
{
	NSMenu *m = [[NSMenu alloc] initWithTitle: title]; m.autoenablesItems = YES;
	for (NSArray *r in rows) {
		if (!r.count) { [m addItem: [NSMenuItem separatorItem]]; continue; }
		if (r.count == 2) { NSMenuItem *it = [m addItemWithTitle: r[0] action: NULL keyEquivalent: @""]; it.submenu = Build(r[0], r[1], target); NSImage *im = MenuIcon(r[0]); if ([im isKindOfClass: [NSImage class]]) it.image = im; continue; }
		SEL a = [r[1] isKindOfClass: [NSString class]] ? NSSelectorFromString(r[1]) : NULL; BOOL ours = a && [r[1] hasPrefix: @"cmd"];
		if (ours && ![target respondsToSelector: a]) a = NULL;
		NSMenuItem *it = [m addItemWithTitle: r[0] action: a keyEquivalent: r[2]]; int mods = [r[3] intValue];
		it.keyEquivalentModifierMask = (mods & N8 ? 0 : NSEventModifierFlagCommand) | (mods & S1 ? NSEventModifierFlagShift : 0) | (mods & O2 ? NSEventModifierFlagOption : 0) | (mods & K4 ? NSEventModifierFlagControl : 0) | (mods & F16 ? NSEventModifierFlagFunction : 0);
		if (mods & ALT) it.alternate = YES; else { NSImage *im = MenuIcon(r[0]); if ([im isKindOfClass: [NSImage class]]) it.image = im; }
		if (ours) it.target = target;
	}
	return m;
}
static NSMenu *Add(NSMenu *bar, NSString *title, NSArray *rows, id target)
{
	NSMenuItem *it = [bar addItemWithTitle: title action: NULL keyEquivalent: @""]; NSMenu *m = Build(title, rows, target); it.submenu = m; m.delegate = target; return m;
}

/* Context menus.  kind 0: the desktop (read from the real Finder on the Mac VM: real-04-desktop-contextmenu.png, 2026-12-02; the Sort By items are those of the View menu);
 * kind 1: one or more icons (desktop or window); kind 2: the background of a Finder window.  Kinds 1 and 2 were NOT captured on the real Finder (the Mac VM was stopped): the rows are what macOS 26's
 * Finder shows for a file or folder and for a window's background as far as the author knows them (unverified); the titles name the selection as the real ones do. */
NSMenu *FCBuildContextMenu(int kind, NSArray *sel, id target)
{
	NSString *name = sel.count == 1 ? [NSString stringWithFormat: @"“%@”", [sel[0] lastPathComponent]] : [NSString stringWithFormat: @"%lu Items", (unsigned long)sel.count];
	NSArray *sortBy = S(@"Sort By", @[ I(@"None", @"cmdSortNone:", nil, N8), SEP, I(@"Snap to Grid", @"cmdSnapToGrid:", nil, N8), SEP, I(@"Name", @"cmdSortName:", nil, N8), I(@"Kind", @"cmdSortKind:", nil, N8),
		I(@"Date Last Opened", @"cmdSortOpened:", nil, N8), I(@"Date Added", @"cmdSortAdded:", nil, N8), I(@"Date Modified", @"cmdSortModified:", nil, N8), I(@"Date Created", @"cmdSortCreated:", nil, N8), I(@"Size", @"cmdSortSize:", nil, N8), I(@"Tags", nil, nil, N8) ]);
	NSArray *cleanBy = S(@"Clean Up By", @[ I(@"Name", @"cmdCleanUpName:", nil, N8), I(@"Kind", @"cmdCleanUpKind:", nil, N8), I(@"Date Modified", @"cmdCleanUpModified:", nil, N8), I(@"Date Created", @"cmdCleanUpCreated:", nil, N8), I(@"Size", @"cmdCleanUpSize:", nil, N8), I(@"Tags", @"cmdCleanUpTags:", nil, N8) ]);
	NSArray *groupStacks = S(@"Group Stacks By", @[ I(@"None", @"cmdStackNone:", nil, N8), SEP, I(@"Kind", @"cmdStackKind:", @"2", K4), I(@"Date Last Opened", @"cmdStackOpened:", @"3", K4), I(@"Date Added", @"cmdStackAdded:", @"4", K4), I(@"Date Modified", @"cmdStackModified:", @"5", K4), I(@"Date Created", @"cmdStackCreated:", nil, N8), I(@"Tags", @"cmdStackTags:", @"7", K4) ]);
	BOOL stacked = FCTheDesktopView().useStacks;
	NSArray *rows;
	if (kind == 0) rows = @[ I(@"New Folder", @"cmdNewFolder:", nil, N8), SEP, I(@"Get Info", @"cmdGetInfo:", nil, N8), I(@"Change Wallpaper…", @"cmdChangeBackground:", nil, N8), I(@"Edit Widgets…", @"cmdEditWidgets:", nil, N8), SEP,
		I(@"Use Stacks", @"cmdUseStacks:", nil, N8), stacked ? groupStacks : sortBy, I(@"Clean Up", @"cmdCleanUp:", nil, N8), cleanBy, I(@"Show View Options", @"cmdViewOptions:", nil, N8) ];
	else if (kind == 1) {
		BOOL folder = sel.count == 1 && FCPathIsFolderLike(sel[0]);
		NSMutableArray *r = [NSMutableArray arrayWithObject: I(@"Open", @"cmdOpen:", nil, N8)];
		if (folder) { [r addObject: I(@"Open in New Tab", @"cmdOpenInNewTab:", nil, N8)]; [r addObject: I(@"Open in New Window", @"cmdOpenInNewWindow:", nil, N8)]; }
		else [r addObject: S(@"Open With", @[])];
		BOOL trashed = sel.count > 0; for (NSString *q in sel) if (!FCPathInTrash(q)) trashed = NO;
		[r addObjectsFromArray: @[ SEP, trashed ? I(@"Put Back", @"cmdPutBack:", nil, N8) : I(@"Move to Trash", @"cmdTrash:", nil, N8), SEP, I(@"Get Info", @"cmdGetInfo:", nil, N8), I(@"Rename", @"cmdRename:", nil, N8) ]];
		if (folder) [r addObject: I([@"New Folder with " stringByAppendingString: name], @"cmdNewFolderWithSelection:", nil, N8)];
		[r addObjectsFromArray: @[ I([@"Compress " stringByAppendingString: name], @"cmdCompress:", nil, N8), I(@"Duplicate", @"cmdDuplicate:", nil, N8), I(@"Make Alias", @"cmdMakeAlias:", nil, N8), I([@"Quick Look " stringByAppendingString: name], @"cmdQuickLook:", nil, N8), SEP,
			I([@"Copy " stringByAppendingString: name], @"cmdCopy:", nil, N8), I(@"Share…", @"cmdShare:", nil, N8), SEP, I(@"", nil, nil, N8), I(@"Tags…", @"cmdTags:", nil, N8) ]]; rows = r;
	} else rows = @[ I(@"New Folder", @"cmdNewFolder:", nil, N8), SEP, I(@"Paste", @"cmdPaste:", nil, N8), I(@"Get Info", @"cmdGetInfo:", nil, N8), SEP,
		I(@"Use Groups", @"cmdUseStacks:", nil, N8), sortBy, I(@"Clean Up", @"cmdCleanUp:", nil, N8), cleanBy, I(@"Show View Options", @"cmdViewOptions:", nil, N8) ];
	NSMenu *m = Build(@"", rows, target);
	for (NSMenuItem *i in m.itemArray) {
		if (!i.isSeparatorItem && !i.title.length) i.view = FCTagsRowView();
		if ([i.title isEqualToString: @"Open With"]) [(FCController *)target fillOpenWith: i sel: sel];
		if ([i.title hasPrefix: @"Paste"]) { BOOL f = [NSPasteboard.generalPasteboard canReadObjectForClasses: @[ [NSURL class] ] options: @{ NSPasteboardURLReadingFileURLsOnlyKey: @YES }]; if (f) i.title = @"Paste Item"; }
	}
	return m;
}

/* The context menu of the list, column and gallery views (their NSMenu has this function in its delegate's menuNeedsUpdate:): a right click on an item selects it unless it is selected already (the Finder does), a right click
 * on nothing deselects and gives the window background's menu; the items of a freshly built menu replace the ones of the view's menu. */
void FCFillContextMenu(NSMenu *menu, NSString *clickedPath)
{
	id<FCContext> ctx = [FCController shared].activeContext;
	if (clickedPath && ![[ctx selectedPaths] containsObject: clickedPath]) [ctx selectPaths: @[ clickedPath ]]; else if (!clickedPath) [ctx deselectAllItems];
	NSArray *sel = clickedPath ? [ctx selectedPaths] : @[]; NSMenu *m = FCBuildContextMenu(sel.count ? 1 : 2, sel, [FCController shared]);
	[menu removeAllItems]; for (NSMenuItem *i in [m.itemArray copy]) { [m removeItem: i]; [menu addItem: i]; }
}

NSMenu *FCBuildMainMenu(id target)
{
	NSMenu *bar = [NSMenu new]; NSString *up = Fn(0xF700), *del = Fn(8);
	NSMenu *finder = Add(bar, @"Finder", @[
		I(@"About Finder", @"orderFrontStandardAboutPanel:", nil, 0), SEP,
		I(@"Settings…", @"cmdSettings:", @",", 0), SEP,
		I(@"Empty Trash…", @"cmdEmptyTrash:", del, S1), I(@"Empty Trash", @"cmdEmptyTrashNow:", del, S1 | O2 | ALT), SEP,
		S(@"Services", @[]), SEP,
		I(@"Hide Finder", nil, @"h", 0), I(@"Hide Others", nil, @"h", O2), I(@"Show All", nil, nil, N8) ], target);
	(void)finder;
	Add(bar, @"File", @[
		I(@"New Finder Window", @"cmdNewWindow:", @"n", 0), I(@"New Folder", @"cmdNewFolder:", @"n", S1), I(@"New Folder with Selection", @"cmdNewFolderWithSelection:", @"n", K4),
		I(@"New Smart Folder", @"cmdInert:", nil, N8), I(@"New Tab", @"cmdNewTab:", @"t", 0),
		I(@"Open", @"cmdOpen:", @"o", 0), I(@"Open in New Tab", @"cmdOpenInNewTab:", @"o", K4 | ALT), I(@"Open and Close Window", @"cmdOpenAndClose:", @"o", O2 | ALT),
		S(@"Open With", @[]), I(@"Always Open With", nil, nil, O2 | ALT), I(@"Close Window", @"performClose:", @"w", 0), I(@"Close All", @"cmdCloseAll:", @"w", O2 | ALT), SEP,
		I(@"Get Info", @"cmdGetInfo:", @"i", 0), I(@"Show Inspector", @"cmdGetInfo:", @"i", O2 | ALT), I(@"Get Summary Info", @"cmdGetInfo:", @"i", K4 | ALT), I(@"Rename", @"cmdRename:", nil, N8),
		I(@"Compress", @"cmdCompress:", nil, N8), I(@"Compress", @"cmdCompress:", nil, O2 | ALT),
		I(@"Duplicate", @"cmdDuplicate:", @"d", 0), I(@"Duplicate Exactly", @"cmdDuplicate:", @"d", S1 | O2 | ALT), I(@"Make Alias", @"cmdMakeAlias:", @"a", K4),
		I(@"Quick Look", @"cmdQuickLook:", @"y", 0), I(@"Slideshow", @"cmdSlideshow:", @"y", O2 | ALT), I(@"Print", @"cmdInert:", @"p", 0), SEP,
		I(@"Share…", @"cmdShare:", nil, N8), I(@"Manage Shared File…", nil, nil, N8), SEP,
		I(@"Show Original", @"cmdShowOriginal:", @"r", 0), I(@"Add to Sidebar", @"cmdInert:", @"t", K4), I(@"Add to Dock", nil, @"t", S1 | K4 | ALT), SEP,
		I(@"Move to Trash", @"cmdTrash:", del, 0), I(@"Delete Immediately…", @"cmdDeleteImmediately:", del, O2 | ALT), I(@"Eject", @"cmdEject:", @"e", 0), I(@"Eject", @"cmdEject:", @"e", K4 | ALT), I(@"Eject", @"cmdEject:", @"e", O2 | ALT), SEP,
		I(@"", nil, nil, N8) /* the row of tag colours: replaced by FCTagsRowItem */, I(@"Tags…", @"cmdTags:", nil, N8), SEP,
		I(@"Find", @"cmdFind:", @"f", 0), I(@"Find by Name…", @"cmdFind:", @"f", S1 | K4 | ALT) ], target);
	Add(bar, @"Edit", @[
		I(@"Undo", @"undo:", @"z", 0), I(@"Redo", @"redo:", @"z", S1), SEP,
		I(@"Cut", @"cmdCut:", @"x", 0), I(@"Copy", @"cmdCopy:", @"c", 0), I(@"Copy as Pathname", @"cmdCopyPathname:", @"c", O2 | ALT), I(@"Copy as Link", nil, @"c", O2 | K4 | ALT),
		I(@"Paste", @"cmdPaste:", @"v", 0), I(@"Move Item Here", @"cmdMoveHere:", @"v", O2 | ALT), I(@"Paste Exactly", @"cmdPaste:", @"v", S1 | O2 | ALT),
		I(@"Select All", @"cmdSelectAll:", @"a", 0), I(@"Deselect All", @"cmdDeselectAll:", @"a", O2 | ALT), SEP,
		I(@"Show Clipboard", nil, nil, N8) ], target);       /* AutoFill, Start Dictation… and Emoji & Symbols are added by AppKit itself (a second copy of ours showed up twice) */
	Add(bar, @"View", @[
		I(@"as Icons", @"cmdViewIcons:", @"1", 0), I(@"as List", @"cmdViewList:", @"2", 0), I(@"as Columns", @"cmdViewColumns:", @"3", 0), I(@"as Gallery", @"cmdViewGallery:", @"4", 0), SEP,
		I(@"Use Stacks", @"cmdUseStacks:", @"0", K4),
		S(@"Group Stacks By", @[ I(@"None", @"cmdStackNone:", nil, N8), SEP, I(@"Kind", @"cmdStackKind:", @"2", K4), I(@"Date Last Opened", @"cmdStackOpened:", @"3", K4), I(@"Date Added", @"cmdStackAdded:", @"4", K4), I(@"Date Modified", @"cmdStackModified:", @"5", K4), I(@"Date Created", @"cmdStackCreated:", nil, N8), I(@"Tags", @"cmdStackTags:", @"7", K4) ]),
		S(@"Sort By", @[ I(@"None", @"cmdSortNone:", @"0", K4 | O2), SEP, I(@"Snap to Grid", @"cmdSnapToGrid:", nil, N8), SEP,
			I(@"Name", @"cmdSortName:", @"1", K4 | O2), I(@"Kind", @"cmdSortKind:", @"2", K4 | O2), I(@"Date Last Opened", @"cmdSortOpened:", @"3", K4 | O2), I(@"Date Added", @"cmdSortAdded:", @"4", K4 | O2),
			I(@"Date Modified", @"cmdSortModified:", @"5", K4 | O2), I(@"Date Created", @"cmdSortCreated:", nil, N8), I(@"Size", @"cmdSortSize:", @"6", K4 | O2), I(@"Tags", @"cmdSortTags:", @"7", K4 | O2) ]),
		I(@"Clean Up", @"cmdCleanUp:", nil, N8), I(@"Clean Up Selection", nil, nil, O2 | ALT),
		S(@"Clean Up By", @[ I(@"Name", @"cmdCleanUpName:", @"1", O2), I(@"Kind", @"cmdCleanUpKind:", @"2", O2), I(@"Date Modified", @"cmdCleanUpModified:", @"5", O2), I(@"Date Created", @"cmdCleanUpCreated:", nil, N8), I(@"Size", @"cmdCleanUpSize:", @"6", O2), I(@"Tags", @"cmdCleanUpTags:", @"7", O2) ]), SEP,
		I(@"Show Tab Bar", @"toggleTabBar:", @"t", S1), I(@"Show All Tabs", @"toggleTabOverview:", @"\\", S1), SEP,
		I(@"Hide Sidebar", @"cmdToggleSidebar:", @"s", K4), I(@"Hide Preview", nil, @"p", S1), SEP,
		I(@"Hide Toolbar", @"cmdToggleToolbar:", @"t", O2), I(@"Show Path Bar", @"cmdTogglePathBar:", @"p", O2), I(@"Show Status Bar", @"cmdToggleStatusBar:", @"/", 0), SEP,
		I(@"Customize Toolbar…", @"runToolbarCustomizationPalette:", nil, N8), SEP, I(@"Show View Options", @"cmdViewOptions:", @"j", 0), I(@"Show Preview Options", nil, nil, N8), SEP,
		I(@"Enter Full Screen", @"toggleFullScreen:", @"f", N8 | F16) ], target);
	Add(bar, @"Go", @[
		I(@"Back", @"cmdBack:", @"[", 0), I(@"Forward", @"cmdForward:", @"]", 0), I(@"Enclosing Folder", @"cmdEnclosing:", up, 0), I(@"Enclosing Folder", @"cmdEnclosing:", up, O2 | ALT),
		I(@"Enclosing Folder in New Window", @"cmdEnclosingInNewWindow:", up, K4 | ALT), I(@"Select Startup Disk", @"cmdGoComputer:", up, S1 | ALT), SEP,
		I(@"Recents", @"cmdGoRecents:", @"f", S1), I(@"Documents", @"cmdGoDocuments:", @"o", S1), I(@"Desktop", @"cmdGoDesktop:", @"d", S1), I(@"Downloads", @"cmdGoDownloads:", @"l", O2), I(@"Home", @"cmdGoHome:", @"h", S1),
		I(@"Library", @"cmdGoLibrary:", nil, O2), I(@"Computer", @"cmdGoComputer:", @"c", S1), I(@"AirDrop", @"cmdGoAirDrop:", @"r", S1), I(@"Network", @"cmdGoNetwork:", @"k", S1), I(@"iCloud Drive", @"cmdGoICloud:", @"i", S1),
		I(@"Shared", @"cmdGoShared:", @"s", S1), I(@"Applications", @"cmdGoApplications:", @"a", S1), I(@"Utilities", @"cmdGoUtilities:", @"u", S1), SEP,
		S(@"Recent Folders", @[]), SEP, I(@"Go to Folder…", @"cmdGoToFolder:", @"g", S1), I(@"Connect to Server…", @"cmdConnectToServer:", @"k", 0) ], target);
	NSMenu *window = Add(bar, @"Window", @[
		I(@"Minimize", @"performMiniaturize:", @"m", 0), I(@"Minimize All", @"cmdMinimizeAll:", @"m", O2 | ALT), I(@"Zoom", @"performZoom:", nil, N8), I(@"Zoom All", nil, nil, O2 | ALT),
		SEP,       /* Fill, Center, Move & Resize, Full Screen Tile and Remove Window from Set are added by AppKit (windowsMenu) */
		I(@"Cycle Through Windows", @"cmdCycleWindows:", @"`", 0), I(@"Show Progress Window", nil, nil, N8), SEP,
		I(@"Bring All to Front", @"arrangeInFront:", nil, N8), I(@"Arrange in Front", @"arrangeInFront:", nil, O2 | ALT), SEP,
		I(@"Show Previous Tab", @"selectPreviousTab:", @"\t", S1 | K4 | N8), I(@"Show Next Tab", @"selectNextTab:", @"\t", K4 | N8), I(@"Move Tab to New Window", @"moveTabToNewWindow:", nil, N8), I(@"Merge All Windows", @"mergeAllWindows:", nil, N8), SEP ], target);
	NSMenu *help = Add(bar, @"Help", @[ I(@"Mac User Guide", @"cmdHelp:", nil, N8), I(@"Tips for Your Mac", @"cmdTips:", nil, N8) ], target);
	for (NSMenuItem *it in bar.itemArray) if ([it.title isEqualToString: @"Finder"]) NSApp.servicesMenu = [[it.submenu itemWithTitle: @"Services"] submenu];
	/* The real Help menu starts with a search field row (the enabled "-" of the dump).  It is NOT built: a text field made while the main menu is built kept the Finder from drawing (MENUS.md 7), and one added when
	 * the menu is first asked for DOES draw but takes the menu's input: Escape and clicks outside no longer close the Help menu (e2e run mnu-final, MENUS.md 10).  Needs the text-field input fix of EVENTS.md first. */
	NSApp.windowsMenu = window; NSApp.helpMenu = help;
	return bar;
}

/* The row of tag colours of the File menu (a view in a menu item, as the real Finder has it): a click puts the colour's tag on the selection, or takes it off when every selected item has it.
 * Tags are the file's user tags ((__bridge NSString *)kCFURLTagNamesKey: the extended attribute com.apple.metadata:_kMDItemUserTags, Apple's own format).  Layout and colours from real-03-menu-file.png (unverified: the exact
 * metrics, the hover ring). */
@interface FCTagsRow : NSView
@end
@implementation FCTagsRow
static NSArray *TagNames(void) { return @[ @"Red", @"Orange", @"Yellow", @"Green", @"Blue", @"Purple", @"Gray" ]; }
static NSColor *TagColor(NSUInteger i) { CGFloat c[7][3] = { { 1, .27, .23 }, { 1, .62, .04 }, { 1, .84, .04 }, { .19, .82, .35 }, { .04, .52, 1 }, { .75, .35, .95 }, { .6, .6, .62 } }; return [NSColor colorWithSRGBRed: c[i][0] green: c[i][1] blue: c[i][2] alpha: 1]; }
- (NSRect)dotRect:(NSUInteger)i { return NSMakeRect(14 + i * 25, 8, 14, 14); }
- (void)drawRect:(NSRect)r { for (NSUInteger i = 0; i < 7; i++) { [TagColor(i) setFill]; [[NSBezierPath bezierPathWithOvalInRect: [self dotRect: i]] fill]; } }
- (void)mouseUp:(NSEvent *)e
{
	NSPoint p = [self convertPoint: e.locationInWindow fromView: nil]; NSInteger hit = -1; for (NSUInteger i = 0; i < 7; i++) if (NSPointInRect(p, NSInsetRect([self dotRect: i], -5, -5))) hit = (NSInteger)i; if (hit < 0) return;
	NSString *tag = TagNames()[hit]; NSArray *sel = [[FCController shared].activeContext selectedPaths]; BOOL all = sel.count > 0;
	for (NSString *path in sel) { NSArray *t = nil; [[NSURL fileURLWithPath: path] getResourceValue: &t forKey: (__bridge NSString *)kCFURLTagNamesKey error: NULL]; if (![t containsObject: tag]) all = NO; }
	for (NSString *path in sel) {
		NSArray *t = nil; NSURL *u = [NSURL fileURLWithPath: path]; [u getResourceValue: &t forKey: (__bridge NSString *)kCFURLTagNamesKey error: NULL]; NSMutableArray *n = [(t ?: @[]) mutableCopy];
		if (all) [n removeObject: tag]; else if (![n containsObject: tag]) [n addObject: tag];
		[u setResourceValue: n forKey: (__bridge NSString *)kCFURLTagNamesKey error: NULL];
	}
	[self.enclosingMenuItem.menu cancelTracking];
}
@end
NSView *FCTagsRowView(void) { return [[FCTagsRow alloc] initWithFrame: NSMakeRect(0, 0, 200, 30)]; }

/* items of the real menus that this Finder does not implement (Smart Folder, Print, Share, Add to Sidebar, Tags...) are enabled as in the real File menu (real-03-menu-file.png) and do nothing: validateMenuItem: in main.m decides when */
@implementation FCController (FCInert)
- (void)cmdInert:(id)s { }
@end
