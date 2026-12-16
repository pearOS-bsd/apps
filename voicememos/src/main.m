/* Voice Memos (com.apple.VoiceMemos) as a program on the Mac's AppKit: sidebar (All Recordings, Favorites, Recently Deleted),
 * the list of recordings, the detail with the waveform and play controls, and the red Record button.
 * Written for pearOS (docs/development/DEFAULT-APPS.md).  Recordings are m4a files in the group container, as the original keeps them;
 * titles are read from CloudRecordings.db (Core Data, table ZCLOUDRECORDING) when it exists.  iCloud sync is not done. */
#import <Cocoa/Cocoa.h>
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
		([NSColor.controlAccentColor colorWithAlphaComponent: i / (double)n <= _progress ? 1 : 0.35]).set;
		[[NSBezierPath bezierPathWithRoundedRect: NSMakeRect(i * w + 0.5, mid - h / 2, MAX(1, w - 1.5), h) xRadius: 1 yRadius: 1] fill];
	}
}
@end

#pragma mark Controller

@interface VMApp : NSObject <NSApplicationDelegate, NSTableViewDataSource, NSTableViewDelegate, NSOutlineViewDataSource, NSOutlineViewDelegate, AVAudioPlayerDelegate, AVAudioRecorderDelegate>
@end
@implementation VMApp {
	NSWindow *_win; NSOutlineView *_side; NSTableView *_table; NSTextField *_title, *_date, *_time; VMWave *_wave; NSButton *_play, *_rec;
	NSArray<VMRec *> *_all, *_shown; NSArray<NSString *> *_items; NSInteger _filter; AVAudioPlayer *_player; AVAudioRecorder *_recorder; NSTimer *_timer;
}
- (void)applicationDidFinishLaunching: (NSNotification *)n {
	_items = @[@"All Recordings", @"Favorites", @"Recently Deleted"]; [self buildMenu]; [self buildWindow]; [self reload];
	[_win makeKeyAndOrderFront: nil]; [NSApp activateIgnoringOtherApps: YES];
}
- (BOOL)applicationShouldTerminateAfterLastWindowClosed: (NSApplication *)a { return YES; }
- (void)buildMenu {
	NSMenu *bar = [NSMenu new]; NSApp.mainMenu = bar;
	void (^add)(NSString *, NSArray *) = ^(NSString *t, NSArray *items) {
		NSMenuItem *mi = [bar addItemWithTitle: t action: nil keyEquivalent: @""]; NSMenu *m = [[NSMenu alloc] initWithTitle: t]; mi.submenu = m;
		for (NSArray *i in items) { if (!i.count) { [m addItem: NSMenuItem.separatorItem]; continue; }
			NSMenuItem *x = [m addItemWithTitle: i[0] action: NSSelectorFromString(i[1]) keyEquivalent: i[2]]; if ([i[1] isEqual: @"newRec:"] || [i[1] isEqual: @"toggleRec:"]) x.target = self; if (i.count > 3) x.keyEquivalentModifierMask = [i[3] unsignedIntegerValue]; }
	};
	add(@"Voice Memos", @[@[@"About Voice Memos", @"orderFrontStandardAboutPanel:", @""], @[], @[@"Hide Voice Memos", @"hide:", @"h"], @[@"Hide Others", @"hideOtherApplications:", @"h", @(NSEventModifierFlagOption | NSEventModifierFlagCommand)], @[@"Show All", @"unhideAllApplications:", @""], @[], @[@"Quit Voice Memos", @"terminate:", @"q"]]);
	add(@"File", @[@[@"New Recording", @"newRec:", @"n"], @[], @[@"Close Window", @"performClose:", @"w"]]);
	add(@"Edit", @[@[@"Undo", @"undo:", @"z"], @[@"Redo", @"redo:", @"Z"], @[], @[@"Cut", @"cut:", @"x"], @[@"Copy", @"copy:", @"c"], @[@"Paste", @"paste:", @"v"], @[@"Delete", @"delete:", @""], @[@"Select All", @"selectAll:", @"a"]]);
	add(@"Recording", @[@[@"Play", @"playPause:", @" "]]);
	add(@"View", @[@[@"Enter Full Screen", @"toggleFullScreen:", @"f", @(NSEventModifierFlagControl | NSEventModifierFlagCommand)]]);
	add(@"Window", @[@[@"Minimize", @"performMiniaturize:", @"m"], @[@"Zoom", @"performZoom:", @""]]);
	add(@"Help", @[]);
}
- (NSButton *)symbol: (NSString *)s sel: (SEL)a size: (CGFloat)sz {
	NSButton *b = [NSButton buttonWithImage: [NSImage imageWithSystemSymbolName: s accessibilityDescription: nil] target: self action: a];
	b.bordered = NO; b.symbolConfiguration = [NSImageSymbolConfiguration configurationWithPointSize: sz weight: NSFontWeightRegular]; return b;
}
- (void)buildWindow {
	_win = [[NSWindow alloc] initWithContentRect: NSMakeRect(0, 0, 900, 600) styleMask: NSWindowStyleMaskTitled | NSWindowStyleMaskClosable | NSWindowStyleMaskMiniaturizable | NSWindowStyleMaskResizable | NSWindowStyleMaskFullSizeContentView backing: NSBackingStoreBuffered defer: NO];
	_win.title = @"Voice Memos"; _win.minSize = NSMakeSize(560, 360); [_win center]; _win.releasedWhenClosed = NO; _win.restorable = NO;
	NSSplitView *sp = [[NSSplitView alloc] initWithFrame: [_win.contentView bounds]]; sp.vertical = YES; sp.dividerStyle = NSSplitViewDividerStyleThin; sp.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable;
	// sidebar
	NSScrollView *ss = [[NSScrollView alloc] initWithFrame: NSMakeRect(0, 0, 200, 600)]; _side = [[NSOutlineView alloc] initWithFrame: ss.bounds]; _side.headerView = nil; _side.style = NSTableViewStyleSourceList;
	NSTableColumn *sc = [[NSTableColumn alloc] initWithIdentifier: @"s"]; [_side addTableColumn: sc]; _side.outlineTableColumn = sc; _side.dataSource = self; _side.delegate = self; ss.documentView = _side; ss.drawsBackground = NO;
	NSVisualEffectView *sv = [[NSVisualEffectView alloc] initWithFrame: ss.frame]; sv.material = NSVisualEffectMaterialSidebar; sv.blendingMode = NSVisualEffectBlendingModeBehindWindow; ss.frame = sv.bounds; ss.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable; [sv addSubview: ss];
	// list
	NSScrollView *ls = [[NSScrollView alloc] initWithFrame: NSMakeRect(0, 0, 280, 600)]; _table = [[NSTableView alloc] initWithFrame: ls.bounds]; _table.headerView = nil; _table.rowHeight = 56;
	NSTableColumn *tc = [[NSTableColumn alloc] initWithIdentifier: @"t"]; tc.resizingMask = NSTableColumnAutoresizingMask; [_table addTableColumn: tc]; _table.dataSource = self; _table.delegate = self; ls.documentView = _table; ls.hasVerticalScroller = YES;
	// detail
	NSView *dv = [[NSView alloc] initWithFrame: NSMakeRect(0, 0, 420, 600)];
	_title = [NSTextField labelWithString: @""]; _title.font = [NSFont systemFontOfSize: 22 weight: NSFontWeightBold];
	_date = [NSTextField labelWithString: @""]; _date.textColor = NSColor.secondaryLabelColor;
	_wave = [[VMWave alloc] initWithFrame: NSZeroRect]; _time = [NSTextField labelWithString: @"0:00"]; _time.font = [NSFont monospacedDigitSystemFontOfSize: 12 weight: NSFontWeightRegular]; _time.textColor = NSColor.secondaryLabelColor;
	_play = [self symbol: @"play.fill" sel: @selector(playPause:) size: 24]; NSButton *back = [self symbol: @"gobackward.15" sel: @selector(skipBack:) size: 20], *fwd = [self symbol: @"goforward.15" sel: @selector(skipFwd:) size: 20];
	_rec = [NSButton buttonWithTitle: @"" target: self action: @selector(toggleRec:)]; _rec.bordered = NO; _rec.wantsLayer = YES; _rec.layer.cornerRadius = 15; _rec.layer.backgroundColor = NSColor.systemRedColor.CGColor; _rec.toolTip = @"Record";
	for (NSView *v in @[_title, _date, _wave, _time, back, _play, fwd, _rec]) { v.translatesAutoresizingMaskIntoConstraints = NO; [dv addSubview: v]; }
	NSDictionary *vs = NSDictionaryOfVariableBindings(_title, _date, _wave, _time, back, _play, fwd, _rec);
	[NSLayoutConstraint activateConstraints: [[NSLayoutConstraint constraintsWithVisualFormat: @"H:|-24-[_title]-24-|" options: 0 metrics: nil views: vs] arrayByAddingObjectsFromArray: [[NSLayoutConstraint constraintsWithVisualFormat: @"H:|-24-[_date]-24-|" options: 0 metrics: nil views: vs] arrayByAddingObjectsFromArray: [[NSLayoutConstraint constraintsWithVisualFormat: @"H:|-24-[_wave]-24-|" options: 0 metrics: nil views: vs] arrayByAddingObjectsFromArray: [NSLayoutConstraint constraintsWithVisualFormat: @"V:|-60-[_title]-2-[_date]-24-[_wave(120)]-8-[_time]" options: 0 metrics: nil views: vs]]]]];
	[NSLayoutConstraint activateConstraints: @[[_play.centerXAnchor constraintEqualToAnchor: dv.centerXAnchor], [_play.bottomAnchor constraintEqualToAnchor: dv.bottomAnchor constant: -20], [back.trailingAnchor constraintEqualToAnchor: _play.leadingAnchor constant: -24], [back.centerYAnchor constraintEqualToAnchor: _play.centerYAnchor], [fwd.leadingAnchor constraintEqualToAnchor: _play.trailingAnchor constant: 24], [fwd.centerYAnchor constraintEqualToAnchor: _play.centerYAnchor], [_rec.widthAnchor constraintEqualToConstant: 30], [_rec.heightAnchor constraintEqualToConstant: 30], [_rec.leadingAnchor constraintEqualToAnchor: dv.leadingAnchor constant: 20], [_rec.centerYAnchor constraintEqualToAnchor: _play.centerYAnchor]]];
	[sp addSubview: sv]; [sp addSubview: ls]; [sp addSubview: dv]; _win.contentView = sp;
	[sp setPosition: 200 ofDividerAtIndex: 0]; [sp setPosition: 480 ofDividerAtIndex: 1]; [_side expandItem: nil]; [_side selectRowIndexes: [NSIndexSet indexSetWithIndex: 0] byExtendingSelection: NO];
}
#pragma mark Data
- (void)reload { _all = LoadRecordings(); [self applyFilter]; }
- (void)applyFilter {
	NSMutableArray *r = [NSMutableArray array];
	if (_filter != 2) for (VMRec *m in _all) if (_filter == 0 || m.favorite) [r addObject: m];
	_shown = r; [_table reloadData]; if (r.count) [_table selectRowIndexes: [NSIndexSet indexSetWithIndex: 0] byExtendingSelection: NO]; else [self show: nil];
}
- (void)show: (VMRec *)m {
	[_player stop]; _player = nil; _play.image = [NSImage imageWithSystemSymbolName: @"play.fill" accessibilityDescription: nil];
	_title.stringValue = m.title ?: @""; _date.stringValue = m ? [NSDateFormatter localizedStringFromDate: m.date dateStyle: NSDateFormatterLongStyle timeStyle: NSDateFormatterShortStyle] : @"";
	_time.stringValue = m ? Dur(m.duration) : @""; _wave.progress = 0; _wave.levels = m ? [self levels: m] : nil; _wave.needsDisplay = YES;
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
	if (_recorder.recording) { [_recorder stop]; _recorder = nil; _rec.layer.cornerRadius = 15; [self reload]; return; }
	[NSFileManager.defaultManager createDirectoryAtPath: RecDir() withIntermediateDirectories: YES attributes: nil error: nil];
	NSDateFormatter *f = [NSDateFormatter new]; f.dateFormat = @"yyyyMMdd HHmmss"; NSString *p = [RecDir() stringByAppendingPathComponent: [[f stringFromDate: NSDate.date] stringByAppendingString: @".m4a"]];
	NSDictionary *set = @{AVFormatIDKey: @(kAudioFormatMPEG4AAC), AVSampleRateKey: @48000, AVNumberOfChannelsKey: @1};
	NSError *e; _recorder = [[AVAudioRecorder alloc] initWithURL: [NSURL fileURLWithPath: p] settings: set error: &e];
	if (!_recorder || ![_recorder record]) { _recorder = nil; NSAlert *a = [NSAlert new]; a.messageText = @"Voice Memos cannot record."; a.informativeText = e.localizedDescription ?: @"No input device or microphone access."; [a runModal]; return; }
	_rec.layer.cornerRadius = 6;
}
@end

int main(int argc, char **argv) {
	@autoreleasepool {
		if (argc > 1 && !strcmp(argv[1], "--selftest")) { printf("recordings: %lu in %s\n", (unsigned long)LoadRecordings().count, RecDir().UTF8String); return 0; }
		NSApplication *a = NSApplication.sharedApplication; a.activationPolicy = NSApplicationActivationPolicyRegular; VMApp *d = [VMApp new]; a.delegate = d; [a run];
	}
	return 0;
}
