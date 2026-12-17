/* ColorPink Utility (the ColorSync Utility, bundle id com.apple.ColorSyncUtility) as a program on the Mac's AppKit: the window of
 * 590 x 488 with the toolbar (Profile First Aid, Profiles, Devices, Filters, Calculator) and the Profile First Aid page with its
 * text area and the Repair, Verify and Help buttons.  Frames are those the original's accessibility tree reports on the Mac VM
 * (2026-12-17).  Data is real: the profiles and devices come from the ColorSync framework (ColorSyncIterateInstalledProfiles,
 * ColorSyncIterateDeviceProfiles) and Verify runs ColorSyncProfileVerify on every installed profile.  The wording of the pages is
 * ours.  Not done: editing a profile, the Calculator page, the layout of the Profiles, Devices and Filters pages (not measured
 * yet: they are plain lists here).  Written for pearOS (docs/development/DEFAULT-APPS.md), BSD-2-Clause. */
#import <Cocoa/Cocoa.h>
#import <ApplicationServices/ApplicationServices.h>
#import "../../common/MenuSpec.h"
#import "MenuSpecData.h"

static NSString *const kPanes[] = {@"Profile First Aid", @"Profiles", @"Devices", @"Filters", @"Calculator"};
static NSString *const kSyms[] = {@"cross.case", @"doc.text", @"display", @"slider.horizontal.3", @"function"};

/* the ColorSync iterators take C callbacks; the user pointer carries the array or the report */
static bool ProfileName(CFDictionaryRef info, void *u) {
	NSDictionary *d = (__bridge NSDictionary *)info; NSString *n = d[(__bridge NSString *)kColorSyncProfileDescription] ?: [d[(__bridge NSString *)kColorSyncProfileURL] lastPathComponent];
	[(__bridge NSMutableArray *)u addObject: n ?: @"(unnamed)"]; return true;
}
static bool DeviceName(CFDictionaryRef info, void *u) {
	NSDictionary *d = (__bridge NSDictionary *)info; NSString *n = d[(__bridge NSString *)kColorSyncDeviceDescription]; if (n) [(__bridge NSMutableArray *)u addObject: n]; return true;
}
typedef struct { void *out; int *counts; } VerifyCtx;
static bool VerifyOne(CFDictionaryRef info, void *u) {
	VerifyCtx *c = u; NSMutableString *out = (__bridge NSMutableString *)c->out; NSDictionary *d = (__bridge NSDictionary *)info; NSURL *url = d[(__bridge NSString *)kColorSyncProfileURL]; if (!url) return true;
	ColorSyncProfileRef pr = ColorSyncProfileCreateWithURL((__bridge CFURLRef)url, NULL); if (!pr) return true; c->counts[0]++;
	CFErrorRef err = NULL; bool ok = ColorSyncProfileVerify(pr, &err, NULL);
	if (!ok) { c->counts[1]++; [out appendFormat: @"%@: %@\n", url.lastPathComponent, err ? (__bridge_transfer NSString *)CFErrorCopyDescription(err) : @"failed"]; }
	if (err) CFRelease(err); CFRelease(pr); return true;
}

@interface CSApp : NSObject <NSApplicationDelegate, NSToolbarDelegate, NSTableViewDataSource, NSTableViewDelegate>
@end
@implementation CSApp {
	NSWindow *_win; NSView *_body; NSTextView *_text; NSTableView *_table; NSArray<NSString *> *_rows; NSInteger _pane; NSButton *_verify, *_repair;
}
- (void)applicationDidFinishLaunching: (NSNotification *)n {
	NSMenu *bar = MSBuild(kMenuSpec, @"ColorPink Utility", @{ @"Verify": @"verify:" }, self, @{});
	NSApp.mainMenu = bar;
	for (NSMenuItem *mi in bar.itemArray) {
		if (mi == bar.itemArray.firstObject) for (NSMenuItem *x in mi.submenu.itemArray) if ([x.title isEqual: @"Services"]) { NSMenu *sv = [[NSMenu alloc] initWithTitle: @"Services"]; x.submenu = sv; NSApp.servicesMenu = sv; }
		if ([mi.title isEqual: @"Window"]) NSApp.windowsMenu = mi.submenu; if ([mi.title isEqual: @"Help"]) NSApp.helpMenu = mi.submenu;
	}
	_win = [[NSWindow alloc] initWithContentRect: NSMakeRect(345, 800 - 83 - 488, 590, 400) styleMask: NSWindowStyleMaskTitled | NSWindowStyleMaskClosable | NSWindowStyleMaskMiniaturizable | NSWindowStyleMaskResizable backing: NSBackingStoreBuffered defer: NO];
	_win.releasedWhenClosed = NO; _win.restorable = NO; _win.minSize = NSMakeSize(590, 300);
	NSToolbar *tb = [[NSToolbar alloc] initWithIdentifier: @"ColorSyncUtility"]; tb.delegate = self; tb.displayMode = NSToolbarDisplayModeIconAndLabel; tb.allowsUserCustomization = NO; tb.selectedItemIdentifier = kPanes[0];
	_win.toolbar = tb; _win.toolbarStyle = NSWindowToolbarStyleExpanded;
	_body = [[NSView alloc] initWithFrame: NSMakeRect(0, 0, 590, 400)]; _win.contentView = _body;
	[_win setFrame: NSMakeRect(345, 800 - 83 - 488, 590, 488) display: NO];
	[self showPane: 0]; [_win makeKeyAndOrderFront: nil]; [NSApp activateIgnoringOtherApps: YES];
}
- (BOOL)applicationShouldTerminateAfterLastWindowClosed: (NSApplication *)a { return YES; }
- (BOOL)validateMenuItem: (NSMenuItem *)i { return i.action != NULL; }
#pragma mark Toolbar
- (NSArray<NSToolbarItemIdentifier> *)toolbarDefaultItemIdentifiers: (NSToolbar *)t { return @[NSToolbarFlexibleSpaceItemIdentifier, kPanes[0], kPanes[1], kPanes[2], kPanes[3], kPanes[4], NSToolbarFlexibleSpaceItemIdentifier]; }
- (NSArray<NSToolbarItemIdentifier> *)toolbarAllowedItemIdentifiers: (NSToolbar *)t { return [self toolbarDefaultItemIdentifiers: t]; }
- (NSArray<NSToolbarItemIdentifier> *)toolbarSelectableItemIdentifiers: (NSToolbar *)t { return @[kPanes[0], kPanes[1], kPanes[2], kPanes[3], kPanes[4]]; }
- (NSToolbarItem *)toolbar: (NSToolbar *)t itemForItemIdentifier: (NSToolbarItemIdentifier)i willBeInsertedIntoToolbar: (BOOL)f {
	for (NSInteger k = 0; k < 5; k++) if ([i isEqual: kPanes[k]]) {
		NSToolbarItem *it = [[NSToolbarItem alloc] initWithItemIdentifier: i]; it.label = i; it.image = [NSImage imageWithSystemSymbolName: kSyms[k] accessibilityDescription: i]; it.target = self; it.action = @selector(pickPane:); it.tag = k; return it;
	}
	return nil;
}
- (void)pickPane: (NSToolbarItem *)i { [self showPane: i.tag]; }
#pragma mark Panes
- (NSArray<NSString *> *)profileNames {
	NSMutableArray *a = [NSMutableArray array];
	ColorSyncIterateInstalledProfiles(ProfileName, NULL, (__bridge void *)a, NULL);
	return [a sortedArrayUsingSelector: @selector(localizedCaseInsensitiveCompare:)];
}
- (NSArray<NSString *> *)deviceNames {
	NSMutableArray *a = [NSMutableArray array];
	ColorSyncIterateDeviceProfiles(DeviceName, (__bridge void *)a);
	return a;
}
- (NSArray<NSString *> *)filterNames {
	NSMutableArray *a = [NSMutableArray array];
	for (NSString *dir in @[@"/System/Library/Filters", @"/Library/Filters", [@"~/Library/Filters" stringByExpandingTildeInPath]])
		for (NSString *f in [NSFileManager.defaultManager contentsOfDirectoryAtPath: dir error: nil]) if ([f.pathExtension isEqual: @"qfilter"]) [a addObject: f.stringByDeletingPathExtension];
	return [a sortedArrayUsingSelector: @selector(localizedCaseInsensitiveCompare:)];
}
- (void)showPane: (NSInteger)p {
	_pane = p; _win.title = kPanes[p];
	for (NSView *v in [_body.subviews copy]) [v removeFromSuperview];
	if (p == 0) {
		NSScrollView *sc = [[NSScrollView alloc] initWithFrame: NSMakeRect(0, 400 - 344, 590, 344)]; sc.hasVerticalScroller = YES; sc.borderType = NSNoBorder; sc.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable;
		_text = [[NSTextView alloc] initWithFrame: NSMakeRect(0, 0, 571, 344)]; _text.editable = NO; _text.font = [NSFont systemFontOfSize: 13]; _text.textContainerInset = NSMakeSize(6, 6); _text.autoresizingMask = NSViewWidthSizable;
		_text.string = @"About Profile First Aid:\n\nProfile First Aid checks the color profiles installed on this computer for problems.  Choose Verify to check every installed profile; the result is listed here.  Choose Repair to fix the problems that can be fixed.\n\nRepair stays dimmed until Verify has found something it can fix.";
		sc.documentView = _text; [_body addSubview: sc];
		_repair = [NSButton buttonWithTitle: @"Repair" target: self action: @selector(repair:)]; _repair.frame = NSMakeRect(281, 400 - 355, 122, 26); _repair.enabled = NO; _repair.autoresizingMask = NSViewMaxYMargin | NSViewMinXMargin; [_body addSubview: _repair];
		_verify = [NSButton buttonWithTitle: @"Verify" target: self action: @selector(verify:)]; _verify.frame = NSMakeRect(413, 400 - 355, 122, 26); _verify.autoresizingMask = NSViewMaxYMargin | NSViewMinXMargin; [_body addSubview: _verify];
		NSButton *h = [NSButton buttonWithTitle: @"" target: self action: @selector(help:)]; h.bezelStyle = NSBezelStyleHelpButton; h.frame = NSMakeRect(545, 400 - 355, 26, 26); h.autoresizingMask = NSViewMaxYMargin | NSViewMinXMargin; [_body addSubview: h];
		return;
	}
	if (p == 4) {
		NSTextField *t = [NSTextField wrappingLabelWithString: @"The color calculator is not written yet."]; t.frame = NSMakeRect(20, 340, 550, 20); t.textColor = NSColor.secondaryLabelColor; [_body addSubview: t]; return;
	}
	_rows = p == 1 ? [self profileNames] : p == 2 ? [self deviceNames] : [self filterNames];
	NSScrollView *sc = [[NSScrollView alloc] initWithFrame: _body.bounds]; sc.hasVerticalScroller = YES; sc.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable;
	_table = [[NSTableView alloc] initWithFrame: sc.bounds]; NSTableColumn *c = [[NSTableColumn alloc] initWithIdentifier: @"n"]; c.title = p == 1 ? @"Profile" : p == 2 ? @"Device" : @"Filter"; c.width = 560; [_table addTableColumn: c];
	_table.dataSource = self; _table.delegate = self; _table.usesAlternatingRowBackgroundColors = YES; sc.documentView = _table; [_body addSubview: sc];
}
- (NSInteger)numberOfRowsInTableView: (NSTableView *)t { return _rows.count; }
- (id)tableView: (NSTableView *)t objectValueForTableColumn: (NSTableColumn *)c row: (NSInteger)r { return _rows[r]; }
#pragma mark Profile First Aid
- (void)verify: (id)s {
	NSMutableString *out = [NSMutableString stringWithString: @"Verifying installed profiles:\n\n"]; int counts[2] = {0, 0};
	VerifyCtx ctx = {(__bridge void *)out, counts};
	ColorSyncIterateInstalledProfiles(VerifyOne, NULL, &ctx, NULL);
	[out appendFormat: @"\n%d profiles checked, %d with problems.\n", counts[0], counts[1]]; _text.string = out;
}
- (void)repair: (id)s { NSBeep(); }
- (void)help: (id)s { NSBeep(); }
@end

int main(void) {
	@autoreleasepool { NSApplication *app = [NSApplication sharedApplication]; CSApp *d = [CSApp new]; app.delegate = d; app.activationPolicy = NSApplicationActivationPolicyRegular; [app run]; }
	return 0;
}
