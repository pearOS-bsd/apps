/* The Settings window of Safari 26: toolbar panes General, Tabs, AutoFill, Passwords, Search, Security, Privacy, Websites, Profiles, Extensions, Advanced.
 * Positions and texts are those read with the accessibility API from Safari 26.6.2 on the Mac VM (2026-12-17); the controls read and write the same keys of the
 * preference domain com.apple.Safari (PPrefs).  Controls that need a service we do not have are shown as Safari shows them without it.  Written for pearOS, BSD-2-Clause. */
#import "Pafari.h"
#include <objc/runtime.h>

@interface PPane : NSViewController
@property (copy) NSString *paneTitle; @property CGFloat contentHeight;
@end
@implementation PPane
- (void)loadView { NSView *v = [[NSView alloc] initWithFrame: NSMakeRect(0, 0, 836, self.contentHeight)]; self.view = v; }
@end

@interface PFlipPane : NSView @end
@implementation PFlipPane - (BOOL)isFlipped { return YES; } @end

/* AX coordinates (screen, top left) of the window at x 340 / content top y 281 -> the pane's own flipped coordinates */
static NSRect R(CGFloat x, CGFloat y, CGFloat w, CGFloat h) { return NSMakeRect(x - 340, y - 281, w, h); }

@interface PSettingsController : NSObject
+ (instancetype)shared; - (void)show;
@end

static void Write(NSString *key, id value) { if (value) [PPrefs() setObject: value forKey: key]; else [PPrefs() removeObjectForKey: key]; [PPrefs() synchronize]; }

/* one of the two Tab layout choices (Separate / Compact): a small window drawing, ringed when chosen; the preference is ShowStandaloneTabBar */
@interface PLayoutButton : NSControl
@property BOOL separate;
@end
@interface PControlTarget : NSObject
+ (instancetype)shared;
- (void)popup: (NSPopUpButton *)p; - (void)check: (NSButton *)b; - (void)text: (NSTextField *)t; - (void)layout: (PLayoutButton *)b;
@end
@implementation PLayoutButton
- (BOOL)isFlipped { return YES; }
- (BOOL)on { BOOL sep = [PPrefs() objectForKey: @"ShowStandaloneTabBar"] ? [PPrefs() boolForKey: @"ShowStandaloneTabBar"] : YES; return sep == self.separate; }
- (void)drawRect: (NSRect)r {
	NSRect b = NSInsetRect(self.bounds, 2, 2); NSBezierPath *p = [NSBezierPath bezierPathWithRoundedRect: b xRadius: 6 yRadius: 6];
	[[NSColor colorWithSRGBRed: .35 green: .6 blue: .75 alpha: 1] setFill]; [p fill];
	NSRect win = NSMakeRect(b.origin.x + 8, b.origin.y + 8, b.size.width - 16, b.size.height - 8); [[NSColor whiteColor] setFill]; [[NSBezierPath bezierPathWithRoundedRect: win xRadius: 4 yRadius: 4] fill];
	[[NSColor colorWithWhite: .85 alpha: 1] setFill]; NSRectFill(NSMakeRect(win.origin.x + 2, win.origin.y + 2, win.size.width - 4, 6));
	if (self.separate) { [[NSColor colorWithWhite: .7 alpha: 1] setFill]; NSRectFill(NSMakeRect(win.origin.x + 2, win.origin.y + 10, win.size.width - 4, 5)); }
	if ([self on]) { [NSColor.controlAccentColor setStroke]; NSBezierPath *ring = [NSBezierPath bezierPathWithRoundedRect: NSInsetRect(self.bounds, 1.5, 1.5) xRadius: 7 yRadius: 7]; ring.lineWidth = 3; [ring stroke]; }
}
- (void)mouseDown: (NSEvent *)e { [self sendAction: self.action to: self.target]; }
@end
@implementation PControlTarget
+ (instancetype)shared { static PControlTarget *t; static dispatch_once_t o; dispatch_once(&o, ^{ t = [PControlTarget new]; }); return t; }
- (void)popup: (NSPopUpButton *)p { NSDictionary *s = objc_getAssociatedObject(p, "spec"); NSArray *items = s[@"items"]; NSInteger i = p.indexOfSelectedItem; if (i < 0 || i >= (NSInteger)items.count) return;
	void (^custom)(NSInteger) = s[@"apply"]; if (custom) { custom(i); return; } id v = items[i][1]; Write(s[@"key"], [v isEqual: NSNull.null] ? nil : v); }
- (void)check: (NSButton *)b { NSDictionary *s = objc_getAssociatedObject(b, "spec"); BOOL on = b.state == NSControlStateValueOn; if ([s[@"invert"] boolValue]) on = !on; Write(s[@"key"], @(on)); }
- (void)layout: (PLayoutButton *)b { Write(@"ShowStandaloneTabBar", @(b.separate)); for (NSView *v in b.superview.subviews) [v setNeedsDisplay: YES]; }
- (void)text: (NSTextField *)t { NSDictionary *s = objc_getAssociatedObject(t, "spec"); Write(s[@"key"], t.stringValue.length ? t.stringValue : nil); }
@end

#pragma mark Control makers
static NSTextField *Label(NSView *p, NSString *t, NSRect r, BOOL right) {
	NSTextField *l = [NSTextField labelWithString: t]; l.frame = r; l.font = [NSFont systemFontOfSize: 13]; if (right) l.alignment = NSTextAlignmentRight; [p addSubview: l]; return l;
}
static NSTextField *Small(NSView *p, NSString *t, NSRect r) {
	NSTextField *l = [NSTextField wrappingLabelWithString: t]; l.frame = r; l.font = [NSFont systemFontOfSize: 11]; l.textColor = NSColor.secondaryLabelColor; [p addSubview: l]; return l;
}
/* items: @[@[title, value], ...]; the value written to key (NSNull removes the key); def: the index shown when the key is absent */
static NSPopUpButton *Popup(NSView *p, NSRect r, NSString *key, NSArray *items, NSInteger def) {
	NSPopUpButton *b = [[NSPopUpButton alloc] initWithFrame: r pullsDown: NO]; for (NSArray *i in items) [b addItemWithTitle: i[0]];
	id cur = key ? [PPrefs() objectForKey: key] : nil; NSInteger sel = def; if (cur) for (NSUInteger i = 0; i < items.count; i++) if ([items[i][1] isEqual: cur]) sel = i;
	[b selectItemAtIndex: sel]; b.target = PControlTarget.shared; b.action = @selector(popup:); objc_setAssociatedObject(b, "spec", @{@"key": key ?: @"", @"items": items}, OBJC_ASSOCIATION_RETAIN); [p addSubview: b]; return b;
}
static NSButton *Check(NSView *p, NSRect r, NSString *title, NSString *key, BOOL def, BOOL invert) {
	NSButton *b = [NSButton checkboxWithTitle: title target: PControlTarget.shared action: @selector(check:)]; b.frame = r;
	BOOL on = [PPrefs() objectForKey: key] ? [PPrefs() boolForKey: key] : def; if (invert) on = !on; b.state = on ? NSControlStateValueOn : NSControlStateValueOff;
	objc_setAssociatedObject(b, "spec", @{@"key": key, @"invert": @(invert)}, OBJC_ASSOCIATION_RETAIN); [p addSubview: b]; return b;
}
static NSButton *Push(NSView *p, NSRect r, NSString *title, BOOL enabled) { NSButton *b = [NSButton buttonWithTitle: title target: nil action: NULL]; b.frame = r; b.bezelStyle = NSBezelStyleRounded; b.enabled = enabled; [p addSubview: b]; return b; }
static NSButton *Help(NSView *p, CGFloat y) { NSButton *b = [NSButton buttonWithTitle: @"" target: nil action: NULL]; b.bezelStyle = NSBezelStyleHelpButton; b.frame = R(1131, y, 26, 26); b.toolTip = @"Help"; [p addSubview: b]; return b; }

#pragma mark Panes
static PPane *Pane(NSString *title, CGFloat h, void (^build)(NSView *)) {
	PPane *vc = [PPane new]; vc.paneTitle = title; vc.contentHeight = h; vc.title = title; [vc loadView]; PFlipPane *f = [[PFlipPane alloc] initWithFrame: vc.view.bounds]; f.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable; [vc.view addSubview: f]; build(f); vc.preferredContentSize = NSMakeSize(836, h); return vc;
}

static NSArray *Ages(void) { return @[@[@"After one day", @1], @[@"After one week", @7], @[@"After two weeks", @14], @[@"After one month", @31], @[@"After one year", @365], @[@"Manually", @365000]]; }

static PPane *General(void) {
	return Pane(@"General", 421, ^(NSView *p) {
		Label(p, @"Pafari opens with:", R(580, 304, 111, 18), YES);
		NSPopUpButton *op = Popup(p, R(697, 300, 302, 26), nil, @[@[@"A new window", @0], @[@"A new private window", @1], @[@"All windows from last session", @2], @[@"All non-private windows from last session", @3]], 0);
		NSInteger cur = [PPrefs() boolForKey: PKeyAlwaysRestoreSession] ? ([PPrefs() boolForKey: PKeyExcludePrivateWhenRestoring] ? 3 : 2) : ([PPrefs() boolForKey: PKeyOpenPrivateWhenNotRestoring] ? 1 : 0); [op selectItemAtIndex: cur];
		objc_setAssociatedObject(op, "spec", @{@"items": @[@[@"", @0], @[@"", @1], @[@"", @2], @[@"", @3]], @"apply": ^(NSInteger i) {
			Write(PKeyAlwaysRestoreSession, @(i >= 2)); Write(PKeyOpenPrivateWhenNotRestoring, @(i == 1)); Write(PKeyExcludePrivateWhenRestoring, @(i == 3)); }}, OBJC_ASSOCIATION_RETAIN);
		Label(p, @"New windows open with:", R(539, 337, 152, 18), YES);
		Popup(p, R(697, 333, 302, 26), PKeyNewWindowBehavior, @[@[@"Start Page", @4], @[@"Homepage", @0], @[@"Empty Page", @1], @[@"Same Page", @2], @[@"Tabs for Favorites", @5]], 0);
		Label(p, @"New tabs open with:", R(565, 370, 126, 18), YES);
		Popup(p, R(697, 366, 302, 26), PKeyNewTabBehavior, @[@[@"Start Page", @4], @[@"Homepage", @0], @[@"Empty Page", @1], @[@"Same Page", @2]], 0);
		Label(p, @"Homepage:", R(619, 401, 72, 18), YES);
		NSTextField *hp = [NSTextField textFieldWithString: [PPrefs() stringForKey: PKeyHomePage] ?: @""]; hp.frame = R(697, 399, 302, 26); hp.placeholderString = @"https://www.apple.com/startpage/"; hp.target = PControlTarget.shared; hp.action = @selector(text:); objc_setAssociatedObject(hp, "spec", @{@"key": PKeyHomePage}, OBJC_ASSOCIATION_RETAIN); [p addSubview: hp];
		Push(p, R(697, 433, 146, 26), @"Set to Current Page", NO);
		Label(p, @"Remove history items:", R(555, 484, 136, 18), YES);
		Popup(p, R(697, 480, 302, 26), PKeyHistoryAgeInDaysLimit, Ages(), 4);
		Label(p, @"Start Page Favorites:", R(563, 517, 128, 18), YES);
		Popup(p, R(697, 513, 302, 26), nil, @[@[@"Favorites", @"BookmarksBar"]], 0);
		Label(p, @"File download location:", R(550, 564, 141, 18), YES);
		Popup(p, R(697, 560, 302, 26), nil, @[@[@"Downloads", [NSHomeDirectory() stringByAppendingPathComponent: @"Downloads"]], @[@"Other…", @"other"]], 0);
		Label(p, @"Remove download list items:", R(517, 597, 174, 18), YES);
		Popup(p, R(697, 593, 302, 26), PKeyDownloadsClearingPolicy, @[@[@"After one day", @3], @[@"When Pafari quits", @1], @[@"Upon successful download", @2], @[@"Manually", @0]], 0);
		Check(p, R(697, 631, 239, 18), @"Open “safe” files after downloading", PKeyAutoOpenSafeDownloads, YES, NO);
		Small(p, @"“Safe” files include movies, pictures, sounds, text documents, and archives.", R(715, 653, 241, 30));
		Help(p, 657);
	});
}
static PPane *Tabs(void) {
	return Pane(@"Tabs", 377, ^(NSView *p) {
		Label(p, @"Open pages in tabs instead of windows:", R(460, 310, 243, 18), YES);
		Popup(p, R(709, 306, 132, 26), @"TabCreationPolicy", @[@[@"Never", @0], @[@"Automatically", @1], @[@"Always", @2]], 1);   /* Never 0, Automatically 1 measured; Always: the experiment did not move the key, 2 is assumed */
		Label(p, @"Automatically close tabs:", R(460, 346, 243, 18), YES);
		Popup(p, R(709, 342, 149, 22), @"CloseTabsAutomatically", @[@[@"Manually", @0], @[@"After one day", @1], @[@"After one week", @2], @[@"After one month", @3]], 0);
		Label(p, @"Tab layout:", R(635, 414, 68, 18), YES);
		Label(p, @"Separate", R(719, 435, 57, 18), NO); Label(p, @"Compact", R(811, 435, 57, 18), NO);
		for (int i = 0; i < 2; i++) { PLayoutButton *lb = [[PLayoutButton alloc] initWithFrame: R(709 + 92 * i, 378, 78, 56)]; lb.separate = i == 0; lb.target = PControlTarget.shared; lb.action = @selector(layout:); lb.toolTip = i == 0 ? @"Show tabs in a separate tab bar under the toolbar." : @"Show tabs in the toolbar. The active tab is the Smart Search field."; [p addSubview: lb]; }
		Check(p, R(709, 457, 153, 18), @"Show color in tab bar", @"NeverUseBackgroundColorInToolbar", NO, YES);
		Check(p, R(709, 479, 230, 18), @"Always show website titles in tabs", @"EnableNarrowTabs", YES, YES);
		Label(p, @"Navigation:", R(632, 509, 71, 18), YES);
		Check(p, R(709, 509, 222, 18), @"⌘‐click opens a link in a new tab", @"CommandClickMakesTabs", YES, NO);
		Check(p, R(709, 531, 319, 18), @"When a new tab or window opens, make it active", @"OpenNewTabsInFront", NO, NO);
		Check(p, R(709, 553, 245, 18), @"Use ⌘‐1 through ⌘‐9 to switch tabs", @"Command1Through9SwitchesTabs", YES, NO);
		NSArray *legend = @[@[@"⌘‐click:", @"Opens a link in a new tab."], @[@"⌘‐Shift‐click:", @"Opens a link in a new tab, and makes it the active tab."], @[@"⌘‐Option‐click:", @"Opens a link in a new window."], @[@"⌘‐Option‐Shift‐click:", @"Opens a link in a new window, and makes it the active window."]];
		for (NSUInteger i = 0; i < 4; i++) { NSTextField *k = Small(p, legend[i][0], R(500, 575 + 16 * i, 203, 16)); k.alignment = NSTextAlignmentRight; Small(p, legend[i][1], R(709, 575 + 16 * i, 330, 16)); }
		Help(p, 613);
	});
}
static PPane *AutoFill(void) {
	return Pane(@"AutoFill", 149, ^(NSView *p) {
		Label(p, @"AutoFill web forms:", R(527, 299, 118, 18), YES);
		Check(p, R(651, 299, 241, 18), @"Using information from my contacts", @"AutoFillFromAddressBook", YES, NO); Push(p, R(919, 298, 70, 22), @"Edit…", NO).controlSize = NSControlSizeSmall;
		Check(p, R(651, 329, 191, 18), @"User names and passwords", @"AutoFillPasswords", YES, NO);
		Check(p, R(651, 359, 99, 18), @"Credit cards", @"AutoFillCreditCardData", YES, NO);
		Check(p, R(651, 389, 97, 18), @"Other forms", @"AutoFillMiscellaneousForms", YES, NO);
		Help(p, 385);
	});
}
static PPane *Passwords(void) {
	return Pane(@"Passwords", 152, ^(NSView *p) {
		NSTextField *h = Label(p, @"All Your Passwords in One Place", R(545, 315, 202, 16), NO); h.font = [NSFont systemFontOfSize: 13 weight: NSFontWeightSemibold];
		NSBox *card = [[NSBox alloc] initWithFrame: R(498, 301, 520, 115)]; card.boxType = NSBoxCustom; card.fillColor = [NSColor colorWithWhite: .5 alpha: .1]; card.borderWidth = 0; card.cornerRadius = 12; card.contentViewMargins = NSZeroSize; [p addSubview: card positioned: NSWindowBelow relativeTo: nil];
		Small(p, @"Passwords, passkeys, and verification codes are safely stored in the new Passwords app and are available to use in Pafari and other apps.", R(545, 333, 440, 28));
		NSBox *line = [[NSBox alloc] initWithFrame: R(545, 370, 463, 1)]; line.boxType = NSBoxSeparator; [p addSubview: line];
		Push(p, R(882, 382, 126, 24), @"Open Passwords", YES);
	});
}
static PPane *Search(void) {
	return Pane(@"Search", 302, ^(NSView *p) {
		Label(p, @"Search engine:", R(481, 304, 196, 18), YES);
		Popup(p, R(683, 300, 130, 26), @"SearchProviderIdentifier", @[@[@"Google", @"Google"], @[@"Yahoo", @"Yahoo"], @[@"Bing", @"Bing"], @[@"DuckDuckGo", @"DuckDuckGo"], @[@"Ecosia", @"Ecosia"]], 0);
		Check(p, R(683, 330, 352, 18), @"Also use in Private Browsing", @"PrivateSearchEngineUsesNormalSearchEngineToggle", YES, NO);
		Label(p, @"Smart Search field:", R(481, 414, 196, 18), YES);
		Check(p, R(683, 414, 352, 18), @"Include search engine suggestions", @"SuppressSearchSuggestions", YES, YES);
		Small(p, @"Private Browsing uses on-device information to provide search suggestions. No data is shared with the service provider.", R(701, 438, 334, 30));
		Check(p, R(683, 474, 352, 18), @"Include Pafari Suggestions", @"UniversalSearchEnabled", YES, NO);
		Check(p, R(683, 494, 202, 26), @"Enable Quick Website Search", @"WebsiteSpecificSearchEnabled", YES, NO); Push(p, R(891, 494, 144, 26), @"Manage Websites…", NO);
		Check(p, R(683, 522, 352, 18), @"Preload Top Hit in the background", @"PreloadTopHit", YES, NO);
		Check(p, R(683, 546, 352, 18), @"Show Start Page", @"ShowStartPageInSearch", YES, NO);
		Help(p, 538);
	});
}
static PPane *Security(void) {
	return Pane(@"Security", 146, ^(NSView *p) {
		Label(p, @"Fraudulent sites:", R(558, 300, 103, 18), YES); Check(p, R(667, 300, 351, 18), @"Warn when visiting a fraudulent website", @"WarnAboutFraudulentWebsites", YES, NO);
		Small(p, @"Pafari uses Google Safe Browsing to identify fraudulent websites.", R(687, 324, 349, 16));
		Label(p, @"Web content:", R(578, 352, 83, 18), YES); Check(p, R(667, 352, 132, 18), @"Enable JavaScript", @"WebKitJavaScriptEnabled", YES, NO);
		Label(p, @"Non-secure site connections:", R(480, 390, 181, 18), YES); Check(p, R(667, 390, 314, 18), @"Warn before connecting to a website over HTTP", @"WarnAboutInsecureHTTP", NO, NO);
		Help(p, 382);
	});
}
static PPane *Privacy(void) {
	return Pane(@"Privacy", 266, ^(NSView *p) {
		Label(p, @"Website tracking:", R(516, 300, 108, 18), YES); Check(p, R(630, 300, 370, 18), @"Prevent cross-site tracking", @"BlockStoragePolicy", YES, NO);
		Label(p, @"Hide IP address:", R(516, 336, 108, 18), YES); Check(p, R(630, 336, 204, 18), @"Hide IP address from trackers", @"HideIPAddressFromTrackers", YES, NO);
		Small(p, @"Your IP address can be used to determine personal information, like your location. To protect this information, Pafari can hide your IP address from known trackers.", R(648, 360, 352, 44));
		NSButton *lm = [NSButton buttonWithTitle: @"Learn more…" target: nil action: NULL]; lm.bordered = NO; lm.contentTintColor = NSColor.linkColor; lm.font = [NSFont systemFontOfSize: 11]; lm.frame = R(819, 387, 70, 16); [p addSubview: lm];
		Label(p, @"Website data:", R(516, 426, 108, 18), YES); Push(p, R(630, 422, 169, 26), @"Manage Website Data…", NO);
		Label(p, @"Private Browsing:", R(516, 466, 108, 18), YES); Check(p, R(630, 466, 370, 18), @"Require password to view locked tabs", @"PrivateBrowsingRequiresAuthentication", NO, NO);
		Push(p, R(359, 502, 140, 26), @"Advanced Settings", NO); Push(p, R(950, 502, 171, 26), @"About Pafari & Privacy…", NO); Help(p, 502);
	});
}
/* a source list of the Websites and Extensions panes (rows of 39 pt, as measured) */
@interface PSourceTable : NSObject <NSTableViewDataSource, NSTableViewDelegate>
@property (strong) NSArray<NSArray *> *rows;     /* @[title, symbol] or @[title] for a section header */
@end
@implementation PSourceTable
- (NSInteger)numberOfRowsInTableView: (NSTableView *)t { return (NSInteger)self.rows.count; }
- (BOOL)tableView: (NSTableView *)t isGroupRow: (NSInteger)r { return self.rows[r].count == 1; }
- (CGFloat)tableView: (NSTableView *)t heightOfRow: (NSInteger)r { return self.rows[r].count == 1 ? 22 : 39; }
- (NSView *)tableView: (NSTableView *)t viewForTableColumn: (NSTableColumn *)c row: (NSInteger)r {
	NSArray *row = self.rows[r]; NSTableCellView *v = [NSTableCellView new]; NSTextField *f = [NSTextField labelWithString: row[0]]; f.translatesAutoresizingMaskIntoConstraints = NO; [v addSubview: f]; v.textField = f;
	if (row.count == 1) { f.font = [NSFont systemFontOfSize: 11 weight: NSFontWeightSemibold]; f.textColor = NSColor.secondaryLabelColor; [NSLayoutConstraint activateConstraints: @[[f.leadingAnchor constraintEqualToAnchor: v.leadingAnchor constant: 13], [f.centerYAnchor constraintEqualToAnchor: v.centerYAnchor]]]; return v; }
	NSImageView *iv = [NSImageView imageViewWithImage: PSym(row[1], nil)]; iv.translatesAutoresizingMaskIntoConstraints = NO; [v addSubview: iv]; iv.contentTintColor = NSColor.whiteColor; iv.wantsLayer = YES; iv.layer.backgroundColor = [NSColor colorWithSRGBRed: .35 green: .55 blue: .9 alpha: 1].CGColor; iv.layer.cornerRadius = 7;
	[NSLayoutConstraint activateConstraints: @[[iv.leadingAnchor constraintEqualToAnchor: v.leadingAnchor constant: 6], [iv.centerYAnchor constraintEqualToAnchor: v.centerYAnchor], [iv.widthAnchor constraintEqualToConstant: 28], [iv.heightAnchor constraintEqualToConstant: 28], [f.leadingAnchor constraintEqualToAnchor: iv.trailingAnchor constant: 10], [f.centerYAnchor constraintEqualToAnchor: v.centerYAnchor]]];
	return v;
}
- (BOOL)tableView: (NSTableView *)t shouldSelectRow: (NSInteger)r { return self.rows[r].count > 1; }
@end
static NSScrollView *SourceList(NSView *p, NSRect r, NSArray *rows) {
	NSScrollView *sv = [[NSScrollView alloc] initWithFrame: r]; sv.hasVerticalScroller = YES; sv.borderType = NSBezelBorder; NSTableView *t = [[NSTableView alloc] initWithFrame: sv.bounds]; t.headerView = nil; t.style = NSTableViewStyleSourceList;
	NSTableColumn *c = [[NSTableColumn alloc] initWithIdentifier: @"c"]; c.resizingMask = NSTableColumnAutoresizingMask; [t addTableColumn: c];
	PSourceTable *ds = [PSourceTable new]; ds.rows = rows; t.dataSource = ds; t.delegate = ds; objc_setAssociatedObject(t, "ds", ds, OBJC_ASSOCIATION_RETAIN); sv.documentView = t; [p addSubview: sv];
	for (NSUInteger i = 0; i < rows.count; i++) if (((NSArray *)rows[i]).count > 1) { [t selectRowIndexes: [NSIndexSet indexSetWithIndex: i] byExtendingSelection: NO]; break; }
	return sv;
}
static PPane *Websites(void) {
	return Pane(@"Websites", 512, ^(NSView *p) {
		SourceList(p, R(359, 300, 219, 453), @[@[@"General"], @[@"Reader", @"doc.text"], @[@"Content Blockers", @"checkmark.shield"], @[@"Auto-Play", @"play.fill"], @[@"Page Zoom", @"plus.magnifyingglass"], @[@"Camera", @"video.fill"], @[@"Microphone", @"mic.fill"], @[@"Screen Sharing", @"rectangle.on.rectangle"], @[@"Location", @"location.fill"], @[@"Downloads", @"arrow.down.circle.fill"], @[@"Notifications", @"bell.fill"], @[@"Pop-up Windows", @"rectangle.on.rectangle.angled"], @[@"Lockdown Mode", @"hand.raised.fill"]]);
		Label(p, @"Automatically use Reader on the websites below:", R(623, 316, 514, 18), NO);
		NSScrollView *box = [[NSScrollView alloc] initWithFrame: R(622, 341, 516, 345)]; box.borderType = NSBezelBorder; [p addSubview: box];
		NSTextField *none = [NSTextField labelWithString: @"No Configured Websites"]; none.font = [NSFont systemFontOfSize: 13]; none.textColor = NSColor.tertiaryLabelColor; none.frame = R(622, 505, 516, 18); none.alignment = NSTextAlignmentCenter; [p addSubview: none];
		Push(p, R(623, 696, 75, 26), @"Remove", NO);
		Label(p, @"When visiting other websites:", R(881, 700, 181, 18), YES); Popup(p, R(1068, 696, 70, 26), nil, @[@[@"Off", @0], @[@"On", @1]], 0);
		Help(p, 748);
	});
}
static PPane *Profiles(void) {
	return Pane(@"Profiles", 241, ^(NSView *p) {
		Small(p, @"Profiles allow you to keep your personal browsing separate from your work or school browsing.\n\nYour history, cookies, and website data will be separated based on which profile you are using. You can also manage your extensions independently per profile.\n\nWhen you start using Profiles, a Personal profile will be automatically created for you based on your current settings. You can name your second profile, give it an icon, and also set custom Favorites.", R(507, 357, 502, 114)).font = [NSFont systemFontOfSize: 13];
		NSButton *lm = [NSButton buttonWithTitle: @"Learn more…" target: nil action: NULL]; lm.bordered = NO; lm.contentTintColor = NSColor.linkColor; lm.frame = R(560, 453, 80, 18); [p addSubview: lm];
		Push(p, R(686, 481, 144, 26), @"Start Using Profiles", NO);
	});
}
static PPane *Extensions(void) {
	return Pane(@"Extensions", 512, ^(NSView *p) {
		NSScrollView *sv = SourceList(p, R(360, 301, 205, 443), @[@[@"Add Extensions", @"puzzlepiece.extension"]]); (void)sv;
		NSBox *box = [[NSBox alloc] initWithFrame: R(575, 301, 581, 443)]; box.boxType = NSBoxCustom; box.fillColor = NSColor.textBackgroundColor; box.borderColor = NSColor.separatorColor; box.borderWidth = 1; box.contentViewMargins = NSZeroSize; [p addSubview: box];
		NSTextField *t = [NSTextField wrappingLabelWithString: @"Supercharge your Pafari browsing with extensions that can find discounts, block ads, and more."]; t.font = [NSFont systemFontOfSize: 15]; t.textColor = NSColor.secondaryLabelColor; t.frame = R(725, 548, 280, 60); [p addSubview: t];
		Push(p, R(783, 648, 166, 29), @"Browse Extensions", NO).bezelColor = NSColor.controlAccentColor;
		Help(p, 753);
	});
}
static PPane *Advanced(void) {
	return Pane(@"Advanced", 450, ^(NSView *p) {
		Label(p, @"Smart Search field:", R(440, 300, 118, 18), YES); Check(p, R(564, 300, 182, 18), @"Show full website address", PKeyShowFullURL, NO, NO);
		Label(p, @"Accessibility:", R(440, 342, 118, 18), YES); Check(p, R(564, 338, 225, 26), @"Never use font sizes smaller than", @"WebKitMinimumFontSizeEnabled", NO, NO);
		NSComboBox *cb = [[NSComboBox alloc] initWithFrame: R(795, 338, 54, 26)]; [cb addItemsWithObjectValues: @[@"9", @"10", @"11", @"12", @"14", @"18", @"24"]]; cb.stringValue = [NSString stringWithFormat: @"%ld", (long)([PPrefs() objectForKey: @"WebKitMinimumFontSize"] ? [PPrefs() integerForKey: @"WebKitMinimumFontSize"] : 9)]; [p addSubview: cb];
		Check(p, R(564, 368, 306, 18), @"Press Tab to highlight each item on a webpage", @"WebKitTabToLinksPreferenceKey", NO, NO); Small(p, @"Option-Tab highlights each item.", R(582, 390, 306, 16));
		Label(p, @"Privacy:", R(440, 430, 118, 18), YES); Check(p, R(564, 426, 341, 26), @"Use advanced tracking and fingerprinting protection", @"EnableEnhancedPrivacyInRegularBrowsing", YES, NO);
		Popup(p, R(911, 426, 166, 26), nil, @[@[@"in Private Browsing", @0], @[@"in all browsing", @1]], 0);
		Check(p, R(564, 456, 380, 18), @"Allow privacy-preserving measurement of ad effectiveness", @"WebKitPrivateClickMeasurementEnabled", YES, NO);
		Check(p, R(564, 478, 125, 18), @"Block all cookies", @"BlockAllCookies", NO, NO);
		Label(p, @"Reading List:", R(440, 516, 118, 18), YES); Check(p, R(564, 516, 300, 18), @"Save articles for offline reading automatically", @"ReadingListSaveArticlesOfflineAutomatically", NO, NO);
		Label(p, @"Style sheet:", R(440, 558, 118, 18), YES); Popup(p, R(564, 554, 282, 26), nil, @[@[@"None Selected", @""], @[@"Other…", @"other"]], 0);
		Label(p, @"Default encoding:", R(440, 604, 118, 18), YES); Popup(p, R(564, 600, 282, 26), @"WebKitDefaultTextEncodingName", @[@[@"Western (ISO Latin 1)", @"iso-8859-1"], @[@"Unicode (UTF-8)", @"utf-8"]], 0);
		Label(p, @"Proxies:", R(440, 650, 118, 18), YES); Push(p, R(564, 646, 137, 26), @"Change Settings…", NO);
		Check(p, R(564, 691, 493, 18), @"Show features for web developers", @"IncludeDevelopMenu", NO, NO);
		Help(p, 686);
	});
}

#pragma mark Window
@interface PSettingsController () <NSTabViewDelegate>
@end
@implementation PSettingsController {
	NSWindow *_win; NSTabViewController *_tabs;
}
+ (instancetype)shared { static PSettingsController *c; static dispatch_once_t o; dispatch_once(&o, ^{ c = [PSettingsController new]; }); return c; }
- (void)show {
	if (!_win) {
		_tabs = [NSTabViewController new]; _tabs.tabStyle = NSTabViewControllerTabStyleToolbar;
		NSArray *spec = @[@[General(), @"gearshape"], @[Tabs(), @"square.on.square"], @[AutoFill(), @"rectangle.and.pencil.and.ellipsis"], @[Passwords(), @"key"], @[Search(), @"magnifyingglass"], @[Security(), @"lock"], @[Privacy(), @"hand.raised"], @[Websites(), @"globe"], @[Profiles(), @"person"], @[Extensions(), @"puzzlepiece.extension"], @[Advanced(), @"gearshape.2"]];
		for (NSArray *s in spec) { PPane *vc = s[0]; NSTabViewItem *it = [NSTabViewItem tabViewItemWithViewController: vc]; it.label = vc.paneTitle; it.image = PSym(s[1], vc.paneTitle); [_tabs addTabViewItem: it]; }
		_win = [NSWindow windowWithContentViewController: _tabs]; _win.styleMask = NSWindowStyleMaskTitled | NSWindowStyleMaskClosable; _win.toolbarStyle = NSWindowToolbarStylePreference; _win.title = @"General"; _win.releasedWhenClosed = NO; [_win center]; _win.frameAutosaveName = @"Preferences";
	}
	[_win makeKeyAndOrderFront: nil];
}
@end

@implementation PSettings
+ (void)show { [PSettingsController.shared show]; }
@end
