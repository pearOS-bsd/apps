/* The Finder's menu bar (titles, order and key equivalents as the real Finder's menus on macOS 26.7.2, read with the accessibility API on the Mac VM, 2026-12-01).  An item whose command the
 * controller does not implement yet has no action, so it shows disabled.  The Apple menu is the system's (the window server draws it). */
#import "FCCommon.h"

enum { MC = 1, MS = 2, MO = 4, MK = 8 };
static NSString *Fn(unichar c) { return [NSString stringWithCharacters: &c length: 1]; }
static NSArray *I(NSString *t, NSString *s, NSString *k, int m) { return @[ t, s ?: [NSNull null], k ?: @"", @(m) ]; }
static NSArray *S(NSString *t, NSArray *rows) { return @[ t, rows ]; }
#define SEP @[]

static NSMenu *Build(NSString *title, NSArray *rows, id target)
{
	NSMenu *m = [[NSMenu alloc] initWithTitle: title];
	for (NSArray *r in rows) {
		if (!r.count) { [m addItem: [NSMenuItem separatorItem]]; continue; }
		if (r.count == 2) { NSMenuItem *it = [m addItemWithTitle: r[0] action: NULL keyEquivalent: @""]; it.submenu = Build(r[0], r[1], target); continue; }
		SEL a = [r[1] isKindOfClass: [NSString class]] ? NSSelectorFromString(r[1]) : NULL; BOOL ours = a && [r[1] hasPrefix: @"cmd"];
		if (ours && ![target respondsToSelector: a]) a = NULL;
		NSMenuItem *it = [m addItemWithTitle: r[0] action: a keyEquivalent: r[2]]; int mods = [r[3] intValue];
		it.keyEquivalentModifierMask = (mods & MC ? NSEventModifierFlagCommand : 0) | (mods & MS ? NSEventModifierFlagShift : 0) | (mods & MO ? NSEventModifierFlagOption : 0) | (mods & MK ? NSEventModifierFlagControl : 0);
		if (ours) it.target = target;
	}
	return m;
}
static void Add(NSMenu *bar, NSString *title, NSArray *rows, id target, NSMenu **out)
{
	NSMenuItem *it = [bar addItemWithTitle: title action: NULL keyEquivalent: @""]; NSMenu *m = Build(title, rows, target); it.submenu = m; if (out) *out = m;
}

NSMenu *FCBuildMainMenu(id target)
{
	NSMenu *bar = [NSMenu new]; NSString *up = Fn(0xF700), *del = Fn(8);
	NSMenu *services = nil, *window = nil, *help = nil;
	Add(bar, @"Finder", @[
		I(@"About Finder", @"orderFrontStandardAboutPanel:", nil, 0), SEP,
		I(@"Settings…", @"cmdSettings:", @",", MC), SEP,
		I(@"Empty Trash…", @"cmdEmptyTrash:", del, MC | MS), SEP,
		S(@"Services", @[]), SEP,
		I(@"Hide Finder", @"hide:", @"h", MC), I(@"Hide Others", @"hideOtherApplications:", @"h", MC | MO), I(@"Show All", @"unhideAllApplications:", nil, 0) ], target, NULL);
	Add(bar, @"File", @[
		I(@"New Finder Window", @"cmdNewWindow:", @"n", MC), I(@"New Folder", @"cmdNewFolder:", @"n", MC | MS), I(@"New Folder with Selection", @"cmdNewFolderWithSelection:", @"n", MC | MK),
		I(@"New Burn Folder", nil, nil, 0), I(@"New Smart Folder", nil, nil, 0), I(@"New Tab", @"cmdNewTab:", @"t", MC),
		I(@"Open", @"cmdOpen:", @"o", MC), I(@"Open in New Window", @"cmdOpenInNewWindow:", @"o", MC | MK), I(@"Open in New Window and Close", nil, @"o", MC | MK | MO),
		S(@"Open With", @[]), I(@"Close Window", @"performClose:", @"w", MC), I(@"Close All", @"cmdCloseAll:", @"w", MC | MO), SEP,
		I(@"Get Info", @"cmdGetInfo:", @"i", MC), I(@"Show Inspector", nil, @"i", MC | MO), I(@"Rename", @"cmdRename:", nil, 0), I(@"Compress", @"cmdCompress:", nil, 0),
		I(@"Duplicate", @"cmdDuplicate:", @"d", MC), I(@"Make Alias", @"cmdMakeAlias:", @"a", MC | MK), I(@"Quick Look", @"cmdQuickLook:", @"y", MC), I(@"Print", nil, @"p", MC), SEP,
		I(@"Share…", nil, nil, 0), SEP, I(@"Show Original", @"cmdShowOriginal:", @"r", MC), I(@"Add to Sidebar", @"cmdAddToSidebar:", @"t", MC | MK), I(@"Add to Dock", nil, @"t", MC | MK | MS), SEP,
		I(@"Move to Trash", @"cmdTrash:", del, MC), I(@"Delete Immediately…", @"cmdDeleteImmediately:", del, MC | MO), I(@"Eject", @"cmdEject:", @"e", MC), SEP,
		I(@"Find", @"cmdFind:", @"f", MC) ], target, NULL);
	NSMenu *file = nil; for (NSMenuItem *it in bar.itemArray) if ([it.title isEqualToString: @"File"]) file = it.submenu; file.delegate = target;
	Add(bar, @"Edit", @[
		I(@"Undo", @"undo:", @"z", MC), I(@"Redo", @"redo:", @"z", MC | MS), SEP,
		I(@"Cut", @"cmdCut:", @"x", MC), I(@"Copy", @"cmdCopy:", @"c", MC), I(@"Copy as Pathname", @"cmdCopyPathname:", @"c", MC | MO), I(@"Paste Item", @"cmdPaste:", @"v", MC), I(@"Move Items Here", @"cmdMoveHere:", @"v", MC | MO),
		I(@"Select All", @"cmdSelectAll:", @"a", MC), I(@"Deselect All", @"cmdDeselectAll:", @"a", MC | MO), SEP,
		I(@"Show Clipboard", nil, nil, 0), SEP, I(@"Start Dictation…", @"startDictation:", nil, 0), I(@"Emoji & Symbols", @"orderFrontCharacterPalette:", @"e", MC | MK) ], target, NULL);
	Add(bar, @"View", @[
		I(@"as Icons", @"cmdViewIcons:", @"1", MC), I(@"as List", @"cmdViewList:", @"2", MC), I(@"as Columns", @"cmdViewColumns:", @"3", MC), I(@"as Gallery", @"cmdViewGallery:", @"4", MC), SEP,
		I(@"Use Stacks", nil, @"0", MC | MK), S(@"Group By", @[ I(@"None", nil, nil, 0), SEP, I(@"Kind", nil, nil, 0), I(@"Date Modified", nil, nil, 0) ]),
		S(@"Sort By", @[ I(@"None", @"cmdSortNone:", @"0", MC | MK | MO), SEP, I(@"Snap to Grid", @"cmdSnapToGrid:", nil, 0), SEP,
			I(@"Name", @"cmdSortName:", @"1", MC | MK | MO), I(@"Kind", @"cmdSortKind:", @"2", MC | MK | MO), I(@"Date Last Opened", nil, @"3", MC | MK | MO), I(@"Date Added", nil, @"4", MC | MK | MO),
			I(@"Date Modified", @"cmdSortModified:", @"5", MC | MK | MO), I(@"Date Created", @"cmdSortCreated:", nil, 0), I(@"Size", @"cmdSortSize:", @"6", MC | MK | MO), I(@"Tags", nil, @"7", MC | MK | MO) ]),
		I(@"Clean Up", @"cmdCleanUp:", nil, 0), I(@"Clean Up Selection", nil, nil, 0),
		S(@"Clean Up By", @[ I(@"Name", @"cmdCleanUpName:", @"1", MC | MK), I(@"Kind", @"cmdCleanUpKind:", @"2", MC | MK), I(@"Date Modified", @"cmdCleanUpModified:", @"5", MC | MK), I(@"Date Created", nil, nil, 0), I(@"Size", @"cmdCleanUpSize:", @"6", MC | MK) ]), SEP,
		I(@"Hide Tab Bar", nil, @"t", MC | MS), I(@"Show All Tabs", nil, @"\\", MC | MS), SEP,
		I(@"Hide Sidebar", @"cmdToggleSidebar:", @"s", MC | MO), I(@"Hide Preview", nil, @"p", MC | MS), SEP,
		I(@"Hide Toolbar", @"toggleToolbarShown:", @"t", MC | MO), I(@"Hide Path Bar", @"cmdTogglePathBar:", @"p", MC | MO), I(@"Hide Status Bar", @"cmdToggleStatusBar:", @"/", MC), SEP,
		I(@"Customize Toolbar…", @"runToolbarCustomizationPalette:", nil, 0), SEP, I(@"Show View Options", @"cmdViewOptions:", @"j", MC), I(@"Show Preview Options", nil, nil, 0), SEP,
		I(@"Enter Full Screen", @"toggleFullScreen:", @"f", MC | MK) ], target, NULL);
	Add(bar, @"Go", @[
		I(@"Back", @"cmdBack:", @"[", MC), I(@"Forward", @"cmdForward:", @"]", MC), I(@"Enclosing Folder", @"cmdEnclosing:", up, MC), I(@"Open Enclosing Folder in New Window", nil, up, MC | MK),
		I(@"Select Startup Disk", @"cmdGoComputer:", up, MC | MS), SEP,
		I(@"Recents", nil, @"f", MC | MS), I(@"Documents", @"cmdGoDocuments:", @"o", MC | MS), I(@"Desktop", @"cmdGoDesktop:", @"d", MC | MS), I(@"Downloads", @"cmdGoDownloads:", @"l", MC | MO), I(@"Home", @"cmdGoHome:", @"h", MC | MS),
		I(@"Library", @"cmdGoLibrary:", nil, 0), I(@"Computer", @"cmdGoComputer:", @"c", MC | MS), I(@"AirDrop", nil, @"r", MC | MS), I(@"Network", nil, @"k", MC | MS), I(@"iCloud Drive", nil, @"i", MC | MS),
		I(@"Shared", nil, @"s", MC | MS), I(@"Applications", @"cmdGoApplications:", @"a", MC | MS), I(@"Utilities", @"cmdGoUtilities:", @"u", MC | MS), SEP,
		S(@"Recent Folders", @[]), SEP, I(@"Go to Folder…", @"cmdGoToFolder:", @"g", MC | MS), I(@"Connect to Server…", nil, @"k", MC) ], target, NULL);
	Add(bar, @"Window", @[
		I(@"Minimize", @"performMiniaturize:", @"m", MC), I(@"Minimize All", @"cmdMinimizeAll:", @"m", MC | MO), I(@"Zoom", @"performZoom:", nil, 0), SEP,
		I(@"Cycle Through Windows", @"cmdCycleWindows:", @"`", MC), SEP, I(@"Bring All to Front", @"arrangeInFront:", nil, 0) ], target, &window);
	Add(bar, @"Help", @[ I(@"Mac User Guide", nil, @"?", MC) ], target, &help);
	for (NSMenuItem *it in bar.itemArray) if ([it.title isEqualToString: @"Finder"]) services = [[it.submenu itemWithTitle: @"Services"] submenu];
	if (services) NSApp.servicesMenu = services; if (window) NSApp.windowsMenu = window; if (help) NSApp.helpMenu = help;
	return bar;
}
