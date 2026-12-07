/* Get Info, Quick Look and the Finder's settings window.  Plain AppKit windows with labels; the real Finder's panels are SwiftUI/AppKit hybrids, these carry the same information. */
#import "FCCommon.h"
#import "FCEntry.h"
#import "FCBrowser.h"
#import "FCSidebar.h"
#import "FCGetInfo.h"
extern NSImage *FCSymbol(NSString *name, CGFloat size, CGFloat grey);
#include <sys/stat.h>
#include <pwd.h>
#include <grp.h>

static NSTextField *Label(NSString *s, NSRect r, BOOL bold, BOOL right, BOOL secondary)
{
	NSTextField *t = [[NSTextField alloc] initWithFrame: r]; t.stringValue = s ?: @""; t.editable = NO; t.bordered = NO; t.drawsBackground = NO; t.font = [NSFont systemFontOfSize: 13 weight: bold ? NSFontWeightSemibold : NSFontWeightRegular];
	if (right) t.alignment = NSTextAlignmentRight; if (secondary) t.textColor = NSColor.secondaryLabelColor; return t;
}
/* ---- Quick Look: a window with the picture, or the icon, of the item ---- */
static NSWindow *gQuick;
void FCShowQuickLook(NSString *path)
{
	if (gQuick) { [gQuick close]; gQuick = nil; }
	NSWindow *w = [[NSWindow alloc] initWithContentRect: NSMakeRect(260, 200, 640, 520) styleMask: NSWindowStyleMaskTitled | NSWindowStyleMaskClosable | NSWindowStyleMaskResizable backing: NSBackingStoreBuffered defer: NO];
	w.title = path.lastPathComponent; w.releasedWhenClosed = NO; NSImageView *iv = [[NSImageView alloc] initWithFrame: NSMakeRect(0, 0, 640, 520)]; iv.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable; w.contentView = iv;
	FCEntry *e = [FCEntry new]; e->name = path.lastPathComponent; e->path = path; __weak NSImageView *wiv = iv; [e loadIconPixels: 512 changed: ^{ NSImageView *s = wiv; if (s) s.image = e->icon; }]; objc_setAssociatedObject(w, "entry", e, OBJC_ASSOCIATION_RETAIN);
	gQuick = w; [w makeKeyAndOrderFront: nil];
}

/* Controls drawn by the program: on pearOS a regular checkbox in the ON state, the title of a small "+" button and the arrows of a pop-up are not drawn by the system's cells (the classic-SDK cells have no assets for them), so the Settings window
 * (and Connect to Server, Get Info) draw them the way the real ones look: a blue box with a white tick, a grey rounded button, a grey pop-up with a chevron pair. */
@interface FCSCheck : NSButton @end
@implementation FCSCheck
- (void)drawRect:(NSRect)r
{
	BOOL on = self.state == NSControlStateValueOn; NSRect b = NSMakeRect(1, floor((NSHeight(self.bounds) - 14) / 2), 14, 14); NSBezierPath *p = [NSBezierPath bezierPathWithRoundedRect: b xRadius: 4 yRadius: 4];
	if (on) { [[NSColor colorWithSRGBRed: 0 green: 0.478 blue: 1 alpha: 1] setFill]; [p fill]; CGFloat f = self.isFlipped ? -1 : 1; NSBezierPath *c = [NSBezierPath bezierPath]; [c moveToPoint: NSMakePoint(NSMinX(b) + 3.5, NSMidY(b))]; [c lineToPoint: NSMakePoint(NSMinX(b) + 6, NSMidY(b) - 2.6 * f)]; [c lineToPoint: NSMakePoint(NSMaxX(b) - 3, NSMidY(b) + 3.4 * f)]; c.lineWidth = 1.8; c.lineCapStyle = NSLineCapStyleRound; c.lineJoinStyle = NSLineJoinStyleRound; [NSColor.whiteColor setStroke]; [c stroke]; }
	else { [NSColor.controlBackgroundColor setFill]; [p fill]; [[NSColor colorWithWhite: 0.5 alpha: 0.55] setStroke]; p.lineWidth = 1; [[NSBezierPath bezierPathWithRoundedRect: NSInsetRect(b, 0.5, 0.5) xRadius: 4 yRadius: 4] stroke]; }
	NSDictionary *at = @{ NSFontAttributeName: [NSFont systemFontOfSize: 13], NSForegroundColorAttributeName: NSColor.labelColor }; NSSize z = [self.title sizeWithAttributes: at]; [self.title drawAtPoint: NSMakePoint(24, floor((NSHeight(self.bounds) - z.height) / 2)) withAttributes: at];
}
- (void)mouseDown:(NSEvent *)e { self.state = self.state == NSControlStateValueOn ? NSControlStateValueOff : NSControlStateValueOn; [self setNeedsDisplay: YES]; [self.target performSelector: self.action withObject: self]; }
@end
@interface FCSPlainButton : NSButton { @public BOOL accent; } @end
@implementation FCSPlainButton
- (void)drawRect:(NSRect)r
{
	if (accent && self.enabled) [[NSColor colorWithSRGBRed: 0 green: 0.478 blue: 1 alpha: 1] setFill]; else [[NSColor colorWithWhite: 0.5 alpha: self.enabled ? 0.2 : 0.1] setFill]; [[NSBezierPath bezierPathWithRoundedRect: NSInsetRect(self.bounds, 1, 1) xRadius: 5 yRadius: 5] fill];
	NSDictionary *at = @{ NSFontAttributeName: [NSFont systemFontOfSize: 14], NSForegroundColorAttributeName: accent && self.enabled ? NSColor.whiteColor : self.enabled ? NSColor.labelColor : NSColor.tertiaryLabelColor }; NSSize z = [self.title sizeWithAttributes: at]; [self.title drawAtPoint: NSMakePoint(NSMidX(self.bounds) - z.width / 2, NSMidY(self.bounds) - z.height / 2) withAttributes: at];
}
- (void)mouseDown:(NSEvent *)e { if (self.enabled) [self.target performSelector: self.action withObject: self]; }
@end
@interface FCSPopup : NSPopUpButton @end
@implementation FCSPopup
- (void)drawRect:(NSRect)r
{
	[[NSColor colorWithWhite: 0.5 alpha: 0.18] setFill]; [[NSBezierPath bezierPathWithRoundedRect: self.bounds xRadius: NSHeight(self.bounds) / 2 yRadius: NSHeight(self.bounds) / 2] fill];
	NSString *t = self.titleOfSelectedItem ?: @""; NSDictionary *at = @{ NSFontAttributeName: [NSFont systemFontOfSize: 13], NSForegroundColorAttributeName: NSColor.labelColor }; NSSize z = [t sizeWithAttributes: at]; [t drawAtPoint: NSMakePoint(12, NSMidY(self.bounds) - z.height / 2) withAttributes: at];
	CGFloat x = NSMaxX(self.bounds) - 14, y = NSMidY(self.bounds); [NSColor.labelColor setStroke]; for (int d = -1; d <= 1; d += 2) { NSBezierPath *c = [NSBezierPath bezierPath]; [c moveToPoint: NSMakePoint(x - 3, y + d * 5)]; [c lineToPoint: NSMakePoint(x, y + d * 2)]; [c lineToPoint: NSMakePoint(x + 3, y + d * 5)]; c.lineWidth = 1.4; c.lineCapStyle = NSLineCapStyleRound; [c stroke]; }
}
@end
NSButton *FCMakeCheckbox(NSString *title, id target, SEL action) { FCSCheck *b = [[FCSCheck alloc] initWithFrame: NSMakeRect(0, 0, 200, 22)]; b.title = title; b.target = target; b.action = action; return b; }
NSButton *FCMakePlainButton(NSString *title, id target, SEL action) { FCSPlainButton *b = [[FCSPlainButton alloc] initWithFrame: NSMakeRect(0, 0, 26, 22)]; b.title = title; b.target = target; b.action = action; return b; }
NSButton *FCMakeAccentButton(NSString *title, id target, SEL action) { FCSPlainButton *b = (FCSPlainButton *)FCMakePlainButton(title, target, action); b->accent = YES; b.frame = NSMakeRect(0, 0, 82, 28); return b; }
NSPopUpButton *FCMakePopup(NSRect f) { return [[FCSPopup alloc] initWithFrame: f pullsDown: NO]; }

/* ---- Finder Settings (Mac VM 26.7.2, 2026-12-07: the window is 377 wide, a toolbar of four panes General, Tags, Sidebar, Advanced, each pane its own height).  It is an NSTabViewController with the toolbar tab style, which is what AppKit does
 * for a preferences window: AppKit swaps the panes and resizes the window itself (an earlier version swapped the content view by hand and the window server drew the window scrambled).  The keys are the real Finder's (com.apple.finder);
 * the sidebar ones are in FCSidebar.m. ---- */
@interface FCSFlipped : NSView @end
@implementation FCSFlipped - (BOOL)isFlipped { return YES; } @end
/* a view that draws a (rounded) box or a dot: fill, border, radius */
@interface FCSBox : FCSFlipped { @public NSColor *fill, *border; CGFloat radius; } @end
@implementation FCSBox
- (void)drawRect:(NSRect)r { NSBezierPath *p = [NSBezierPath bezierPathWithRoundedRect: NSInsetRect(self.bounds, border ? 0.5 : 0, border ? 0.5 : 0) xRadius: radius yRadius: radius]; if (fill) { [fill setFill]; [p fill]; } if (border) { [border setStroke]; p.lineWidth = 1; [p stroke]; } }
@end
static FCSBox *Box(NSRect f, NSColor *fill, NSColor *border, CGFloat radius) { FCSBox *b = [[FCSBox alloc] initWithFrame: f]; b->fill = fill; b->border = border; b->radius = radius; return b; }
@interface FCTagRow : FCSFlipped { @public NSString *name; NSColor *color; BOOL selected; } @end
@implementation FCTagRow
- (void)drawRect:(NSRect)r { if (selected) { [NSColor.selectedContentBackgroundColor setFill]; NSRectFill(self.bounds); } }
@end
@interface FCSettings : NSObject
{ @public NSWindow *window; NSMutableArray<FCTagRow *> *tagRows; NSInteger tagSel; NSView *tagList; }
@end
static NSString *const kPaneIDs[] = { @"General", @"Tags", @"Sidebar", @"Advanced" };
@implementation FCSettings
+ (BOOL)boolForKey:(NSString *)k default:(BOOL)d { id v = CFBridgingRelease(CFPreferencesCopyAppValue((__bridge CFStringRef)k, CFSTR("com.apple.finder"))); return v ? [v boolValue] : d; }
static NSTextField *Cap(NSString *s, CGFloat x, CGFloat cy, CGFloat w, CGFloat size, NSColor *c)
{
	NSTextField *t = [NSTextField labelWithString: s]; t.font = [NSFont systemFontOfSize: size]; t.textColor = c ?: NSColor.labelColor; t.frame = NSMakeRect(x, cy - ceil(size * 1.25) / 2, w, ceil(size * 1.25)); return t;       /* a label by the centre of its line */
}
- (void)toggled:(NSButton *)b
{
	NSString *k = b.identifier; BOOL on = b.state == NSControlStateValueOn;
	if ([k hasPrefix: @"sidebar:"]) { FCSidebarSetShows([k substringFromIndex: 8], on); return; }
	if ([k hasPrefix: @"tagside:"]) { CFPreferencesSetAppValue((__bridge CFStringRef)[@"SidebarTag" stringByAppendingString: [k substringFromIndex: 8]], on ? kCFBooleanTrue : kCFBooleanFalse, CFSTR("com.apple.finder")); CFPreferencesAppSynchronize(CFSTR("com.apple.finder")); [[NSNotificationCenter defaultCenter] postNotificationName: FCSidebarChanged object: nil]; return; }
	CFStringRef dom = [k isEqualToString: @"AppleShowAllExtensions"] || [k hasPrefix: @"com.apple.springing"] ? kCFPreferencesAnyApplication : CFSTR("com.apple.finder");
	CFPreferencesSetAppValue((__bridge CFStringRef)k, on ? kCFBooleanTrue : kCFBooleanFalse, dom); CFPreferencesAppSynchronize(dom); [FCTheDesktopView() reloadContents];
}
/* a checkbox with its centre line at cy (measured on the Mac), x = the frame's left edge */
- (NSButton *)check:(NSString *)key title:(NSString *)t x:(CGFloat)x cy:(CGFloat)cy default:(BOOL)d
{
	NSButton *b = FCMakeCheckbox(t, self, @selector(toggled:)); b.frame = NSMakeRect(x, cy - 11, 330 - x, 22); b.identifier = key; BOOL on;
	if ([key hasPrefix: @"sidebar:"]) on = FCSidebarShows([key substringFromIndex: 8]); else if ([key hasPrefix: @"tagside:"]) on = FCSidebarShowsTag([key substringFromIndex: 8]);
	else if ([key isEqualToString: @"AppleShowAllExtensions"] || [key hasPrefix: @"com.apple.springing"]) { id g = CFBridgingRelease(CFPreferencesCopyValue((__bridge CFStringRef)key, kCFPreferencesAnyApplication, kCFPreferencesCurrentUser, kCFPreferencesAnyHost)); on = g ? [g boolValue] : NO; } else on = [FCSettings boolForKey: key default: d];
	b.state = on ? NSControlStateValueOn : NSControlStateValueOff; return b;
}
/* General: the desktop items, "New Finder windows show" (NewWindowTarget: PfAF Recents, PfDe, PfDo, PfID iCloud Drive, PfHm, PfCm), "Open folders in tabs instead of new windows" (FinderSpawnTab) */
- (void)newWindowTargetChosen:(NSPopUpButton *)p
{
	NSString *code = @[ @"PfAF", @"PfDe", @"PfDo", @"PfID", @"PfHm", @"PfCm" ][(NSUInteger)p.indexOfSelectedItem]; CFPreferencesSetAppValue(CFSTR("NewWindowTarget"), (__bridge CFStringRef)code, CFSTR("com.apple.finder")); CFPreferencesAppSynchronize(CFSTR("com.apple.finder"));
}
- (NSView *)generalPane
{
	NSView *v = [[FCSFlipped alloc] initWithFrame: NSMakeRect(0, 0, 377, 263)]; [v addSubview: Cap(@"Show these items on the desktop:", 30, 25, 330, 13, nil)]; CGFloat cy = 49;
	for (NSArray *r in @[ @[ @"ShowHardDrivesOnDesktop", @"Hard disks", @NO ], @[ @"ShowExternalHardDrivesOnDesktop", @"External disks", @YES ], @[ @"ShowRemovableMediaOnDesktop", @"CDs, DVDs, and iPods", @YES ], @[ @"ShowMountedServersOnDesktop", @"Connected servers", @NO ] ]) { [v addSubview: [self check: r[0] title: r[1] x: 46 cy: cy default: [r[2] boolValue]]]; cy += 22.7; }
	[v addSubview: Cap(@"New Finder windows show:", 30, 156, 330, 13, nil)]; NSPopUpButton *pop = FCMakePopup(NSMakeRect(48, 172, 284, 25));
	for (NSString *t in @[ @"Recents", @"Desktop", @"Documents", @"iCloud Drive", NSUserName(), @"Computer" ]) [pop addItemWithTitle: t];
	NSString *cur = CFBridgingRelease(CFPreferencesCopyAppValue(CFSTR("NewWindowTarget"), CFSTR("com.apple.finder"))); NSUInteger ix = [@[ @"PfAF", @"PfDe", @"PfDo", @"PfID", @"PfHm", @"PfCm" ] indexOfObject: cur ?: @"PfAF"]; [pop selectItemAtIndex: ix == NSNotFound ? 0 : (NSInteger)ix]; pop.target = self; pop.action = @selector(newWindowTargetChosen:); [v addSubview: pop];
	[v addSubview: [self check: @"FinderSpawnTab" title: @"Open folders in tabs instead of new windows" x: 29 cy: 233 default: YES]]; return v;
}
/* Advanced: the checkboxes, "Keep folders on top", "When performing a search:" (FXDefaultSearchScope: SCev This Mac, SCcf the current folder, SCsp the previous scope) */
- (void)searchScopeChosen:(NSPopUpButton *)p { NSString *c = @[ @"SCev", @"SCcf", @"SCsp" ][(NSUInteger)p.indexOfSelectedItem]; CFPreferencesSetAppValue(CFSTR("FXDefaultSearchScope"), (__bridge CFStringRef)c, CFSTR("com.apple.finder")); CFPreferencesAppSynchronize(CFSTR("com.apple.finder")); }
- (NSView *)advancedPane
{
	NSView *v = [[FCSFlipped alloc] initWithFrame: NSMakeRect(0, 0, 377, 305)]; CGFloat cy = 29;
	for (NSArray *r in @[ @[ @"AppleShowAllExtensions", @"Show all filename extensions", @NO ], @[ @"FXEnableExtensionChangeWarning", @"Show warning before changing an extension", @YES ], @[ @"FXEnableRemoveFromICloudDriveWarning", @"Show warning before removing from iCloud Drive", @YES ],
		@[ @"WarnOnEmptyTrash", @"Show warning before emptying the Trash", @YES ], @[ @"FXRemoveOldTrashItems", @"Remove items from the Trash after 30 days", @NO ] ]) { [v addSubview: [self check: r[0] title: r[1] x: 28 cy: cy default: [r[2] boolValue]]]; cy += 26; }
	[v addSubview: Cap(@"Keep folders on top:", 28, 159, 330, 13, nil)]; [v addSubview: [self check: @"_FXSortFoldersFirst" title: @"In windows when sorting by name" x: 56 cy: 185 default: NO]]; [v addSubview: [self check: @"_FXSortFoldersFirstOnDesktop" title: @"On Desktop" x: 56 cy: 211 default: NO]];
	[v addSubview: Cap(@"When performing a search:", 28, 245, 330, 13, nil)]; NSPopUpButton *pop = FCMakePopup(NSMakeRect(50, 261, 238, 24)); for (NSString *t in @[ @"Search This Mac", @"Search the Current Folder", @"Use the Previous Search Scope" ]) [pop addItemWithTitle: t];
	NSString *cur = CFBridgingRelease(CFPreferencesCopyAppValue(CFSTR("FXDefaultSearchScope"), CFSTR("com.apple.finder"))); NSUInteger ix = [@[ @"SCev", @"SCcf", @"SCsp" ] indexOfObject: cur ?: @"SCev"]; [pop selectItemAtIndex: ix == NSNotFound ? 0 : (NSInteger)ix]; pop.target = self; pop.action = @selector(searchScopeChosen:); [v addSubview: pop]; return v;
}
/* Sidebar: "Show these items in the sidebar:" and a scrolling list of the items in four groups; a checkbox, the symbol and the title in rows 28 apart (Mac VM 26.7.2) */
- (NSView *)sidebarPane
{
	NSView *v = [[FCSFlipped alloc] initWithFrame: NSMakeRect(0, 0, 377, 611)]; [v addSubview: Cap(@"Show these items in the sidebar:", 28, 28, 330, 13, nil)];
	NSScrollView *sc = [[NSScrollView alloc] initWithFrame: NSMakeRect(20, 40, 335, 550)]; sc.hasVerticalScroller = YES; sc.drawsBackground = NO; NSMutableArray *rows = [NSMutableArray array]; CGFloat y = 4;
	NSView *doc = [[FCSFlipped alloc] initWithFrame: NSMakeRect(0, 0, 320, 10)];
	for (NSDictionary *g in FCSidebarSettingsSections()) {
		if ([g[@"title"] length]) { y += 6; [doc addSubview: Cap(g[@"title"], 20, y + 8, 200, 11, NSColor.secondaryLabelColor)]; y += 22; }
		for (NSArray *i in g[@"items"]) {
			NSButton *b = [self check: [@"sidebar:" stringByAppendingString: i[0]] title: @"" x: 20 cy: y + 14 default: [i[2] boolValue]]; b.frame = NSMakeRect(24, y + 3, 22, 22); [doc addSubview: b];
			NSImage *im = FCSymbol(i[3], 14, 40); if (im) { NSImageView *iv = [NSImageView imageViewWithImage: im]; iv.frame = NSMakeRect(50, y + 6, 16, 16); [doc addSubview: iv]; }
			[doc addSubview: Cap(i[1], 70, y + 14, 240, 13, nil)]; y += 28; }
	}
	(void)rows; doc.frame = NSMakeRect(0, 0, 320, y + 4); sc.documentView = doc; [v addSubview: sc]; return v;
}
/* Tags: "Show these tags in the sidebar:", the list of tags (colour dot, name, a checkbox), + and -, the favorite tags box and "Tint folders based on tags" */
static NSArray *AllTags(void)
{
	NSMutableArray *a = [NSMutableArray arrayWithArray: @[ @[ @"Red", [NSColor systemRedColor] ], @[ @"Orange", [NSColor systemOrangeColor] ], @[ @"Yellow", [NSColor systemYellowColor] ], @[ @"Green", [NSColor systemGreenColor] ], @[ @"Blue", [NSColor systemBlueColor] ], @[ @"Purple", [NSColor systemPurpleColor] ], @[ @"Gray", [NSColor systemGrayColor] ],
		@[ @"Work", [NSNull null] ], @[ @"Home", [NSNull null] ], @[ @"Important", [NSNull null] ] ]];
	NSArray *extra = CFBridgingRelease(CFPreferencesCopyAppValue(CFSTR("FCCustomTags"), CFSTR("com.apple.finder"))); for (NSString *t in [extra isKindOfClass: [NSArray class]] ? extra : @[]) [a addObject: @[ t, [NSNull null] ]]; return a;
}
- (void)tagPlus:(id)s
{
	NSMutableArray *extra = [CFBridgingRelease(CFPreferencesCopyAppValue(CFSTR("FCCustomTags"), CFSTR("com.apple.finder"))) mutableCopy] ?: [NSMutableArray array]; NSString *n = @"New Tag"; int k = 1; while ([[AllTags() valueForKey: @"firstObject"] containsObject: n]) n = [NSString stringWithFormat: @"New Tag %d", ++k];
	[extra addObject: n]; CFPreferencesSetAppValue(CFSTR("FCCustomTags"), (__bridge CFPropertyListRef)extra, CFSTR("com.apple.finder")); CFPreferencesAppSynchronize(CFSTR("com.apple.finder")); [FCSettings rebuildTagsIn: self];
}
- (void)tagMinus:(id)s
{
	NSArray *all = AllTags(); if (tagSel < 10 || tagSel >= (NSInteger)all.count) return; NSMutableArray *extra = [CFBridgingRelease(CFPreferencesCopyAppValue(CFSTR("FCCustomTags"), CFSTR("com.apple.finder"))) mutableCopy]; [extra removeObject: all[(NSUInteger)tagSel][0]];
	CFPreferencesSetAppValue(CFSTR("FCCustomTags"), (__bridge CFPropertyListRef)extra, CFSTR("com.apple.finder")); CFPreferencesAppSynchronize(CFSTR("com.apple.finder")); tagSel = -1; [FCSettings rebuildTagsIn: self];
}
+ (void)rebuildTagsIn:(FCSettings *)h { NSTabViewController *tv = (NSTabViewController *)h->window.contentViewController; NSTabViewItem *it = tv.tabViewItems[1]; it.viewController.view = [h tagsPane]; tv.selectedTabViewItemIndex = 1; }
- (NSView *)tagsPane
{
	NSView *v = [[FCSFlipped alloc] initWithFrame: NSMakeRect(0, 0, 377, 504)]; [v addSubview: Cap(@"Show these tags in the sidebar:", 28, 29, 330, 13, nil)];
	NSArray *all = AllTags(); CGFloat y = 0; FCSBox *box = Box(NSMakeRect(20, 39, 337, 250), nil, [NSColor colorWithWhite: 0.5 alpha: 0.4], 0); tagRows = [NSMutableArray array]; NSInteger i = 0;
	for (NSArray *t in all) {
		FCTagRow *row = [[FCTagRow alloc] initWithFrame: NSMakeRect(0, y, 337, 20)]; row->name = t[0]; row->selected = i == tagSel; [tagRows addObject: row];
		if (i % 2) [row addSubview: Box(row.bounds, [NSColor colorWithWhite: 0.5 alpha: 0.08], nil, 0)];
		[row addSubview: Box(NSMakeRect(15, 4, 12, 12), [t[1] isKindOfClass: [NSColor class]] ? t[1] : nil, [t[1] isKindOfClass: [NSColor class]] ? nil : NSColor.tertiaryLabelColor, 6)];
		[row addSubview: Cap(t[0], 35, 10, 240, 13, nil)];
		NSButton *cb = [self check: [@"tagside:" stringByAppendingString: t[0]] title: @"" x: 300 cy: 10 default: YES]; cb.frame = NSMakeRect(304, 0, 24, 20); [row addSubview: cb]; [box addSubview: row]; y += 20; i++;
	}
	[v addSubview: box];
	NSButton *plus = FCMakePlainButton(@"+", self, @selector(tagPlus:)); plus.frame = NSMakeRect(20, 297, 24, 22); [v addSubview: plus]; NSButton *minus = FCMakePlainButton(@"−", self, @selector(tagMinus:)); minus.frame = NSMakeRect(45, 297, 24, 22); [v addSubview: minus];
	[v addSubview: Cap(@"Drag your favorite tags to the area below to make them", 28, 340, 340, 11, nil)]; [v addSubview: Cap(@"available for quick use in Finder menus.", 28, 353, 340, 11, nil)];
	NSView *fav = Box(NSMakeRect(61, 369, 255, 68), NSColor.textBackgroundColor, [NSColor colorWithWhite: 0.5 alpha: 0.4], 4); [v addSubview: fav];
	[fav addSubview: Cap(@"Tags…", 22, 13, 120, 12, NSColor.tertiaryLabelColor)]; CGFloat dx = 32; for (NSUInteger k = 0; k < 7; k++) { [fav addSubview: Box(NSMakeRect(dx - 6, 28, 12, 12), all[k][1], nil, 6)]; dx += 32; }
	NSTextField *fl = Cap(@"Favorite Tags", 0, 54, 255, 11, NSColor.secondaryLabelColor); fl.alignment = NSTextAlignmentCenter; [fav addSubview: fl];
	NSView *tint = Box(NSMakeRect(20, 449, 337, 35), [NSColor colorWithWhite: 0.5 alpha: 0.1], nil, 8); [v addSubview: tint];
	[tint addSubview: Cap(@"Tint folders based on tags", 18, 17, 220, 13, nil)]; NSButton *sw = [self check: @"FCTintFoldersByTag" title: @"" x: 284 cy: 17 default: YES]; sw.frame = NSMakeRect(290, 6, 24, 22); [tint addSubview: sw]; return v;
}
- (NSViewController *)pane:(NSString *)n
{
	NSView *v = [n isEqualToString: @"General"] ? [self generalPane] : [n isEqualToString: @"Tags"] ? [self tagsPane] : [n isEqualToString: @"Sidebar"] ? [self sidebarPane] : [self advancedPane];
	NSViewController *vc = [NSViewController new]; vc.view = v; vc.title = n; vc.preferredContentSize = v.frame.size; return vc;
}
@end
void FCShowSettings(void)
{
	static FCSettings *h; if (h) { [h->window makeKeyAndOrderFront: nil]; return; } h = [FCSettings new]; h->tagSel = -1;
	NSTabViewController *tv = [NSTabViewController new]; tv.tabStyle = NSTabViewControllerTabStyleToolbar;
	for (NSUInteger i = 0; i < 4; i++) {
		NSViewController *vc = [h pane: kPaneIDs[i]]; NSTabViewItem *it = [NSTabViewItem tabViewItemWithViewController: vc]; it.label = kPaneIDs[i];
		NSString *sym = i == 0 ? @"gearshape" : i == 1 ? @"tag" : i == 2 ? @"sidebar.left" : @"gearshape.2"; NSImage *im = FCSymbol(sym, 20, 0); [im setTemplate: YES]; it.image = im; [tv addTabViewItem: it];
	}
	h->window = [NSWindow windowWithContentViewController: tv]; h->window.releasedWhenClosed = NO; h->window.toolbarStyle = NSWindowToolbarStylePreference; h->window.title = @"General"; [h->window center]; { NSRect f = h->window.frame; [h->window setFrameTopLeftPoint: NSMakePoint(NSMinX(f), NSScreen.mainScreen.frame.size.height - 36)]; } [h->window makeKeyAndOrderFront: nil];
}
/* a test aid: select a pane of the Settings window by name */
void FCSettingsSelectPane(NSString *name) { NSUInteger i = [@[ @"General", @"Tags", @"Sidebar", @"Advanced" ] indexOfObject: name]; if (i == NSNotFound) return; FCShowSettings(); NSWindow *w = [NSApp.windows.lastObject class] ? nil : nil; (void)w; for (NSWindow *x in NSApp.windows) if ([x.contentViewController isKindOfClass: [NSTabViewController class]]) ((NSTabViewController *)x.contentViewController).selectedTabViewItemIndex = (NSInteger)i; }
