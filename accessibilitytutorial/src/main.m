/* Accessibility Tutorial (com.apple.AccessibilityOnboarding) as a program on the Mac's AppKit.
 * Measured on the Mac VM (macOS 26.7.2, vGPU, 2026-12-17): a 960 x 552 window at (160,104) titled "Voice Control Tutorial", a toolbar with a home
 * button, a scrolling page with a banner (blue half with a waveform, white half "Learn how to use Voice Control" / "Voice Control will
 * automatically be enabled for each collection."), the heading "Collections" and a grid of cards: Getting Started (4 lessons), Introduction
 * to Dictation (7 lessons), Text Editing (4 lessons) in the first row.  Menus: Accessibility Tutorial, Edit, Format, View, Window, Help
 * (MenuSpecData.h, accessibility API).
 * Not written: the lessons behind the cards, the rows of the grid below the first (not measured), Voice Control itself: the cards are disabled.
 * The waveform and the glyphs are drawn here, not Apple's artwork.  Written for pearOS, BSD-2-Clause. */
#import <Cocoa/Cocoa.h>
#import "../../common/MenuSpec.h"
#import "../../common/SafeSymbol.h"
#import "MenuSpecData.h"

@interface ATFlip : NSView @end
@implementation ATFlip - (BOOL)isFlipped { return YES; } @end

@interface ATBanner : ATFlip @end
@implementation ATBanner
- (void)drawRect: (NSRect)r {
	CGFloat W = NSWidth(self.bounds), H = NSHeight(self.bounds), half = W * 0.495;
	[[[NSGradient alloc] initWithStartingColor: [NSColor colorWithRed: 0.0 green: 0.48 blue: 1 alpha: 1] endingColor: [NSColor colorWithRed: 0.25 green: 0.62 blue: 1 alpha: 1]] drawInRect: NSMakeRect(0, 0, half, H) angle: 0];
	[NSColor.whiteColor setFill]; CGFloat cx = half / 2, cy = H / 2;
	NSBezierPath *l = [NSBezierPath bezierPath]; [l moveToPoint: NSMakePoint(cx - 100, cy)]; [l lineToPoint: NSMakePoint(cx - 62, cy - 20)]; [l lineToPoint: NSMakePoint(cx - 62, cy + 20)]; [l closePath]; [l fill];
	NSBezierPath *rr = [NSBezierPath bezierPath]; [rr moveToPoint: NSMakePoint(cx + 100, cy)]; [rr lineToPoint: NSMakePoint(cx + 62, cy - 20)]; [rr lineToPoint: NSMakePoint(cx + 62, cy + 20)]; [rr closePath]; [rr fill];
	CGFloat hs[] = {60, 120, 60}; for (int k = 0; k < 3; k++) [[NSBezierPath bezierPathWithRoundedRect: NSMakeRect(cx - 44 + k * 38, cy - hs[k] / 2 - (k == 1 ? 18 : 0), 14, hs[k] + (k == 1 ? 36 : 0)) xRadius: 7 yRadius: 7] fill];
	[[NSColor colorWithWhite: 0.8 alpha: 1] setStroke]; NSBezierPath *b = [NSBezierPath bezierPathWithRoundedRect: NSInsetRect(self.bounds, 0.5, 0.5) xRadius: 6 yRadius: 6]; [b stroke];
}
@end

static NSTextField *Lbl(NSString *s, CGFloat size, NSFontWeight w, NSColor *c, NSRect f) { NSTextField *t = [NSTextField wrappingLabelWithString: s]; t.font = [NSFont systemFontOfSize: size weight: w]; t.textColor = c; t.frame = f; return t; }

@interface ATApp : NSObject <NSApplicationDelegate, NSToolbarDelegate> @end
@implementation ATApp { NSWindow *_win; }
- (void)applicationDidFinishLaunching: (NSNotification *)n {
	_win = [[NSWindow alloc] initWithContentRect: NSMakeRect(0, 0, 960, 500) styleMask: NSWindowStyleMaskTitled | NSWindowStyleMaskClosable | NSWindowStyleMaskMiniaturizable | NSWindowStyleMaskResizable backing: NSBackingStoreBuffered defer: NO];
	_win.title = @"Voice Control Tutorial"; _win.titleVisibility = NSWindowTitleHidden; _win.toolbarStyle = NSWindowToolbarStyleUnified; _win.releasedWhenClosed = NO;
	NSToolbar *tb = [[NSToolbar alloc] initWithIdentifier: @"AccessibilityTutorialToolbar"]; tb.delegate = self; tb.displayMode = NSToolbarDisplayModeIconOnly; _win.toolbar = tb;
	NSView *doc = [ATFlip new]; doc.frame = NSMakeRect(0, 0, 941, 640);
	ATBanner *ban = [[ATBanner alloc] initWithFrame: NSMakeRect(64, 29, 814, 208)]; [doc addSubview: ban];
	[ban addSubview: Lbl(@"Learn how to use Voice Control", 21, NSFontWeightBold, NSColor.labelColor, NSMakeRect(428, 64, 360, 28))];
	[ban addSubview: Lbl(@"Voice Control will automatically be enabled for each collection.", 13, NSFontWeightRegular, NSColor.labelColor, NSMakeRect(428, 100, 300, 36))];
	[doc addSubview: Lbl(@"Collections", 18, NSFontWeightSemibold, NSColor.labelColor, NSMakeRect(64, 273, 200, 24))];
	NSArray *cards = @[@[@"Getting Started", @"Learn the basics of Voice Control", @"4 lessons", @"info.circle"], @[@"Introduction to Dictation", @"Write documents with your voice", @"7 lessons", @"mic.fill"], @[@"Text Editing", @"Correct, update, and format text", @"4 lessons", @"textformat"]];
	for (NSUInteger k = 0; k < cards.count; k++) {
		NSArray *c = cards[k]; CGFloat x = 85 + 264 * k;
		NSView *tile = [ATFlip new]; tile.wantsLayer = YES; tile.layer.cornerRadius = 6; tile.layer.backgroundColor = [NSColor colorWithWhite: 0.5 alpha: 0.10].CGColor; tile.frame = NSMakeRect(x, 313, 244, 100); [doc addSubview: tile];
		NSImageView *iv = [NSImageView imageViewWithImage: [NSImage pearSymbol: c[3] accessibilityDescription: c[0]]]; iv.contentTintColor = NSColor.systemBlueColor; iv.symbolConfiguration = [NSImageSymbolConfiguration configurationWithPointSize: 40 weight: NSFontWeightLight]; iv.frame = NSMakeRect(97, 22, 50, 56); [tile addSubview: iv];
		[doc addSubview: Lbl(c[0], 13, NSFontWeightSemibold, NSColor.labelColor, NSMakeRect(x, 431, 244, 18))];
		[doc addSubview: Lbl(c[1], 13, NSFontWeightRegular, NSColor.secondaryLabelColor, NSMakeRect(x, 449, 244, 18))];
		[doc addSubview: Lbl(c[2], 10, NSFontWeightRegular, NSColor.tertiaryLabelColor, NSMakeRect(x, 470, 244, 14))];
	}
	NSScrollView *sv = [[NSScrollView alloc] initWithFrame: NSMakeRect(0, 0, 960, 500)]; sv.hasVerticalScroller = YES; sv.drawsBackground = NO; sv.documentView = doc; sv.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable; _win.contentView = sv;
	[_win setContentSize: NSMakeSize(960, 500)];
	NSRect sf = NSScreen.mainScreen.frame; [_win setFrameTopLeftPoint: NSMakePoint(160, NSMaxY(sf) - 104)];
	[_win makeKeyAndOrderFront: nil]; [NSApp activateIgnoringOtherApps: YES];
	@try {
		NSMenu *bar = MSBuild(kMenuSpec, @"Accessibility Tutorial", @{}, nil, @{}); NSApp.mainMenu = bar;
		for (NSMenuItem *mi in bar.itemArray) {
			if (mi == bar.itemArray.firstObject) for (NSMenuItem *x in mi.submenu.itemArray) if ([x.title isEqual: @"Services"]) { NSMenu *sv2 = [[NSMenu alloc] initWithTitle: @"Services"]; x.submenu = sv2; NSApp.servicesMenu = sv2; }
			if ([mi.title isEqual: @"Window"]) NSApp.windowsMenu = mi.submenu; if ([mi.title isEqual: @"Help"]) NSApp.helpMenu = mi.submenu;
		}
	} @catch (NSException *e) { NSLog(@"Accessibility Tutorial: menu bar not built: %@", e); }
}
- (NSArray<NSToolbarItemIdentifier> *)toolbarDefaultItemIdentifiers: (NSToolbar *)t { return @[@"ATHome", @"ATTitle", NSToolbarFlexibleSpaceItemIdentifier]; }
- (NSArray<NSToolbarItemIdentifier> *)toolbarAllowedItemIdentifiers: (NSToolbar *)t { return [self toolbarDefaultItemIdentifiers: t]; }
- (NSToolbarItem *)toolbar: (NSToolbar *)t itemForItemIdentifier: (NSToolbarItemIdentifier)i willBeInsertedIntoToolbar: (BOOL)f {
	if ([i isEqual: @"ATTitle"]) { NSToolbarItem *ti = [[NSToolbarItem alloc] initWithItemIdentifier: i]; NSTextField *l = [NSTextField labelWithString: @"Voice Control Tutorial"]; l.font = [NSFont systemFontOfSize: 13 weight: NSFontWeightSemibold]; ti.view = l; ti.bordered = NO; return ti; }
	NSToolbarItem *it = [[NSToolbarItem alloc] initWithItemIdentifier: i]; it.image = [NSImage pearSymbol: @"house" accessibilityDescription: @"Home"]; it.label = @"Home"; it.bordered = YES; it.enabled = NO; return it;
}
- (BOOL)applicationShouldTerminateAfterLastWindowClosed: (NSApplication *)a { return YES; }
- (BOOL)validateMenuItem: (NSMenuItem *)i { return i.action != NULL; }
@end

int main(void) {
	@autoreleasepool { NSApplication *app = [NSApplication sharedApplication]; ATApp *d = [ATApp new]; app.delegate = d; app.activationPolicy = NSApplicationActivationPolicyRegular; [app run]; }
	return 0;
}
