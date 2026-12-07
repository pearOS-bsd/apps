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

/* ---- Settings: the real Finder's window has a toolbar of four panes (General, Tags, Sidebar, Advanced).  The keys are the real Finder's (com.apple.finder); the sidebar ones are in FCSidebar.m. ---- */
@interface FCSettings : NSObject <NSToolbarDelegate>
{ @public NSWindow *window; NSMutableDictionary<NSString *, NSView *> *panes; }
@end
static NSString *const kPaneIDs[] = { @"General", @"Tags", @"Sidebar", @"Advanced" };
@implementation FCSettings
+ (BOOL)boolForKey:(NSString *)k default:(BOOL)d { id v = CFBridgingRelease(CFPreferencesCopyAppValue((__bridge CFStringRef)k, CFSTR("com.apple.finder"))); return v ? [v boolValue] : d; }
- (void)toggled:(NSButton *)b
{
	NSString *k = b.identifier; BOOL on = b.state == NSControlStateValueOn;
	if ([k hasPrefix: @"sidebar:"]) { FCSidebarSetShows([k substringFromIndex: 8], on); return; }
	CFStringRef dom = [k isEqualToString: @"AppleShowAllExtensions"] || [k hasPrefix: @"com.apple.springing"] ? kCFPreferencesAnyApplication : CFSTR("com.apple.finder");
	CFPreferencesSetAppValue((__bridge CFStringRef)k, on ? kCFBooleanTrue : kCFBooleanFalse, dom); CFPreferencesAppSynchronize(dom); [FCTheDesktopView() reloadContents];
}
- (NSView *)checkboxPane:(NSArray *)lines width:(CGFloat)w
{
	/* lines: a string is a heading, an array is (key, title, default[, domain-flag]) */
	CGFloat h = 20; for (id l in lines) h += [l isKindOfClass: [NSString class]] ? 26 : 24; h += 10;
	NSView *v = [[NSView alloc] initWithFrame: NSMakeRect(0, 0, w, h)]; CGFloat y = h - 20;
	for (id l in lines) {
		if ([l isKindOfClass: [NSString class]]) { y -= 26; NSTextField *t = Label(l, NSMakeRect(24, y + 2, w - 48, 18), NO, NO, NO); [v addSubview: t]; continue; }
		y -= 24; NSArray *r = l; NSButton *b = [NSButton checkboxWithTitle: r[1] target: self action: @selector(toggled:)]; b.frame = NSMakeRect(44, y, w - 70, 22); b.identifier = r[0];
		BOOL on; if ([r[0] hasPrefix: @"sidebar:"]) on = FCSidebarShows([r[0] substringFromIndex: 8]); else if ([r[0] isEqualToString: @"AppleShowAllExtensions"] || [r[0] hasPrefix: @"com.apple.springing"]) { id g = CFBridgingRelease(CFPreferencesCopyValue((__bridge CFStringRef)r[0], kCFPreferencesAnyApplication, kCFPreferencesCurrentUser, kCFPreferencesAnyHost)); on = g ? [g boolValue] : NO; } else on = [FCSettings boolForKey: r[0] default: [r[2] boolValue]];
		b.state = on ? NSControlStateValueOn : NSControlStateValueOff; [v addSubview: b];
	}
	return v;
}
/* General: "New Finder windows show" (NewWindowTarget: PfAF Recents, PfDe, PfDo, PfID iCloud Drive, PfHm, PfCm), "Open folders in tabs instead of new windows" (FinderSpawnTab), the desktop items, spring-loaded folders (the global com.apple.springing.enabled) */
- (void)newWindowTargetChosen:(NSPopUpButton *)p
{
	NSString *code = @[ @"PfAF", @"PfDe", @"PfDo", @"PfID", @"PfHm", @"PfCm" ][(NSUInteger)p.indexOfSelectedItem]; CFPreferencesSetAppValue(CFSTR("NewWindowTarget"), (__bridge CFStringRef)code, CFSTR("com.apple.finder")); CFPreferencesAppSynchronize(CFSTR("com.apple.finder"));
}
- (NSView *)generalPane
{
	NSView *top = [self checkboxPane: @[ @"Show these items on the desktop:", @[ @"ShowHardDrivesOnDesktop", @"Hard disks", @NO ], @[ @"ShowExternalHardDrivesOnDesktop", @"External disks", @YES ], @[ @"ShowRemovableMediaOnDesktop", @"CDs, DVDs, and iPods", @YES ], @[ @"ShowMountedServersOnDesktop", @"Connected servers", @NO ] ] width: 440];
	NSView *bottom = [self checkboxPane: @[ @[ @"FinderSpawnTab", @"Open folders in tabs instead of new windows", @YES ] ] width: 440];       /* the real General pane: the desktop items, the popup, the tabs checkbox (Mac VM 26.7.2) */
	CGFloat th = NSHeight(top.frame), bh = NSHeight(bottom.frame), mid = 64; NSView *v = [[NSView alloc] initWithFrame: NSMakeRect(0, 0, 440, th + mid + bh)];
	bottom.frame = NSMakeRect(0, 0, 440, bh); [v addSubview: bottom]; top.frame = NSMakeRect(0, bh + mid, 440, th); [v addSubview: top];
	[v addSubview: Label(@"New Finder windows show:", NSMakeRect(24, bh + mid - 24, 300, 18), NO, NO, NO)]; NSPopUpButton *pop = [[NSPopUpButton alloc] initWithFrame: NSMakeRect(24, bh + 14, 250, 26) pullsDown: NO];
	for (NSString *t in @[ @"Recents", @"Desktop", @"Documents", @"iCloud Drive", NSUserName(), @"Computer" ]) [pop addItemWithTitle: t];
	NSString *cur = CFBridgingRelease(CFPreferencesCopyAppValue(CFSTR("NewWindowTarget"), CFSTR("com.apple.finder"))); NSUInteger ix = [@[ @"PfAF", @"PfDe", @"PfDo", @"PfID", @"PfHm", @"PfCm" ] indexOfObject: cur ?: @"PfAF"]; [pop selectItemAtIndex: ix == NSNotFound ? 0 : (NSInteger)ix]; pop.target = self; pop.action = @selector(newWindowTargetChosen:); [v addSubview: pop];
	return v;
}
/* Advanced: the checkboxes, then "When performing a search:" (FXDefaultSearchScope: SCev This Mac, SCcf the current folder, SCsp the previous scope) */
- (void)searchScopeChosen:(NSPopUpButton *)p { NSString *c = @[ @"SCev", @"SCcf", @"SCsp" ][(NSUInteger)p.indexOfSelectedItem]; CFPreferencesSetAppValue(CFSTR("FXDefaultSearchScope"), (__bridge CFStringRef)c, CFSTR("com.apple.finder")); CFPreferencesAppSynchronize(CFSTR("com.apple.finder")); }
- (NSView *)advancedPane
{
	NSView *base = [self paneNamed: @"Advanced-"]; CGFloat bh = NSHeight(base.frame); NSView *v = [[NSView alloc] initWithFrame: NSMakeRect(0, 0, 440, bh + 66)]; base.frame = NSMakeRect(0, 66, 440, bh); [v addSubview: base];
	[v addSubview: Label(@"When performing a search:", NSMakeRect(24, 38, 300, 18), NO, NO, NO)]; NSPopUpButton *pop = [[NSPopUpButton alloc] initWithFrame: NSMakeRect(24, 8, 240, 26) pullsDown: NO]; for (NSString *t in @[ @"Search This Mac", @"Search the Current Folder", @"Use the Previous Search Scope" ]) [pop addItemWithTitle: t];
	NSString *cur = CFBridgingRelease(CFPreferencesCopyAppValue(CFSTR("FXDefaultSearchScope"), CFSTR("com.apple.finder"))); NSUInteger ix = [@[ @"SCev", @"SCcf", @"SCsp" ] indexOfObject: cur ?: @"SCev"]; [pop selectItemAtIndex: ix == NSNotFound ? 0 : (NSInteger)ix]; pop.target = self; pop.action = @selector(searchScopeChosen:); [v addSubview: pop]; return v;
}
- (NSView *)paneNamed:(NSString *)n
{
	if (access("/tmp/finder-oldgeneral", F_OK) == 0 && [n isEqualToString: @"General"]) n = @"General-";       /* a test aid: the first General pane (no popup), to tell a drawing fault of the window server from one of the layout */
	if ([n isEqualToString: @"General"]) return [self generalPane];
	if ([n isEqualToString: @"General-"]) return [self checkboxPane: @[ @"Show these items on the desktop:", @[ @"ShowHardDrivesOnDesktop", @"Hard disks", @NO ], @[ @"ShowExternalHardDrivesOnDesktop", @"External disks", @YES ], @[ @"ShowRemovableMediaOnDesktop", @"CDs, DVDs, and iPods", @YES ], @[ @"ShowMountedServersOnDesktop", @"Connected servers", @YES ] ] width: 440];
	if ([n isEqualToString: @"Sidebar"]) {
		NSMutableArray *l = [NSMutableArray arrayWithObject: @"Show these items in the sidebar:"];
		for (NSDictionary *s in FCSidebarSettingsSections()) { [l addObject: s[@"title"]]; for (NSArray *i in s[@"items"]) [l addObject: @[ [@"sidebar:" stringByAppendingString: i[0]], i[1], i[2] ]]; }
		return [self checkboxPane: l width: 360];
	}
	if ([n isEqualToString: @"Advanced"]) return [self advancedPane];
	if ([n isEqualToString: @"Advanced-"]) return [self checkboxPane: @[ @[ @"AppleShowAllExtensions", @"Show all filename extensions", @NO ], @[ @"FXEnableExtensionChangeWarning", @"Show warning before changing an extension", @YES ], @[ @"FXEnableRemoveFromICloudDriveWarning", @"Show warning before removing from iCloud Drive", @YES ],
		@[ @"WarnOnEmptyTrash", @"Show warning before emptying the Trash", @YES ], @[ @"FXRemoveOldTrashItems", @"Remove items from the Trash after 30 days", @NO ], @"Keep folders on top:", @[ @"_FXSortFoldersFirst", @"In windows when sorting by name", @NO ], @[ @"_FXSortFoldersFirstOnDesktop", @"On Desktop", @NO ] ] width: 440];
	NSView *v = [[NSView alloc] initWithFrame: NSMakeRect(0, 0, 440, 230)]; [v addSubview: Label(@"Show these tags in the sidebar:", NSMakeRect(24, 196, 380, 18), NO, NO, NO)]; CGFloat y = 168;
	for (NSString *t in @[ @"Red", @"Orange", @"Yellow", @"Green", @"Blue", @"Purple", @"Gray" ]) { [v addSubview: Label(t, NSMakeRect(44, y, 300, 18), NO, NO, NO)]; y -= 22; } return v;
}
- (void)select:(NSString *)n
{
	if (!panes) panes = [NSMutableDictionary dictionary]; NSView *v = panes[n]; if (!v) { v = [self paneNamed: n]; panes[n] = v; }
	NSRect f = window.frame; window.contentView = v; window.title = n; [window setContentSize: v.frame.size]; NSRect g = window.frame; [window setFrameOrigin: NSMakePoint(f.origin.x, NSMaxY(f) - NSHeight(g))]; window.toolbar.selectedItemIdentifier = n;
}
- (void)paneClicked:(NSToolbarItem *)i { [self select: i.itemIdentifier]; }
- (NSArray *)toolbarDefaultItemIdentifiers:(NSToolbar *)t { return @[ kPaneIDs[0], kPaneIDs[1], kPaneIDs[2], kPaneIDs[3] ]; }
- (NSArray *)toolbarAllowedItemIdentifiers:(NSToolbar *)t { return [self toolbarDefaultItemIdentifiers: t]; }
- (NSArray *)toolbarSelectableItemIdentifiers:(NSToolbar *)t { return [self toolbarDefaultItemIdentifiers: t]; }
- (NSToolbarItem *)toolbar:(NSToolbar *)t itemForItemIdentifier:(NSString *)ident willBeInsertedIntoToolbar:(BOOL)f
{
	NSToolbarItem *it = [[NSToolbarItem alloc] initWithItemIdentifier: ident]; it.label = ident; it.target = self; it.action = @selector(paneClicked:);
	NSString *sym = [ident isEqualToString: @"General"] ? @"gearshape" : [ident isEqualToString: @"Tags"] ? @"tag" : [ident isEqualToString: @"Sidebar"] ? @"sidebar.left" : @"gearshape.2"; NSImage *im = FCSymbol(sym, 20, 0); [im setTemplate: YES]; it.image = im; return it;
}
@end
void FCShowSettings(void)
{
	static FCSettings *h; if (h) { [h->window makeKeyAndOrderFront: nil]; return; } h = [FCSettings new];
	h->window = [[NSWindow alloc] initWithContentRect: NSMakeRect(300, 300, 440, 250) styleMask: NSWindowStyleMaskTitled | NSWindowStyleMaskClosable backing: NSBackingStoreBuffered defer: NO]; h->window.releasedWhenClosed = NO;
	NSToolbar *tb = [[NSToolbar alloc] initWithIdentifier: @"FinderSettings"]; tb.delegate = h; tb.displayMode = NSToolbarDisplayModeIconAndLabel; h->window.toolbar = tb; h->window.toolbarStyle = NSWindowToolbarStylePreference;
	[h select: @"General"]; [h->window makeKeyAndOrderFront: nil];
}
