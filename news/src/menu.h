/* Menu bar from an indented list of titles (two spaces per level, "---" a separator), the titles are the ones the original's menu
 * bar shows (read with the accessibility API on the Mac VM).  Standard items get the AppKit action and key; items we do not
 * implement keep no action (greyed), as a menu of an application that does not do them yet. */
#import <Cocoa/Cocoa.h>
#import <QuartzCore/QuartzCore.h>

static void PMenuAdd(NSMenu *m, NSString *title, id target, NSDictionary *own) {
	static NSDictionary *std; if (!std) std = @{
		@"Hide Others": @[@"hideOtherApplications:", @"h", @(NSEventModifierFlagOption | NSEventModifierFlagCommand)], @"Show All": @[@"unhideAllApplications:", @"", @0],
		@"Quit and Keep Windows": @[@"terminate:", @"q", @(NSEventModifierFlagOption | NSEventModifierFlagCommand)],
		@"Close": @[@"performClose:", @"w", @(NSEventModifierFlagCommand)], @"Close All": @[@"closeAll:", @"w", @(NSEventModifierFlagOption | NSEventModifierFlagCommand)],
		@"Undo": @[@"undo:", @"z", @(NSEventModifierFlagCommand)], @"Redo": @[@"redo:", @"z", @(NSEventModifierFlagShift | NSEventModifierFlagCommand)],
		@"Cut": @[@"cut:", @"x", @(NSEventModifierFlagCommand)], @"Copy": @[@"copy:", @"c", @(NSEventModifierFlagCommand)], @"Paste": @[@"paste:", @"v", @(NSEventModifierFlagCommand)],
		@"Paste and Match Style": @[@"pasteAsPlainText:", @"v", @(NSEventModifierFlagOption | NSEventModifierFlagShift | NSEventModifierFlagCommand)],
		@"Delete": @[@"delete:", @"", @0], @"Select All": @[@"selectAll:", @"a", @(NSEventModifierFlagCommand)],
		@"Find…": @[@"performTextFinderAction:", @"f", @(NSEventModifierFlagCommand)], @"Start Dictation…": @[@"startDictation:", @"", @0], @"Emoji & Symbols": @[@"orderFrontCharacterPalette:", @"e", @(NSEventModifierFlagControl | NSEventModifierFlagCommand)],
		@"Minimize": @[@"performMiniaturize:", @"m", @(NSEventModifierFlagCommand)], @"Zoom": @[@"performZoom:", @"", @0], @"Bring All to Front": @[@"arrangeInFront:", @"", @0],
		@"Enter Full Screen": @[@"toggleFullScreen:", @"f", @(NSEventModifierFlagControl | NSEventModifierFlagCommand)],
		@"Show Sidebar": @[@"toggleSidebar:", @"s", @(NSEventModifierFlagControl | NSEventModifierFlagCommand)], @"Hide Sidebar": @[@"toggleSidebar:", @"s", @(NSEventModifierFlagControl | NSEventModifierFlagCommand)],
		@"Print…": @[@"print:", @"p", @(NSEventModifierFlagCommand)]};
	NSMenuItem *it = [m addItemWithTitle: title action: NULL keyEquivalent: @""];
	NSArray *s = own[[NSString stringWithFormat: @"%@>%@", m.title, title]] ?: own[title] ?: std[title];
	if ([title hasPrefix: @"Hide "] && ![title isEqual: @"Hide Others"] && ![title hasSuffix: @"Sidebar"] && ![title hasSuffix: @"Toolbar"]) s = @[@"hide:", @"h", @(NSEventModifierFlagCommand)];
	if ([title hasPrefix: @"Quit "] && ![title isEqual: @"Quit and Keep Windows"]) s = @[@"terminate:", @"q", @(NSEventModifierFlagCommand)];
	if ([title hasPrefix: @"About "]) s = @[@"orderFrontStandardAboutPanel:", @"", @0];
	if (s) { it.action = NSSelectorFromString(s[0]); it.keyEquivalent = s[1]; it.keyEquivalentModifierMask = [s[2] unsignedIntegerValue]; if (own[title] || own[[NSString stringWithFormat: @"%@>%@", m.title, title]]) it.target = target; }
}
/* own: title -> @[selector, key, modifiers] for the items the program implements itself (target is the delegate) */
static void PMenuBuild(NSString *spec, id target, NSDictionary *own) {
	NSMenu *bar = [NSMenu new]; NSMutableArray<NSMenuItem *> *last = [NSMutableArray array];
	for (NSString *line in [spec componentsSeparatedByString: @"\n"]) {
		if (!line.length) continue; NSUInteger d = 0; while ([line hasPrefix: [@"" stringByPaddingToLength: (d + 1) * 2 withString: @" " startingAtIndex: 0]]) d++;
		NSString *t = [line substringFromIndex: d * 2]; NSMenu *parent;
		if (d == 0) parent = bar; else { NSMenuItem *p = last[d - 1]; if (!p.submenu) p.submenu = [[NSMenu alloc] initWithTitle: p.title]; parent = p.submenu; p.submenu.autoenablesItems = YES; }
		while (last.count > d) [last removeLastObject];
		if ([t isEqual: @"---"]) { [parent addItem: NSMenuItem.separatorItem]; [last addObject: parent.itemArray.lastObject]; continue; }
		if (d == 0) { NSMenuItem *it = [bar addItemWithTitle: t action: NULL keyEquivalent: @""]; it.submenu = [[NSMenu alloc] initWithTitle: t]; [last addObject: it];
			if ([t isEqual: @"Window"]) NSApp.windowsMenu = it.submenu; if ([t isEqual: @"Help"]) NSApp.helpMenu = it.submenu; continue; }
		PMenuAdd(parent, t, target, own); [last addObject: parent.itemArray.lastObject];
	}
	NSApp.mainMenu = bar;
	for (NSMenuItem *i in bar.itemArray.firstObject.submenu.itemArray) if ([i.title isEqual: @"Services"]) { [i.submenu removeAllItems]; NSApp.servicesMenu = i.submenu; }
}
