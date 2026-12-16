/* Archive Utility (com.apple.archiveutility) as a program on the Mac's AppKit: opens the archives the Finder hands to it (zip, cpio, tar,
 * tar.gz / tar.bz2, gz, bz2, Z), expands them next to the archive, and has the Settings window with the same pop-up buttons and preference keys
 * (dearchive-into-location, dearchive-move-after..., archive-format ...).  Expanding runs ditto(1), tar(1), gunzip(1) and bunzip2(1) as the original does.
 * Written for pearOS (docs/development/DEFAULT-APPS.md). */
#import <Cocoa/Cocoa.h>
#import <objc/runtime.h>

static NSUserDefaults *Prefs(void) { return NSUserDefaults.standardUserDefaults; }
static NSString *Sel(NSString *key, NSString *def) { return [Prefs() dictionaryForKey: key][@"Selection"] ?: def; }
static void SetSel(NSString *key, NSString *v) { [Prefs() setObject: @{ @"Selection": v } forKey: key]; }

@interface AUController : NSObject <NSApplicationDelegate>
@property (strong) NSWindow *settings; @property (strong) dispatch_queue_t queue;
@end

@implementation AUController
- (instancetype)init { self = [super init]; _queue = dispatch_queue_create("archiveutility", DISPATCH_QUEUE_SERIAL); return self; }
- (BOOL)run: (NSString *)tool args: (NSArray *)args cwd: (NSString *)cwd {
	NSTask *t = [NSTask new]; t.executableURL = [NSURL fileURLWithPath: tool]; t.arguments = args; if (cwd) t.currentDirectoryURL = [NSURL fileURLWithPath: cwd]; t.standardOutput = NSFileHandle.fileHandleWithNullDevice; t.standardError = NSFileHandle.fileHandleWithNullDevice;
	if (![t launchAndReturnError: nil]) return NO; [t waitUntilExit]; return t.terminationStatus == 0;
}
- (NSURL *)freeURL: (NSURL *)u { NSFileManager *fm = NSFileManager.defaultManager; if (![fm fileExistsAtPath: u.path]) return u; NSString *base = u.URLByDeletingPathExtension.lastPathComponent, *ext = u.pathExtension; NSURL *dir = u.URLByDeletingLastPathComponent;
	for (int i = 2; ; i++) { NSURL *c = [dir URLByAppendingPathComponent: ext.length ? [NSString stringWithFormat: @"%@ %d.%@", base, i, ext] : [NSString stringWithFormat: @"%@ %d", base, i]]; if (![fm fileExistsAtPath: c.path]) return c; } }
- (NSURL *)expand: (NSURL *)a {
	NSString *ext = a.pathExtension.lowercaseString, *name = a.lastPathComponent; NSURL *dir = a.URLByDeletingLastPathComponent; NSFileManager *fm = NSFileManager.defaultManager;
	if ([Sel(@"dearchive-into-location", @"UseSameFolder") isEqual: @"UseDesktop"]) dir = [fm URLsForDirectory: NSDesktopDirectory inDomains: NSUserDomainMask].firstObject;
	BOOL tar = [name.lowercaseString hasSuffix: @".tar.gz"] || [name.lowercaseString hasSuffix: @".tgz"] || [name.lowercaseString hasSuffix: @".tar.bz2"] || [name.lowercaseString hasSuffix: @".tbz2"] || [ext isEqual: @"tar"];
	NSString *stem = a.URLByDeletingPathExtension.lastPathComponent; if ([stem.lowercaseString hasSuffix: @".tar"]) stem = [stem substringToIndex: stem.length - 4];
	NSURL *tmp = [dir URLByAppendingPathComponent: [NSString stringWithFormat: @".Archive Utility %u", arc4random()]]; [fm createDirectoryAtURL: tmp withIntermediateDirectories: YES attributes: nil error: nil]; BOOL ok;
	if ([ext isEqual: @"zip"]) ok = [self run: @"/usr/bin/ditto" args: @[ @"-x", @"-k", a.path, tmp.path ] cwd: nil];
	else if ([ext isEqual: @"cpgz"]) ok = [self run: @"/usr/bin/ditto" args: @[ @"-x", a.path, tmp.path ] cwd: nil];
	else if (tar || [ext isEqual: @"cpio"]) ok = [self run: @"/usr/bin/tar" args: @[ @"-xf", a.path, @"-C", tmp.path ] cwd: nil];
	else if ([ext isEqual: @"gz"] || [ext isEqual: @"bz2"] || [ext isEqual: @"z"]) { NSURL *out = [tmp URLByAppendingPathComponent: stem]; ok = [self run: @"/bin/sh" args: @[ @"-c", [NSString stringWithFormat: @"%@ -c \"$1\" > \"$2\"", [ext isEqual: @"bz2"] ? @"/usr/bin/bunzip2" : @"/usr/bin/gunzip"], @"sh", a.path, out.path ] cwd: nil]; }
	else ok = NO;
	NSURL *result = nil;
	if (ok) { NSArray<NSURL *> *items = [fm contentsOfDirectoryAtURL: tmp includingPropertiesForKeys: nil options: NSDirectoryEnumerationSkipsHiddenFiles error: nil];
		// one top-level item: it goes next to the archive as it is; several: into a folder named after the archive (as the original does)
		if (items.count == 1) { result = [self freeURL: [dir URLByAppendingPathComponent: items[0].lastPathComponent]]; [fm moveItemAtURL: items[0] toURL: result error: nil]; [fm removeItemAtURL: tmp error: nil]; }
		else { result = [self freeURL: [dir URLByAppendingPathComponent: stem]]; [fm moveItemAtURL: tmp toURL: result error: nil]; } }
	else [fm removeItemAtURL: tmp error: nil];
	return result;
}
- (void)application: (NSApplication *)app openFiles: (NSArray<NSString *> *)files {
	dispatch_async(self.queue, ^{
		NSMutableArray *done = [NSMutableArray array]; BOOL failed = NO;
		for (NSString *f in files) { NSURL *a = [NSURL fileURLWithPath: f]; NSURL *r = [self expand: a];
			if (!r) { failed = YES; continue; } [done addObject: r];
			NSString *after = Sel(@"dearchive-move-after-location", @"UseSameFolder"), *mode = [Prefs() stringForKey: @"dearchive-move-after"] ?: @"none";
			if ([mode isEqual: @"trash"]) [NSFileManager.defaultManager trashItemAtURL: a resultingItemURL: nil error: nil]; else if ([mode isEqual: @"delete"]) [NSFileManager.defaultManager removeItemAtURL: a error: nil]; (void)after; }
		dispatch_async(dispatch_get_main_queue(), ^{
			if (failed) { NSAlert *al = [NSAlert new]; al.messageText = @"Unable to expand."; al.informativeText = @"The archive is not in a format that Archive Utility understands."; [al runModal]; }
			if (done.count && ([Prefs() objectForKey: @"dearchive-reveal-after"] ? [Prefs() boolForKey: @"dearchive-reveal-after"] : YES)) [NSWorkspace.sharedWorkspace activateFileViewerSelectingURLs: done];
			if (!NSApp.windows.count || ![NSApp.windows.firstObject isVisible]) [NSApp terminate: nil];
		});
	});
	[app replyToOpenOrPrint: NSApplicationDelegateReplySuccess];
}
- (BOOL)applicationShouldTerminateAfterLastWindowClosed: (NSApplication *)a { return NO; }
- (NSPopUpButton *)popup: (NSArray *)titles at: (NSRect)f key: (NSString *)key values: (NSArray *)vals dict: (BOOL)dict def: (NSString *)def {
	NSPopUpButton *p = [[NSPopUpButton alloc] initWithFrame: f pullsDown: NO]; [p addItemsWithTitles: titles]; p.target = self; p.action = @selector(popupChanged:); p.identifier = key;
	NSString *cur = dict ? Sel(key, def) : ([Prefs() stringForKey: key] ?: def); NSUInteger i = [vals indexOfObject: cur]; [p selectItemAtIndex: i == NSNotFound ? 0 : i]; objc_setAssociatedObject(p, "vals", @[ vals, @(dict) ], OBJC_ASSOCIATION_RETAIN); return p;
}
- (void)popupChanged: (NSPopUpButton *)p { NSArray *a = objc_getAssociatedObject(p, "vals"); NSString *v = a[0][p.indexOfSelectedItem]; if ([a[1] boolValue]) SetSel(p.identifier, v); else [Prefs() setObject: v forKey: p.identifier]; }
- (void)checkChanged: (NSButton *)b { [Prefs() setBool: b.state == NSControlStateValueOn forKey: b.identifier]; }
- (void)showSettings: (id)s {
	if (!self.settings) {
		NSWindow *w = [[NSWindow alloc] initWithContentRect: NSMakeRect(112, 162, 477, 293) styleMask: NSWindowStyleMaskTitled | NSWindowStyleMaskClosable backing: NSBackingStoreBuffered defer: NO]; w.title = @"Archive Utility Settings"; [w setFrameOrigin: NSMakePoint(112, 162)]; w.releasedWhenClosed = NO; NSView *v = w.contentView; CGFloat H = 321 - 28;
		void (^label)(NSString *, CGFloat) = ^(NSString *t, CGFloat y) { NSTextField *l = [NSTextField labelWithString: t]; l.alignment = NSTextAlignmentRight; l.frame = NSMakeRect(10, y, 150, 17); [v addSubview: l]; };
		label(@"Save expanded files:", H - 52); [v addSubview: [self popup: @[ @"into same directory as archive", @"on the Desktop" ] at: NSMakeRect(153, H - 56, 230, 25) key: @"dearchive-into-location" values: @[ @"UseSameFolder", @"UseDesktop" ] dict: YES def: @"UseSameFolder"]];
		label(@"After expanding:", H - 86); [v addSubview: [self popup: @[ @"leave archive alone", @"move archive to Trash", @"delete archive" ] at: NSMakeRect(153, H - 90, 170, 25) key: @"dearchive-move-after" values: @[ @"none", @"trash", @"delete" ] dict: NO def: @"none"]];
		NSButton *c1 = [NSButton checkboxWithTitle: @"Reveal expanded item(s) in Finder" target: self action: @selector(checkChanged:)]; c1.identifier = @"dearchive-reveal-after"; c1.frame = NSMakeRect(160, H - 118, 300, 18); c1.state = [Prefs() objectForKey: c1.identifier] ? ([Prefs() boolForKey: c1.identifier] ? NSControlStateValueOn : NSControlStateValueOff) : NSControlStateValueOn; [v addSubview: c1];
		NSButton *c2 = [NSButton checkboxWithTitle: @"Keep expanding if possible" target: self action: @selector(checkChanged:)]; c2.identifier = @"dearchive-recursively"; c2.frame = NSMakeRect(160, H - 140, 300, 18); c2.state = [Prefs() objectForKey: c2.identifier] ? ([Prefs() boolForKey: c2.identifier] ? NSControlStateValueOn : NSControlStateValueOff) : NSControlStateValueOn; [v addSubview: c2];
		NSBox *sep = [[NSBox alloc] initWithFrame: NSMakeRect(0, H - 158, 477, 1)]; sep.boxType = NSBoxSeparator; [v addSubview: sep];
		label(@"Save archives:", H - 193); [v addSubview: [self popup: @[ @"into same directory as files being archived" ] at: NSMakeRect(153, H - 197, 305, 25) key: @"archive-into-location" values: @[ @"UseSameFolder" ] dict: YES def: @"UseSameFolder"]];
		label(@"Use archive format:", H - 227); [v addSubview: [self popup: @[ @"compressed archive", @"zip" ] at: NSMakeRect(153, H - 231, 198, 25) key: @"archive-format" values: @[ @"cpgz", @"zip" ] dict: NO def: @"cpgz"]];
		label(@"After archiving:", H - 261); [v addSubview: [self popup: @[ @"leave files alone", @"move files to Trash" ] at: NSMakeRect(153, H - 265, 175, 25) key: @"archive-move-after" values: @[ @"none", @"trash" ] dict: NO def: @"none"]];
		NSButton *c3 = [NSButton checkboxWithTitle: @"Reveal archive in Finder" target: self action: @selector(checkChanged:)]; c3.identifier = @"archive-reveal-after"; c3.frame = NSMakeRect(160, H - 288, 300, 18); c3.state = [Prefs() boolForKey: c3.identifier] ? NSControlStateValueOn : NSControlStateValueOff; [v addSubview: c3];
		self.settings = w;
	}
	[self.settings makeKeyAndOrderFront: nil];
}
- (void)applicationDidFinishLaunching: (NSNotification *)n {}
@end

static NSMenuItem *Add(NSMenu *m, NSString *t, SEL a, NSString *k, NSEventModifierFlags f) { NSMenuItem *i = [m addItemWithTitle: t action: a keyEquivalent: k]; i.keyEquivalentModifierMask = f ?: NSEventModifierFlagCommand; return i; }
static NSMenu *Top(NSMenu *bar, NSString *t) { NSMenu *m = [[NSMenu alloc] initWithTitle: t]; [bar addItemWithTitle: t action: nil keyEquivalent: @""].submenu = m; return m; }
int main(void) {
	@autoreleasepool {
		NSApplication *app = [NSApplication sharedApplication]; AUController *c = [AUController new]; app.delegate = c; app.activationPolicy = NSApplicationActivationPolicyRegular;
		NSMenu *bar = [NSMenu new]; app.mainMenu = bar; NSMenu *a = Top(bar, @"Archive Utility");
		Add(a, @"About Archive Utility", @selector(orderFrontStandardAboutPanel:), @"", 0); [a addItem: NSMenuItem.separatorItem]; [Add(a, @"Settings…", @selector(showSettings:), @",", 0) setTarget: c]; [a addItem: NSMenuItem.separatorItem];
		NSMenu *sv = [[NSMenu alloc] initWithTitle: @"Services"]; [a addItemWithTitle: @"Services" action: nil keyEquivalent: @""].submenu = sv; app.servicesMenu = sv; [a addItem: NSMenuItem.separatorItem];
		Add(a, @"Hide Archive Utility", @selector(hide:), @"h", 0); Add(a, @"Hide Others", @selector(hideOtherApplications:), @"h", NSEventModifierFlagCommand | NSEventModifierFlagOption); Add(a, @"Show All", @selector(unhideAllApplications:), @"", 0); [a addItem: NSMenuItem.separatorItem]; Add(a, @"Quit Archive Utility", @selector(terminate:), @"q", 0);
		NSMenu *f = Top(bar, @"File"); Add(f, @"Close", @selector(performClose:), @"w", 0);
		NSMenu *e = Top(bar, @"Edit"); Add(e, @"Undo", @selector(undo:), @"z", 0); Add(e, @"Redo", @selector(redo:), @"z", NSEventModifierFlagCommand | NSEventModifierFlagShift); [e addItem: NSMenuItem.separatorItem]; Add(e, @"Cut", @selector(cut:), @"x", 0); Add(e, @"Copy", @selector(copy:), @"c", 0); Add(e, @"Paste", @selector(paste:), @"v", 0); Add(e, @"Select All", @selector(selectAll:), @"a", 0);
		NSMenu *w = Top(bar, @"Window"); Add(w, @"Minimize", @selector(performMiniaturize:), @"m", 0); Add(w, @"Zoom", @selector(performZoom:), @"", 0); [w addItem: NSMenuItem.separatorItem]; Add(w, @"Bring All to Front", @selector(arrangeInFront:), @"", 0); app.windowsMenu = w;
		[app run];
	}
	return 0;
}
