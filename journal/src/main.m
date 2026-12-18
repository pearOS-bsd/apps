/* Journal (com.apple.journal) as a program on the Mac's AppKit.
 * Measured on the Mac VM (macOS 26.7.2, vGPU, first run, 2026-12-17/18): the window (918 x 699 at 181,30) shows the timeline behind a
 * modal "Welcome to Journal" sheet (482 x 600: icon, title, three lines, Continue); one Continue (no sign-in, no other page) leaves the
 * timeline: toolbar with the sidebar button, a "+" button and a Search field; sidebar with an Insights card ("0 Entries This Year"), a
 * Places card and the "Journals" list with one journal "Journal" (count 0); the content is the title "Journal" and the empty state
 * "No Entries / To add an entry, click the plus button.".  The original keeps LastShownOnboardingVersionDefaultsKey = (26,7,2) in its
 * preferences after the sheet; the sheet is shown again until that key is written.
 * Not written: entries, the editor behind "+", search, Insights and Places contents (the original's store and its sync service are
 * not reachable), so "+" and Search are disabled and the Places card shows no map.  Written for pearOS, BSD-2-Clause. */
#import <Cocoa/Cocoa.h>
#import "../../common/MenuSpec.h"
#import "../../common/SafeSymbol.h"
#import "MenuSpecData.h"

static NSColor *Purple(void) { return [NSColor colorWithRed: 0.39 green: 0.33 blue: 0.96 alpha: 1]; }
static NSArray<NSNumber *> *Shown(void) { return @[@26, @7, @2]; }

/* our own butterfly glyph (two wings); not Apple's artwork */
@interface JNButterfly : NSView @property (strong) NSColor *left, *right; @end
@implementation JNButterfly
- (void)drawRect: (NSRect)r {
	CGFloat W = NSWidth(self.bounds), H = NSHeight(self.bounds), cx = W / 2;
	for (int side = 0; side < 2; side++) {
		CGFloat s = side ? 1 : -1; NSColor *c = side ? (_right ?: Purple()) : (_left ?: Purple());
		NSBezierPath *up = [NSBezierPath bezierPath]; [up moveToPoint: NSMakePoint(cx + s * 0.04 * W, H * 0.5)];
		[up curveToPoint: NSMakePoint(cx + s * 0.44 * W, H * 0.95) controlPoint1: NSMakePoint(cx + s * 0.1 * W, H * 0.95) controlPoint2: NSMakePoint(cx + s * 0.3 * W, H * 1.02)];
		[up curveToPoint: NSMakePoint(cx + s * 0.04 * W, H * 0.5) controlPoint1: NSMakePoint(cx + s * 0.5 * W, H * 0.55) controlPoint2: NSMakePoint(cx + s * 0.2 * W, H * 0.5)];
		NSBezierPath *lo = [NSBezierPath bezierPath]; [lo moveToPoint: NSMakePoint(cx + s * 0.04 * W, H * 0.46)];
		[lo curveToPoint: NSMakePoint(cx + s * 0.36 * W, H * 0.05) controlPoint1: NSMakePoint(cx + s * 0.4 * W, H * 0.42) controlPoint2: NSMakePoint(cx + s * 0.42 * W, H * 0.1)];
		[lo curveToPoint: NSMakePoint(cx + s * 0.04 * W, H * 0.46) controlPoint1: NSMakePoint(cx + s * 0.12 * W, H * 0.0) controlPoint2: NSMakePoint(cx + s * 0.04 * W, H * 0.2)];
		[c setFill]; [up fill]; [[c colorWithAlphaComponent: 0.8] setFill]; [lo fill];
	}
}
@end

@interface JNFlip : NSView @end
@implementation JNFlip - (BOOL)isFlipped { return YES; } @end

/* a rounded card of the sidebar */
@interface JNCard : NSView @property (strong) NSColor *top, *bottom; @end
@implementation JNCard
- (BOOL)isFlipped { return YES; }
- (void)drawRect: (NSRect)r {
	NSBezierPath *p = [NSBezierPath bezierPathWithRoundedRect: self.bounds xRadius: 14 yRadius: 14];
	NSGradient *g = [[NSGradient alloc] initWithStartingColor: _top endingColor: _bottom]; [g drawInBezierPath: p angle: 90];
}
@end

static NSTextField *Label(NSString *s, CGFloat size, NSFontWeight w, NSColor *c) {
	NSTextField *t = [NSTextField labelWithString: s]; t.font = [NSFont systemFontOfSize: size weight: w]; t.textColor = c; t.translatesAutoresizingMaskIntoConstraints = NO; return t;
}

@interface JNSide : NSViewController @end
@implementation JNSide
- (void)loadView {
	NSView *v = [JNFlip new]; v.frame = NSMakeRect(0, 0, 200, 600); self.view = v;
	JNCard *ins = [JNCard new]; ins.top = [NSColor colorWithRed: 0.55 green: 0.55 blue: 0.93 alpha: 1]; ins.bottom = [NSColor colorWithRed: 0.66 green: 0.48 blue: 0.88 alpha: 1];
	JNCard *pl = [JNCard new]; pl.top = [NSColor colorWithRed: 0.62 green: 0.74 blue: 0.52 alpha: 1]; pl.bottom = [NSColor colorWithRed: 0.50 green: 0.70 blue: 0.62 alpha: 1];
	NSTextField *a = Label(@"Insights", 13, NSFontWeightSemibold, NSColor.whiteColor), *n = Label(@"0", 34, NSFontWeightBold, NSColor.whiteColor);
	NSTextField *b = Label(@"Entries", 11, NSFontWeightSemibold, NSColor.whiteColor), *c = Label(@"This Year", 11, NSFontWeightRegular, [NSColor colorWithWhite: 1 alpha: 0.7]);
	NSTextField *pt = Label(@"Places", 13, NSFontWeightSemibold, NSColor.whiteColor);
	NSTextField *jt = Label(@"Journals", 13, NSFontWeightSemibold, NSColor.secondaryLabelColor);
	NSView *row = [JNFlip new]; row.wantsLayer = YES; row.layer.backgroundColor = Purple().CGColor; row.layer.cornerRadius = 10;
	JNButterfly *bf = [JNButterfly new]; bf.left = [NSColor colorWithWhite: 1 alpha: 0.95]; bf.right = [NSColor colorWithWhite: 1 alpha: 0.8];
	NSTextField *rn = Label(@"Journal", 13, NSFontWeightMedium, NSColor.whiteColor), *rc = Label(@"0", 13, NSFontWeightRegular, [NSColor colorWithWhite: 1 alpha: 0.85]);
	NSButton *add = [NSButton buttonWithImage: [NSImage pearSymbol: @"plus" accessibilityDescription: @"New Journal"] target: nil action: nil]; add.bordered = NO; add.enabled = NO; add.translatesAutoresizingMaskIntoConstraints = NO;
	for (NSView *x in @[ins, pl, jt, add, row]) { x.translatesAutoresizingMaskIntoConstraints = NO; [v addSubview: x]; }
	for (NSView *x in @[a, n, b, c]) [ins addSubview: x]; [ins addSubview: a]; [pl addSubview: pt];
	for (NSView *x in @[bf, rn, rc]) { x.translatesAutoresizingMaskIntoConstraints = NO; [row addSubview: x]; }
	NSMutableArray *k = [NSMutableArray array];
	void (^C)(NSView *, NSLayoutAttribute, NSView *, NSLayoutAttribute, CGFloat) = ^(NSView *x, NSLayoutAttribute xa, NSView *y, NSLayoutAttribute ya, CGFloat d) {
		[k addObject: [NSLayoutConstraint constraintWithItem: x attribute: xa relatedBy: NSLayoutRelationEqual toItem: y attribute: ya multiplier: 1 constant: d]]; };
	for (NSView *x in @[ins, pl, row]) { C(x, NSLayoutAttributeLeading, v, NSLayoutAttributeLeading, 10); C(x, NSLayoutAttributeTrailing, v, NSLayoutAttributeTrailing, -10); }
	C(ins, NSLayoutAttributeTop, v, NSLayoutAttributeTop, 52); [k addObject: [ins.heightAnchor constraintEqualToConstant: 88]];
	C(pl, NSLayoutAttributeTop, ins, NSLayoutAttributeBottom, 16); [k addObject: [pl.heightAnchor constraintEqualToConstant: 88]];
	C(jt, NSLayoutAttributeTop, pl, NSLayoutAttributeBottom, 16); C(jt, NSLayoutAttributeLeading, v, NSLayoutAttributeLeading, 16);
	C(add, NSLayoutAttributeCenterY, jt, NSLayoutAttributeCenterY, 0); C(add, NSLayoutAttributeTrailing, v, NSLayoutAttributeTrailing, -14);
	C(row, NSLayoutAttributeTop, jt, NSLayoutAttributeBottom, 8); [k addObject: [row.heightAnchor constraintEqualToConstant: 32]];
	for (NSView *x in @[a, n, b, c]) { x.translatesAutoresizingMaskIntoConstraints = NO; C(x, NSLayoutAttributeLeading, ins, NSLayoutAttributeLeading, 10); }
	C(a, NSLayoutAttributeTop, ins, NSLayoutAttributeTop, 6); C(n, NSLayoutAttributeTop, ins, NSLayoutAttributeTop, 16); C(b, NSLayoutAttributeTop, ins, NSLayoutAttributeTop, 52); C(c, NSLayoutAttributeTop, ins, NSLayoutAttributeTop, 66);
	pt.translatesAutoresizingMaskIntoConstraints = NO; C(pt, NSLayoutAttributeLeading, pl, NSLayoutAttributeLeading, 10); C(pt, NSLayoutAttributeTop, pl, NSLayoutAttributeTop, 6);
	C(bf, NSLayoutAttributeLeading, row, NSLayoutAttributeLeading, 8); C(bf, NSLayoutAttributeCenterY, row, NSLayoutAttributeCenterY, 0); [k addObject: [bf.widthAnchor constraintEqualToConstant: 20]]; [k addObject: [bf.heightAnchor constraintEqualToConstant: 18]];
	C(rn, NSLayoutAttributeLeading, bf, NSLayoutAttributeTrailing, 8); C(rn, NSLayoutAttributeCenterY, row, NSLayoutAttributeCenterY, 0);
	C(rc, NSLayoutAttributeTrailing, row, NSLayoutAttributeTrailing, -10); C(rc, NSLayoutAttributeCenterY, row, NSLayoutAttributeCenterY, 0);
	[NSLayoutConstraint activateConstraints: k];
}
@end

@interface JNMain : NSViewController @end
@implementation JNMain
- (void)loadView {
	NSView *v = [JNFlip new]; v.frame = NSMakeRect(0, 0, 700, 600); self.view = v;
	NSTextField *t = Label(@"Journal", 28, NSFontWeightBold, NSColor.labelColor); [v addSubview: t];
	JNButterfly *bf = [JNButterfly new]; bf.left = [NSColor colorWithRed: 0.45 green: 0.5 blue: 0.95 alpha: 1]; bf.right = [NSColor colorWithRed: 0.98 green: 0.45 blue: 0.45 alpha: 1]; bf.translatesAutoresizingMaskIntoConstraints = NO; [v addSubview: bf];
	NSTextField *h = Label(@"No Entries", 24, NSFontWeightBold, NSColor.secondaryLabelColor), *s = Label(@"To add an entry, click the plus button.", 13, NSFontWeightRegular, NSColor.secondaryLabelColor);
	[v addSubview: h]; [v addSubview: s];
	[NSLayoutConstraint activateConstraints: @[
		[t.leadingAnchor constraintEqualToAnchor: v.leadingAnchor constant: 24], [t.topAnchor constraintEqualToAnchor: v.topAnchor constant: 52],
		[bf.centerXAnchor constraintEqualToAnchor: v.centerXAnchor], [bf.centerYAnchor constraintEqualToAnchor: v.centerYAnchor constant: -50], [bf.widthAnchor constraintEqualToConstant: 54], [bf.heightAnchor constraintEqualToConstant: 54],
		[h.centerXAnchor constraintEqualToAnchor: v.centerXAnchor], [h.topAnchor constraintEqualToAnchor: bf.bottomAnchor constant: 14],
		[s.centerXAnchor constraintEqualToAnchor: v.centerXAnchor], [s.topAnchor constraintEqualToAnchor: h.bottomAnchor constant: 12]]];
}
@end

@interface JNWelcome : NSViewController @property (copy) void (^done)(void); @end
@implementation JNWelcome
- (void)loadView {
	NSView *v = [JNFlip new]; v.frame = NSMakeRect(0, 0, 482, 600); self.view = v;
	NSView *icon = [JNFlip new]; icon.wantsLayer = YES; icon.layer.cornerRadius = 16; icon.layer.backgroundColor = [NSColor colorWithRed: 0.12 green: 0.12 blue: 0.22 alpha: 1].CGColor; icon.frame = NSMakeRect(206, 80, 70, 70); [v addSubview: icon];
	JNButterfly *bf = [JNButterfly new]; bf.left = [NSColor colorWithRed: 0.55 green: 0.45 blue: 0.98 alpha: 1]; bf.right = [NSColor colorWithRed: 0.98 green: 0.42 blue: 0.5 alpha: 1]; bf.frame = NSMakeRect(14, 14, 42, 42); [icon addSubview: bf];
	NSTextField *w1 = Label(@"Welcome to", 22, NSFontWeightBold, Purple()), *w2 = Label(@"Journal", 22, NSFontWeightBold, NSColor.blackColor);
	w1.translatesAutoresizingMaskIntoConstraints = YES; w2.translatesAutoresizingMaskIntoConstraints = YES; w1.frame = NSMakeRect(60, 198, 300, 28); w2.frame = NSMakeRect(60, 224, 300, 28); [v addSubview: w1]; [v addSubview: w2];
	NSArray *rows = @[@[@"person.badge.plus", @"Write about your day and add photos, videos, places, and more."], @[@"calendar.badge.clock", @"Schedule time for writing, view journaling streaks, and make it a habit."], @[@"lock.fill", @"Securely sync entries using iCloud, and lock your journal to keep it private."]];
	CGFloat y = 280; for (NSArray *r in rows) {
		NSImageView *iv = [NSImageView imageViewWithImage: [NSImage pearSymbol: r[0] accessibilityDescription: nil]]; iv.contentTintColor = Purple(); iv.symbolConfiguration = [NSImageSymbolConfiguration configurationWithPointSize: 28 weight: NSFontWeightRegular]; iv.frame = NSMakeRect(60, y, 40, 40); [v addSubview: iv];
		NSTextField *t = [NSTextField wrappingLabelWithString: r[1]]; t.font = [NSFont systemFontOfSize: 13]; t.frame = NSMakeRect(116, y - 2, 300, 44); [v addSubview: t]; y += 74; }
	NSButton *b = [NSButton buttonWithTitle: @"Continue" target: self action: @selector(cont:)]; b.bezelStyle = NSBezelStyleRounded; b.controlSize = NSControlSizeLarge; b.bezelColor = Purple(); b.keyEquivalent = @"\r"; b.frame = NSMakeRect(195, 530, 102, 32); [v addSubview: b];
}
- (void)cont: (id)s { [NSUserDefaults.standardUserDefaults setObject: Shown() forKey: @"LastShownOnboardingVersionDefaultsKey"]; [self.presentingViewController dismissViewController: self]; if (_done) _done(); }
@end

@interface JNApp : NSObject <NSApplicationDelegate, NSToolbarDelegate>
@end
@implementation JNApp { NSWindow *_win; NSSplitViewController *_split; }
- (void)applicationDidFinishLaunching: (NSNotification *)n {
	@try {
		NSMenu *bar = MSBuild(kMenuSpec, @"Journal", @{@"Hide Sidebar": @"toggleSidebar:", @"Show Sidebar": @"toggleSidebar:"}, nil, @{});
		NSApp.mainMenu = bar;
		for (NSMenuItem *mi in bar.itemArray) {
			if (mi == bar.itemArray.firstObject) for (NSMenuItem *x in mi.submenu.itemArray) if ([x.title isEqual: @"Services"]) { NSMenu *sv = [[NSMenu alloc] initWithTitle: @"Services"]; x.submenu = sv; NSApp.servicesMenu = sv; }
			if ([mi.title isEqual: @"Window"]) NSApp.windowsMenu = mi.submenu; if ([mi.title isEqual: @"Help"]) NSApp.helpMenu = mi.submenu;
		}
	} @catch (NSException *e) { NSLog(@"Journal: menu bar not built: %@", e); }
	_split = [NSSplitViewController new];
	NSSplitViewItem *side = [NSSplitViewItem sidebarWithViewController: [JNSide new]]; side.minimumThickness = 180; side.maximumThickness = 260; side.canCollapse = YES;
	NSSplitViewItem *main = [NSSplitViewItem contentListWithViewController: [JNMain new]];
	[_split addSplitViewItem: side]; [_split addSplitViewItem: main];
	_win = [NSWindow windowWithContentViewController: _split];
	_win.styleMask = NSWindowStyleMaskTitled | NSWindowStyleMaskClosable | NSWindowStyleMaskMiniaturizable | NSWindowStyleMaskResizable | NSWindowStyleMaskFullSizeContentView;
	_win.titleVisibility = NSWindowTitleHidden; _win.title = @"Journal";
	NSToolbar *tb = [[NSToolbar alloc] initWithIdentifier: @"JournalToolbar"]; tb.delegate = self; tb.displayMode = NSToolbarDisplayModeIconOnly; _win.toolbar = tb;
	[_win setContentSize: NSMakeSize(918, 699)];
	NSRect sf = NSScreen.mainScreen.frame; [_win setFrameTopLeftPoint: NSMakePoint(181, NSMaxY(sf) - 30)];
	[_win makeKeyAndOrderFront: nil]; [NSApp activateIgnoringOtherApps: YES];
	NSArray *seen = [NSUserDefaults.standardUserDefaults arrayForKey: @"LastShownOnboardingVersionDefaultsKey"];
	if (![seen isEqual: Shown()]) { JNWelcome *w = [JNWelcome new]; [_split presentViewControllerAsSheet: w]; }
}
- (NSArray<NSToolbarItemIdentifier> *)toolbarDefaultItemIdentifiers: (NSToolbar *)t { return @[NSToolbarToggleSidebarItemIdentifier, NSToolbarSidebarTrackingSeparatorItemIdentifier, NSToolbarFlexibleSpaceItemIdentifier, @"JNAdd", @"JNSearch"]; }
- (NSArray<NSToolbarItemIdentifier> *)toolbarAllowedItemIdentifiers: (NSToolbar *)t { return [self toolbarDefaultItemIdentifiers: t]; }
- (NSToolbarItem *)toolbar: (NSToolbar *)t itemForItemIdentifier: (NSToolbarItemIdentifier)i willBeInsertedIntoToolbar: (BOOL)f {
	if ([i isEqual: @"JNAdd"]) { NSToolbarItem *it = [[NSToolbarItem alloc] initWithItemIdentifier: i]; it.image = [NSImage pearSymbol: @"plus" accessibilityDescription: @"New Entry"]; it.label = @"New Entry"; it.bordered = YES; it.enabled = NO; return it; }
	if ([i isEqual: @"JNSearch"]) { NSSearchToolbarItem *it = [[NSSearchToolbarItem alloc] initWithItemIdentifier: i]; it.searchField.placeholderString = @"Search"; it.searchField.enabled = NO; it.resignsFirstResponderWithCancel = YES; return it; }
	return nil;
}
- (BOOL)applicationShouldTerminateAfterLastWindowClosed: (NSApplication *)a { return YES; }
- (BOOL)validateMenuItem: (NSMenuItem *)i { return i.action != NULL; }
@end

int main(void) {
	@autoreleasepool { NSApplication *app = [NSApplication sharedApplication]; JNApp *d = [JNApp new]; app.delegate = d; app.activationPolicy = NSApplicationActivationPolicyRegular; [app run]; }
	return 0;
}
