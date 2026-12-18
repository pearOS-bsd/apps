/* Hanja Tool (com.apple.inputmethod.Korean.HanjaTool 6.4): the editor of the user's Hanja dictionary of the Korean input method.
 * Measured on the Mac VM (macOS 26.7.2, 2026-12-18): one window "HanjaTool" 419 x 310 (table Hangul / Hanja, Add, Remove, Search) and
 * a sheet "Hangul: / Hanja:" (Cancel, Save) on Add; errors in an alert sheet with the Basso sound.  The logic below is the one of the
 * original's DictionaryController (decompiled with Ghidra, the numbers are its validation codes):
 *   - the user dictionary is the Dictionary Services package ~/Library/Dictionaries/KoreanHanjaUserIDXDictionary (Apple's IDX trie
 *     format, written with the IDX* functions of CoreServices, loaded at run time); a record is key = Hangul, data = "Hangul<TAB>Hanja"
 *     as UTF-16BE;
 *   - the system dictionary KoreanSystemDictionary.dictionary is read from the bundle or, as the original does, from the Korean input
 *     method's HanjaTool.app: Apple's data is never in this repository;
 *   - Save checks: Hangul longer than 7 syllables (1), Hangul field not all Hangul (3), Hanja and Hangul of another length (4), a non-Hanja
 *     character (2), a Hangul syllable the system dictionary does not know (5), the word already there (duplicate), any other failure.
 * Only English strings.  Written for pearOS, BSD-2-Clause. */
#import <Cocoa/Cocoa.h>
#import <dlfcn.h>
#import "MenuSpec.h"
#import "SafeSymbol.h"

extern int ublock_getCode(int c);   /* ICU, libicucore */

/* ---- IDX (CoreServices, private) ---- */
typedef void *IDXRef;
static struct {
	IDXRef (*create)(CFAllocatorRef, CFURLRef, void *); Boolean (*pkg)(CFURLRef, void *); void (*setSearch)(IDXRef, CFStringRef, CFStringRef);
	long (*perform)(IDXRef, void *, void *); long (*match)(IDXRef, long, const void **, long *);
	Boolean (*add)(IDXRef, CFStringRef, CFDataRef, void *); Boolean (*del)(IDXRef, CFStringRef, CFDataRef, void *); CFStringRef exact, all; BOOL ok;
} IDX;
static void IDXLoad(void) {
	void *h = dlopen("/System/Library/Frameworks/CoreServices.framework/CoreServices", RTLD_LAZY); if (!h) return;
	IDX.create = dlsym(h, "IDXCreateIndexObject"); IDX.pkg = dlsym(h, "IDXCreateDictionaryPackage"); IDX.setSearch = dlsym(h, "IDXSetSearchString");
	IDX.perform = dlsym(h, "IDXPerformSearch"); IDX.match = dlsym(h, "IDXGetMatchDataPtr"); IDX.add = dlsym(h, "IDXAddRecord"); IDX.del = dlsym(h, "IDXDeleteRecord");
	CFStringRef *e = dlsym(h, "kIDXSearchExactMatch"), *a = dlsym(h, "kIDXSearchAllMatch"); if (e) IDX.exact = *e; if (a) IDX.all = *a;
	IDX.ok = IDX.create && IDX.pkg && IDX.setSearch && IDX.perform && IDX.match && IDX.add && IDX.del && IDX.exact && IDX.all;
}
static const CFStringEncoding kUTF16BE = 0x10000100;
static NSString *RecStr(const void *p, long n) { return CFBridgingRelease(CFStringCreateWithBytes(NULL, p, n, kUTF16BE, false)); }
static void CollectCB(IDXRef i, const void *p, long n, void *x, void *ctx) { [(__bridge NSMutableArray *)ctx addObject: RecStr(p, n)]; }                 /* FUN_100000ad2: the whole record */
static void CollectHanjaCB(IDXRef i, const void *p, long n, void *x, void *ctx) {                                                                           /* FUN_100000b05: the part after the TAB */
	NSString *s = RecStr(p, n); NSRange r = [s rangeOfString: @"\t"]; [(__bridge NSMutableArray *)ctx addObject: r.location == NSNotFound ? @"" : [s substringFromIndex: r.location + 1]];
}
static NSData *RecordData(NSString *hangul, NSString *hanja) {
	NSString *s = [NSString stringWithFormat: @"%@\t%@", hangul, hanja]; UInt8 buf[256]; CFIndex used = 0;
	CFStringGetBytes((__bridge CFStringRef)s, CFRangeMake(0, s.length), kUTF16BE, 0, false, buf, 256, &used); return [NSData dataWithBytes: buf length: used];
}
static BOOL IsHangulChar(unichar c) { int b = ublock_getCode(c); return b == 0x1e || b == 0x41 || b == 0x4a; }
static BOOL IsHanjaChar(unichar c) { return (ublock_getCode(c) & ~1) == 0x46; }

static NSString *L(NSString *key) {   /* the original's Localizable.loctable, "en" */
	static NSDictionary *d; if (!d) d = @{
		@"AttemptToRegisterNonHangul": @"The Hangul field contains characters that are not Hangul. All characters must be Hangul.",
		@"AttemptToRegisterNonHanja": @"The Hanja field contains characters that are not Hanja. All characters must be Hanja.",
		@"Cancel": @"Cancel", @"DuplicateEntryString": @"This word was not added because it has already been added.",
		@"EntryTooLong": @"The word you entered is longer than what is allowed (seven syllables).",
		@"HangulHanjaLengthMismatch": @"The number of Hanja does not match the number of Hangul. Make sure the Hanja and Hangul match.",
		@"NoMatchingHanjaForHangul": @"There is no corresponding Hanja for the Hangul. Check to make sure the Hangul is correct.",
		@"RegistrationErrorAlert": @"There was an error adding to the Hanja Dictionary.", @"RegistrationFailedString": @"This word cannot be registered." };
	return d[key] ?: key;
}

static const char *kMenu =
"MENU \"Hanja Tool\"\n"
"  \"About Hanja Tool\" key=\"\" mods=8\n"
"  null\n"
"  \"Services\"\n"
"  null\n"
"  \"Hide Hanja Tool\" key=\"H\" mods=0\n"
"  \"Hide Others\" key=\"H\" mods=2\n"
"  \"Show All\"\n"
"  null\n"
"  \"Quit Hanja Tool\" key=\"Q\" mods=0\n"
"MENU \"Edit\"\n"
"  \"Undo\" key=\"Z\" mods=0\n"
"  \"Redo\" key=\"Z\" mods=1\n"
"  null\n"
"  \"Cut\" key=\"X\" mods=0\n"
"  \"Copy\" key=\"C\" mods=0\n"
"  \"Paste\" key=\"V\" mods=0\n"
"  \"Delete\"\n"
"  \"Select All\" key=\"A\" mods=0\n"
"MENU \"Window\"\n"
"  \"Minimize\" key=\"M\" mods=0\n"
"  \"Zoom\"\n"
"  null\n"
"  \"Bring All to Front\"\n";

@interface Controller : NSObject <NSTableViewDataSource, NSTableViewDelegate, NSTextFieldDelegate, NSWindowDelegate>
@property NSWindow *win, *sheet; @property NSTableView *table; @property NSSearchField *search; @property NSButton *addB, *delB, *saveB, *cancelB;
@property NSTextField *hangulF, *hanjaF; @property NSMutableArray *hangulEntries, *hanjaEntries; @property IDXRef user, sys; @property BOOL didAdd; @property long searchOptions;
@end

@implementation Controller
- (NSURL *)userDictURL { return [NSURL fileURLWithPath: [NSHomeDirectory() stringByAppendingString: @"/Library/Dictionaries/KoreanHanjaUserIDXDictionary"] isDirectory: YES]; }
- (IDXRef)openUser {                                                                      /* FUN_1000012b1 */
	NSString *dir = [NSHomeDirectory() stringByAppendingString: @"/Library/Dictionaries"]; NSFileManager *fm = NSFileManager.defaultManager;
	BOOL isDir = NO; BOOL had = [fm fileExistsAtPath: dir isDirectory: &isDir] && isDir;
	if (!had && ![fm createDirectoryAtPath: dir withIntermediateDirectories: YES attributes: nil error: nil]) return NULL;
	NSURL *u = self.userDictURL; BOOL pkgHad = [fm fileExistsAtPath: u.path];
	if (!pkgHad && !IDX.pkg((__bridge CFURLRef)u, NULL)) return NULL;
	return IDX.create(NULL, (__bridge CFURLRef)u, NULL);
}
- (IDXRef)openSystem {                                                                    /* FUN_100000b81 */
	NSBundle *b = NSBundle.mainBundle; NSURL *u = [b URLForResource: @"KoreanSystemDictionary" withExtension: @"dictionary"];
	if (!u) {
		NSURL *app = [b URLForResource: @"HanjaTool" withExtension: @"app"]; NSBundle *ab = app ? [NSBundle bundleWithURL: app] : nil;
		u = [ab URLForResource: @"KoreanSystemDictionary" withExtension: @"dictionary"];
		if (!u) { NSString *p = @"/System/Library/Input Methods/KoreanIM.app/Contents/PlugIns/KIM_Extension.appex/Contents/Resources/HanjaTool.app/Contents/Resources/KoreanSystemDictionary.dictionary";
			if ([NSFileManager.defaultManager fileExistsAtPath: p]) u = [NSURL fileURLWithPath: p]; }
	}
	return u ? IDX.create(NULL, (__bridge CFURLRef)u, NULL) : NULL;
}
- (instancetype)init {
	if (!(self = [super init])) return nil;
	_hangulEntries = [NSMutableArray array]; _hanjaEntries = [NSMutableArray array];
	if (IDX.ok) { _user = [self openUser]; if (_user) { _sys = [self openSystem]; if (!_sys) fputs("couldn't Open System dictionary for com.apple.application.inputmethod.KoreanIM\n", stderr); else [self loadDictionary]; } }
	return self;
}
- (void)loadDictionary {                                                                  /* FUN_100001099 */
	NSMutableArray *hg = [NSMutableArray array], *hj = [NSMutableArray array]; NSString *q = _search.stringValue ?: @""; int mode = _searchOptions == 1 ? 1 : (_searchOptions == 2 ? 2 : 0);
	if (_user) {
		IDX.setSearch(_user, NULL, IDX.all); const void *ptrs[100]; long lens[100]; long n;
		while ((n = IDX.match(_user, 100, ptrs, lens)) != 0) for (long i = 0; i < n; i++) {
			NSArray *parts = [RecStr(ptrs[i], lens[i]) componentsSeparatedByString: @"\t"]; if (parts.count < 2) continue; NSString *a = parts[0], *b = parts[1];
			BOOL hit = q.length == 0 || [a rangeOfString: q options: NSAnchoredSearch].location != NSNotFound || (mode != 1 && [b rangeOfString: q options: NSAnchoredSearch].location != NSNotFound);
			if (hit) { [hg addObject: a]; [hj addObject: b]; }
		}
	}
	_hangulEntries = hg; _hanjaEntries = hj;
}
- (void)updateView { [self loadDictionary]; [_table reloadData]; }
- (long)totalRecords {                                                                    /* FUN_100001000 */
	if (!_user) return 0; IDX.setSearch(_user, NULL, IDX.all); const void *p[100]; long l[100], t = 0, n; while ((n = IDX.match(_user, 100, p, l)) != 0) t += n; return t;
}
- (long)countFor: (NSString *)s {                                                         /* FUN_100000c4f */
	NSMutableArray *a = [NSMutableArray array]; IDX.setSearch(_sys, (__bridge CFStringRef)s, IDX.exact); IDX.perform(_sys, CollectCB, (__bridge void *)a); return (long)a.count;
}
- (BOOL)canConvertToHanja: (NSString *)reading { for (NSUInteger i = 0; i < reading.length; i++) if ([self countFor: [reading substringWithRange: NSMakeRange(i, 1)]] == 0) return NO; return YES; }
- (BOOL)hangulFieldCheck: (NSString *)s { for (NSUInteger i = 0; i < s.length; i++) if (!IsHangulChar([s characterAtIndex: i])) return NO; return YES; }
- (int)hanjaFieldCheck: (NSString *)hanja hangulReading: (NSString *)reading {
	if (hanja.length != reading.length) return 4;
	for (NSUInteger i = 0; i < hanja.length; i++) if (!IsHanjaChar([hanja characterAtIndex: i])) return 2;
	return [self canConvertToHanja: reading] ? 0 : 5;
}
- (int)validateNewEntry: (NSString *)hanja reading: (NSString *)reading {
	if (reading.length >= 8) return 1; if (![self hangulFieldCheck: reading]) return 3; return [self hanjaFieldCheck: hanja hangulReading: reading];
}
- (int)addRecordHangul: (NSString *)hg hanja: (NSString *)hj {                            /* FUN_100000dcd: 0 ok, -7109 duplicate, -1 failed */
	NSMutableArray *have = [NSMutableArray array]; IDX.setSearch(_user, (__bridge CFStringRef)hg, IDX.exact); IDX.perform(_user, CollectHanjaCB, (__bridge void *)have);
	if ([have containsObject: hj]) return -7109;
	return IDX.add(_user, (__bridge CFStringRef)hg, (__bridge CFDataRef)RecordData(hg, hj), NULL) ? 0 : -1;
}
- (void)promptOnInvalidEntry: (int)code {
	NSString *k = code == 1 ? @"EntryTooLong" : code == 2 ? @"AttemptToRegisterNonHanja" : code == 3 ? @"AttemptToRegisterNonHangul" : code == 4 ? @"HangulHanjaLengthMismatch" : code == 5 ? @"NoMatchingHanjaForHangul" : code == -7109 ? @"DuplicateEntryString" : @"RegistrationFailedString";
	[[NSSound soundNamed: @"Basso"] play];
	NSAlert *a = [NSAlert new]; a.messageText = L(@"RegistrationErrorAlert"); a.informativeText = L(k); [a addButtonWithTitle: L(@"Cancel")]; NSImage *ic = NSApp.applicationIconImage; if (ic) a.icon = ic;
	[a beginSheetModalForWindow: _sheet completionHandler: nil];
}
- (void)closeAddEntrySheetAndSave: (id)sender {
	NSString *hanja = _hanjaF.stringValue, *hangul = _hangulF.stringValue; int c = [self validateNewEntry: hanja reading: hangul];
	if (c == 0) { c = [self addRecordHangul: hangul hanja: hanja]; if (c == 0) { [NSApp stopModal]; [NSApp endSheet: _sheet returnCode: 1]; return; } }
	[self promptOnInvalidEntry: c];
}
- (void)closeAddEntrySheetAndCancel: (id)sender { [NSApp stopModal]; [NSApp endSheet: _sheet returnCode: 2]; }
- (void)didEndSheet: (NSWindow *)sheet returnCode: (int)rc contextInfo: (void *)ci { _didAdd = rc == 1; [sheet orderOut: self]; _hangulF.stringValue = @""; _hanjaF.stringValue = @""; }
- (BOOL)promptForNewEntry {
	_didAdd = NO; [NSApp beginSheet: _sheet modalForWindow: _win modalDelegate: self didEndSelector: @selector(didEndSheet:returnCode:contextInfo:) contextInfo: NULL];
	_saveB.enabled = NO; [NSApp runModalForWindow: _sheet]; return _didAdd;
}
- (void)createNewEntry: (id)sender {
	if ([self promptForNewEntry]) { [self updateView]; long n = [self totalRecords]; [_table selectRowIndexes: [NSIndexSet indexSetWithIndex: (NSUInteger)n] byExtendingSelection: NO]; [_table scrollRowToVisible: n]; }
}
- (void)deleteSelectedEntry: (id)sender {
	NSInteger r = _table.selectedRow; if (r == -1) return;
	NSString *hg = _hangulEntries[r], *hj = _hanjaEntries[r];
	IDX.del(_user, (__bridge CFStringRef)hg, (__bridge CFDataRef)RecordData(hg, hj), NULL);
	[self updateView]; [_table noteNumberOfRowsChanged];
	if (r > 0) { [_table selectRowIndexes: [NSIndexSet indexSetWithIndex: r - 1] byExtendingSelection: NO]; [_table scrollRowToVisible: r - 1]; }
}
- (void)filterDataForSearch: (id)sender { [self updateView]; }
- (NSInteger)numberOfRowsInTableView: (NSTableView *)t { return (NSInteger)_hangulEntries.count; }
- (id)tableView: (NSTableView *)t objectValueForTableColumn: (NSTableColumn *)c row: (NSInteger)r {
	if ([c.identifier isEqual: @"hanja"]) return _hanjaEntries[r]; if ([c.identifier isEqual: @"hangul"]) return _hangulEntries[r]; return nil;
}
- (NSView *)tableView: (NSTableView *)t viewForTableColumn: (NSTableColumn *)c row: (NSInteger)r {    /* the original's cells: a text field inset 6 / 1 (measured: 177 x 16 in a 185 x 18 cell) */
	NSTableCellView *v = [t makeViewWithIdentifier: c.identifier owner: self];
	if (!v) {
		v = [[NSTableCellView alloc] initWithFrame: NSMakeRect(0, 0, c.width, 18)]; v.identifier = c.identifier;
		NSTextField *tf = [NSTextField labelWithString: @""]; tf.frame = NSMakeRect(6, 1, c.width - 8, 16); tf.autoresizingMask = NSViewWidthSizable; tf.lineBreakMode = NSLineBreakByTruncatingTail; [v addSubview: tf]; v.textField = tf;
	}
	v.textField.stringValue = [self tableView: t objectValueForTableColumn: c row: r]; return v;
}
- (void)tableViewSelectionDidChange: (NSNotification *)n { _delB.enabled = _table.selectedRow != -1; }
- (void)controlTextDidChange: (NSNotification *)n {
	if (n.object == _hangulF || n.object == _hanjaF) _saveB.enabled = ![_hangulF.stringValue isEqual: @""] && ![_hanjaF.stringValue isEqual: @""];
}
- (void)controlTextDidEndEditing: (NSNotification *)n {
	if ([n.userInfo[@"NSTextMovement"] intValue] == NSTextMovementReturn && _saveB.enabled) [self closeAddEntrySheetAndSave: nil];
}
- (void)windowWillClose: (NSNotification *)n { [NSApp terminate: self]; }
@end

static NSTextField *Label(NSString *s, NSRect f) { NSTextField *t = [NSTextField labelWithString: s]; t.frame = f; t.alignment = NSTextAlignmentRight; return t; }

@interface AppDelegate : NSObject <NSApplicationDelegate> @property Controller *c; @end
@implementation AppDelegate
- (void)applicationDidFinishLaunching: (NSNotification *)n { @try { [self launch]; } @catch (NSException *e) { NSLog(@"launch failed: %@ %@", e, e.callStackSymbols); } }
- (void)launch {
	Controller *c = [Controller new]; _c = c;
	CGFloat sh = NSScreen.screens.firstObject.frame.size.height;
	NSWindow *w = [[NSWindow alloc] initWithContentRect: NSMakeRect(729, sh - 330 - 310, 419, 310) styleMask: NSWindowStyleMaskTitled | NSWindowStyleMaskClosable | NSWindowStyleMaskMiniaturizable | NSWindowStyleMaskResizable backing: NSBackingStoreBuffered defer: NO];
	w.title = @"HanjaTool"; w.releasedWhenClosed = NO; w.delegate = c; c.win = w;
	CGFloat dy = w.frame.size.height - w.contentView.frame.size.height;      /* title bar: the measured frames count from the window top */
	[w setFrame: NSMakeRect(729, sh - 330 - 310, 419, 310) display: NO]; NSView *cv = w.contentView; CGFloat H = cv.frame.size.height;
	#define TOP(t, h) (H - ((t) - dy) - (h))
	#define INS(x, y, w, h) NSMakeRect((x) + 1, TOP((y) + 1, (h) - 2), (w) - 2, (h) - 2)   /* AX reports a push button / field 1 px larger on each side than its frame */
	NSScrollView *sc = [[NSScrollView alloc] initWithFrame: NSMakeRect(20, TOP(52, 198), 379, 198)]; sc.hasVerticalScroller = YES; sc.autohidesScrollers = YES; sc.borderType = NSBezelBorder; sc.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable;
	NSTableView *t = [[NSTableView alloc] initWithFrame: sc.bounds]; t.style = NSTableViewStylePlain; t.intercellSpacing = NSMakeSize(0, 0); t.usesAlternatingRowBackgroundColors = YES; t.rowHeight = 18; t.columnAutoresizingStyle = NSTableViewLastColumnOnlyAutoresizingStyle; t.allowsColumnReordering = NO;
	for (NSArray *col in @[@[@"hangul", @"Hangul", @185], @[@"hanja", @"Hanja", @192]]) { NSTableColumn *tc = [[NSTableColumn alloc] initWithIdentifier: col[0]]; tc.title = col[1]; tc.width = [col[2] doubleValue]; tc.editable = NO; [t addTableColumn: tc]; }
	t.dataSource = c; t.delegate = c; sc.documentView = t; c.table = t; [cv addSubview: sc];
	NSButton *add = [NSButton buttonWithTitle: @"Add" target: c action: @selector(createNewEntry:)]; add.frame = INS(19, 265, 51, 26); add.autoresizingMask = NSViewMinYMargin | NSViewMaxXMargin;
	NSButton *rem = [NSButton buttonWithTitle: @"Remove" target: c action: @selector(deleteSelectedEntry:)]; rem.frame = INS(80, 265, 75, 26); rem.autoresizingMask = NSViewMinYMargin | NSViewMaxXMargin;
	NSSearchField *sf = [[NSSearchField alloc] initWithFrame: INS(245, 265, 155, 26)]; sf.target = c; sf.action = @selector(filterDataForSearch:); sf.autoresizingMask = NSViewMinYMargin | NSViewMinXMargin; sf.sendsSearchStringImmediately = YES;
	c.addB = add; c.delB = rem; c.search = sf; for (NSView *v in @[add, rem, sf]) [cv addSubview: v];
	NSWindow *s = [[NSWindow alloc] initWithContentRect: NSMakeRect(0, 0, 317, 129) styleMask: NSWindowStyleMaskTitled backing: NSBackingStoreBuffered defer: NO]; s.releasedWhenClosed = NO; c.sheet = s; NSView *sv = s.contentView;
	CGFloat sH = sv.frame.size.height;
	NSTextField *hgl = Label(@"Hangul:", NSMakeRect(30, sH - 20 - 21, 49, 21)), *hjl = Label(@"Hanja:", NSMakeRect(38, sH - 57 - 18, 41, 18));
	NSTextField *hg = [NSTextField textFieldWithString: @""], *hj = [NSTextField textFieldWithString: @""]; hg.frame = NSMakeRect(86, sH - 20 - 24, 211, 24); hj.frame = NSMakeRect(86, sH - 54 - 24, 211, 24);
	hg.delegate = c; hj.delegate = c; c.hangulF = hg; c.hanjaF = hj;
	NSButton *cancel = [NSButton buttonWithTitle: L(@"Cancel") target: c action: @selector(closeAddEntrySheetAndCancel:)]; cancel.frame = NSMakeRect(145, sH - 85 - 24, 70, 24); cancel.keyEquivalent = @"\033";
	NSButton *save = [NSButton buttonWithTitle: @"Save" target: c action: @selector(closeAddEntrySheetAndSave:)]; save.frame = NSMakeRect(227, sH - 85 - 24, 70, 24); save.keyEquivalent = @"\r"; save.enabled = NO; c.saveB = save; c.cancelB = cancel;
	for (NSView *v in @[hgl, hjl, hg, hj, cancel, save]) [sv addSubview: v];
	[w makeKeyAndOrderFront: nil]; [NSApp activateIgnoringOtherApps: YES]; [w makeFirstResponder: t];
}
- (BOOL)applicationShouldTerminateAfterLastWindowClosed: (NSApplication *)a { return YES; }
@end

int main(int argc, const char *argv[]) {
	@autoreleasepool {
		IDXLoad();
		NSApplication *app = NSApplication.sharedApplication;
		NSMenu *bar = MSBuild(kMenu, @"Hanja Tool", @{}, nil, nil);
		for (NSMenuItem *x in bar.itemArray.firstObject.submenu.itemArray) if ([x.title isEqual: @"Services"]) { NSMenu *sv = [[NSMenu alloc] initWithTitle: @"Services"]; x.submenu = sv; app.servicesMenu = sv; }
		app.mainMenu = bar; app.windowsMenu = bar.itemArray.lastObject.submenu;
		AppDelegate *d = [AppDelegate new]; app.delegate = d; [app run];
	}
	return 0;
}
