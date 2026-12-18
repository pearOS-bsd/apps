/* Installer (com.apple.installer 6.2.0 / 1359.120.1.700.1) on the Mac's AppKit and Security.  Measured on the Mac VM (macOS 26.7.2) with a package made by
 * pkgbuild: with no package the program shows the Open panel (888 x 448 at 196,95); with one it shows "Install <name>", 620 x 448 at (330,120), the step
 * list on the left (Introduction, Destination Select, Installation Type, Installation, Summary), the heading ("Welcome to the <name> Installer"), the
 * bordered text ("You will be guided through the steps necessary to install this software."), Go Back / Continue; Continue went to Installation Type
 * ("Standard Install on "Untitled"", "This will take 1 KB of space on your computer.", "Click Install to perform a standard installation of this software
 * on the disk "Untitled".", Change Install Location..., Go Back, Install).  The package is read with pkgutil --expand (PackageInfo / Distribution: title,
 * installKBytes); Install runs /usr/sbin/installer through Authorization Services and shows its progress.  Not measured, written from the names of the
 * steps only: Read Me and License pages (shown when the Distribution names them), the Summary wording, Change Install Location (not written: the button
 * is disabled), the Installer Log window.  Written for pearOS (docs/development/apps/installer.md). */
#import <Cocoa/Cocoa.h>
#import <Security/Security.h>
#import "../../common/QuickMenu.h"

@interface FView : NSView @end
@implementation FView - (BOOL)isFlipped { return YES; } @end

@interface IPkg : NSObject @property (copy) NSString *path, *title, *welcome, *readme, *license; @property (assign) long kbytes; @property (copy) NSString *tmp; @end
@implementation IPkg @end

static NSString *Run(NSString *tool, NSArray *args, int *rc) {
	NSTask *t = [NSTask new]; t.executableURL = [NSURL fileURLWithPath: tool]; t.arguments = args; NSPipe *p = [NSPipe pipe]; t.standardOutput = p; t.standardError = p; NSError *e = nil;
	if (![t launchAndReturnError: &e]) { if (rc) *rc = -1; return @""; } NSData *d = [p.fileHandleForReading readDataToEndOfFile]; [t waitUntilExit]; if (rc) *rc = t.terminationStatus; return [[NSString alloc] initWithData: d encoding: NSUTF8StringEncoding] ?: @"";
}
static NSString *TextOf(NSString *path) {
	if (!path) return nil; NSAttributedString *a = [[NSAttributedString alloc] initWithURL: [NSURL fileURLWithPath: path] options: @{} documentAttributes: nil error: nil]; return a.string;
}
static IPkg *ReadPackage(NSString *path) {
	IPkg *p = [IPkg new]; p.path = path; p.title = path.lastPathComponent.stringByDeletingPathExtension; NSString *tmp = [NSTemporaryDirectory() stringByAppendingPathComponent: [NSString stringWithFormat: @"installer-%u", arc4random()]]; p.tmp = tmp; int rc = 0;
	BOOL isDir = NO; [NSFileManager.defaultManager fileExistsAtPath: path isDirectory: &isDir];
	if (!isDir) Run(@"/usr/sbin/pkgutil", @[ @"--expand", path, tmp ], &rc); else tmp = path;
	NSString *dist = [tmp stringByAppendingPathComponent: @"Distribution"]; NSData *dd = [NSData dataWithContentsOfFile: dist]; long kb = 0;
	if (dd) { NSXMLDocument *x = [[NSXMLDocument alloc] initWithData: dd options: 0 error: nil]; NSString *t = [[x nodesForXPath: @"//title" error: nil].firstObject stringValue]; if (t.length) p.title = t;
		for (NSString *k in @[ @"welcome", @"readme", @"license" ]) { NSXMLElement *e = [x nodesForXPath: [@"//" stringByAppendingString: k] error: nil].firstObject; NSString *f = [e attributeForName: @"file"].stringValue; if (f) { NSString *full = [tmp stringByAppendingPathComponent: [@"Resources/en.lproj" stringByAppendingPathComponent: f]]; if (![NSFileManager.defaultManager fileExistsAtPath: full]) full = [tmp stringByAppendingPathComponent: [@"Resources" stringByAppendingPathComponent: f]]; [p setValue: TextOf(full) forKey: k]; } } }
	for (NSString *f in [NSFileManager.defaultManager subpathsAtPath: tmp] ?: @[]) if ([f.lastPathComponent isEqual: @"PackageInfo"]) { NSXMLDocument *x = [[NSXMLDocument alloc] initWithData: [NSData dataWithContentsOfFile: [tmp stringByAppendingPathComponent: f]] options: 0 error: nil]; kb += [[[[x nodesForXPath: @"//payload" error: nil].firstObject attributeForName: @"installKBytes"] stringValue] longLongValue]; }
	p.kbytes = kb; return p;
}
static NSString *SizeText(long kb) { return kb < 1024 ? [NSString stringWithFormat: @"%ld KB", kb] : kb < 1024 * 1024 ? [NSString stringWithFormat: @"%.1f MB", kb / 1024.0] : [NSString stringWithFormat: @"%.1f GB", kb / 1048576.0]; }

@interface InstApp : NSObject <NSApplicationDelegate>
@property (strong) NSWindow *win; @property (strong) FView *root; @property (strong) IPkg *pkg; @property (strong) NSArray<NSString *> *steps; @property (assign) NSInteger step; @property (strong) NSProgressIndicator *bar; @property (strong) NSTextField *status; @property (copy) NSString *result; @property (assign) BOOL opened;
@end
@implementation InstApp
- (void)applicationDidFinishLaunching: (NSNotification *)n {
	QMInstall(@"Installer", @[ @[ @"File", @"Open…|openDocument:|o", @"Close|performClose:|w", @"Save…", @"-", @"Show Files", @"-", @"Page Setup…", @"Print…" ],
		@[ @"Edit", @"Cut|cut:|x", @"Copy|copy:|c", @"Paste|paste:|v", @"Clear|delete:|", @"Select All|selectAll:|a" ] ], @"Installer Help", self);
	if (!self.opened) [self openDocument: nil];
}
- (BOOL)applicationShouldTerminateAfterLastWindowClosed: (NSApplication *)a { return YES; }
- (BOOL)application: (NSApplication *)a openFile: (NSString *)f { self.opened = YES; [self openPackage: f]; return YES; }
- (void)openDocument: (id)s {
	NSOpenPanel *p = [NSOpenPanel openPanel]; p.allowedFileTypes = @[ @"pkg", @"mpkg" ]; p.prompt = @"Open"; if ([p runModal] == NSModalResponseOK) [self openPackage: p.URL.path]; else if (!self.win) [NSApp terminate: nil];
}
- (void)openPackage: (NSString *)path {
	self.pkg = ReadPackage(path); NSMutableArray *st = [NSMutableArray arrayWithObject: @"Introduction"]; if (self.pkg.readme) [st addObject: @"Read Me"]; if (self.pkg.license) [st addObject: @"License"]; [st addObjectsFromArray: @[ @"Destination Select", @"Installation Type", @"Installation", @"Summary" ]]; self.steps = st; self.step = 0;
	if (!self.win) { self.win = [[NSWindow alloc] initWithContentRect: NSMakeRect(0, 0, 620, 416) styleMask: NSWindowStyleMaskTitled | NSWindowStyleMaskClosable | NSWindowStyleMaskMiniaturizable | NSWindowStyleMaskFullSizeContentView backing: NSBackingStoreBuffered defer: NO]; self.win.releasedWhenClosed = NO; self.win.titlebarSeparatorStyle = NSTitlebarSeparatorStyleLine; self.root = [[FView alloc] initWithFrame: NSMakeRect(0, 0, 620, 448)]; self.win.contentView = self.root; NSRect sf = NSScreen.screens[0].frame; [self.win setFrame: NSMakeRect(330, NSMaxY(sf) - 120 - 448, 620, 448) display: YES]; }
	self.win.title = [@"Install " stringByAppendingString: self.pkg.title]; self.win.representedURL = [NSURL fileURLWithPath: path]; [self show]; [self.win makeKeyAndOrderFront: nil]; [NSApp activateIgnoringOtherApps: YES];
}
- (NSTextField *)text: (NSString *)s frame: (NSRect)r font: (NSFont *)f { NSTextField *t = [NSTextField wrappingLabelWithString: s]; t.font = f; t.frame = r; [self.root addSubview: t]; return t; }
- (NSButton *)button: (NSString *)t x: (CGFloat)x w: (CGFloat)w action: (SEL)a { NSButton *b = [NSButton buttonWithTitle: t target: self action: a]; b.frame = NSMakeRect(x, 410, w, 24); [self.root addSubview: b]; return b; }
- (void)show {
	[self.root.subviews makeObjectsPerformSelector: @selector(removeFromSuperview)]; NSString *cur = self.steps[self.step]; NSString *disk = [NSFileManager.defaultManager displayNameAtPath: @"/"];
	for (NSUInteger i = 0; i < self.steps.count; i++) { NSView *dot = [[NSView alloc] initWithFrame: NSMakeRect(22, 95 + 24 * i, 7, 7)]; dot.wantsLayer = YES; dot.layer.cornerRadius = 3.5; dot.layer.backgroundColor = ((NSInteger)i == self.step ? NSColor.controlAccentColor : (NSInteger)i < self.step ? NSColor.tertiaryLabelColor : NSColor.quaternaryLabelColor).CGColor; [self.root addSubview: dot];
		NSTextField *l = [NSTextField labelWithString: self.steps[i]]; l.font = (NSInteger)i == self.step ? [NSFont boldSystemFontOfSize: 13] : [NSFont systemFontOfSize: 13]; l.textColor = (NSInteger)i > self.step ? NSColor.tertiaryLabelColor : NSColor.labelColor; l.frame = NSMakeRect(38, 89 + 24 * i, 140, 18); [self.root addSubview: l]; }
	NSString *head = @"", *body = @""; BOOL last = [cur isEqual: @"Summary"];
	if ([cur isEqual: @"Introduction"]) { head = [NSString stringWithFormat: @"Welcome to the %@ Installer", self.pkg.title]; body = self.pkg.welcome ?: @"You will be guided through the steps necessary to install this software."; }
	else if ([cur isEqual: @"Read Me"]) { head = @"Important Information"; body = self.pkg.readme; } else if ([cur isEqual: @"License"]) { head = @"Software License Agreement"; body = self.pkg.license; }
	else if ([cur isEqual: @"Destination Select"]) { head = @"Select a Destination"; body = [NSString stringWithFormat: @"Install on the disk “%@”.", disk]; }
	else if ([cur isEqual: @"Installation Type"]) { head = [NSString stringWithFormat: @"Standard Install on “%@”", disk]; body = [NSString stringWithFormat: @"This will take %@ of space on your computer.\n\nClick Install to perform a standard installation of this software on the disk “%@”.", SizeText(self.pkg.kbytes), disk]; }
	else if ([cur isEqual: @"Installation"]) { head = @"Installing"; } else { head = self.result ? @"The installation failed." : @"The installation was successful."; body = self.result ?: @"The software was installed."; }
	[self text: head frame: NSMakeRect(188, 46, 410, 18) font: [NSFont systemFontOfSize: 13]]; NSBox *box = [[NSBox alloc] initWithFrame: NSMakeRect(182, 69, 418, 327)]; box.boxType = NSBoxCustom; box.borderColor = NSColor.separatorColor; box.borderWidth = 1; box.fillColor = NSColor.textBackgroundColor; [self.root addSubview: box];
	[self text: body frame: NSMakeRect(196, 79, 390, 250) font: [NSFont systemFontOfSize: 13]];
	if ([cur isEqual: @"Installation Type"]) { NSButton *c = [NSButton buttonWithTitle: @"Change Install Location…" target: nil action: nil]; c.frame = NSMakeRect(408, 358, 177, 24); c.enabled = NO; [self.root addSubview: c]; }
	if ([cur isEqual: @"Installation"]) { self.bar = [[NSProgressIndicator alloc] initWithFrame: NSMakeRect(196, 130, 390, 12)]; self.bar.style = NSProgressIndicatorStyleBar; self.bar.minValue = 0; self.bar.maxValue = 100; [self.root addSubview: self.bar]; self.status = [self text: @"Preparing for installation…" frame: NSMakeRect(196, 150, 390, 18) font: [NSFont systemFontOfSize: 11]]; return; }
	NSButton *back = [self button: @"Go Back" x: 437 w: 76 action: @selector(back:)]; back.enabled = self.step > 0 && !last;
	if (last) { [self button: @"Close" x: 521 w: 79 action: @selector(done:)]; back.hidden = YES; } else [self button: [cur isEqual: @"Installation Type"] ? @"Install" : @"Continue" x: 521 w: 79 action: [cur isEqual: @"Installation Type"] ? @selector(install:) : @selector(next:)];
}
- (void)next: (id)s { self.step++; if ([self.steps[self.step] isEqual: @"Destination Select"]) self.step++; [self show]; }
- (void)back: (id)s { self.step--; if ([self.steps[self.step] isEqual: @"Destination Select"]) self.step--; [self show]; }
- (void)done: (id)s { [self.win close]; }
- (void)install: (id)s {
	AuthorizationRef a = NULL; if (AuthorizationCreate(NULL, kAuthorizationEmptyEnvironment, kAuthorizationFlagDefaults, &a) != errAuthorizationSuccess) return;
	AuthorizationItem it = { kAuthorizationRightExecute, 0, NULL, 0 }; AuthorizationRights rt = { 1, &it }; if (AuthorizationCopyRights(a, &rt, kAuthorizationEmptyEnvironment, kAuthorizationFlagInteractionAllowed | kAuthorizationFlagExtendRights, NULL) != errAuthorizationSuccess) { AuthorizationFree(a, 0); return; }
	self.step++; [self show]; self.result = nil; FILE *pipe = NULL; const char *args[] = { "-verboseR", "-pkg", self.pkg.path.fileSystemRepresentation, "-target", "/", NULL };
	if (AuthorizationExecuteWithPrivileges(a, "/usr/sbin/installer", kAuthorizationFlagDefaults, (char *const *)args, &pipe) != errAuthorizationSuccess || !pipe) { self.result = @"The installer could not be started."; self.step++; [self show]; return; }
	dispatch_async(dispatch_get_global_queue(0, 0), ^{ char line[1024]; BOOL ok = NO; while (fgets(line, sizeof line, pipe)) { NSString *l = [NSString stringWithUTF8String: line]; double pct = -1; if ([l hasPrefix: @"installer:%"]) pct = [[l substringFromIndex: 11] doubleValue]; if ([l containsString: @"The install was successful"]) ok = YES;
		dispatch_async(dispatch_get_main_queue(), ^{ if (pct >= 0) { self.bar.doubleValue = pct; self.status.stringValue = [NSString stringWithFormat: @"Installing… %.0f%%", pct]; } else if ([l hasPrefix: @"installer:PHASE:"]) self.status.stringValue = [l substringFromIndex: 16]; }); }
		fclose(pipe); dispatch_async(dispatch_get_main_queue(), ^{ self.result = ok ? nil : @"The installer reported an error."; self.step = self.steps.count - 1; [self show]; }); });
}
- (void)showHelp: (id)s { [NSWorkspace.sharedWorkspace openURL: [NSURL URLWithString: @"https://support.apple.com/guide/mac-help/mchlp1253/mac"]]; }
@end

int main(int argc, char **argv) {
	@autoreleasepool {
		if (argc > 2 && !strcmp(argv[1], "--selftest")) { IPkg *p = ReadPackage([NSString stringWithUTF8String: argv[2]]); printf("title %s kbytes %ld\n", p.title.UTF8String, p.kbytes); return 0; }
		if (argc > 1 && !strcmp(argv[1], "--selftest")) { printf("installer: %s\n", [NSFileManager.defaultManager isExecutableFileAtPath: @"/usr/sbin/installer"] ? "present" : "absent"); return 0; }
		NSApplication *a = NSApplication.sharedApplication; InstApp *d = [InstApp new]; a.delegate = d; [a setActivationPolicy: NSApplicationActivationPolicyRegular]; [a activateIgnoringOtherApps: YES]; [a run];
	}
	return 0;
}
