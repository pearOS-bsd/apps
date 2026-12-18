/* Installer (com.apple.installer 6.2.0 / 1359.120.1.700.1) on the Mac's AppKit and Security.  Measured on the Mac VM (macOS 26.7.2) with a package made by
 * pkgbuild: with no package the program shows the Open panel (888 x 448 at 196,95); with one it shows "Install <name>", 620 x 448 at (330,120), the step
 * list on the left (Introduction, Destination Select, Installation Type, Installation, Summary), the heading ("Welcome to the <name> Installer"), the
 * bordered text ("You will be guided through the steps necessary to install this software."), Go Back / Continue; Continue went to Installation Type
 * ("Standard Install on "Untitled"", "This will take 1 KB of space on your computer.", "Click Install to perform a standard installation of this software
 * on the disk "Untitled".", Change Install Location..., Go Back, Install).  The package is read with pkgutil --expand (PackageInfo / Distribution: title,
 * installKBytes); Install runs /usr/sbin/installer through Authorization Services and shows its progress.
 * Second round on the Mac VM (a package with Welcome, ReadMe, License and Conclusion resources): the pages show the package's own files as rich text; Read Me and
 * License have Print... and Save... buttons; Continue on License asks for the agreement (sheet: Read License / Disagree / Agree); Change Install Location is
 * enabled and opens the Destination Select page (prompt, the volumes with available and total space, the space needed, the chosen disk; Go Back is disabled
 * there); Install moves to the Installation page ("Preparing for installation...") and then asks for the password (SecurityAgent: "Installer is trying to
 * install new software."); Cmd-L opens the Installer Log window (popup Show Errors Only, search field).  Not measured: the Summary and Conclusion wording after a
 * real install (the original's password prompt could not be answered over ssh), the Save... file format, the log popup's other items, the install run itself.
 * Written for pearOS (docs/development/apps/installer.md). */
#import <Cocoa/Cocoa.h>
#import <Security/Security.h>
#import "../../common/QuickMenu.h"

@interface FView : NSView @end
@implementation FView - (BOOL)isFlipped { return YES; } @end

@interface IPkg : NSObject @property (copy) NSString *path, *title; @property (strong) NSAttributedString *welcome, *readme, *license; @property (assign) long kbytes; @property (copy) NSString *tmp; @end
@implementation IPkg @end

static NSString *Run(NSString *tool, NSArray *args, int *rc) {
	NSTask *t = [NSTask new]; t.executableURL = [NSURL fileURLWithPath: tool]; t.arguments = args; NSPipe *p = [NSPipe pipe]; t.standardOutput = p; t.standardError = p; NSError *e = nil;
	if (![t launchAndReturnError: &e]) { if (rc) *rc = -1; return @""; } NSData *d = [p.fileHandleForReading readDataToEndOfFile]; [t waitUntilExit]; if (rc) *rc = t.terminationStatus; return [[NSString alloc] initWithData: d encoding: NSUTF8StringEncoding] ?: @"";
}
/* the page texts are the package's own files (HTML, RTF, RTFD or plain text), shown as rich text as the original does; plain text in the system font */
static NSAttributedString *TextOf(NSString *path) {
	if (!path) return nil; NSURL *u = [NSURL fileURLWithPath: path]; BOOL plain = [path.pathExtension.lowercaseString isEqual: @"txt"];
	if (plain) { NSString *t = [NSString stringWithContentsOfURL: u encoding: NSUTF8StringEncoding error: nil] ?: [NSString stringWithContentsOfURL: u encoding: NSMacOSRomanStringEncoding error: nil]; return t ? [[NSAttributedString alloc] initWithString: t attributes: @{ NSFontAttributeName: [NSFont systemFontOfSize: 13], NSForegroundColorAttributeName: NSColor.textColor }] : nil; }
	return [[NSAttributedString alloc] initWithURL: u options: @{} documentAttributes: nil error: nil];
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
@property (strong) NSWindow *win; @property (strong) FView *root; @property (strong) IPkg *pkg; @property (strong) NSArray<NSString *> *steps; @property (assign) NSInteger step; @property (strong) NSProgressIndicator *bar; @property (strong) NSTextField *status; @property (copy) NSString *result; @property (assign) BOOL opened, agreed, fromChange; @property (copy) NSString *destPath; @property (strong) NSArray<NSDictionary *> *volumes; @property (strong) NSTextField *destInfo; @property (strong) NSWindow *logWin, *agreeSheet; @property (strong) NSTextView *logView; @property (strong) NSMutableArray<NSString *> *logLines; @property (strong) NSPopUpButton *logFilter; @property (strong) NSSearchField *logSearch;
@end
@implementation InstApp
- (void)applicationDidFinishLaunching: (NSNotification *)n {
	self.logLines = [NSMutableArray array];
	QMInstall(@"Installer", @[ @[ @"File", @"Open…|openDocument:|o", @"Close|performClose:|w", @"Save…", @"-", @"Show Files", @"-", @"Page Setup…", @"Print…" ],
		@[ @"Edit", @"Cut|cut:|x", @"Copy|copy:|c", @"Paste|paste:|v", @"Clear|delete:|", @"Select All|selectAll:|a" ] ], @"Installer Help", self);
	NSMenuItem *li = [NSApp.windowsMenu insertItemWithTitle: @"Installer Log" action: @selector(showLog:) keyEquivalent: @"l" atIndex: 0]; li.target = self; [NSApp.windowsMenu insertItem: NSMenuItem.separatorItem atIndex: 1];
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
	[self.root.subviews makeObjectsPerformSelector: @selector(removeFromSuperview)]; NSString *cur = self.steps[self.step]; NSString *disk = [NSFileManager.defaultManager displayNameAtPath: self.destPath ?: @"/"];
	for (NSUInteger i = 0; i < self.steps.count; i++) { NSView *dot = [[NSView alloc] initWithFrame: NSMakeRect(22, 95 + 24 * i, 7, 7)]; dot.wantsLayer = YES; dot.layer.cornerRadius = 3.5; dot.layer.backgroundColor = ((NSInteger)i == self.step ? NSColor.controlAccentColor : (NSInteger)i < self.step ? NSColor.tertiaryLabelColor : NSColor.quaternaryLabelColor).CGColor; [self.root addSubview: dot];
		NSTextField *l = [NSTextField labelWithString: self.steps[i]]; l.font = (NSInteger)i == self.step ? [NSFont boldSystemFontOfSize: 13] : [NSFont systemFontOfSize: 13]; l.textColor = (NSInteger)i > self.step ? NSColor.tertiaryLabelColor : NSColor.labelColor; l.frame = NSMakeRect(38, 89 + 24 * i, 140, 18); [self.root addSubview: l]; }
	NSString *head = @"", *body = @""; NSAttributedString *rich = nil; BOOL last = [cur isEqual: @"Summary"];
	if ([cur isEqual: @"Introduction"]) { head = [NSString stringWithFormat: @"Welcome to the %@ Installer", self.pkg.title]; body = @"You will be guided through the steps necessary to install this software."; rich = self.pkg.welcome; }
	else if ([cur isEqual: @"Read Me"]) { head = @"Important Information"; rich = self.pkg.readme; } else if ([cur isEqual: @"License"]) { head = @"Software License Agreement"; rich = self.pkg.license; }
	else if ([cur isEqual: @"Destination Select"]) { head = @"Select a Destination"; body = @""; }
	else if ([cur isEqual: @"Installation Type"]) { head = [NSString stringWithFormat: @"Standard Install on “%@”", disk]; body = [NSString stringWithFormat: @"This will take %@ of space on your computer.\n\nClick Install to perform a standard installation of this software on the disk “%@”.", SizeText(self.pkg.kbytes), disk]; }
	else if ([cur isEqual: @"Installation"]) { head = @"Installing"; } else { head = self.result ? @"The installation failed." : @"The installation was successful."; body = self.result ?: @"The software was installed."; }
	[self text: head frame: NSMakeRect(188, 46, 410, 18) font: [NSFont systemFontOfSize: 13]]; NSBox *box = [[NSBox alloc] initWithFrame: NSMakeRect(182, 69, 418, 327)]; box.boxType = NSBoxCustom; box.borderColor = NSColor.separatorColor; box.borderWidth = 1; box.fillColor = NSColor.textBackgroundColor; [self.root addSubview: box];
	if (rich) { NSScrollView *sv = [[NSScrollView alloc] initWithFrame: NSMakeRect(184, 70, 414, 325)]; sv.hasVerticalScroller = YES; sv.autohidesScrollers = YES; sv.borderType = NSNoBorder; NSTextView *tv = [[NSTextView alloc] initWithFrame: NSMakeRect(0, 0, 414, 325)]; tv.editable = NO; tv.drawsBackground = YES; tv.backgroundColor = NSColor.textBackgroundColor; tv.textContainerInset = NSMakeSize(4, 4); tv.autoresizingMask = NSViewWidthSizable; [tv.textStorage setAttributedString: rich]; sv.documentView = tv; [self.root addSubview: sv]; }
	else if ([cur isEqual: @"Destination Select"]) [self buildDestination];
	else [self text: body frame: NSMakeRect(196, 79, 390, 250) font: [NSFont systemFontOfSize: 13]];
	if ([cur isEqual: @"Read Me"] || [cur isEqual: @"License"]) { [self button: @"Print…" x: 186 w: 90 action: @selector(printPage:)].frame = NSMakeRect(186, 410, 90, 26); [self button: @"Save…" x: 286 w: 90 action: @selector(savePage:)].frame = NSMakeRect(286, 410, 90, 26); }
	if ([cur isEqual: @"Installation Type"]) { NSButton *c = [NSButton buttonWithTitle: @"Change Install Location…" target: self action: @selector(changeLocation:)]; c.frame = NSMakeRect(408, 358, 177, 24); [self.root addSubview: c]; }
	if ([cur isEqual: @"Installation"]) { self.bar = [[NSProgressIndicator alloc] initWithFrame: NSMakeRect(196, 130, 390, 12)]; self.bar.style = NSProgressIndicatorStyleBar; self.bar.minValue = 0; self.bar.maxValue = 100; [self.root addSubview: self.bar]; self.status = [self text: @"Preparing for installation…" frame: NSMakeRect(196, 150, 390, 18) font: [NSFont systemFontOfSize: 11]]; return; }
	NSButton *back = [self button: @"Go Back" x: 437 w: 76 action: @selector(back:)]; back.enabled = self.step > 0 && !last && !([cur isEqual: @"Destination Select"] && self.fromChange);
	if (last) { [self button: @"Close" x: 521 w: 79 action: @selector(done:)]; back.hidden = YES; } else [self button: [cur isEqual: @"Installation Type"] ? @"Install" : @"Continue" x: 521 w: 79 action: [cur isEqual: @"Installation Type"] ? @selector(install:) : @selector(next:)];
}
/* License: Continue asks for the agreement (sheet text and buttons measured on the original) */
- (void)next: (id)s { if ([self.steps[self.step] isEqual: @"License"] && !self.agreed) { [self askAgree]; return; } [self advance]; }
- (void)askAgree {
	NSWindow *w = [[NSWindow alloc] initWithContentRect: NSMakeRect(0, 0, 507, 179) styleMask: NSWindowStyleMaskTitled backing: NSBackingStoreBuffered defer: NO]; FView *c = [[FView alloc] initWithFrame: NSMakeRect(0, 0, 507, 179)]; w.contentView = c; self.agreeSheet = w;
	NSTextField *a = [NSTextField wrappingLabelWithString: @"To continue installing the software you must agree to the terms of the software license agreement."]; a.font = [NSFont boldSystemFontOfSize: 13]; a.frame = NSMakeRect(20, 18, 468, 36); [c addSubview: a];
	NSTextField *b = [NSTextField wrappingLabelWithString: @"Click Agree to continue or click Disagree to cancel the installation and quit the Installer."]; b.font = [NSFont systemFontOfSize: 13]; b.frame = NSMakeRect(20, 62, 468, 36); [c addSubview: b];
	NSButton *r = [NSButton buttonWithTitle: @"Read License" target: self action: @selector(readLicense:)]; r.frame = NSMakeRect(20, 136, 106, 24); [c addSubview: r];
	NSButton *d = [NSButton buttonWithTitle: @"Disagree" target: self action: @selector(disagree:)]; d.frame = NSMakeRect(327, 136, 80, 24); [c addSubview: d];
	NSButton *g = [NSButton buttonWithTitle: @"Agree" target: self action: @selector(agree:)]; g.frame = NSMakeRect(417, 136, 70, 24); g.keyEquivalent = @"\r"; [c addSubview: g];
	[self.win beginSheet: w completionHandler: nil];
}
- (void)readLicense: (id)s { [self.win endSheet: self.agreeSheet]; [self.agreeSheet orderOut: nil]; }
- (void)disagree: (id)s { [self.win endSheet: self.agreeSheet]; [self.agreeSheet orderOut: nil]; [NSApp terminate: nil]; }
- (void)agree: (id)s { [self.win endSheet: self.agreeSheet]; [self.agreeSheet orderOut: nil]; self.agreed = YES; [self advance]; }
- (void)printPage: (id)s { for (NSView *v in self.root.subviews) if ([v isKindOfClass: NSScrollView.class]) { [((NSScrollView *)v).documentView print: s]; return; } }
- (void)savePage: (id)s { NSTextView *tv = nil; for (NSView *v in self.root.subviews) if ([v isKindOfClass: NSScrollView.class]) tv = ((NSScrollView *)v).documentView; if (!tv) return; NSSavePanel *p = [NSSavePanel savePanel]; p.nameFieldStringValue = [self.steps[self.step] isEqual: @"License"] ? @"License.rtf" : @"Read Me.rtf"; if ([p runModal] == NSModalResponseOK) [[tv RTFFromRange: NSMakeRange(0, tv.string.length)] writeToURL: p.URL atomically: YES]; }
/* Change Install Location opens the Destination Select page (layout measured on the original): the prompt, the volumes with free and total space, the space needed and the chosen disk */
- (void)changeLocation: (id)s { self.fromChange = YES; self.step = [self.steps indexOfObject: @"Destination Select"]; [self show]; }
static NSString *Bytes(double b, BOOL total) { return b >= 1e9 ? [NSString stringWithFormat: total ? @"%.2f GB" : @"%.1f GB", b / 1e9] : [NSString stringWithFormat: @"%.1f MB", b / 1e6]; }
- (void)buildDestination {
	NSArray *keys = @[ NSURLVolumeNameKey, NSURLVolumeAvailableCapacityKey, NSURLVolumeTotalCapacityKey, NSURLVolumeIsReadOnlyKey ]; NSMutableArray *vols = [NSMutableArray array];
	for (NSURL *u in [NSFileManager.defaultManager mountedVolumeURLsIncludingResourceValuesForKeys: keys options: 0] ?: @[]) { if ([u.path hasPrefix: @"/System/Volumes/"] || [u.path hasPrefix: @"/dev"]) continue; NSDictionary *v = [u resourceValuesForKeys: keys error: nil]; [vols addObject: @{ @"url": u, @"name": v[NSURLVolumeNameKey] ?: u.lastPathComponent, @"avail": v[NSURLVolumeAvailableCapacityKey] ?: @0, @"total": v[NSURLVolumeTotalCapacityKey] ?: @0, @"ro": v[NSURLVolumeIsReadOnlyKey] ?: @NO }]; }
	self.volumes = vols; if (!self.destPath) self.destPath = @"/";
	[self text: [NSString stringWithFormat: @"Select the disk where you want to install the %@ software.", self.pkg.title] frame: NSMakeRect(196, 79, 390, 44) font: [NSFont systemFontOfSize: 13]];
	for (NSNumber *yy in @[ @65, @213 ]) { CGFloat y = yy.doubleValue; NSBox *sep = [[NSBox alloc] initWithFrame: NSMakeRect(183, 70 + y, 416, 1)]; sep.boxType = NSBoxSeparator; [self.root addSubview: sep]; }
	for (NSUInteger i = 0; i < vols.count && i < 4; i++) { NSDictionary *v = vols[i]; BOOL ro = [v[@"ro"] boolValue]; NSImage *ic = [NSWorkspace.sharedWorkspace iconForFile: [v[@"url"] path]]; ic.size = NSMakeSize(64, 64); CGFloat x0 = 190 + 134 * i;
		NSButton *b = [NSButton buttonWithTitle: @"" target: self action: @selector(pickVolume:)]; b.tag = i; b.bordered = NO; b.imagePosition = NSImageOnly; b.image = ic; b.wantsLayer = YES; b.layer.cornerRadius = 6; b.enabled = !ro; b.alphaValue = ro ? 0.45 : 1;
		b.frame = NSMakeRect(x0, 133, 130, 86); b.layer.backgroundColor = [[v[@"url"] path] isEqual: self.destPath] ? [NSColor colorWithWhite: 0.5 alpha: 0.2].CGColor : NULL; [self.root addSubview: b];
		NSImage *badge = [NSImage imageWithSystemSymbolName: ro ? @"exclamationmark.triangle.fill" : @"arrow.down.circle.fill" accessibilityDescription: nil]; if (badge) { NSImageView *bv = [NSImageView imageViewWithImage: badge]; bv.contentTintColor = ro ? NSColor.systemYellowColor : NSColor.systemGreenColor; bv.frame = NSMakeRect(86, 6, 24, 24); [b addSubview: bv]; }
		NSArray *lines = @[ v[@"name"], [NSString stringWithFormat: @"%@ available", Bytes([v[@"avail"] doubleValue], NO)], [NSString stringWithFormat: @"%@ total", Bytes([v[@"total"] doubleValue], YES)] ];
		for (int k = 0; k < 3; k++) { NSTextField *l = [NSTextField labelWithString: lines[k]]; l.alignment = NSTextAlignmentCenter; l.lineBreakMode = NSLineBreakByTruncatingMiddle; l.font = k == 0 ? [NSFont boldSystemFontOfSize: 12] : [NSFont systemFontOfSize: 11]; l.textColor = ro ? NSColor.disabledControlTextColor : NSColor.labelColor; l.frame = NSMakeRect(x0, 221 + 16 * k, 130, 15); [self.root addSubview: l]; }
	}
	NSString *name = @""; for (NSDictionary *v in vols) if ([[v[@"url"] path] isEqual: self.destPath]) name = v[@"name"];
	self.destInfo = [self text: [NSString stringWithFormat: @"Installing this software requires %@ of space.\n\nYou have chosen to install this software on the disk “%@”.", SizeText(self.pkg.kbytes), name] frame: NSMakeRect(196, 360, 390, 60) font: [NSFont systemFontOfSize: 13]]; self.destInfo.frame = NSMakeRect(196, 300, 390, 60);
}
- (void)pickVolume: (NSButton *)b { self.destPath = [self.volumes[b.tag][@"url"] path]; [self show]; }
/* the Installer Log window (frame, popup, print and save buttons, search field measured on the original); the lines are what this process logs */
- (void)log: (NSString *)line { [self.logLines addObject: [NSString stringWithFormat: @"%lu %@ %@ Installer[%d]: %@", (unsigned long)self.logLines.count + 1, [NSDateFormatter localizedStringFromDate: NSDate.date dateStyle: NSDateFormatterNoStyle timeStyle: NSDateFormatterMediumStyle], NSProcessInfo.processInfo.hostName, getpid(), line]]; [self refreshLog]; }
- (void)refreshLog { if (!self.logView) return; BOOL errs = [self.logFilter.titleOfSelectedItem isEqual: @"Show Errors Only"]; NSString *q = self.logSearch.stringValue; NSMutableArray *o = [NSMutableArray array]; for (NSString *l in self.logLines) { if (errs && ![l.lowercaseString containsString: @"fail"] && ![l.lowercaseString containsString: @"error"]) continue; if (q.length && ![l localizedCaseInsensitiveContainsString: q]) continue; [o addObject: l]; } self.logView.string = [o componentsJoinedByString: @"\n"]; }
- (void)showLog: (id)s {
	if (!self.logWin) {
		NSRect sf = NSScreen.screens[0].frame; NSWindow *w = [[NSWindow alloc] initWithContentRect: NSMakeRect(18, NSMaxY(sf) - 497 - 220, 1244, 220) styleMask: NSWindowStyleMaskTitled | NSWindowStyleMaskClosable | NSWindowStyleMaskMiniaturizable | NSWindowStyleMaskResizable backing: NSBackingStoreBuffered defer: NO]; w.title = @"Installer Log"; w.releasedWhenClosed = NO; self.logWin = w;
		NSScrollView *sv = [[NSScrollView alloc] initWithFrame: w.contentView.bounds]; sv.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable; sv.hasVerticalScroller = YES; self.logView = [[NSTextView alloc] initWithFrame: sv.bounds]; self.logView.editable = NO; self.logView.font = [NSFont userFixedPitchFontOfSize: 11]; self.logView.autoresizingMask = NSViewWidthSizable; sv.documentView = self.logView; w.contentView = sv;
		NSTitlebarAccessoryViewController *ac = [NSTitlebarAccessoryViewController new]; NSView *bar = [[NSView alloc] initWithFrame: NSMakeRect(0, 0, 1244, 36)]; ac.view = bar; ac.layoutAttribute = NSLayoutAttributeBottom;
		self.logFilter = [[NSPopUpButton alloc] initWithFrame: NSMakeRect(620, 6, 186, 24) pullsDown: NO]; [self.logFilter addItemsWithTitles: @[ @"Show Errors Only", @"Show All Logs" ]]; self.logFilter.target = self; self.logFilter.action = @selector(logChanged:); [bar addSubview: self.logFilter];
		self.logSearch = [[NSSearchField alloc] initWithFrame: NSMakeRect(912, 6, 320, 24)]; self.logSearch.placeholderString = @"Search"; self.logSearch.target = self; self.logSearch.action = @selector(logChanged:); [bar addSubview: self.logSearch];
		[w addTitlebarAccessoryViewController: ac];
	}
	[self refreshLog]; [self.logWin makeKeyAndOrderFront: nil];
}
- (void)logChanged: (id)s { [self refreshLog]; }
- (void)advance { self.step++; if ([self.steps[self.step] isEqual: @"Destination Select"]) self.step++; [self show]; }
- (void)back: (id)s { self.step--; if ([self.steps[self.step] isEqual: @"Destination Select"]) self.step--; [self show]; }
- (void)done: (id)s { [self.win close]; }
- (void)install: (id)s {
	/* the original moves to the Installation page first ("Preparing for installation…"), then asks for the password (SecurityAgent: "Installer is trying to install new software.") */
	self.step++; self.result = nil; [self show]; [self log: @"Preparing for installation"];
	dispatch_async(dispatch_get_main_queue(), ^{
		AuthorizationRef a = NULL; if (AuthorizationCreate(NULL, kAuthorizationEmptyEnvironment, kAuthorizationFlagDefaults, &a) != errAuthorizationSuccess) { self.step--; [self show]; return; }
		AuthorizationItem it = { "system.install.software", 0, NULL, 0 }; AuthorizationRights rt = { 1, &it }; AuthorizationEnvironment env = { 0, NULL }; AuthorizationItem pr = { kAuthorizationEnvironmentPrompt, 0, NULL, 0 }; NSString *prompt = @"Installer is trying to install new software."; pr.value = (void *)prompt.UTF8String; pr.valueLength = strlen(prompt.UTF8String); env.count = 1; env.items = &pr;
		if (AuthorizationCopyRights(a, &rt, &env, kAuthorizationFlagInteractionAllowed | kAuthorizationFlagExtendRights, NULL) != errAuthorizationSuccess) { AuthorizationFree(a, 0); [self log: @"Authorization failed"]; self.step--; [self show]; return; }
		FILE *pipe = NULL; const char *target = (self.destPath ?: @"/").fileSystemRepresentation; const char *args[] = { "-verboseR", "-pkg", self.pkg.path.fileSystemRepresentation, "-target", target, NULL };
		if (AuthorizationExecuteWithPrivileges(a, "/usr/sbin/installer", kAuthorizationFlagDefaults, (char *const *)args, &pipe) != errAuthorizationSuccess || !pipe) { self.result = @"The installer could not be started."; self.step++; [self show]; return; }
		dispatch_async(dispatch_get_global_queue(0, 0), ^{ char line[1024]; BOOL ok = NO; while (fgets(line, sizeof line, pipe)) { NSString *l = [NSString stringWithUTF8String: line]; double pct = -1; if ([l hasPrefix: @"installer:%"]) pct = [[l substringFromIndex: 11] doubleValue]; if ([l containsString: @"The install was successful"]) ok = YES;
			dispatch_async(dispatch_get_main_queue(), ^{ if (pct >= 0) { self.bar.doubleValue = pct; self.status.stringValue = [NSString stringWithFormat: @"Installing… %.0f%%", pct]; } else if ([l hasPrefix: @"installer:PHASE:"]) self.status.stringValue = [l substringFromIndex: 16]; else if (l.length > 1) [self log: [l stringByTrimmingCharactersInSet: NSCharacterSet.newlineCharacterSet]]; }); }
			fclose(pipe); dispatch_async(dispatch_get_main_queue(), ^{ self.result = ok ? nil : @"The installer reported an error."; if (!ok) [self log: @"The installer reported an error"]; self.step = self.steps.count - 1; [self show]; }); });
	});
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
