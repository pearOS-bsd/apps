/* PearScript Utility (com.apple.AppleScriptUtility, the original is named after Apple's script language; ours has a name of its own) on the Mac's
 * AppKit.  Window 440 x 334 with the controls, frames and titles of the original's MainMenu.nib (read from the nib on the Mac VM, macOS 26.7.2):
 * Default Script Editor popup, GUI Scripting, Folder Actions, Script menu options.  The original's window did not appear on the VM in 9 seconds,
 * so it was not compared visually.  Keys: com.apple.scriptmenu ScriptMenuEnabled (the one the original's domain holds on the VM); ShowLibraryScripts
 * and ApplicationScriptsPosition are the names of the original's setters (setShowLibraryScripts:, setApplicationScriptsPosition:), not read from a file.
 * "Enable GUI Scripting" is not written: the original asks the system's TCC database for it; ours shows the box disabled.  The titles of the two radio
 * buttons (Top, Bottom) are taken from the action names scriptMenuShowAppAtTop: / AtBottom:.  Written for pearOS (docs/development/apps/pearscriptutility.md). */
#import <Cocoa/Cocoa.h>
#import <UniformTypeIdentifiers/UniformTypeIdentifiers.h>

static NSMenu *Sub(NSMenu *bar, NSString *t) { NSMenuItem *i = [bar addItemWithTitle: t action: nil keyEquivalent: @""]; NSMenu *m = [[NSMenu alloc] initWithTitle: t]; i.submenu = m; return m; }
static NSMenuItem *Item(NSMenu *m, NSString *t, SEL a, NSString *k, NSEventModifierFlags f) { NSMenuItem *i = [m addItemWithTitle: t action: a keyEquivalent: k]; i.keyEquivalentModifierMask = f; return i; }
#define CMD NSEventModifierFlagCommand
#define SM @"com.apple.scriptmenu"

@interface PSApp : NSObject <NSApplicationDelegate>
@property (strong) NSWindow *win; @property (strong) NSPopUpButton *editor; @property (strong) NSButton *menuOn, *lib; @property (strong) NSMatrix *pos;
@end
@implementation PSApp
- (void)buildMenus {
	NSMenu *bar = [NSMenu new]; NSString *n = @"PearScript Utility"; NSMenu *a = Sub(bar, n);
	Item(a, [@"About " stringByAppendingString: n], @selector(orderFrontStandardAboutPanel:), @"", 0); [a addItem: NSMenuItem.separatorItem]; NSApp.servicesMenu = Sub(a, @"Services"); [a addItem: NSMenuItem.separatorItem];
	Item(a, [@"Hide " stringByAppendingString: n], @selector(hide:), @"h", CMD); Item(a, @"Hide Others", @selector(hideOtherApplications:), @"h", CMD | NSEventModifierFlagOption); Item(a, @"Show All", @selector(unhideAllApplications:), @"", 0);
	[a addItem: NSMenuItem.separatorItem]; Item(a, [@"Quit " stringByAppendingString: n], @selector(terminate:), @"q", CMD);
	NSMenu *f = Sub(bar, @"File"); Item(f, @"Close", @selector(performClose:), @"w", CMD);
	NSMenu *e = Sub(bar, @"Edit"); Item(e, @"Undo", @selector(undo:), @"z", CMD); Item(e, @"Redo", @selector(redo:), @"Z", CMD); [e addItem: NSMenuItem.separatorItem];
	Item(e, @"Cut", @selector(cut:), @"x", CMD); Item(e, @"Copy", @selector(copy:), @"c", CMD); Item(e, @"Paste", @selector(paste:), @"v", CMD); Item(e, @"Delete", @selector(delete:), @"", 0); Item(e, @"Select All", @selector(selectAll:), @"a", CMD);
	NSMenu *w = Sub(bar, @"Window"); Item(w, @"Minimize", @selector(performMiniaturize:), @"m", CMD); [w addItem: NSMenuItem.separatorItem]; Item(w, @"Bring All to Front", @selector(arrangeInFront:), @"", 0); NSApp.windowsMenu = w;
	NSMenu *h = Sub(bar, @"Help"); Item(h, @"AppleScript Help", @selector(showHelp:), @"?", CMD); NSApp.helpMenu = h; NSApp.mainMenu = bar;
}
- (NSTextField *)label: (NSString *)s frame: (NSRect)r right: (BOOL)right { NSTextField *t = [NSTextField labelWithString: s]; t.frame = r; if (right) t.alignment = NSTextAlignmentRight; [self.win.contentView addSubview: t]; return t; }
- (NSButton *)button: (NSString *)s type: (NSButtonType)ty frame: (NSRect)r action: (SEL)a { NSButton *b = [NSButton new]; b.title = s; [b setButtonType: ty]; if (ty == NSButtonTypeMomentaryPushIn) b.bezelStyle = NSBezelStyleRounded; b.frame = r; b.target = self; b.action = a; [self.win.contentView addSubview: b]; return b; }
- (void)fillEditors {
	[self.editor removeAllItems]; UTType *st = [UTType typeWithFilenameExtension: @"scpt"]; NSURL *def = st ? [NSWorkspace.sharedWorkspace URLForApplicationToOpenContentType: st] : nil; NSArray<NSURL *> *all = st ? [NSWorkspace.sharedWorkspace URLsForApplicationsToOpenContentType: st] : @[];
	if (!all.count) { [self.editor addItemWithTitle: @"No Script Editor found"]; self.editor.enabled = NO; }
	for (NSURL *u in all) { NSString *n = [NSFileManager.defaultManager displayNameAtPath: u.path]; [self.editor addItemWithTitle: n]; self.editor.lastItem.representedObject = u; if ([u isEqual: def]) [self.editor selectItem: self.editor.lastItem]; }
	[self.editor.menu addItem: NSMenuItem.separatorItem]; [self.editor addItemWithTitle: @"Select..."]; self.editor.lastItem.tag = -1; self.editor.enabled = YES; self.editor.toolTip = @"Choose any available application.";
}
- (void)editorChanged: (id)s {
	NSMenuItem *it = self.editor.selectedItem; NSURL *u = it.representedObject;
	if (it.tag == -1) { NSOpenPanel *p = [NSOpenPanel openPanel]; p.prompt = @"Select Default Script Editor"; p.allowedContentTypes = @[ UTTypeApplicationBundle ]; p.directoryURL = [NSURL fileURLWithPath: @"/Applications"]; u = [p runModal] == NSModalResponseOK ? p.URL : nil; if (!u) { [self fillEditors]; return; } }
	NSString *bid = [NSBundle bundleWithURL: u].bundleIdentifier; for (NSString *x in @[ @"scpt", @"applescript", @"scptd" ]) { UTType *t = [UTType typeWithFilenameExtension: x]; if (t && bid) [NSWorkspace.sharedWorkspace setDefaultApplicationAtURL: u toOpenContentType: t completionHandler: ^(NSError *e) {}]; }
	[self fillEditors];
}
- (void)accessibility: (id)s { [NSWorkspace.sharedWorkspace openURL: [NSURL URLWithString: @"x-apple.systempreferences:com.apple.preference.universalaccess"]]; }
- (void)folderActions: (id)s { [NSWorkspace.sharedWorkspace openURL: [NSURL fileURLWithPath: @"/System/Library/CoreServices/Applications/Folder Actions Setup.app"]]; }
- (void)scriptMenu: (id)s {
	NSUserDefaults *d = [[NSUserDefaults alloc] initWithSuiteName: SM]; [d setBool: self.menuOn.state == NSControlStateValueOn forKey: @"ScriptMenuEnabled"]; [d setBool: self.lib.state == NSControlStateValueOn forKey: @"ShowLibraryScripts"]; [d setInteger: self.pos.selectedRow forKey: @"ApplicationScriptsPosition"]; [d synchronize];
	self.lib.enabled = self.pos.enabled = self.menuOn.state == NSControlStateValueOn;
}
- (void)applicationDidFinishLaunching: (NSNotification *)note {
	[self buildMenus];
	self.win = [[NSWindow alloc] initWithContentRect: NSMakeRect(0, 0, 440, 334) styleMask: NSWindowStyleMaskTitled | NSWindowStyleMaskClosable | NSWindowStyleMaskMiniaturizable backing: NSBackingStoreBuffered defer: NO]; self.win.title = @"PearScript Utility"; self.win.releasedWhenClosed = NO;
	[self label: @"Default Script Editor:" frame: NSMakeRect(17, 296, 136, 17) right: YES];
	self.editor = [[NSPopUpButton alloc] initWithFrame: NSMakeRect(159, 290, 264, 26) pullsDown: NO]; self.editor.target = self; self.editor.action = @selector(editorChanged:); [self.win.contentView addSubview: self.editor]; [self fillEditors];
	[self label: @"GUI Scripting:" frame: NSMakeRect(62, 257, 91, 17) right: YES];
	NSButton *gui = [self button: @"Enable GUI Scripting" type: NSButtonTypeSwitch frame: NSMakeRect(160, 256, 150, 18) action: nil]; gui.enabled = NO;
	NSTextField *note2 = [self label: @"Enabling GUI Scripting will also enable access for assistive devices.  See Accessibility preferences for more information." frame: NSMakeRect(159, 208, 264, 42) right: NO]; note2.font = [NSFont systemFontOfSize: 11]; note2.textColor = NSColor.secondaryLabelColor; note2.lineBreakMode = NSLineBreakByWordWrapping; note2.maximumNumberOfLines = 3;
	[self button: @"Accessibility..." type: NSButtonTypeMomentaryPushIn frame: NSMakeRect(156, 177, 158, 32) action: @selector(accessibility:)];
	[self label: @"Folder Actions:" frame: NSMakeRect(54, 147, 99, 17) right: YES];
	[self button: @"Set Up Actions..." type: NSButtonTypeMomentaryPushIn frame: NSMakeRect(156, 137, 144, 32) action: @selector(folderActions:)];
	NSBox *sep = [[NSBox alloc] initWithFrame: NSMakeRect(20, 124, 396, 1)]; sep.boxType = NSBoxSeparator; [self.win.contentView addSubview: sep];
	NSUserDefaults *d = [[NSUserDefaults alloc] initWithSuiteName: SM];
	self.menuOn = [self button: @"Show Script menu in menu bar" type: NSButtonTypeSwitch frame: NSMakeRect(55, 92, 215, 18) action: @selector(scriptMenu:)]; self.menuOn.state = [d boolForKey: @"ScriptMenuEnabled"] ? NSControlStateValueOn : NSControlStateValueOff;
	self.lib = [self button: @"Show Computer scripts" type: NSButtonTypeSwitch frame: NSMakeRect(87, 66, 169, 18) action: @selector(scriptMenu:)]; self.lib.state = [d boolForKey: @"ShowLibraryScripts"] ? NSControlStateValueOn : NSControlStateValueOff;
	[self label: @"Show application scripts at:" frame: NSMakeRect(86, 39, 180, 17) right: NO];
	NSButtonCell *proto = [NSButtonCell new]; proto.buttonType = NSButtonTypeRadio; proto.title = @"Radio";
	self.pos = [[NSMatrix alloc] initWithFrame: NSMakeRect(273, 18, 69, 38) mode: NSRadioModeMatrix prototype: proto numberOfRows: 2 numberOfColumns: 1]; self.pos.cellSize = NSMakeSize(69, 18); self.pos.intercellSpacing = NSMakeSize(4, 2);
	[self.pos cellAtRow: 0 column: 0].title = @"Top"; [self.pos cellAtRow: 1 column: 0].title = @"Bottom"; [self.pos selectCellAtRow: [d integerForKey: @"ApplicationScriptsPosition"] ? 1 : 0 column: 0]; self.pos.target = self; self.pos.action = @selector(scriptMenu:); [self.win.contentView addSubview: self.pos];
	self.lib.enabled = self.pos.enabled = self.menuOn.state == NSControlStateValueOn;
	[self.win center]; [self.win makeKeyAndOrderFront: nil]; [NSApp activateIgnoringOtherApps: YES];
}
- (BOOL)applicationShouldTerminateAfterLastWindowClosed: (NSApplication *)a { return YES; }
@end

int main(int argc, char **argv) {
	@autoreleasepool {
		NSApplication *app = [NSApplication sharedApplication]; PSApp *d = [PSApp new]; app.delegate = d;
		if (argc > 1 && !strcmp(argv[1], "--selftest")) { [d buildMenus]; printf("pearscriptutility selftest ok: %ld top menus\n", (long)NSApp.mainMenu.numberOfItems); return NSApp.mainMenu.numberOfItems == 5 ? 0 : 1; }
		[app run];
	}
	return 0;
}
