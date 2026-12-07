/* Go > Go to Folder, Go > Connect to Server and Go > Recent Folders.  Panels of our own, not NSAlert: runModal gives no answer on pearOS (FCConfirmPanel, FCFileOps.m).
 * Go to Folder: Apple's sheet is a 460 x 183 window with one field ("Go to Folder") and a list of the folders that complete what is typed; Tab completes, Return goes, Escape closes
 * (Mac VM 26.7.2, FINDER-PARITY.md).  Connect to Server: Apple's window is 486 x 234 (com.apple.finder FXConnectToBounds), "Server Address:", "Favorite Servers:", + / - buttons, Browse, Connect;
 * the last address is FXConnectToLastURL.  Recent Folders: com.apple.finder FXRecentFolders, an array of { name, file-bookmark }, newest first, at most 10. */
#import "FCCommon.h"
#import "FCBrowser.h"
#import "FCVirtual.h"
#include <unistd.h>
#include <sys/wait.h>

extern void FCRememberRecentFolder(NSString *path);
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
- (void)cancel:(id)s { [self.panel orderOut: nil]; }
- (void)go:(id)s
{
	NSString *p = self.field.stringValue.stringByExpandingTildeInPath; BOOL d = NO; if (p.length && [[NSFileManager defaultManager] fileExistsAtPath: p isDirectory: &d]) { [self.panel orderOut: nil]; [[FCController shared] goToPath: d ? p : p.stringByDeletingLastPathComponent selecting: d ? nil : p]; return; }
	self.error.stringValue = @"The folder can’t be found.";
}
@end
void FCShowGoToFolder(void) { static FCGoToController *c; if (!c) c = [FCGoToController new]; [c show]; }

/* ---- Connect to Server ---- */
@interface FCConnectController : NSObject <NSTextFieldDelegate, FCParityTextDelegate>
@property (strong) NSWindow *window; @property (strong) NSTextField *address, *status; @property (strong) NSButton *connect;
@end
@implementation FCConnectController
- (BOOL)control:(NSControl *)c textView:(NSTextView *)tv doCommandBySelector:(SEL)sel { if (sel == @selector(insertNewline:)) { [self connect: nil]; return YES; } if (sel == @selector(cancelOperation:)) { [self.window orderOut: nil]; return YES; } return NO; }
- (void)show
{
	if (!self.window) {
		NSWindow *w = [[NSWindow alloc] initWithContentRect: NSMakeRect(0, 0, 486, 234) styleMask: NSWindowStyleMaskTitled | NSWindowStyleMaskClosable backing: NSBackingStoreBuffered defer: NO]; w.title = @"Connect to Server"; w.releasedWhenClosed = NO; self.window = w; NSView *v = [[NSView alloc] initWithFrame: NSMakeRect(0, 0, 486, 234)]; w.contentView = v;
		NSTextField *l = [NSTextField labelWithString: @"Server Address:"]; l.font = [NSFont systemFontOfSize: 13]; l.frame = NSMakeRect(20, 198, 200, 18); [v addSubview: l];
		self.address = [[NSTextField alloc] initWithFrame: NSMakeRect(20, 168, 446, 26)]; self.address.delegate = self; [self.address setValue: @"smb://server/share" forKey: @"placeholderString"]; [v addSubview: self.address];
		NSTextField *f = [NSTextField labelWithString: @"Favorite Servers:"]; f.font = [NSFont systemFontOfSize: 11]; f.frame = NSMakeRect(20, 146, 200, 16); [v addSubview: f];
		NSBox *box = [[NSBox alloc] initWithFrame: NSMakeRect(20, 52, 446, 90)]; box.boxType = NSBoxSeparator; box.frame = NSMakeRect(20, 51, 446, 1); [v addSubview: box];
		self.status = [NSTextField labelWithString: @""]; self.status.font = [NSFont systemFontOfSize: 11]; self.status.textColor = NSColor.systemRedColor; self.status.frame = NSMakeRect(20, 100, 446, 40); [self.status setValue: @YES forKey: @"usesSingleLineMode"]; [v addSubview: self.status];
		NSButton *browse = [NSButton buttonWithTitle: @"Browse" target: self action: @selector(browse:)]; browse.frame = NSMakeRect(302, 12, 82, 28); [v addSubview: browse];
		self.connect = [NSButton buttonWithTitle: @"Connect" target: self action: @selector(connect:)]; self.connect.frame = NSMakeRect(388, 12, 82, 28); [v addSubview: self.connect];
	}
	id last = CFBridgingRelease(CFPreferencesCopyAppValue(CFSTR("FXConnectToLastURL"), CFSTR("com.apple.finder"))); self.address.stringValue = [last isKindOfClass: [NSString class]] ? last : @""; self.status.stringValue = @"";
	[self.window center]; [NSApp activateIgnoringOtherApps: YES]; [self.window makeKeyAndOrderFront: nil]; [self.window makeFirstResponder: self.address];
}
- (void)browse:(id)s { [self.window orderOut: nil]; [[FCController shared] goToPath: FCPathNetwork selecting: nil]; }
- (void)connect:(id)s
{
	NSString *t = [self.address.stringValue stringByTrimmingCharactersInSet: NSCharacterSet.whitespaceAndNewlineCharacterSet]; if (!t.length) return; if ([t rangeOfString: @"://"].location == NSNotFound) t = [@"smb://" stringByAppendingString: t];
	NSURL *u = [NSURL URLWithString: t]; NSString *sc = u.scheme.lowercaseString; if (!u.host.length && ![sc isEqualToString: @"file"]) { self.status.stringValue = @"The server address is not valid."; return; }
	CFPreferencesSetAppValue(CFSTR("FXConnectToLastURL"), (__bridge CFStringRef)t, CFSTR("com.apple.finder")); CFPreferencesAppSynchronize(CFSTR("com.apple.finder"));
	if ([@[ @"smb", @"cifs", @"nfs" ] containsObject: sc]) {
		/* the file systems are FreeBSD's: mount_smbfs / mount_nfs onto /Volumes/<share> (the real Finder uses NetFS and mounts under /Volumes the same way) */
		NSString *share = u.path.length > 1 ? [u.path.lastPathComponent copy] : u.host, *mp = [@"/Volumes" stringByAppendingPathComponent: share]; [[NSFileManager defaultManager] createDirectoryAtPath: mp withIntermediateDirectories: YES attributes: nil error: NULL];
		NSString *prog = [sc isEqualToString: @"nfs"] ? @"/sbin/mount_nfs" : @"/usr/sbin/mount_smbfs", *src = [sc isEqualToString: @"nfs"] ? [NSString stringWithFormat: @"%@:%@", u.host, u.path.length ? u.path : @"/"] : [NSString stringWithFormat: @"//%@%@%@", u.user ? [u.user stringByAppendingString: @"@"] : @"guest@", u.host, u.path];
		pid_t pid = fork(); if (pid == 0) { execl(prog.UTF8String, prog.UTF8String, "-N", src.UTF8String, mp.UTF8String, (char *)NULL); _exit(127); } int st = 0; if (pid > 0) waitpid(pid, &st, 0);
		if (pid > 0 && WIFEXITED(st) && WEXITSTATUS(st) == 0) { [self.window orderOut: nil]; [[FCController shared] goToPath: mp selecting: nil]; return; }
		self.status.stringValue = [NSString stringWithFormat: @"There was a problem connecting to the server “%@”. The server may not exist or it is unavailable at this time. Check the server name or IP address, check your network connection, and then try again.", u.host]; return;
	}
	[[NSWorkspace sharedWorkspace] openURL: u]; [self.window orderOut: nil];       /* afp, vnc, ftp, http: the application that Launch Services knows for the scheme */
}
@end
void FCShowConnectToServer(void) { static FCConnectController *c; if (!c) c = [FCConnectController new]; [c show]; }
