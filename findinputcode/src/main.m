/* CIMFindInputCodeTool ("FindInputCodeTool", com.apple.CCE.CIMFindInputCode 104, CoreChineseEngine.framework SharedSupport): type a Chinese
 * character and read its input codes.  Measured on the Mac VM (macOS 26.7.2, 2026-12-18; AX tree, menus, screenshots, typing "中"):
 * one floating window "Find Input Code" 454 x 302 (level 3, standard window buttons): a text field, then a table with the columns
 * (character), Pinyin, Wubi, Stroke, Structural (widths 56 / 63 / 63 / 123 / 117, wider than the 414 px list, so a horizontal scroller),
 * rows that grow with the number of codes (for 中: zhōng / zhòng, k / kh / khk, the strokes, "kou, gun").  The template menus
 * (Xcode's: File, Edit, Format, View, Window, Help) with the application name "CIMFindInputCodeTool".
 * The codes come from Apple's Chinese engine (libmecabra, its word properties and Wubixing code function), loaded at run time from the
 * system: its data is not in this repository, so without that library the table stays empty.  See the doc file for what is formatted.
 * Written for pearOS, BSD-2-Clause. */
#import <Cocoa/Cocoa.h>
#import "MenuSpec.h"
#import "SafeSymbol.h"
#import "Codes.h"

static const char *kMenu =
"MENU \"FindInputCodeTool\"\n"
"  \"About CIMFindInputCodeTool\" key=\"\" mods=8\n"
"  null\n"
"  \"Settings…\" key=\",\" mods=0\n"
"  null\n"
"  \"Services\"\n"
"  null\n"
"  \"Hide CIMFindInputCodeTool\" key=\"H\" mods=0\n"
"  \"Hide Others\" key=\"H\" mods=2\n"
"  \"Show All\"\n"
"  null\n"
"  \"Quit CIMFindInputCodeTool\" key=\"Q\" mods=0\n"
"MENU \"File\"\n"
"  \"New\" key=\"N\" mods=0\n"
"  \"Open…\" key=\"O\" mods=0\n"
"  \"Open Recent\"\n"
"  null\n"
"  \"Close\" key=\"W\" mods=0\n"
"  \"Close All\" key=\"W\" mods=2\n"
"  \"Save\" key=\"S\" mods=0\n"
"  \"Save As…\" key=\"S\" mods=1\n"
"  null\n"
"  \"Page Setup...\" key=\"P\" mods=1\n"
"  \"Print…\" key=\"P\" mods=0\n"
"MENU \"Edit\"\n"
"  \"Undo\" key=\"Z\" mods=0\n"
"  \"Redo\" key=\"Z\" mods=1\n"
"  null\n"
"  \"Cut\" key=\"X\" mods=0\n"
"  \"Copy\" key=\"C\" mods=0\n"
"  \"Paste\" key=\"V\" mods=0\n"
"  \"Paste and Match Style\" key=\"V\" mods=3\n"
"  \"Delete\"\n"
"  \"Select All\" key=\"A\" mods=0\n"
"  null\n"
"  \"Find\"\n"
"    \"Find…\" key=\"F\" mods=0\n"
"    \"Find and Replace…\" key=\"F\" mods=2\n"
"    \"Find Next\" key=\"G\" mods=0\n"
"    \"Find Previous\" key=\"G\" mods=1\n"
"    \"Use Selection for Find\" key=\"E\" mods=0\n"
"    \"Jump to Selection\" key=\"J\" mods=0\n"
"  \"Spelling and Grammar\"\n"
"    \"Show Spelling and Grammar\" key=\":\" mods=0\n"
"    \"Check Document Now\" key=\";\" mods=0\n"
"    null\n"
"    \"Check Spelling While Typing\"\n"
"    \"Check Grammar With Spelling\"\n"
"    \"Correct Spelling Automatically\"\n"
"  \"Substitutions\"\n"
"    \"Show Substitutions\"\n"
"    null\n"
"    \"Smart Copy/Paste\"\n"
"    \"Smart Quotes\"\n"
"    \"Smart Dashes\"\n"
"    \"Smart Links\"\n"
"    \"Data Detectors\"\n"
"    \"Text Replacement\"\n"
"  \"Transformations\"\n"
"    \"Make Upper Case\"\n"
"    \"Make Lower Case\"\n"
"    \"Capitalize\"\n"
"  \"Speech\"\n"
"    \"Start Speaking\"\n"
"    \"Stop Speaking\"\n"
"MENU \"Format\"\n"
"  \"Font\"\n"
"    \"Show Fonts\" key=\"T\" mods=0\n"
"    \"Bold\" key=\"B\" mods=0\n"
"    \"Italic\" key=\"I\" mods=0\n"
"    \"Bigger\" key=\"+\" mods=0\n"
"    \"Smaller\" key=\"-\" mods=0\n"
"  \"Text\"\n"
"    \"Align Left\" key=\"{\" mods=0\n"
"    \"Center\" key=\"|\" mods=0\n"
"    \"Justify\"\n"
"    \"Align Right\" key=\"}\" mods=0\n"
"MENU \"View\"\n"
"  \"Show Toolbar\" key=\"T\" mods=2\n"
"  \"Customize Toolbar…\"\n"
"MENU \"Window\"\n"
"  \"Minimize\" key=\"M\" mods=0\n"
"  \"Zoom\"\n"
"  null\n"
"  \"Bring All to Front\"\n"
"MENU \"Help\"\n"
"  \"CIMFindInputCodeTool Help\" key=\"?\" mods=0\n";

@interface Controller : NSObject <NSTableViewDataSource, NSTableViewDelegate, NSTextFieldDelegate, NSWindowDelegate>
@property NSPanel *win; @property NSTextField *field; @property NSTableView *table; @property NSArray<NSArray<NSString *> *> *rows;
@end
@implementation Controller
- (void)controlTextDidChange: (NSNotification *)n { [self refresh]; }
- (void)refresh { _rows = FICCodesForString(_field.stringValue); [_table reloadData]; }
- (NSInteger)numberOfRowsInTableView: (NSTableView *)t { return (NSInteger)_rows.count; }
- (id)tableView: (NSTableView *)t objectValueForTableColumn: (NSTableColumn *)c row: (NSInteger)r { return _rows[r][[t.tableColumns indexOfObject: c]]; }
- (CGFloat)tableView: (NSTableView *)t heightOfRow: (NSInteger)r {
	NSUInteger lines = 1; for (NSString *s in _rows[r]) lines = MAX(lines, [s componentsSeparatedByString: @"\n"].count); return MAX(18, 16 * lines + 2);
}
- (void)windowWillClose: (NSNotification *)n { [NSApp terminate: nil]; }
@end

@interface AppDelegate : NSObject <NSApplicationDelegate> @property Controller *c; @end
@implementation AppDelegate
- (void)applicationDidFinishLaunching: (NSNotification *)n { @try { [self launch]; } @catch (NSException *e) { NSLog(@"launch failed: %@ %@", e, e.callStackSymbols); } }
- (void)launch {
	Controller *c = [Controller new]; _c = c; CGFloat sh = NSScreen.screens.firstObject.frame.size.height;
	NSPanel *w = [[NSPanel alloc] initWithContentRect: NSMakeRect(131, sh - 298 - 302, 454, 302) styleMask: NSWindowStyleMaskTitled | NSWindowStyleMaskClosable | NSWindowStyleMaskMiniaturizable | NSWindowStyleMaskResizable | NSWindowStyleMaskUtilityWindow backing: NSBackingStoreBuffered defer: NO];
	w.title = @"Find Input Code"; w.releasedWhenClosed = NO; w.floatingPanel = YES; w.hidesOnDeactivate = NO; w.delegate = c; c.win = w;
	CGFloat dy = w.frame.size.height - w.contentView.frame.size.height; [w setFrame: NSMakeRect(131, sh - 298 - 302, 454, 302) display: NO];
	NSView *cv = w.contentView; CGFloat H = cv.frame.size.height;
	#define TOP(t, h) (H - ((t) - dy) - (h))
	NSTextField *f = [[NSTextField alloc] initWithFrame: NSMakeRect(20, TOP(42, 24), 414, 24)]; f.delegate = c; f.autoresizingMask = NSViewWidthSizable | NSViewMinYMargin; c.field = f; [cv addSubview: f];
	NSScrollView *sc = [[NSScrollView alloc] initWithFrame: NSMakeRect(20, TOP(68, 214), 414, 214)]; sc.hasVerticalScroller = YES; sc.hasHorizontalScroller = YES; sc.autohidesScrollers = YES; sc.borderType = NSBezelBorder; sc.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable;
	NSTableView *t = [[NSTableView alloc] initWithFrame: sc.bounds]; t.style = NSTableViewStylePlain; t.intercellSpacing = NSMakeSize(0, 0); t.usesAlternatingRowBackgroundColors = YES; t.allowsColumnReordering = NO; t.columnAutoresizingStyle = NSTableViewNoColumnAutoresizing;
	NSArray *cols = @[@[@"character", @"", @56], @[@"pinyin", @"Pinyin", @63], @[@"wubi", @"Wubi", @63], @[@"stroke", @"Stroke", @123], @[@"structural", @"Structural", @117]];
	for (NSArray *col in cols) { NSTableColumn *tc = [[NSTableColumn alloc] initWithIdentifier: col[0]]; tc.title = col[1]; tc.width = [col[2] doubleValue]; tc.minWidth = 20; tc.editable = NO; [t addTableColumn: tc]; }
	t.dataSource = c; t.delegate = c; sc.documentView = t; c.table = t; [cv addSubview: sc]; c.rows = @[];
	[w makeKeyAndOrderFront: nil]; [NSApp activateIgnoringOtherApps: YES];
}
- (BOOL)applicationShouldTerminateAfterLastWindowClosed: (NSApplication *)a { return YES; }
@end

int main(int argc, const char *argv[]) {
	@autoreleasepool {
		NSApplication *app = NSApplication.sharedApplication;
		NSMenu *bar = MSBuild(kMenu, @"CIMFindInputCodeTool", @{}, nil, nil);
		for (NSMenuItem *x in bar.itemArray.firstObject.submenu.itemArray) if ([x.title isEqual: @"Services"]) { NSMenu *sv = [[NSMenu alloc] initWithTitle: @"Services"]; x.submenu = sv; app.servicesMenu = sv; }
		for (NSMenuItem *m in bar.itemArray) for (NSMenuItem *i in m.submenu.itemArray) if ([@[@"Transformations", @"Font", @"Text"] containsObject: i.title]) i.keyEquivalentModifierMask = 0;   /* the original reports these three parents with the no-command flag */
		app.mainMenu = bar; app.windowsMenu = [bar itemWithTitle: @"Window"].submenu; app.helpMenu = bar.itemArray.lastObject.submenu;
		AppDelegate *d = [AppDelegate new]; app.delegate = d; [app run];
	}
	return 0;
}
