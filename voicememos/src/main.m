/* Voice Memos (com.apple.VoiceMemos) as a program on the Mac's AppKit: sidebar (All Recordings, Favorites, Recently Deleted),
 * the list of recordings, the detail with the waveform and play controls, and the red Record button.
 * Written for pearOS (docs/development/DEFAULT-APPS.md).  Recordings are m4a files in the group container, as the original keeps them;
 * titles are read from CloudRecordings.db (Core Data, table ZCLOUDRECORDING) when it exists.  iCloud sync is not done. */
#import "menu.h"
#import <AVFoundation/AVFoundation.h>
#import <sqlite3.h>

static NSString *RecDir(void) {
	NSString *e = NSProcessInfo.processInfo.environment[@"VM_DIR"]; if (e) return e;
	return [NSHomeDirectory() stringByAppendingPathComponent: @"Library/Group Containers/group.com.apple.VoiceMemos.shared/Recordings"];
}

#pragma mark Model

@interface VMRec : NSObject
@property (copy) NSString *title, *path; @property (strong) NSDate *date; @property double duration; @property BOOL favorite;
@end
@implementation VMRec @end

static NSArray<VMRec *> *LoadRecordings(void) {
	NSMutableDictionary<NSString *, NSString *> *labels = [NSMutableDictionary dictionary]; NSMutableSet *favs = [NSMutableSet set];
	sqlite3 *db = NULL; NSString *dbp = [RecDir() stringByAppendingPathComponent: @"CloudRecordings.db"];
	if (sqlite3_open_v2(dbp.fileSystemRepresentation, &db, SQLITE_OPEN_READONLY, NULL) == SQLITE_OK) {
		sqlite3_stmt *st = NULL;
		if (sqlite3_prepare_v2(db, "select ZPATH, ZCUSTOMLABEL, ZISFAVORITE from ZCLOUDRECORDING", -1, &st, NULL) == SQLITE_OK) {
			while (sqlite3_step(st) == SQLITE_ROW) {
				const char *p = (const char *)sqlite3_column_text(st, 0), *l = (const char *)sqlite3_column_text(st, 1);
				if (p && l) labels[[@(p) lastPathComponent]] = @(l);
				if (p && sqlite3_column_int(st, 2)) [favs addObject: [@(p) lastPathComponent]];
			}
			sqlite3_finalize(st);
		}
	}
	if (db) sqlite3_close(db);
	NSMutableArray *r = [NSMutableArray array]; NSFileManager *fm = NSFileManager.defaultManager;
	for (NSString *f in [fm contentsOfDirectoryAtPath: RecDir() error: nil]) {
		if (![f.pathExtension isEqualToString: @"m4a"] && ![f.pathExtension isEqualToString: @"qta"]) continue;
		NSString *p = [RecDir() stringByAppendingPathComponent: f];
		VMRec *m = [VMRec new]; m.path = p; m.title = labels[f] ?: f.stringByDeletingPathExtension;
		m.date = [fm attributesOfItemAtPath: p error: nil][NSFileCreationDate] ?: NSDate.date; m.favorite = [favs containsObject: f];
		AVURLAsset *a = [AVURLAsset URLAssetWithURL: [NSURL fileURLWithPath: p] options: nil]; m.duration = CMTimeGetSeconds(a.duration); if (isnan(m.duration)) m.duration = 0;
		[r addObject: m];
	}
	[r sortUsingComparator: ^NSComparisonResult(VMRec *a, VMRec *b) { return [b.date compare: a.date]; }];
	return r;
}

static NSString *Dur(double d) { int s = (int)d; return s >= 3600 ? [NSString stringWithFormat: @"%d:%02d:%02d", s / 3600, s / 60 % 60, s % 60] : [NSString stringWithFormat: @"%d:%02d", s / 60, s % 60]; }

#pragma mark Waveform

@interface VMWave : NSView @property (strong) NSArray<NSNumber *> *levels; @property double progress; @end
@implementation VMWave
- (void)drawRect: (NSRect)r {
	[NSColor.tertiaryLabelColor setFill]; NSUInteger n = _levels.count; if (!n) { NSRectFill(NSMakeRect(0, NSMidY(self.bounds), NSWidth(self.bounds), 1)); return; }
	CGFloat w = NSWidth(self.bounds) / n, mid = NSMidY(self.bounds);
	for (NSUInteger i = 0; i < n; i++) {
		CGFloat h = MAX(2, _levels[i].floatValue * NSHeight(self.bounds) * 0.9);
		[[NSColor.controlAccentColor colorWithAlphaComponent: i / (double)n <= _progress ? 1 : 0.35] set];
		[[NSBezierPath bezierPathWithRoundedRect: NSMakeRect(i * w + 0.5, mid - h / 2, MAX(1, w - 1.5), h) xRadius: 1 yRadius: 1] fill];
	}
}
@end

#pragma mark Controller

@interface VMApp : NSObject <NSApplicationDelegate, NSTableViewDataSource, NSTableViewDelegate, NSOutlineViewDataSource, NSOutlineViewDelegate, AVAudioPlayerDelegate, AVAudioRecorderDelegate, NSToolbarDelegate>
@end
@implementation VMApp {
	NSWindow *_win; NSOutlineView *_side; NSTableView *_table; NSTextField *_title, *_date, *_time; VMWave *_wave; NSButton *_play, *_rec; NSView *_empty; NSArray *_detailViews;
	NSArray<VMRec *> *_all, *_shown; NSArray<NSString *> *_items; NSInteger _filter; AVAudioPlayer *_player; AVAudioRecorder *_recorder; NSTimer *_timer;
}
- (void)applicationDidFinishLaunching: (NSNotification *)n {
	_items = @[@"All Recordings"]; [self buildMenu]; [self buildWindow]; [self reload];
	[_win makeKeyAndOrderFront: nil]; [NSApp activateIgnoringOtherApps: YES];
}
- (BOOL)applicationShouldTerminateAfterLastWindowClosed: (NSApplication *)a { return YES; }
- (void)buildMenu {
	PMenuBuild(@"Voice Memos\n  About Voice Memos\n  ---\n  Settings…\n  Reset Identifier…\n  ---\n  Services\n    No Services Apply\n    Services Settings…\n  ---\n  Hide Voice Memos\n  Hide Others\n  Show All\n  ---\n  Quit Voice Memos\n  Quit and Keep Windows\n"
"File\n  Start New Recording\n  Done Editing\n  Duplicate\n  Rename…\n  ---\n  ---\n  ---\n  Close\n  Close All\n  ---\n"
"Edit\n  Undo\n  Redo\n  ---\n  Cut\n  Copy\n  Paste\n  Paste and Match Style\n  Delete\n  Select All\n  ---\n  Edit Recording\n  Trim Recording\n  Favorite Recording\n  Enhance Recording\n  Skip Silence\n  Studio Voice\n  ---\n  Spelling and Grammar\n    Check Document Now\n    ---\n    Check Spelling While Typing\n    Check Grammar With Spelling\n    Correct Spelling Automatically\n  Substitutions\n    Smart Substitutions\n    ---\n    Smart Copy/Paste\n    Smart Quotes\n    Smart Dashes\n    Smart Links\n    Text Replacement\n  Transformations\n    Make Upper Case\n    Make Lower Case\n    Capitalize\n  Speech\n    Start Speaking\n    Stop Speaking\n  ---\n  AutoFill\n    Contact…\n    Passwords…\n    Credit Card…\n  Start Dictation…\n  Emoji & Symbols\n"
"View\n  Show Sidebar\n  Enter Full Screen\n"
"Controls\n  Play/Pause Recording\n  Jump Backward 15s\n  Jump Forward 15s\n"
"Window\n  Minimize\n  Zoom\n  ---\n  Bring All to Front\n"
"Help\n  Voice Memos Help\n", self, @{@"Start New Recording": @[@"newRec:", @"n", @(NSEventModifierFlagCommand)], @"Play/Pause Recording": @[@"playPause:", @" ", @0], @"Jump Backward 15s": @[@"skipBack:", @"", @0], @"Jump Forward 15s": @[@"skipFwd:", @"", @0]});
}
- (NSButton *)symbol: (NSString *)s sel: (SEL)a size: (CGFloat)sz {
	NSButton *b = [NSButton buttonWithImage: [NSImage imageWithSystemSymbolName: s accessibilityDescription: nil] target: self action: a];
	b.bordered = NO; b.symbolConfiguration = [NSImageSymbolConfiguration configurationWithPointSize: sz weight: NSFontWeightRegular]; return b;
}
- (void)buildWindow {
	_win = [[NSWindow alloc] initWithContentRect: NSMakeRect(128, 71, 1024, 698) styleMask: NSWindowStyleMaskTitled | NSWindowStyleMaskClosable | NSWindowStyleMaskMiniaturizable | NSWindowStyleMaskResizable | NSWindowStyleMaskFullSizeContentView backing: NSBackingStoreBuffered defer: NO];
	_win.title = @"All Recordings"; _win.minSize = NSMakeSize(640, 400); _win.releasedWhenClosed = NO; _win.restorable = NO; _win.titlebarAppearsTransparent = NO;
	NSSplitViewController *sc = [NSSplitViewController new];
	// sidebar (hidden at first, as in the original)
	NSViewController *svc = [NSViewController new]; NSScrollView *ss = [[NSScrollView alloc] initWithFrame: NSMakeRect(0, 0, 200, 600)]; _side = [[NSOutlineView alloc] initWithFrame: ss.bounds]; _side.headerView = nil; _side.style = NSTableViewStyleSourceList;
	NSTableColumn *scol = [[NSTableColumn alloc] initWithIdentifier: @"s"]; [_side addTableColumn: scol]; _side.outlineTableColumn = scol; _side.dataSource = self; _side.delegate = self; ss.documentView = _side; ss.drawsBackground = NO; svc.view = ss;
	NSSplitViewItem *si = [NSSplitViewItem sidebarWithViewController: svc]; si.minimumThickness = 180; si.maximumThickness = 280; si.collapsed = YES; [sc addSplitViewItem: si];
	// list pane: 320 points wide, the table, the empty state and the red Record button
	NSViewController *lvc = [NSViewController new]; NSView *lv = [[NSView alloc] initWithFrame: NSMakeRect(0, 0, 320, 698)]; lvc.view = lv;
	NSScrollView *ls = [[NSScrollView alloc] initWithFrame: NSMakeRect(0, 70, 320, 570)]; ls.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable; _table = [[NSTableView alloc] initWithFrame: ls.bounds]; _table.headerView = nil; _table.rowHeight = 56;
	NSTableColumn *tc = [[NSTableColumn alloc] initWithIdentifier: @"t"]; tc.resizingMask = NSTableColumnAutoresizingMask; [_table addTableColumn: tc]; _table.dataSource = self; _table.delegate = self; ls.documentView = _table; ls.hasVerticalScroller = NO; [lv addSubview: ls];
	_empty = [[NSView alloc] initWithFrame: NSMakeRect(0, 200, 320, 200)]; _empty.autoresizingMask = NSViewWidthSizable | NSViewMinYMargin | NSViewMaxYMargin;
	NSImageView *fi = [NSImageView imageViewWithImage: [NSImage imageWithSystemSymbolName: @"folder" accessibilityDescription: nil]]; fi.symbolConfiguration = [NSImageSymbolConfiguration configurationWithPointSize: 48 weight: NSFontWeightLight]; fi.contentTintColor = NSColor.tertiaryLabelColor; fi.frame = NSMakeRect(130, 110, 60, 56); [_empty addSubview: fi];
	NSTextField *e1 = [NSTextField labelWithString: @"No Recordings"]; e1.font = [NSFont systemFontOfSize: 17 weight: NSFontWeightBold]; e1.alignment = NSTextAlignmentCenter; e1.frame = NSMakeRect(0, 78, 320, 22); [_empty addSubview: e1];
	NSTextField *e2 = [NSTextField labelWithString: @"Click the Record button to start a Voice Memo"]; e2.font = [NSFont systemFontOfSize: 11]; e2.textColor = NSColor.secondaryLabelColor; e2.alignment = NSTextAlignmentCenter; e2.frame = NSMakeRect(0, 58, 320, 14); [_empty addSubview: e2]; [lv addSubview: _empty];
	_rec = [NSButton buttonWithTitle: @"" target: self action: @selector(toggleRec:)]; _rec.bordered = NO; _rec.wantsLayer = YES; _rec.layer.cornerRadius = 20; _rec.layer.backgroundColor = [NSColor colorWithRed: 1 green: 0.22 blue: 0.24 alpha: 1].CGColor; _rec.toolTip = @"Record"; _rec.frame = NSMakeRect(140, 20, 40, 40); _rec.autoresizingMask = NSViewMinXMargin | NSViewMaxXMargin | NSViewMaxYMargin; [lv addSubview: _rec];
	NSSplitViewItem *li = [NSSplitViewItem contentListWithViewController: lvc]; li.minimumThickness = 280; li.maximumThickness = 400; [sc addSplitViewItem: li];
	// detail
	NSViewController *dvc = [NSViewController new]; NSView *dv = [[NSView alloc] initWithFrame: NSMakeRect(0, 0, 704, 698)]; dvc.view = dv;
	_title = [NSTextField labelWithString: @""]; _title.font = [NSFont systemFontOfSize: 22 weight: NSFontWeightBold];
	_date = [NSTextField labelWithString: @""]; _date.textColor = NSColor.secondaryLabelColor;
	_wave = [[VMWave alloc] initWithFrame: NSZeroRect]; _time = [NSTextField labelWithString: @""]; _time.font = [NSFont monospacedDigitSystemFontOfSize: 12 weight: NSFontWeightRegular]; _time.textColor = NSColor.secondaryLabelColor;
	_play = [self symbol: @"play.fill" sel: @selector(playPause:) size: 24]; NSButton *back = [self symbol: @"gobackward.15" sel: @selector(skipBack:) size: 20], *fwd = [self symbol: @"goforward.15" sel: @selector(skipFwd:) size: 20];
	NSArray *dvs = @[_title, _date, _wave, _time, back, _play, fwd]; _detailViews = dvs;
	for (NSView *v in dvs) { v.translatesAutoresizingMaskIntoConstraints = NO; [dv addSubview: v]; }
	NSDictionary *vs = NSDictionaryOfVariableBindings(_title, _date, _wave, _time);
	[NSLayoutConstraint activateConstraints: [[NSLayoutConstraint constraintsWithVisualFormat: @"H:|-24-[_title]-24-|" options: 0 metrics: nil views: vs] arrayByAddingObjectsFromArray: [[NSLayoutConstraint constraintsWithVisualFormat: @"H:|-24-[_date]-24-|" options: 0 metrics: nil views: vs] arrayByAddingObjectsFromArray: [[NSLayoutConstraint constraintsWithVisualFormat: @"H:|-24-[_wave]-24-|" options: 0 metrics: nil views: vs] arrayByAddingObjectsFromArray: [NSLayoutConstraint constraintsWithVisualFormat: @"V:|-80-[_title]-2-[_date]-24-[_wave(120)]-8-[_time]" options: 0 metrics: nil views: vs]]]]];
	[NSLayoutConstraint activateConstraints: @[[_play.centerXAnchor constraintEqualToAnchor: dv.centerXAnchor], [_play.bottomAnchor constraintEqualToAnchor: dv.bottomAnchor constant: -30], [back.trailingAnchor constraintEqualToAnchor: _play.leadingAnchor constant: -24], [back.centerYAnchor constraintEqualToAnchor: _play.centerYAnchor], [fwd.leadingAnchor constraintEqualToAnchor: _play.trailingAnchor constant: 24], [fwd.centerYAnchor constraintEqualToAnchor: _play.centerYAnchor]]];
	NSSplitViewItem *di = [NSSplitViewItem splitViewItemWithViewController: dvc]; di.minimumThickness = 320; [sc addSplitViewItem: di];
	_win.contentViewController = sc; [_win setFrame: NSMakeRect(128, 800 - 31 - 698, 1024, 698) display: NO];
	NSToolbar *tb = [[NSToolbar alloc] initWithIdentifier: @"main"]; tb.displayMode = NSToolbarDisplayModeIconOnly; tb.delegate = self; _win.toolbar = tb; _win.toolbarStyle = NSWindowToolbarStyleUnified;
	[_side expandItem: nil];
	NSTitlebarAccessoryViewController *acc = [NSTitlebarAccessoryViewController new]; NSView *box = [[NSView alloc] initWithFrame: NSMakeRect(0, 0, 100, 28)];
	NSButton *nf = [NSButton buttonWithImage: [NSImage imageWithSystemSymbolName: @"folder.badge.plus" accessibilityDescription: @"New Folder"] target: nil action: NULL]; nf.bezelStyle = NSBezelStyleTexturedRounded; nf.frame = NSMakeRect(0, 0, 44, 28); nf.enabled = NO; nf.toolTip = @"New Folder (not implemented)"; [box addSubview: nf];
	NSButton *tg = [NSButton buttonWithImage: [NSImage imageWithSystemSymbolName: @"sidebar.left" accessibilityDescription: @"Sidebar"] target: nil action: @selector(toggleSidebar:)]; tg.bezelStyle = NSBezelStyleTexturedRounded; tg.frame = NSMakeRect(52, 0, 44, 28); [box addSubview: tg]; acc.view = box; acc.layoutAttribute = NSLayoutAttributeLeft; [_win addTitlebarAccessoryViewController: acc];
}
- (NSArray *)toolbarDefaultItemIdentifiers: (NSToolbar *)t { return @[NSToolbarFlexibleSpaceItemIdentifier, @"search"]; }
- (NSArray *)toolbarAllowedItemIdentifiers: (NSToolbar *)t { return [self toolbarDefaultItemIdentifiers: t]; }
- (NSToolbarItem *)toolbar: (NSToolbar *)t itemForItemIdentifier: (NSString *)i willBeInsertedIntoToolbar: (BOOL)f {
	if ([i isEqual: @"search"]) { NSSearchToolbarItem *s = [[NSSearchToolbarItem alloc] initWithItemIdentifier: i]; s.searchField.placeholderString = @"Search"; s.preferredWidthForSearchField = 325; return s; }
	if ([i isEqual: @"toggle"]) { NSToolbarItem *x = [[NSToolbarItem alloc] initWithItemIdentifier: i]; x.image = [NSImage imageWithSystemSymbolName: @"sidebar.left" accessibilityDescription: @"Sidebar"]; x.label = @"Sidebar"; x.action = @selector(toggleSidebar:); x.bordered = YES; return x; }
	return nil;
}
#pragma mark Data
- (void)reload { _all = LoadRecordings(); [self applyFilter]; }
- (void)applyFilter {
	NSMutableArray *r = [NSMutableArray array];
	if (_filter != 2) for (VMRec *m in _all) if (_filter == 0 || m.favorite) [r addObject: m];
	_shown = r; _empty.hidden = r.count > 0; [_table reloadData]; if (r.count) [_table selectRowIndexes: [NSIndexSet indexSetWithIndex: 0] byExtendingSelection: NO]; else [self show: nil];
}
- (void)show: (VMRec *)m {
	[_player stop]; _player = nil; _play.image = [NSImage imageWithSystemSymbolName: @"play.fill" accessibilityDescription: nil];
	_title.stringValue = m.title ?: @""; _date.stringValue = m ? [NSDateFormatter localizedStringFromDate: m.date dateStyle: NSDateFormatterLongStyle timeStyle: NSDateFormatterShortStyle] : @"";
	_time.stringValue = m ? Dur(m.duration) : @""; _wave.progress = 0; _wave.levels = m ? [self levels: m] : nil; _wave.needsDisplay = YES; for (NSView *v in _detailViews) v.hidden = !m;
}
- (NSArray *)levels: (VMRec *)m { /* peaks of the first channel in 100 buckets */
	AVAudioFile *f = [[AVAudioFile alloc] initForReading: [NSURL fileURLWithPath: m.path] error: nil]; if (!f || !f.length) return @[];
	AVAudioPCMBuffer *b = [[AVAudioPCMBuffer alloc] initWithPCMFormat: f.processingFormat frameCapacity: (AVAudioFrameCount)MIN(f.length, 4000000)]; if (![f readIntoBuffer: b error: nil]) return @[];
	NSMutableArray *o = [NSMutableArray array]; AVAudioFrameCount per = MAX(1, b.frameLength / 100); const float *d = b.floatChannelData[0];
	for (AVAudioFrameCount i = 0; i + per <= b.frameLength; i += per) { float p = 0; for (AVAudioFrameCount k = i; k < i + per; k++) p = MAX(p, fabsf(d[k])); [o addObject: @(MIN(1, p * 1.5))]; }
	return o;
}
- (NSInteger)numberOfRowsInTableView: (NSTableView *)t { return _shown.count; }
- (NSView *)tableView: (NSTableView *)t viewForTableColumn: (NSTableColumn *)c row: (NSInteger)r {
	VMRec *m = _shown[r]; NSTableCellView *v = [[NSTableCellView alloc] initWithFrame: NSMakeRect(0, 0, 280, 56)];
	NSTextField *a = [NSTextField labelWithString: m.title], *b = [NSTextField labelWithString: [NSDateFormatter localizedStringFromDate: m.date dateStyle: NSDateFormatterMediumStyle timeStyle: NSDateFormatterNoStyle]], *d = [NSTextField labelWithString: Dur(m.duration)];
	a.font = [NSFont systemFontOfSize: 13 weight: NSFontWeightSemibold]; for (NSTextField *x in @[b, d]) { x.font = [NSFont systemFontOfSize: 11]; x.textColor = NSColor.secondaryLabelColor; }
	a.frame = NSMakeRect(12, 31, 256, 17); b.frame = NSMakeRect(12, 9, 180, 15); d.frame = NSMakeRect(200, 9, 68, 15); d.alignment = NSTextAlignmentRight;
	[v addSubview: a]; [v addSubview: b]; [v addSubview: d]; return v;
}
- (void)tableViewSelectionDidChange: (NSNotification *)n { NSInteger r = _table.selectedRow; [self show: r >= 0 ? _shown[r] : nil]; }
- (NSInteger)outlineView: (NSOutlineView *)o numberOfChildrenOfItem: (id)i { return i ? 0 : _items.count; }
- (id)outlineView: (NSOutlineView *)o child: (NSInteger)k ofItem: (id)i { return _items[k]; }
- (BOOL)outlineView: (NSOutlineView *)o isItemExpandable: (id)i { return NO; }
- (NSView *)outlineView: (NSOutlineView *)o viewForTableColumn: (NSTableColumn *)c item: (NSString *)i {
	NSTableCellView *v = [[NSTableCellView alloc] initWithFrame: NSMakeRect(0, 0, 200, 28)]; NSString *sym = @[@"waveform", @"heart", @"trash"][[_items indexOfObject: i]];
	NSImageView *iv = [NSImageView imageViewWithImage: [NSImage imageWithSystemSymbolName: sym accessibilityDescription: nil]]; iv.frame = NSMakeRect(6, 5, 18, 18); iv.contentTintColor = NSColor.controlAccentColor;
	NSTextField *t = [NSTextField labelWithString: i]; t.frame = NSMakeRect(30, 6, 160, 17); [v addSubview: iv]; [v addSubview: t]; return v;
}
- (void)outlineViewSelectionDidChange: (NSNotification *)n { if (_side.selectedRow >= 0) { _filter = _side.selectedRow; [self applyFilter]; } }
#pragma mark Actions
- (void)playPause: (id)s {
	if (_player.playing) { [_player pause]; _play.image = [NSImage imageWithSystemSymbolName: @"play.fill" accessibilityDescription: nil]; [_timer invalidate]; return; }
	NSInteger r = _table.selectedRow; if (r < 0) return;
	if (!_player) { _player = [[AVAudioPlayer alloc] initWithContentsOfURL: [NSURL fileURLWithPath: _shown[r].path] error: nil]; _player.delegate = self; }
	[_player play]; _play.image = [NSImage imageWithSystemSymbolName: @"pause.fill" accessibilityDescription: nil];
	_timer = [NSTimer scheduledTimerWithTimeInterval: 0.1 repeats: YES block: ^(NSTimer *t) { self->_wave.progress = self->_player.currentTime / MAX(0.1, self->_player.duration); self->_wave.needsDisplay = YES; self->_time.stringValue = Dur(self->_player.currentTime); }];
}
- (void)audioPlayerDidFinishPlaying: (AVAudioPlayer *)p successfully: (BOOL)ok { [_timer invalidate]; _player = nil; _play.image = [NSImage imageWithSystemSymbolName: @"play.fill" accessibilityDescription: nil]; _wave.progress = 0; _wave.needsDisplay = YES; }
- (void)skipBack: (id)s { _player.currentTime = MAX(0, _player.currentTime - 15); }
- (void)skipFwd: (id)s { _player.currentTime = MIN(_player.duration, _player.currentTime + 15); }
- (void)newRec: (id)s { [self toggleRec: s]; }
- (void)toggleRec: (id)s {
	if (_recorder.recording) { [_recorder stop]; _recorder = nil; _rec.layer.cornerRadius = 20; [self reload]; return; }
	[NSFileManager.defaultManager createDirectoryAtPath: RecDir() withIntermediateDirectories: YES attributes: nil error: nil];
	NSDateFormatter *f = [NSDateFormatter new]; f.dateFormat = @"yyyyMMdd HHmmss"; NSString *p = [RecDir() stringByAppendingPathComponent: [[f stringFromDate: NSDate.date] stringByAppendingString: @".m4a"]];
	NSDictionary *set = @{AVFormatIDKey: @(kAudioFormatMPEG4AAC), AVSampleRateKey: @48000, AVNumberOfChannelsKey: @1};
	NSError *e; _recorder = [[AVAudioRecorder alloc] initWithURL: [NSURL fileURLWithPath: p] settings: set error: &e];
	if (!_recorder || ![_recorder record]) { _recorder = nil; NSAlert *a = [NSAlert new]; a.messageText = @"Voice Memos cannot record."; a.informativeText = e.localizedDescription ?: @"No input device or microphone access."; [a runModal]; return; }
	_rec.layer.cornerRadius = 8;
}
@end

int main(int argc, char **argv) {
	@autoreleasepool {
		if (argc > 1 && !strcmp(argv[1], "--selftest")) { printf("recordings: %lu in %s\n", (unsigned long)LoadRecordings().count, RecDir().UTF8String); return 0; }
		NSApplication *a = NSApplication.sharedApplication; a.activationPolicy = NSApplicationActivationPolicyRegular; VMApp *d = [VMApp new]; a.delegate = d; [a run];
	}
	return 0;
}
