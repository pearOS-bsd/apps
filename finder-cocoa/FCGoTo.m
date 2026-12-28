/* Go > Go to Folder, Go > Connect to Server and Go > Recent Folders.  Panels of our own, not NSAlert: runModal gives no answer on pearOS (FCConfirmPanel, FCFileOps.m).
 * Go to Folder: Apple's sheet is a 460 x 183 window with one field ("Go to Folder") and a list of the folders that complete what is typed; Tab completes, Return goes, Escape closes
 * (Mac VM 26.7.2, FINDER-PARITY.md).  Connect to Server: Apple's window is 486 x 234 (com.apple.finder FXConnectToBounds), "Server Address:", "Favorite Servers:", + / - buttons, Browse, Connect;
 * the last address is FXConnectToLastURL.  Recent Folders: com.apple.finder FXRecentFolders, an array of { name, file-bookmark }, newest first, at most 10. */
#import "FCCommon.h"
#import "FCBrowser.h"
#import "FCVirtual.h"
#include <unistd.h>
#include <sys/wait.h>

extern void FCRememberRecentFolder(NSString *path); extern NSImage *FCSymbol(NSString *name, CGFloat size, CGFloat grey);
static NSString *Abbrev(NSString *p) { NSString *h = NSHomeDirectory(); if ([p isEqualToString: h]) return @"~"; return [p hasPrefix: [h stringByAppendingString: @"/"]] ? [@"~" stringByAppendingString: [p substringFromIndex: h.length]] : p; }

/* ---- Recent Folders ---- */
void FCRememberRecentFolder(NSString *path)
{
	if (!path.length || FCIsVirtualPath(path) || ![[NSFileManager defaultManager] fileExistsAtPath: path]) return;
	NSArray *old = CFBridgingRelease(CFPreferencesCopyAppValue(CFSTR("FXRecentFolders"), CFSTR("com.apple.finder"))); NSMutableArray *a = [NSMutableArray array];
	NSData *bm = [[NSURL fileURLWithPath: path] bookmarkDataWithOptions: 0 includingResourceValuesForKeys: nil relativeToURL: nil error: NULL]; if (!bm) return;
	[a addObject: @{ @"name": path.lastPathComponent.length ? path.lastPathComponent : @"Macintosh HD", @"file-bookmark": bm }];
	for (NSDictionary *d in [old isKindOfClass: [NSArray class]] ? old : @[]) { if (a.count >= 10) break; NSURL *u = [NSURL URLByResolvingBookmarkData: d[@"file-bookmark"] options: 0 relativeToURL: nil bookmarkDataIsStale: NULL error: NULL]; if (u && ![u.path isEqualToString: path]) [a addObject: d]; }
	CFPreferencesSetAppValue(CFSTR("FXRecentFolders"), (__bridge CFPropertyListRef)a, CFSTR("com.apple.finder")); CFPreferencesAppSynchronize(CFSTR("com.apple.finder"));
}
void FCFillRecentFoldersMenu(NSMenu *m, id target, SEL action)
{
	[m removeAllItems]; NSArray *a = CFBridgingRelease(CFPreferencesCopyAppValue(CFSTR("FXRecentFolders"), CFSTR("com.apple.finder")));
	for (NSDictionary *d in [a isKindOfClass: [NSArray class]] ? a : @[]) { NSURL *u = [NSURL URLByResolvingBookmarkData: d[@"file-bookmark"] options: 0 relativeToURL: nil bookmarkDataIsStale: NULL error: NULL]; if (!u) continue; NSMenuItem *i = [m addItemWithTitle: d[@"name"] action: action keyEquivalent: @""]; i.target = target; i.representedObject = u.path; }
	if (!m.numberOfItems) { NSMenuItem *i = [m addItemWithTitle: @"Clear Menu" action: NULL keyEquivalent: @""]; (void)i; }
	else { [m addItem: [NSMenuItem separatorItem]]; NSMenuItem *c = [m addItemWithTitle: @"Clear Menu" action: @selector(cmdClearRecentFolders:) keyEquivalent: @""]; c.target = target; }
}

/* ---- Go to Folder ---- */
@interface FCGoToController : NSObject <NSTextFieldDelegate, FCParityTextDelegate>
@property (strong) NSPanel *panel; @property (strong) NSTextField *field, *error; @property (strong) NSMutableArray<NSButton *> *rows;
@end
@implementation FCGoToController
- (void)show
{
	if (!self.panel) {
		NSPanel *p = [[NSPanel alloc] initWithContentRect: NSMakeRect(0, 0, 460, 183) styleMask: NSWindowStyleMaskTitled | NSWindowStyleMaskClosable backing: NSBackingStoreBuffered defer: NO]; p.title = @"Go to Folder"; p.releasedWhenClosed = NO; p.hidesOnDeactivate = NO; self.panel = p;
		NSView *v = [[NSView alloc] initWithFrame: NSMakeRect(0, 0, 460, 183)]; p.contentView = v;
		NSTextField *l = [NSTextField labelWithString: @"Go to the folder:"]; l.font = [NSFont systemFontOfSize: 13]; l.frame = NSMakeRect(18, 146, 300, 18); [v addSubview: l];
		self.field = [[NSTextField alloc] initWithFrame: NSMakeRect(18, 112, 424, 26)]; self.field.delegate = self; self.field.font = [NSFont systemFontOfSize: 14]; [self.field setValue: @"Go to Folder" forKey: @"placeholderString"]; [v addSubview: self.field];
		self.error = [NSTextField labelWithString: @""]; self.error.font = [NSFont systemFontOfSize: 11]; self.error.textColor = NSColor.systemRedColor; self.error.frame = NSMakeRect(20, 92, 420, 16); [v addSubview: self.error];
		self.rows = [NSMutableArray array];
		NSButton *cancel = [NSButton buttonWithTitle: @"Cancel" target: self action: @selector(cancel:)]; cancel.frame = NSMakeRect(268, 8, 82, 24); [v addSubview: cancel];
		NSButton *go = [NSButton buttonWithTitle: @"Go" target: self action: @selector(go:)]; go.frame = NSMakeRect(358, 8, 84, 24); [v addSubview: go];
	}
	NSWindow *w = [FCBrowser frontBrowser].window; NSRect f = w ? w.frame : NSScreen.mainScreen.frame; [self.panel setFrameTopLeftPoint: NSMakePoint(NSMidX(f) - 230, NSMaxY(f) - 100)];
	self.field.stringValue = @""; self.error.stringValue = @""; [self refreshRows]; [NSApp activateIgnoringOtherApps: YES]; [self.panel makeKeyAndOrderFront: nil]; [self.panel makeFirstResponder: self.field];
}
- (NSArray<NSString *> *)completions
{
	NSString *t = self.field.stringValue; if (!t.length) return @[]; NSString *full = t.stringByExpandingTildeInPath; BOOL endsSlash = [t hasSuffix: @"/"]; NSString *dir = endsSlash ? full : full.stringByDeletingLastPathComponent, *part = endsSlash ? @"" : full.lastPathComponent;
	if (![full hasPrefix: @"/"]) return @[]; NSMutableArray *a = [NSMutableArray array];
	for (NSString *n in [[[NSFileManager defaultManager] contentsOfDirectoryAtPath: dir error: NULL] sortedArrayUsingSelector: @selector(localizedStandardCompare:)]) {
		if ([n hasPrefix: @"."] && ![part hasPrefix: @"."]) continue; if (part.length && ![n hasPrefix: part]) continue; NSString *p = [dir stringByAppendingPathComponent: n]; BOOL d = NO; if ([[NSFileManager defaultManager] fileExistsAtPath: p isDirectory: &d] && d) [a addObject: p];
	}
	return a;
}
/* the rows are made new each time and added to the panel: on pearOS a view that was hidden at its first commit stays blank when it is shown later (FCBrowser.m toggleStatusBar) */
- (void)refreshRows
{
	for (NSButton *b in self.rows) [b removeFromSuperview]; [self.rows removeAllObjects]; NSArray *c = [self completions];
	for (NSUInteger i = 0; i < c.count && i < 4; i++) { NSButton *b = [NSButton buttonWithTitle: Abbrev(c[i]) target: self action: @selector(pick:)]; b.bordered = NO; b.font = [NSFont systemFontOfSize: 12]; b.frame = NSMakeRect(18, 66 - i * 20, 424, 18); b.identifier = c[i]; [self.panel.contentView addSubview: b]; [self.rows addObject: b]; }
}
- (void)controlTextDidChange:(NSNotification *)n { self.error.stringValue = @""; [self refreshRows]; }
- (void)pick:(NSButton *)b { self.field.stringValue = [Abbrev(b.identifier) stringByAppendingString: @"/"]; [self refreshRows]; [self.panel makeFirstResponder: self.field]; }
- (BOOL)control:(NSControl *)c textView:(NSTextView *)tv doCommandBySelector:(SEL)sel
{
	if (sel == @selector(insertTab:)) { NSArray *a = [self completions]; if (a.count) { NSString *p = a.count == 1 ? [a[0] stringByAppendingString: @"/"] : a[0]; self.field.stringValue = Abbrev([p hasSuffix: @"/"] ? p : p); [self refreshRows]; } return YES; }
	if (sel == @selector(insertNewline:)) { [self go: nil]; return YES; } if (sel == @selector(cancelOperation:)) { [self cancel: nil]; return YES; } return NO;
}
- (void)cancel:(id)s { FCDebug(@"go to folder: cancel (panel visible %d, key %d)", self.panel.isVisible, self.panel.isKeyWindow); [self.panel orderOut: nil]; FCDebug(@"go to folder: ordered out (visible %d)", self.panel.isVisible); }        /* the e2e (s24) reads these two lines: Escape reached the panel or not, and the panel left or not */
- (void)go:(id)s
{
	NSString *p = self.field.stringValue.stringByExpandingTildeInPath; BOOL d = NO; if (p.length && [[NSFileManager defaultManager] fileExistsAtPath: p isDirectory: &d]) { [self.panel orderOut: nil]; [[FCController shared] goToPath: d ? p : p.stringByDeletingLastPathComponent selecting: d ? nil : p]; return; }
	self.error.stringValue = @"The folder can’t be found."; FCDebug(@"go to folder: '%@' not found", p);
}
@end
void FCShowGoToFolder(void) { static FCGoToController *c; if (!c) c = [FCGoToController new]; [c show]; }

/* ---- Connect to Server ---- */
/* The lists of servers are Launch Services shared file lists, as the real Finder keeps them (Mac VM 26.7.2, ~/Library/Application Support/com.apple.sharedfilelist/): FavoriteServers.sfl4 (the "Favorite Servers" of the window, + and - buttons) and
 * RecentServers.sfl4 (the address field's pop-up, "Clear Recent Servers…", at most 10).  An .sfl4 file is a keyed archive of { items: [ { visibility, CustomItemProperties, Name (the URL), Bookmark, uuid } ], properties }. */
static NSString *SFLPath(NSString *name) { return [NSHomeDirectory() stringByAppendingPathComponent: [@"Library/Application Support/com.apple.sharedfilelist/com.apple.LSSharedFileList." stringByAppendingString: name]]; }
static NSMutableArray<NSDictionary *> *SFLRead(NSString *name)
{
	NSData *d = [NSData dataWithContentsOfFile: SFLPath(name)]; if (!d.length) return [NSMutableArray array]; id root = nil;
	@try { root = [NSKeyedUnarchiver unarchiveObjectWithData: d]; } @catch (id e) { root = nil; }
	if (![root isKindOfClass: [NSDictionary class]]) { root = CFBridgingRelease(CFPropertyListCreateWithData(NULL, (__bridge CFDataRef)d, 0, NULL, NULL)); }
	NSArray *items = [root isKindOfClass: [NSDictionary class]] ? root[@"items"] : nil; NSMutableArray *out = [NSMutableArray array]; for (id i in [items isKindOfClass: [NSArray class]] ? items : @[]) if ([i isKindOfClass: [NSDictionary class]] && [i[@"Name"] length]) [out addObject: i]; return out;
}
static void SFLWrite(NSString *name, NSArray<NSDictionary *> *items, NSDictionary *props)
{
	NSDictionary *root = @{ @"items": items, @"properties": props ?: @{} }; NSData *d = nil; @try { d = [NSKeyedArchiver archivedDataWithRootObject: root requiringSecureCoding: NO error: NULL]; } @catch (id e) { d = nil; }
	if (!d.length) { d = CFBridgingRelease(CFPropertyListCreateData(NULL, (__bridge CFPropertyListRef)root, kCFPropertyListBinaryFormat_v1_0, 0, NULL)); FCDebug(@"sfl: the keyed archive failed, plain property list for %@ (%lu bytes)", name, (unsigned long)d.length); }
	NSString *p = SFLPath(name); [[NSFileManager defaultManager] createDirectoryAtPath: p.stringByDeletingLastPathComponent withIntermediateDirectories: YES attributes: nil error: NULL]; [d writeToFile: p atomically: YES];
}
static NSString *NewUUID(void) { CFUUIDRef u = CFUUIDCreate(NULL); NSString *r = CFBridgingRelease(CFUUIDCreateString(NULL, u)); CFRelease(u); return [NSString stringWithFormat: @"%@", r]; }
static NSDictionary *SFLItem(NSString *url, BOOL recent)
{
	NSData *bm = nil; NSURL *u = [NSURL URLWithString: url]; if (u) bm = [u bookmarkDataWithOptions: 0 includingResourceValuesForKeys: nil relativeToURL: nil error: NULL];
	return @{ @"visibility": @0, @"CustomItemProperties": recent ? @{ @"com.apple.LSSharedFileList.OverrideIcon.OSType": @"srvr" } : @{}, @"Name": url, @"Bookmark": bm ?: [NSData data], @"uuid": NewUUID() };
}
NSArray<NSString *> *FCFavoriteServers(void) { return [SFLRead(@"FavoriteServers.sfl4") valueForKey: @"Name"]; }
NSArray<NSString *> *FCRecentServers(void) { return [SFLRead(@"RecentServers.sfl4") valueForKey: @"Name"]; }
void FCAddFavoriteServer(NSString *url) { NSMutableArray *a = SFLRead(@"FavoriteServers.sfl4"); for (NSDictionary *d in a) if ([d[@"Name"] isEqualToString: url]) return; [a addObject: SFLItem(url, NO)]; SFLWrite(@"FavoriteServers.sfl4", a, @{ @"com.apple.LSSharedFileList.ForceTemplateIcons": @NO }); }
void FCRemoveFavoriteServer(NSString *url) { NSMutableArray *a = SFLRead(@"FavoriteServers.sfl4"); for (NSDictionary *d in [a copy]) if ([d[@"Name"] isEqualToString: url]) [a removeObject: d]; SFLWrite(@"FavoriteServers.sfl4", a, @{ @"com.apple.LSSharedFileList.ForceTemplateIcons": @NO }); }
static void RememberServer(NSString *url)
{
	NSMutableArray *a = SFLRead(@"RecentServers.sfl4"); for (NSDictionary *d in [a copy]) if ([d[@"Name"] isEqualToString: url]) [a removeObject: d]; [a insertObject: SFLItem(url, YES) atIndex: 0]; while (a.count > 10) [a removeLastObject];
	SFLWrite(@"RecentServers.sfl4", a, @{ @"com.apple.LSSharedFileList.MaxAmount": @10 });
}
static void ClearRecentServers(void) { SFLWrite(@"RecentServers.sfl4", @[], @{ @"com.apple.LSSharedFileList.MaxAmount": @10 }); }

/* the list of favorite servers: alternating rows 19 high with a server icon and the URL, one selected at most */
@interface FCServerList : NSView { @public NSArray<NSString *> *urls; NSInteger selected; __weak id target; SEL action; } @end
@implementation FCServerList
- (BOOL)isFlipped { return YES; }
- (void)drawRect:(NSRect)r
{
	[NSColor.textBackgroundColor setFill]; NSRectFill(self.bounds); NSInteger rows = (NSInteger)ceil(NSHeight(self.bounds) / 19);
	for (NSInteger i = 0; i < rows; i++) {
		NSRect rr = NSMakeRect(0, i * 19, NSWidth(self.bounds), 19); BOOL sel = i == selected && i < (NSInteger)urls.count;
		if (sel) { [NSColor.selectedContentBackgroundColor setFill]; NSRectFill(rr); } else if (i % 2) { [[NSColor colorWithWhite: 0.5 alpha: 0.08] setFill]; NSRectFill(rr); }
		if (i < (NSInteger)urls.count) [urls[i] drawAtPoint: NSMakePoint(36, i * 19 + 2) withAttributes: @{ NSFontAttributeName: [NSFont systemFontOfSize: 12], NSForegroundColorAttributeName: sel ? NSColor.alternateSelectedControlTextColor : NSColor.labelColor }];
	}
	[[NSColor colorWithWhite: 0.5 alpha: 0.5] setStroke]; NSFrameRect(self.bounds);
}
- (void)mouseDown:(NSEvent *)e { NSPoint p = [self convertPoint: e.locationInWindow fromView: nil]; NSInteger i = (NSInteger)(p.y / 19); selected = i < (NSInteger)urls.count ? i : -1; [self setNeedsDisplay: YES]; SEL a = e.clickCount == 2 && selected >= 0 ? @selector(serverDoubleClicked:) : action; if ([target respondsToSelector: a]) [target performSelector: a withObject: self]; }
@end

@interface FCConnectController : NSObject <NSTextFieldDelegate, FCParityTextDelegate, NSMenuDelegate>
@property (strong) NSWindow *window; @property (strong) NSTextField *address, *status; @property (strong) NSButton *connect, *plus, *minus; @property (strong) FCServerList *list; 
@end
@implementation FCConnectController
- (BOOL)control:(NSControl *)c textView:(NSTextView *)tv doCommandBySelector:(SEL)sel { if (sel == @selector(insertNewline:)) { [self connect: nil]; return YES; } if (sel == @selector(cancelOperation:)) { [self.window orderOut: nil]; return YES; } return NO; }
- (void)show
{
	if (!self.window) {
		/* 486 x 234 with the title bar (FXConnectToBounds): the content is 486 x 206; the places are those of the real window (Mac VM 26.7.2) */
		NSWindow *w = [[NSWindow alloc] initWithContentRect: NSMakeRect(0, 0, 486, 206) styleMask: NSWindowStyleMaskTitled | NSWindowStyleMaskClosable backing: NSBackingStoreBuffered defer: NO]; w.title = @"Connect to Server"; w.releasedWhenClosed = NO; self.window = w; NSView *v = [[NSView alloc] initWithFrame: NSMakeRect(0, 0, 486, 206)]; w.contentView = v;
		self.address = [[NSTextField alloc] initWithFrame: NSMakeRect(20, 157, 446, 26)]; self.address.delegate = self; [self.address setValue: @"Server Address" forKey: @"placeholderString"]; [v addSubview: self.address];
		NSPopUpButton *rp = [[NSPopUpButton alloc] initWithFrame: NSMakeRect(436, 158, 28, 24) pullsDown: YES]; rp.bordered = NO; [rp addItemWithTitle: @""]; rp.menu.title = @"recents"; rp.menu.delegate = self; [v addSubview: rp];
		NSTextField *f = [NSTextField labelWithString: @"Favorite Servers:"]; f.font = [NSFont systemFontOfSize: 11]; f.frame = NSMakeRect(20, 130, 200, 16); [v addSubview: f];
		self.list = [[FCServerList alloc] initWithFrame: NSMakeRect(20, 53, 446, 72)]; self.list->target = self; self.list->action = @selector(serverClicked:); self.list->selected = -1; [v addSubview: self.list];
		self.status = [NSTextField labelWithString: @""]; self.status.font = [NSFont systemFontOfSize: 11]; self.status.textColor = NSColor.systemRedColor; self.status.frame = NSMakeRect(20, 30, 446, 20); [self.status setValue: @YES forKey: @"usesSingleLineMode"]; [v addSubview: self.status];
		extern NSButton *FCMakePlainButton(NSString *, id, SEL); self.plus = FCMakePlainButton(@"+", self, @selector(addFavorite:)); self.plus.frame = NSMakeRect(20, 20, 26, 24); [v addSubview: self.plus];
		self.minus = FCMakePlainButton(@"−", self, @selector(removeFavorite:)); self.minus.frame = NSMakeRect(46, 20, 26, 24); [v addSubview: self.minus];
		NSPopUpButton *gear = [[NSPopUpButton alloc] initWithFrame: NSMakeRect(72, 20, 54, 24) pullsDown: YES]; [gear addItemWithTitle: @""]; { NSMenuItem *gi = gear.menu.itemArray.firstObject; gi.image = FCSymbol(@"ellipsis.circle", 14, 40); } NSMenuItem *ci = [gear.menu addItemWithTitle: @"Clear Recent Servers…" action: @selector(clearRecents:) keyEquivalent: @""]; ci.target = self; [v addSubview: gear];
		NSButton *help = [NSButton buttonWithTitle: @"?" target: nil action: NULL]; help.frame = NSMakeRect(130, 20, 28, 24); [v addSubview: help];
		NSButton *browse = [NSButton buttonWithTitle: @"Browse" target: self action: @selector(browse:)]; browse.frame = NSMakeRect(300, 20, 82, 28); [v addSubview: browse];
		extern NSButton *FCMakeAccentButton(NSString *, id, SEL); self.connect = FCMakeAccentButton(@"Connect", self, @selector(connect:)); self.connect.frame = NSMakeRect(386, 20, 82, 28); [v addSubview: self.connect];
	}
	id last = CFBridgingRelease(CFPreferencesCopyAppValue(CFSTR("FXConnectToLastURL"), CFSTR("com.apple.finder"))); self.address.stringValue = [last isKindOfClass: [NSString class]] ? last : @""; self.status.stringValue = @""; [self reloadList];
	[self.window center]; [NSApp activateIgnoringOtherApps: YES]; [self.window makeKeyAndOrderFront: nil]; [self.window makeFirstResponder: self.address];
}
- (void)reloadList { self.list->urls = FCFavoriteServers(); self.list->selected = -1; [self.list setNeedsDisplay: YES]; [self updateButtons]; }
- (void)updateButtons { NSString *t = [self.address.stringValue stringByTrimmingCharactersInSet: NSCharacterSet.whitespaceAndNewlineCharacterSet]; self.plus.enabled = t.length && ![self.list->urls containsObject: t]; self.minus.enabled = self.list->selected >= 0; self.connect.enabled = t.length > 0; [self.plus setNeedsDisplay: YES]; [self.minus setNeedsDisplay: YES]; [self.connect setNeedsDisplay: YES]; }
- (void)controlTextDidChange:(NSNotification *)n { [self updateButtons]; }
- (void)serverClicked:(id)s { if (self.list->selected >= 0) self.address.stringValue = self.list->urls[self.list->selected]; [self updateButtons]; }
- (void)serverDoubleClicked:(id)s { [self serverClicked: s]; [self connect: nil]; }
- (void)addFavorite:(id)s { NSString *t = [self.address.stringValue stringByTrimmingCharactersInSet: NSCharacterSet.whitespaceAndNewlineCharacterSet]; if (!t.length) return; FCAddFavoriteServer(t); [self reloadList]; }
- (void)removeFavorite:(id)s { if (self.list->selected < 0) return; FCRemoveFavoriteServer(self.list->urls[self.list->selected]); [self reloadList]; }
- (void)clearRecents:(id)s { ClearRecentServers(); }
- (BOOL)validateMenuItem:(NSMenuItem *)i { return i.action != @selector(clearRecents:) || FCRecentServers().count > 0; }
/* the recents pop-up and the gear menu are pull-down buttons: their menus are filled when they open */
- (void)menuNeedsUpdate:(NSMenu *)m
{
	if ([m.title isEqualToString: @"recents"]) { while (m.numberOfItems > 1) [m removeItem: m.itemArray.lastObject]; for (NSString *u in FCRecentServers()) { NSMenuItem *i = [m addItemWithTitle: u action: @selector(pickRecent:) keyEquivalent: @""]; i.target = self; } if (m.numberOfItems == 1) [m addItemWithTitle: @"No Recent Servers" action: NULL keyEquivalent: @""]; }
}
- (void)pickRecent:(NSMenuItem *)i { self.address.stringValue = i.title; [self updateButtons]; }
- (void)browse:(id)s { [self.window orderOut: nil]; [[FCController shared] goToPath: FCPathNetwork selecting: nil]; }
- (void)connect:(id)s
{
	NSString *t = [self.address.stringValue stringByTrimmingCharactersInSet: NSCharacterSet.whitespaceAndNewlineCharacterSet]; if (!t.length) return; if ([t rangeOfString: @"://"].location == NSNotFound) t = [@"smb://" stringByAppendingString: t];
	NSURL *u = [NSURL URLWithString: t]; NSString *sc = u.scheme.lowercaseString; if (!u.host.length && ![sc isEqualToString: @"file"]) { self.status.stringValue = @"The server address is not valid."; return; }
	CFPreferencesSetAppValue(CFSTR("FXConnectToLastURL"), (__bridge CFStringRef)t, CFSTR("com.apple.finder")); CFPreferencesAppSynchronize(CFSTR("com.apple.finder")); RememberServer(t);
	if ([@[ @"smb", @"cifs", @"nfs" ] containsObject: sc]) {
		/* the file systems are FreeBSD's: mount_smbfs / mount_nfs onto /Volumes/<share> (the real Finder uses NetFS and mounts under /Volumes the same way) */
		NSString *share = u.path.length > 1 ? [u.path.lastPathComponent copy] : u.host, *mp = [@"/Volumes" stringByAppendingPathComponent: share]; [[NSFileManager defaultManager] createDirectoryAtPath: mp withIntermediateDirectories: YES attributes: nil error: NULL];
		NSString *prog = [sc isEqualToString: @"nfs"] ? @"/usr/libexec/pearos/bsd/mount_nfs" : @"/usr/sbin/mount_smbfs", *src = [sc isEqualToString: @"nfs"] ? [NSString stringWithFormat: @"%@:%@", u.host, u.path.length ? u.path : @"/"] : [NSString stringWithFormat: @"//%@%@%@", u.user ? [u.user stringByAppendingString: @"@"] : @"guest@", u.host, u.path];
		pid_t pid = fork(); if (pid == 0) { execl(prog.UTF8String, prog.UTF8String, "-N", src.UTF8String, mp.UTF8String, (char *)NULL); _exit(127); } int st = 0; if (pid > 0) waitpid(pid, &st, 0);
		if (pid > 0 && WIFEXITED(st) && WEXITSTATUS(st) == 0) { [self.window orderOut: nil]; [[FCController shared] goToPath: mp selecting: nil]; return; }
		self.status.stringValue = [NSString stringWithFormat: @"There was a problem connecting to the server “%@”. The server may not exist or it is unavailable at this time. Check the server name or IP address, check your network connection, and then try again.", u.host]; return;
	}
	[[NSWorkspace sharedWorkspace] openURL: u]; [self.window orderOut: nil];       /* afp, vnc, ftp, http: the application that Launch Services knows for the scheme */
}
@end
void FCShowConnectToServer(void) { static FCConnectController *c; if (!c) c = [FCConnectController new]; [c show]; }
