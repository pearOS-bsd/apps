/* QuickMenu.h: a main menu from a short table, for the small stock apps whose menus were read with the accessibility API on the Mac VM
 * (titles only: key equivalents are written where Apple's menu has the standard one).  MenuSpec.h needs the full AX dump with keys and modifiers;
 * this takes one array per menu: the title, then items as "Title|selector|key" (key: lower case = command, upper case = command+shift,
 * "~k" = command+option, "-" alone = separator).  The application menu and the Window and Help menus get their standard items.
 * Written for pearOS, BSD-2-Clause. */
#import <Cocoa/Cocoa.h>

static NSMenuItem *QMAdd(NSMenu *m, NSString *t, NSString *sel, NSString *key, id target) {
	if ([t isEqual: @"-"]) { NSMenuItem *s = NSMenuItem.separatorItem; [m addItem: s]; return s; }
	NSEventModifierFlags f = NSEventModifierFlagCommand;
	if ([key hasPrefix: @"~"]) { f |= NSEventModifierFlagOption; key = [key substringFromIndex: 1]; }
	if (key.length == 1 && [key characterAtIndex: 0] >= 'A' && [key characterAtIndex: 0] <= 'Z') { f |= NSEventModifierFlagShift; key = key.lowercaseString; }
	if (!key.length) f = 0;
	NSMenuItem *i = [m addItemWithTitle: t action: sel.length ? NSSelectorFromString(sel) : NULL keyEquivalent: key ?: @""]; i.keyEquivalentModifierMask = f;
	if (target && sel.length && [target respondsToSelector: NSSelectorFromString(sel)]) i.target = target;
	return i;
}
/* menus: @[ @[ @"File", @"Close|performClose:|w", ... ], ... ]; the app menu and Window / Help (titled helpTitle) are added around them */
static void QMInstall(NSString *app, NSArray<NSArray<NSString *> *> *menus, NSString *helpTitle, id target) {
	NSMenu *bar = [NSMenu new]; NSMenuItem *ai = [bar addItemWithTitle: app action: NULL keyEquivalent: @""]; NSMenu *a = [[NSMenu alloc] initWithTitle: app]; ai.submenu = a;
	QMAdd(a, [@"About " stringByAppendingString: app], @"orderFrontStandardAboutPanel:", @"", nil); QMAdd(a, @"-", nil, nil, nil);
	NSMenuItem *sv = [a addItemWithTitle: @"Services" action: NULL keyEquivalent: @""]; NSMenu *sm = [[NSMenu alloc] initWithTitle: @"Services"]; sv.submenu = sm; NSApp.servicesMenu = sm; QMAdd(a, @"-", nil, nil, nil);
	QMAdd(a, [@"Hide " stringByAppendingString: app], @"hide:", @"h", nil); QMAdd(a, @"Hide Others", @"hideOtherApplications:", @"~h", nil); QMAdd(a, @"Show All", @"unhideAllApplications:", @"", nil);
	QMAdd(a, @"-", nil, nil, nil); QMAdd(a, [@"Quit " stringByAppendingString: app], @"terminate:", @"q", nil);
	for (NSArray<NSString *> *spec in menus) {
		NSMenuItem *mi = [bar addItemWithTitle: spec[0] action: NULL keyEquivalent: @""]; NSMenu *m = [[NSMenu alloc] initWithTitle: spec[0]]; m.autoenablesItems = YES; mi.submenu = m;
		for (NSUInteger k = 1; k < spec.count; k++) { NSArray *p = [spec[k] componentsSeparatedByString: @"|"]; QMAdd(m, p[0], p.count > 1 ? p[1] : @"", p.count > 2 ? p[2] : @"", target); }
	}
	NSMenuItem *wi = [bar addItemWithTitle: @"Window" action: NULL keyEquivalent: @""]; NSMenu *w = [[NSMenu alloc] initWithTitle: @"Window"]; wi.submenu = w; NSApp.windowsMenu = w;
	QMAdd(w, @"Minimize", @"performMiniaturize:", @"m", nil); QMAdd(w, @"Zoom", @"performZoom:", @"", nil); QMAdd(w, @"-", nil, nil, nil); QMAdd(w, @"Bring All to Front", @"arrangeInFront:", @"", nil);
	NSMenuItem *hi = [bar addItemWithTitle: @"Help" action: NULL keyEquivalent: @""]; NSMenu *h = [[NSMenu alloc] initWithTitle: @"Help"]; hi.submenu = h; NSApp.helpMenu = h;
	NSMenuItem *hh = QMAdd(h, helpTitle, @"showHelp:", @"?", nil); (void)hh; NSApp.mainMenu = bar;
}
