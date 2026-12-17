/* Notes (com.apple.Notes) as a program on the Mac's AppKit: three panes (folders, list of notes grouped by date, rich text editor),
 * toolbar with New Note, Delete, Format, Checklist, Table, Attachments, Share and Search, Recently Deleted.
 * Notes are kept in a SQLite database with the tables ZACCOUNT, ZFOLDER, ZNOTE, ZNOTEBODY of the legacy CoreData store of Notes
 * (NotesV7.storedata, bodies as HTML in ZNOTEBODY.ZHTMLSTRING, dates in seconds since 2001-01-01), at
 * ~/Library/Containers/com.apple.Notes/Data/Library/Notes/NotesV7.storedata; NOTES_DB puts it elsewhere.  The current store of macOS
 * (NoteStore.sqlite, gzip protobuf bodies, CloudKit) is not written, no daemon is used.  Written for pearOS. */
#import <Cocoa/Cocoa.h>
#import <UniformTypeIdentifiers/UniformTypeIdentifiers.h>
#import <sqlite3.h>

#pragma mark Store

@interface Note : NSObject
@property NSInteger pk, folder; @property (copy) NSString *title, *snippet, *html; @property (strong) NSDate *created, *modified; @property BOOL trashed;
@end
@implementation Note @end

@interface Folder : NSObject
@property NSInteger pk; @property (copy) NSString *title; @property BOOL trash;
@end
@implementation Folder @end

static NSString *DBPath(void) { const char *e = getenv("NOTES_DB"); return e ? @(e) : [NSHomeDirectory() stringByAppendingPathComponent: @"Library/Containers/com.apple.Notes/Data/Library/Notes/NotesV7.storedata"]; }
static NSDate *FromCD(double s) { return [NSDate dateWithTimeIntervalSinceReferenceDate: s]; }

@interface NoteStore : NSObject { sqlite3 *_db; }
@property (strong) NSMutableArray<Folder *> *folders; @property (strong) NSMutableArray<Note *> *notes;
- (void)open; - (void)reload; - (Note *)newNoteIn: (NSInteger)folder; - (void)save: (Note *)n; - (void)erase: (Note *)n;
@end
@implementation NoteStore
- (void)exec: (NSString *)sql { char *err = NULL; if (sqlite3_exec(_db, sql.UTF8String, NULL, NULL, &err) != SQLITE_OK) { fprintf(stderr, "sqlite: %s\n", err); sqlite3_free(err); } }
- (void)open {
	NSString *p = DBPath(); [NSFileManager.defaultManager createDirectoryAtPath: p.stringByDeletingLastPathComponent withIntermediateDirectories: YES attributes: nil error: nil]; sqlite3_open(p.UTF8String, &_db);
	[self exec: @"CREATE TABLE IF NOT EXISTS ZACCOUNT (Z_PK INTEGER PRIMARY KEY, Z_ENT INTEGER, Z_OPT INTEGER, ZNAME VARCHAR, ZIDENTIFIER VARCHAR);"
	 "CREATE TABLE IF NOT EXISTS ZFOLDER (Z_PK INTEGER PRIMARY KEY, Z_ENT INTEGER, Z_OPT INTEGER, ZACCOUNT INTEGER, ZTITLE VARCHAR, ZIDENTIFIER VARCHAR, ZTRASH INTEGER);"
	 "CREATE TABLE IF NOT EXISTS ZNOTE (Z_PK INTEGER PRIMARY KEY, Z_ENT INTEGER, Z_OPT INTEGER, ZFOLDER INTEGER, ZBODY INTEGER, ZTITLE VARCHAR, ZSNIPPET VARCHAR, ZCREATIONDATE TIMESTAMP, ZMODIFICATIONDATE TIMESTAMP, ZTRASHED INTEGER, ZIDENTIFIER VARCHAR);"
	 "CREATE TABLE IF NOT EXISTS ZNOTEBODY (Z_PK INTEGER PRIMARY KEY, Z_ENT INTEGER, Z_OPT INTEGER, ZOWNER INTEGER, ZHTMLSTRING VARCHAR);"];
	sqlite3_stmt *s; sqlite3_prepare_v2(_db, "SELECT COUNT(*) FROM ZFOLDER", -1, &s, NULL); sqlite3_step(s); int n = sqlite3_column_int(s, 0); sqlite3_finalize(s);
	if (!n) { [self exec: @"INSERT INTO ZACCOUNT (Z_PK, Z_ENT, Z_OPT, ZNAME, ZIDENTIFIER) VALUES (1, 1, 1, 'On My Mac', 'LocalAccount');"
		"INSERT INTO ZFOLDER (Z_PK, Z_ENT, Z_OPT, ZACCOUNT, ZTITLE, ZIDENTIFIER, ZTRASH) VALUES (1, 2, 1, 1, 'Notes', 'DefaultFolder', 0);"
		"INSERT INTO ZFOLDER (Z_PK, Z_ENT, Z_OPT, ZACCOUNT, ZTITLE, ZIDENTIFIER, ZTRASH) VALUES (2, 2, 1, 1, 'Recently Deleted', 'TrashFolder', 1);"]; }
	[self reload];
}
- (void)reload {
	self.folders = [NSMutableArray array]; self.notes = [NSMutableArray array]; sqlite3_stmt *s;
	sqlite3_prepare_v2(_db, "SELECT Z_PK, ZTITLE, ZTRASH FROM ZFOLDER ORDER BY ZTRASH, Z_PK", -1, &s, NULL); while (sqlite3_step(s) == SQLITE_ROW) { Folder *f = [Folder new]; f.pk = sqlite3_column_int64(s, 0); f.title = @((const char *)sqlite3_column_text(s, 1)); f.trash = sqlite3_column_int(s, 2); [self.folders addObject: f]; } sqlite3_finalize(s);
	sqlite3_prepare_v2(_db, "SELECT n.Z_PK, n.ZFOLDER, n.ZTITLE, n.ZSNIPPET, n.ZCREATIONDATE, n.ZMODIFICATIONDATE, n.ZTRASHED, b.ZHTMLSTRING FROM ZNOTE n LEFT JOIN ZNOTEBODY b ON b.ZOWNER = n.Z_PK ORDER BY n.ZMODIFICATIONDATE DESC", -1, &s, NULL);
	while (sqlite3_step(s) == SQLITE_ROW) { Note *n = [Note new]; n.pk = sqlite3_column_int64(s, 0); n.folder = sqlite3_column_int64(s, 1); n.title = @((const char *)sqlite3_column_text(s, 2) ?: ""); n.snippet = @((const char *)sqlite3_column_text(s, 3) ?: ""); n.created = FromCD(sqlite3_column_double(s, 4)); n.modified = FromCD(sqlite3_column_double(s, 5)); n.trashed = sqlite3_column_int(s, 6); n.html = @((const char *)sqlite3_column_text(s, 7) ?: ""); [self.notes addObject: n]; } sqlite3_finalize(s);
}
- (Note *)newNoteIn: (NSInteger)folder {
	Note *n = [Note new]; n.folder = folder; n.title = @""; n.snippet = @""; n.html = @"<html><head></head><body><div><br></div></body></html>"; n.created = n.modified = NSDate.date;
	sqlite3_stmt *s; sqlite3_prepare_v2(_db, "INSERT INTO ZNOTE (Z_ENT, Z_OPT, ZFOLDER, ZTITLE, ZSNIPPET, ZCREATIONDATE, ZMODIFICATIONDATE, ZTRASHED, ZIDENTIFIER) VALUES (3, 1, ?, '', '', ?, ?, 0, ?)", -1, &s, NULL);
	sqlite3_bind_int64(s, 1, folder); sqlite3_bind_double(s, 2, n.created.timeIntervalSinceReferenceDate); sqlite3_bind_double(s, 3, n.created.timeIntervalSinceReferenceDate); sqlite3_bind_text(s, 4, NSUUID.UUID.UUIDString.UTF8String, -1, SQLITE_TRANSIENT); sqlite3_step(s); sqlite3_finalize(s); n.pk = sqlite3_last_insert_rowid(_db);
	sqlite3_prepare_v2(_db, "INSERT INTO ZNOTEBODY (Z_ENT, Z_OPT, ZOWNER, ZHTMLSTRING) VALUES (4, 1, ?, ?)", -1, &s, NULL); sqlite3_bind_int64(s, 1, n.pk); sqlite3_bind_text(s, 2, n.html.UTF8String, -1, SQLITE_TRANSIENT); sqlite3_step(s); sqlite3_finalize(s);
	[self.notes insertObject: n atIndex: 0]; return n;
}
- (void)save: (Note *)n {
	sqlite3_stmt *s; sqlite3_prepare_v2(_db, "UPDATE ZNOTE SET ZFOLDER = ?, ZTITLE = ?, ZSNIPPET = ?, ZMODIFICATIONDATE = ?, ZTRASHED = ? WHERE Z_PK = ?", -1, &s, NULL);
	sqlite3_bind_int64(s, 1, n.folder); sqlite3_bind_text(s, 2, n.title.UTF8String, -1, SQLITE_TRANSIENT); sqlite3_bind_text(s, 3, n.snippet.UTF8String, -1, SQLITE_TRANSIENT); sqlite3_bind_double(s, 4, n.modified.timeIntervalSinceReferenceDate); sqlite3_bind_int(s, 5, n.trashed); sqlite3_bind_int64(s, 6, n.pk); sqlite3_step(s); sqlite3_finalize(s);
	sqlite3_prepare_v2(_db, "UPDATE ZNOTEBODY SET ZHTMLSTRING = ? WHERE ZOWNER = ?", -1, &s, NULL); sqlite3_bind_text(s, 1, n.html.UTF8String, -1, SQLITE_TRANSIENT); sqlite3_bind_int64(s, 2, n.pk); sqlite3_step(s); sqlite3_finalize(s);
}
- (void)erase: (Note *)n { [self exec: [NSString stringWithFormat: @"DELETE FROM ZNOTEBODY WHERE ZOWNER = %ld; DELETE FROM ZNOTE WHERE Z_PK = %ld;", (long)n.pk, (long)n.pk]]; [self.notes removeObject: n]; }
@end

#pragma mark Helpers

static NSString *HTMLOf(NSAttributedString *a) { NSData *d = [a dataFromRange: NSMakeRange(0, a.length) documentAttributes: @{ NSDocumentTypeDocumentAttribute: NSHTMLTextDocumentType, NSCharacterEncodingDocumentAttribute: @(NSUTF8StringEncoding) } error: nil]; return d ? [[NSString alloc] initWithData: d encoding: NSUTF8StringEncoding] : @""; }
static NSAttributedString *SystemFont(NSAttributedString *a) { NSMutableAttributedString *m = [a mutableCopy]; [m enumerateAttribute: NSFontAttributeName inRange: NSMakeRange(0, m.length) options: 0 usingBlock: ^(NSFont *f, NSRange r, BOOL *stop) { if (![f isKindOfClass: NSFont.class] || ![f.familyName hasPrefix: @"Times"]) return; NSFontTraitMask t = [NSFontManager.sharedFontManager traitsOfFont: f]; NSFont *n = [NSFont systemFontOfSize: f.pointSize == 12 ? 14 : f.pointSize weight: (t & NSBoldFontMask) ? NSFontWeightBold : NSFontWeightRegular]; if (t & NSItalicFontMask) n = [NSFontManager.sharedFontManager convertFont: n toHaveTrait: NSItalicFontMask]; [m addAttribute: NSFontAttributeName value: n range: r]; }]; return m; }
static NSAttributedString *FromHTML(NSString *h) { NSData *d = [h dataUsingEncoding: NSUTF8StringEncoding]; NSAttributedString *a = d.length ? [[NSAttributedString alloc] initWithData: d options: @{ NSDocumentTypeDocumentAttribute: NSHTMLTextDocumentType, NSCharacterEncodingDocumentAttribute: @(NSUTF8StringEncoding) } documentAttributes: nil error: nil] : nil; return a ? SystemFont(a) : [NSAttributedString new]; }

#pragma mark Controller

@interface NotesController : NSObject <NSApplicationDelegate, NSTableViewDataSource, NSTableViewDelegate, NSToolbarDelegate, NSTextViewDelegate, NSSearchFieldDelegate>
@property BOOL quiet; @property (strong) NoteStore *store; @property (strong) NSWindow *window; @property (strong) NSTableView *folders, *list; @property (strong) NSTextView *editor; @property (strong) NSSplitView *split, *split2; @property (strong) NSMutableArray *rows; @property (strong) Folder *current; @property (strong) Note *open; @property (copy) NSString *query; @property (strong) NSTextField *listTitle, *dateLabel;
@end

@implementation NotesController
- (NSString *)bucket: (NSDate *)d { NSCalendar *c = NSCalendar.currentCalendar; if ([c isDateInToday: d]) return @"Today"; if ([c isDateInYesterday: d]) return @"Yesterday"; NSTimeInterval a = -[d timeIntervalSinceNow]; if (a < 7 * 86400) return @"Previous 7 Days"; if (a < 30 * 86400) return @"Previous 30 Days"; static NSDateFormatter *f; if (!f) { f = [NSDateFormatter new]; f.dateFormat = @"MMMM yyyy"; } return [f stringFromDate: d]; }
- (void)applicationDidFinishLaunching: (NSNotification *)n {
	self.store = [NoteStore new]; [self.store open]; self.current = self.store.folders.firstObject; self.query = @"";
	NSWindow *w = [[NSWindow alloc] initWithContentRect: NSMakeRect(140, 85, 1000, 660) styleMask: NSWindowStyleMaskTitled | NSWindowStyleMaskClosable | NSWindowStyleMaskMiniaturizable | NSWindowStyleMaskResizable | NSWindowStyleMaskFullSizeContentView backing: NSBackingStoreBuffered defer: NO];
	w.minSize = NSMakeSize(600, 300); w.releasedWhenClosed = NO; w.titleVisibility = NSWindowTitleHidden; w.titlebarAppearsTransparent = YES; [w setFrameAutosaveName: @"Notes Window"]; self.window = w;
	NSVisualEffectView *side = [[NSVisualEffectView alloc] initWithFrame: NSMakeRect(0, 0, 228, 660)]; side.material = NSVisualEffectMaterialSidebar; side.blendingMode = NSVisualEffectBlendingModeBehindWindow;
	NSScrollView *fs = [[NSScrollView alloc] initWithFrame: NSMakeRect(0, 0, 228, 610)]; fs.drawsBackground = NO; fs.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable; NSTableView *ft = [[NSTableView alloc] initWithFrame: fs.bounds]; ft.style = NSTableViewStyleSourceList; ft.headerView = nil; ft.backgroundColor = NSColor.clearColor; NSTableColumn *fc = [[NSTableColumn alloc] initWithIdentifier: @"f"]; fc.resizingMask = NSTableColumnAutoresizingMask; [ft addTableColumn: fc]; ft.dataSource = self; ft.delegate = self; fs.documentView = ft; self.folders = ft; [side addSubview: fs];
	NSScrollView *ls = [[NSScrollView alloc] initWithFrame: NSMakeRect(0, 0, 280, 660)]; ls.hasVerticalScroller = YES; ls.automaticallyAdjustsContentInsets = NO; ls.contentInsets = NSEdgeInsetsMake(52, 0, 0, 0); ls.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable;
	NSTableView *lt = [[NSTableView alloc] initWithFrame: ls.bounds]; lt.headerView = nil; lt.style = NSTableViewStyleInset; NSTableColumn *lc = [[NSTableColumn alloc] initWithIdentifier: @"n"]; lc.resizingMask = NSTableColumnAutoresizingMask; [lt addTableColumn: lc]; lt.dataSource = self; lt.delegate = self; ls.documentView = lt; self.list = lt;
	NSScrollView *es = [[NSScrollView alloc] initWithFrame: NSMakeRect(0, 0, 491, 660)]; es.hasVerticalScroller = YES; es.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable; es.automaticallyAdjustsContentInsets = NO; es.contentInsets = NSEdgeInsetsMake(52, 0, 0, 0);
	NSTextView *tv = [[NSTextView alloc] initWithFrame: NSMakeRect(0, 0, 540, 640)]; tv.richText = YES; tv.allowsUndo = YES; tv.importsGraphics = YES; tv.usesFindBar = YES; tv.textContainerInset = NSMakeSize(24, 16); tv.autoresizingMask = NSViewWidthSizable; tv.verticallyResizable = YES; tv.delegate = self; tv.font = [NSFont systemFontOfSize: 14]; tv.automaticQuoteSubstitutionEnabled = YES; tv.allowedInputSourceLocales = nil; es.documentView = tv; self.editor = tv;
	self.dateLabel = [NSTextField labelWithString: @""]; self.dateLabel.font = [NSFont systemFontOfSize: 11]; self.dateLabel.textColor = NSColor.secondaryLabelColor; self.dateLabel.alignment = NSTextAlignmentCenter; self.dateLabel.frame = NSMakeRect(0, 0, 540, 14);
	NSSplitView *sp2 = [[NSSplitView alloc] initWithFrame: NSMakeRect(200, 0, 800, 640)]; sp2.vertical = YES; sp2.dividerStyle = NSSplitViewDividerStyleThin; [sp2 addSubview: ls]; [sp2 addSubview: es]; sp2.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable; [sp2 setPosition: 280 ofDividerAtIndex: 0]; self.split2 = sp2;
	NSSplitView *sp = [[NSSplitView alloc] initWithFrame: NSMakeRect(0, 0, 1000, 640)]; sp.vertical = YES; sp.dividerStyle = NSSplitViewDividerStyleThin; [sp addSubview: side]; [sp addSubview: sp2]; sp.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable; [sp setPosition: 228 ofDividerAtIndex: 0]; self.split = sp; w.contentView = sp;
	NSToolbar *tb = [[NSToolbar alloc] initWithIdentifier: @"NotesToolbar"]; tb.delegate = self; tb.displayMode = NSToolbarDisplayModeIconOnly; w.toolbar = tb; w.toolbarStyle = NSWindowToolbarStyleUnified;
	[self reloadList]; [self.folders reloadData]; [self.folders selectRowIndexes: [NSIndexSet indexSetWithIndex: 1] byExtendingSelection: NO]; [w makeKeyAndOrderFront: nil];
}
- (BOOL)applicationShouldTerminateAfterLastWindowClosed: (NSApplication *)a { return NO; }
- (void)applicationWillTerminate: (NSNotification *)n { [self commit]; }
- (void)reloadList {
	NSMutableArray *r = [NSMutableArray array]; NSString *last = nil;
	for (Note *n in self.store.notes) { if (n.trashed != self.current.trash) continue; if (!self.current.trash && n.folder != self.current.pk) continue; if (self.query.length && [[n.title stringByAppendingString: [n.snippet stringByAppendingString: n.html]] rangeOfString: self.query options: NSCaseInsensitiveSearch].location == NSNotFound) continue;
		NSString *b = [self bucket: n.modified]; if (![b isEqual: last]) { [r addObject: b]; last = b; } [r addObject: n]; }
	self.rows = r; [self.list reloadData]; self.listTitle.stringValue = self.current.title ?: @"Notes";  { NSUInteger cnt = r.count ? [[r filteredArrayUsingPredicate: [NSPredicate predicateWithFormat: @"NOT SELF isKindOfClass: %@", NSString.class]] count] : 0; self.window.title = [NSString stringWithFormat: @"%@ – %@", self.current.title ?: @"Notes", cnt == 0 ? @"No notes" : cnt == 1 ? @"1 note" : [NSString stringWithFormat: @"%lu notes", (unsigned long)cnt]]; }
	NSInteger i = self.open ? [r indexOfObject: self.open] : NSNotFound; if (i != NSNotFound) [self.list selectRowIndexes: [NSIndexSet indexSetWithIndex: i] byExtendingSelection: NO]; else { self.open = nil; for (NSUInteger k = 0; k < r.count; k++) if ([r[k] isKindOfClass: Note.class]) { [self.list selectRowIndexes: [NSIndexSet indexSetWithIndex: k] byExtendingSelection: NO]; return; } [self show: nil]; }
}
- (void)show: (Note *)n { self.open = n; if (!n) { self.editor.string = @""; self.editor.editable = NO; self.dateLabel.stringValue = @""; return; } self.editor.editable = !n.trashed; [self.editor.textStorage setAttributedString: FromHTML(n.html)]; self.editor.typingAttributes = @{ NSFontAttributeName: [NSFont systemFontOfSize: 14], NSForegroundColorAttributeName: NSColor.textColor }; if (!self.editor.string.length) self.editor.font = [NSFont systemFontOfSize: 14]; static NSDateFormatter *f; if (!f) { f = [NSDateFormatter new]; f.dateStyle = NSDateFormatterLongStyle; f.timeStyle = NSDateFormatterShortStyle; } self.dateLabel.stringValue = [f stringFromDate: n.modified]; }
- (void)commit { Note *n = self.open; if (!n || n.trashed) return; NSString *plain = self.editor.string; NSArray *ls = [plain componentsSeparatedByCharactersInSet: NSCharacterSet.newlineCharacterSet]; NSMutableArray *nz = [NSMutableArray array]; for (NSString *l in ls) if ([l stringByTrimmingCharactersInSet: NSCharacterSet.whitespaceCharacterSet].length) [nz addObject: l];
	NSString *title = nz.firstObject ?: @"", *snip = nz.count > 1 ? nz[1] : @""; NSString *html = HTMLOf(self.editor.textStorage); if ([html isEqual: n.html] && [title isEqual: n.title]) return; n.title = title; n.snippet = snip; n.html = html; n.modified = NSDate.date; [self.store save: n]; self.quiet = YES; [self.folders reloadData]; [self.folders selectRowIndexes: [NSIndexSet indexSetWithIndex: [self.store.folders indexOfObject: self.current] + 1] byExtendingSelection: NO]; self.quiet = NO; }
#pragma mark tables
- (NSInteger)numberOfRowsInTableView: (NSTableView *)t { return t == self.list ? (NSInteger)self.rows.count : (NSInteger)self.store.folders.count + 1; }
- (BOOL)tableView: (NSTableView *)t isGroupRow: (NSInteger)r { return t == self.list ? [self.rows[r] isKindOfClass: NSString.class] : r == 0; }
- (BOOL)tableView: (NSTableView *)t shouldSelectRow: (NSInteger)r { return ![self tableView: t isGroupRow: r]; }
- (CGFloat)tableView: (NSTableView *)t heightOfRow: (NSInteger)r { return t == self.folders ? 28 : [self.rows[r] isKindOfClass: NSString.class] ? 26 : 54; }
- (NSView *)tableView: (NSTableView *)t viewForTableColumn: (NSTableColumn *)c row: (NSInteger)r {
	NSTableCellView *v = [[NSTableCellView alloc] initWithFrame: NSMakeRect(0, 0, 240, 54)];
	if (t == self.folders) { NSTextField *tf = [NSTextField labelWithString: r == 0 ? @"On My Mac" : self.store.folders[r - 1].title]; if (r == 0) { tf.font = [NSFont systemFontOfSize: 11 weight: NSFontWeightSemibold]; tf.textColor = NSColor.secondaryLabelColor; tf.frame = NSMakeRect(2, 4, 180, 16); } else { Folder *f = self.store.folders[r - 1]; NSImageView *im = [NSImageView imageViewWithImage: [NSImage imageWithSystemSymbolName: f.trash ? @"trash" : @"folder" accessibilityDescription: nil]]; im.contentTintColor = NSColor.systemYellowColor; im.frame = NSMakeRect(2, 4, 20, 20); [v addSubview: im]; tf.frame = NSMakeRect(28, 5, 120, 18);
			NSInteger k = 0; for (Note *n in self.store.notes) if (f.trash ? n.trashed : (!n.trashed && n.folder == f.pk)) k++; NSTextField *cn = [NSTextField labelWithString: [NSString stringWithFormat: @"%ld", (long)k]]; cn.textColor = NSColor.secondaryLabelColor; cn.alignment = NSTextAlignmentRight; cn.frame = NSMakeRect(140, 5, 40, 18); [v addSubview: cn]; } [v addSubview: tf]; return v; }
	id it = self.rows[r]; if ([it isKindOfClass: NSString.class]) { NSTextField *tf = [NSTextField labelWithString: it]; tf.font = [NSFont systemFontOfSize: 12 weight: NSFontWeightBold]; tf.frame = NSMakeRect(4, 4, 220, 16); [v addSubview: tf]; return v; }
	Note *n = it; NSTextField *a = [NSTextField labelWithString: n.title.length ? n.title : @"New Note"]; a.font = [NSFont systemFontOfSize: 13 weight: NSFontWeightBold]; a.frame = NSMakeRect(8, 33, 224, 17); a.lineBreakMode = NSLineBreakByTruncatingTail; [v addSubview: a];
	static NSDateFormatter *df; if (!df) { df = [NSDateFormatter new]; df.dateStyle = NSDateFormatterShortStyle; df.timeStyle = NSDateFormatterNoStyle; } NSCalendar *cal = NSCalendar.currentCalendar; NSString *ds = [cal isDateInToday: n.modified] ? [NSDateFormatter localizedStringFromDate: n.modified dateStyle: NSDateFormatterNoStyle timeStyle: NSDateFormatterShortStyle] : [df stringFromDate: n.modified];
	NSTextField *b = [NSTextField labelWithString: [NSString stringWithFormat: @"%@  %@", ds, n.snippet.length ? n.snippet : @"No additional text"]]; b.font = [NSFont systemFontOfSize: 12]; b.textColor = NSColor.secondaryLabelColor; b.frame = NSMakeRect(8, 16, 224, 16); b.lineBreakMode = NSLineBreakByTruncatingTail; [v addSubview: b];
	NSTextField *fo = [NSTextField labelWithString: [self.store.folders filteredArrayUsingPredicate: [NSPredicate predicateWithFormat: @"pk == %ld", (long)n.folder]].firstObject ? [(Folder *)[self.store.folders filteredArrayUsingPredicate: [NSPredicate predicateWithFormat: @"pk == %ld", (long)n.folder]].firstObject title] : @"Notes"]; fo.font = [NSFont systemFontOfSize: 11]; fo.textColor = NSColor.secondaryLabelColor; fo.frame = NSMakeRect(8, 0, 224, 15); [v addSubview: fo]; return v;
}
- (void)tableViewSelectionDidChange: (NSNotification *)n {
	if (self.quiet) return;
	if (n.object == self.folders) { NSInteger r = self.folders.selectedRow; if (r < 1) return; [self commit]; self.current = self.store.folders[r - 1]; self.open = nil; [self reloadList]; return; }
	NSInteger r = self.list.selectedRow; if (r < 0 || r >= (NSInteger)self.rows.count) return; id it = self.rows[r]; if (![it isKindOfClass: Note.class] || it == self.open) return; [self commit]; [self show: it];
}
- (void)textDidChange: (NSNotification *)n { [self commit]; NSInteger i = self.open ? [self.rows indexOfObject: self.open] : NSNotFound; if (i != NSNotFound) [self.list reloadDataForRowIndexes: [NSIndexSet indexSetWithIndex: i] columnIndexes: [NSIndexSet indexSetWithIndex: 0]]; }
#pragma mark actions
- (void)newNote: (id)s { [self commit]; if (self.current.trash) self.current = self.store.folders.firstObject; Note *n = [self.store newNoteIn: self.current.pk]; self.query = @""; [self.folders selectRowIndexes: [NSIndexSet indexSetWithIndex: [self.store.folders indexOfObject: self.current] + 1] byExtendingSelection: NO]; self.open = n; [self reloadList]; [self show: n]; [self.window makeFirstResponder: self.editor]; }
- (void)deleteNote: (id)s { Note *n = self.open; if (!n) return; if (n.trashed) [self.store erase: n]; else { n.trashed = YES; n.html = n.html; [self.store save: n]; } self.open = nil; [self.folders reloadData]; [self reloadList]; }
- (void)checklist: (id)s { [self.editor insertText: @"☐ " replacementRange: self.editor.selectedRange]; }
- (void)table: (id)s { NSTextTable *t = [NSTextTable new]; t.numberOfColumns = 2; NSMutableAttributedString *a = [NSMutableAttributedString new]; for (int i = 0; i < 4; i++) { NSTextTableBlock *b = [[NSTextTableBlock alloc] initWithTable: t startingRow: i / 2 rowSpan: 1 startingColumn: i % 2 columnSpan: 1]; [b setBorderColor: NSColor.separatorColor]; [b setWidth: 1 type: NSTextBlockAbsoluteValueType forLayer: NSTextBlockBorder]; [b setWidth: 4 type: NSTextBlockAbsoluteValueType forLayer: NSTextBlockPadding]; NSMutableParagraphStyle *p = [NSMutableParagraphStyle new]; p.textBlocks = @[ b ]; [a appendAttributedString: [[NSAttributedString alloc] initWithString: @"\n" attributes: @{ NSParagraphStyleAttributeName: p, NSFontAttributeName: [NSFont systemFontOfSize: 14] }]]; } [self.editor.textStorage insertAttributedString: a atIndex: self.editor.selectedRange.location]; [self textDidChange: nil]; }
- (void)attach: (id)s { NSOpenPanel *p = [NSOpenPanel openPanel]; p.allowedContentTypes = @[ UTTypeImage ]; if ([p runModal] != NSModalResponseOK) return; NSFileWrapper *fw = [[NSFileWrapper alloc] initWithURL: p.URL options: 0 error: nil]; NSTextAttachment *at = [[NSTextAttachment alloc] initWithFileWrapper: fw]; [self.editor.textStorage insertAttributedString: [NSAttributedString attributedStringWithAttachment: at] atIndex: self.editor.selectedRange.location]; [self textDidChange: nil]; }
- (void)paragraphStyle: (NSMenuItem *)m { NSRange r = [self.editor.string paragraphRangeForRange: self.editor.selectedRange]; NSFont *f = [@{ @"Title": [NSFont systemFontOfSize: 26 weight: NSFontWeightBold], @"Heading": [NSFont systemFontOfSize: 20 weight: NSFontWeightBold], @"Subheading": [NSFont systemFontOfSize: 16 weight: NSFontWeightBold], @"Body": [NSFont systemFontOfSize: 14], @"Monostyled": [NSFont monospacedSystemFontOfSize: 14 weight: NSFontWeightRegular] } objectForKey: m.title]; if (!f) return; [self.editor.textStorage addAttribute: NSFontAttributeName value: f range: r]; [self textDidChange: nil]; }
- (void)format: (id)s { [NSFontManager.sharedFontManager orderFrontFontPanel: nil]; }
- (void)share: (NSView *)s { if (!self.open) return; NSSharingServicePicker *p = [[NSSharingServicePicker alloc] initWithItems: @[ self.editor.string ]]; [p showRelativeToRect: NSZeroRect ofView: self.window.contentView preferredEdge: NSRectEdgeMinY]; }
- (void)search: (NSSearchField *)f { [self commit]; self.query = f.stringValue; [self reloadList]; }
- (void)toggleSidebar: (id)s { [self.split setPosition: [self.split isSubviewCollapsed: self.split.subviews[0]] ? 228 : 0 ofDividerAtIndex: 0]; }
- (void)exportNote: (id)s { if (!self.open) return; NSSavePanel *p = [NSSavePanel savePanel]; p.nameFieldStringValue = [self.open.title stringByAppendingString: @".rtf"]; if ([p runModal] != NSModalResponseOK) return; NSData *d = [self.editor.textStorage RTFFromRange: NSMakeRange(0, self.editor.textStorage.length) documentAttributes: @{}]; [d writeToURL: p.URL atomically: YES]; }
- (void)importFile: (id)s { NSOpenPanel *p = [NSOpenPanel openPanel]; p.allowsMultipleSelection = YES; p.allowedContentTypes = @[ UTTypeRTF, UTTypePlainText, UTTypeHTML ]; if ([p runModal] != NSModalResponseOK) return; for (NSURL *u in p.URLs) [self importPath: u.path]; [self.folders reloadData]; [self reloadList]; }
- (void)importPath: (NSString *)f { NSAttributedString *a = [[NSAttributedString alloc] initWithURL: [NSURL fileURLWithPath: f] options: @{} documentAttributes: nil error: nil]; if (!a) return; Note *n = [self.store newNoteIn: self.store.folders.firstObject.pk]; NSArray *ls = [a.string componentsSeparatedByString: @"\n"]; n.html = HTMLOf(a); n.title = ls.firstObject ?: @""; n.snippet = ls.count > 1 ? ls[1] : @""; [self.store save: n]; }
- (BOOL)application: (NSApplication *)a openFile: (NSString *)f { if (!self.store) { self.store = [NoteStore new]; [self.store open]; } [self importPath: f]; return YES; }
#pragma mark toolbar
- (NSArray<NSToolbarItemIdentifier> *)toolbarDefaultItemIdentifiers: (NSToolbar *)t { return @[ @"sidebar", NSToolbarSidebarTrackingSeparatorItemIdentifier, @"title", @"delete", @"new", NSToolbarFlexibleSpaceItemIdentifier, @"format", @"checklist", @"table", @"attach", NSToolbarFlexibleSpaceItemIdentifier, @"share", @"search" ]; }
- (NSArray<NSToolbarItemIdentifier> *)toolbarAllowedItemIdentifiers: (NSToolbar *)t { return [self toolbarDefaultItemIdentifiers: t]; }
- (NSToolbarItem *)tool: (NSString *)i symbol: (NSString *)s label: (NSString *)l action: (SEL)a { NSToolbarItem *it = [[NSToolbarItem alloc] initWithItemIdentifier: i]; it.image = [NSImage imageWithSystemSymbolName: s accessibilityDescription: l]; it.label = l; it.toolTip = l; it.target = self; it.action = a; return it; }
- (NSToolbarItem *)toolbar: (NSToolbar *)t itemForItemIdentifier: (NSToolbarItemIdentifier)i willBeInsertedIntoToolbar: (BOOL)b {
	if ([i isEqual: @"sidebar"]) return [self tool: i symbol: @"sidebar.leading" label: @"Sidebar" action: @selector(toggleSidebar:)];
	if ([i isEqual: @"title"]) { NSToolbarItem *it = [[NSToolbarItem alloc] initWithItemIdentifier: i]; self.listTitle = [NSTextField labelWithString: @"Notes"]; self.listTitle.font = [NSFont systemFontOfSize: 13 weight: NSFontWeightBold]; it.view = self.listTitle; it.label = @"Folder"; return it; }
	if ([i isEqual: @"delete"]) return [self tool: i symbol: @"trash" label: @"Delete" action: @selector(deleteNote:)];
	if ([i isEqual: @"new"]) return [self tool: i symbol: @"square.and.pencil" label: @"New Note" action: @selector(newNote:)];
	if ([i isEqual: @"format"]) return [self tool: i symbol: @"textformat" label: @"Format" action: @selector(format:)];
	if ([i isEqual: @"checklist"]) return [self tool: i symbol: @"checklist" label: @"Checklist" action: @selector(checklist:)];
	if ([i isEqual: @"table"]) return [self tool: i symbol: @"tablecells" label: @"Table" action: @selector(table:)];
	if ([i isEqual: @"attach"]) return [self tool: i symbol: @"photo.on.rectangle" label: @"Attachments" action: @selector(attach:)];
	if ([i isEqual: @"share"]) return [self tool: i symbol: @"square.and.arrow.up" label: @"Share" action: @selector(share:)];
	NSToolbarItem *it = [[NSToolbarItem alloc] initWithItemIdentifier: i]; NSSearchField *sf = [[NSSearchField alloc] initWithFrame: NSMakeRect(0, 0, 160, 28)]; sf.placeholderString = @"Search"; sf.target = self; sf.action = @selector(search:); [sf.widthAnchor constraintEqualToConstant: 160].active = YES; it.view = sf; it.label = @"Search"; return it;
}
@end

static int SelfTest(void) {
	int bad = 0; setenv("NOTES_DB", [NSTemporaryDirectory() stringByAppendingPathComponent: [NSUUID.UUID.UUIDString stringByAppendingString: @".storedata"]].UTF8String, 1);
	NoteStore *s = [NoteStore new]; [s open]; if (s.folders.count != 2 || !s.folders[1].trash) { puts("FAIL folders"); bad++; }
	Note *n = [s newNoteIn: 1]; n.title = @"Groceries"; n.snippet = @"milk"; n.html = HTMLOf([[NSAttributedString alloc] initWithString: @"Groceries\nmilk"]); [s save: n];
	NoteStore *s2 = [NoteStore new]; [s2 open]; Note *m = s2.notes.firstObject; if (s2.notes.count != 1 || ![m.title isEqual: @"Groceries"] || ![FromHTML(m.html).string hasPrefix: @"Groceries"]) { puts("FAIL reload"); bad++; }
	[s2 erase: m]; if (s2.notes.count) { puts("FAIL erase"); bad++; }
	puts(bad ? "selftest FAILED" : "selftest ok"); return bad ? 1 : 0;
}

static NSMenuItem *Add(NSMenu *m, NSString *t, SEL a, NSString *k, NSEventModifierFlags f) { NSMenuItem *i = [m addItemWithTitle: t action: a keyEquivalent: k]; i.keyEquivalentModifierMask = f ?: NSEventModifierFlagCommand; return i; }
static NSMenu *Top(NSMenu *bar, NSString *t) { NSMenu *m = [[NSMenu alloc] initWithTitle: t]; [bar addItemWithTitle: t action: nil keyEquivalent: @""].submenu = m; return m; }

int main(int argc, char **argv) {
	@autoreleasepool {
		if (argc > 1 && !strcmp(argv[1], "--selftest")) return SelfTest();
		NSApplication *app = [NSApplication sharedApplication]; NotesController *c = [NotesController new]; app.delegate = c; [app setActivationPolicy: NSApplicationActivationPolicyRegular];
		NSMenu *bar = [NSMenu new]; app.mainMenu = bar; NSMenu *a = Top(bar, @"Notes");
		Add(a, @"About Notes", @selector(orderFrontStandardAboutPanel:), @"", 0); [a addItem: NSMenuItem.separatorItem]; Add(a, @"Settings…", nil, @",", 0); Add(a, @"Accounts…", nil, @"", 0); [a addItem: NSMenuItem.separatorItem]; Add(a, @"Close All Locked Notes", nil, @"", 0); [a addItem: NSMenuItem.separatorItem];
		NSMenu *sv = [[NSMenu alloc] initWithTitle: @"Services"]; [a addItemWithTitle: @"Services" action: nil keyEquivalent: @""].submenu = sv; app.servicesMenu = sv; [a addItem: NSMenuItem.separatorItem];
		Add(a, @"Hide Notes", @selector(hide:), @"h", 0); Add(a, @"Hide Others", @selector(hideOtherApplications:), @"h", NSEventModifierFlagCommand | NSEventModifierFlagOption); Add(a, @"Show All", @selector(unhideAllApplications:), @"", 0); [a addItem: NSMenuItem.separatorItem]; Add(a, @"Quit Notes", @selector(terminate:), @"q", 0); Add(a, @"Quit and Keep Windows", @selector(terminate:), @"q", NSEventModifierFlagCommand | NSEventModifierFlagOption);
		NSMenu *f = Top(bar, @"File"); Add(f, @"New Note", @selector(newNote:), @"n", 0).target = c; Add(f, @"New Folder", nil, @"n", NSEventModifierFlagCommand | NSEventModifierFlagShift); Add(f, @"New Smart Folder", nil, @"", 0); [f addItem: NSMenuItem.separatorItem]; Add(f, @"Share", nil, @"", 0); [f addItem: NSMenuItem.separatorItem]; Add(f, @"Close", @selector(performClose:), @"w", 0); Add(f, @"Close All", @selector(performClose:), @"w", NSEventModifierFlagCommand | NSEventModifierFlagOption); [f addItem: NSMenuItem.separatorItem];
		Add(f, @"Import to Notes…", @selector(importFile:), @"", 0).target = c; [f addItem: NSMenuItem.separatorItem]; NSMenu *ea = [[NSMenu alloc] initWithTitle: @"Export as"]; [ea addItemWithTitle: @"PDF" action: nil keyEquivalent: @""]; [ea addItemWithTitle: @"Markdown" action: nil keyEquivalent: @""]; NSMenuItem *rtf = [ea addItemWithTitle: @"RTF" action: @selector(exportNote:) keyEquivalent: @""]; rtf.target = c; [f addItemWithTitle: @"Export as" action: nil keyEquivalent: @""].submenu = ea;
		[f addItem: NSMenuItem.separatorItem]; Add(f, @"Pin Note", nil, @"", 0); Add(f, @"Lock Note", nil, @"", 0); Add(f, @"Duplicate Note", nil, @"d", 0); [f addItem: NSMenuItem.separatorItem]; Add(f, @"Print…", @selector(print:), @"p", 0);
		NSMenu *e = Top(bar, @"Edit"); Add(e, @"Undo", @selector(undo:), @"z", 0); Add(e, @"Redo", @selector(redo:), @"z", NSEventModifierFlagCommand | NSEventModifierFlagShift); [e addItem: NSMenuItem.separatorItem]; Add(e, @"Cut", @selector(cut:), @"x", 0); Add(e, @"Copy", @selector(copy:), @"c", 0); Add(e, @"Paste", @selector(paste:), @"v", 0); Add(e, @"Paste and Match Style", @selector(pasteAsPlainText:), @"v", NSEventModifierFlagCommand | NSEventModifierFlagOption | NSEventModifierFlagShift); Add(e, @"Delete", @selector(deleteNote:), @"\b", NSEventModifierFlagCommand).target = c; Add(e, @"Select All", @selector(selectAll:), @"a", 0); [e addItem: NSMenuItem.separatorItem]; Add(e, @"Attach File…", @selector(attach:), @"a", NSEventModifierFlagCommand | NSEventModifierFlagShift).target = c; Add(e, @"Add Link…", nil, @"k", 0); [e addItem: NSMenuItem.separatorItem];
		NSMenu *fd = [[NSMenu alloc] initWithTitle: @"Find"]; [fd addItemWithTitle: @"Find…" action: @selector(performTextFinderAction:) keyEquivalent: @"f"].tag = NSTextFinderActionShowFindInterface; [fd addItemWithTitle: @"Find Next" action: @selector(performTextFinderAction:) keyEquivalent: @"g"].tag = NSTextFinderActionNextMatch; [e addItemWithTitle: @"Find" action: nil keyEquivalent: @""].submenu = fd; [e addItem: NSMenuItem.separatorItem]; Add(e, @"Start Dictation…", @selector(startDictation:), @"", 0); Add(e, @"Emoji & Symbols", @selector(orderFrontCharacterPalette:), @"e", NSEventModifierFlagControl | NSEventModifierFlagCommand);
		NSMenu *fm = Top(bar, @"Format"); for (NSArray *k in @[ @[ @"Title", @"t", @(NSEventModifierFlagCommand | NSEventModifierFlagShift) ], @[ @"Heading", @"h", @(NSEventModifierFlagCommand | NSEventModifierFlagShift) ], @[ @"Subheading", @"j", @(NSEventModifierFlagCommand | NSEventModifierFlagShift) ], @[ @"Body", @"b", @(NSEventModifierFlagCommand | NSEventModifierFlagShift) ], @[ @"Monostyled", @"m", @(NSEventModifierFlagCommand | NSEventModifierFlagShift) ] ]) { NSMenuItem *it = [fm addItemWithTitle: k[0] action: @selector(paragraphStyle:) keyEquivalent: k[1]]; it.keyEquivalentModifierMask = [k[2] unsignedIntegerValue]; it.target = c; }
		Add(fm, @"Bulleted List", nil, @"7", NSEventModifierFlagCommand | NSEventModifierFlagShift); Add(fm, @"Dashed List", nil, @"8", NSEventModifierFlagCommand | NSEventModifierFlagShift); Add(fm, @"Numbered List", nil, @"9", NSEventModifierFlagCommand | NSEventModifierFlagShift); [fm addItem: NSMenuItem.separatorItem]; Add(fm, @"Checklist", @selector(checklist:), @"l", NSEventModifierFlagCommand | NSEventModifierFlagShift).target = c; [fm addItem: NSMenuItem.separatorItem]; Add(fm, @"Table", @selector(table:), @"t", NSEventModifierFlagCommand | NSEventModifierFlagOption).target = c; [fm addItem: NSMenuItem.separatorItem];
		NSMenu *fo = [[NSMenu alloc] initWithTitle: @"Font"]; [fo addItemWithTitle: @"Show Fonts" action: @selector(format:) keyEquivalent: @"t"].target = c; [fo addItem: NSMenuItem.separatorItem]; Add(fo, @"Bold", @selector(addFontTrait:), @"b", 0).tag = NSBoldFontMask; Add(fo, @"Italic", @selector(addFontTrait:), @"i", 0).tag = NSItalicFontMask; Add(fo, @"Underline", @selector(underline:), @"u", 0); Add(fo, @"Strikethrough", nil, @"", 0); [fm addItemWithTitle: @"Font" action: nil keyEquivalent: @""].submenu = fo;
		NSMenu *v = Top(bar, @"View"); Add(v, @"Hide Folders", @selector(toggleSidebar:), @"s", NSEventModifierFlagCommand | NSEventModifierFlagControl).target = c; Add(v, @"Enter Full Screen", @selector(toggleFullScreen:), @"f", NSEventModifierFlagCommand | NSEventModifierFlagControl);
		NSMenu *w = Top(bar, @"Window"); Add(w, @"Minimize", @selector(performMiniaturize:), @"m", 0); Add(w, @"Zoom", @selector(performZoom:), @"", 0); [w addItem: NSMenuItem.separatorItem]; Add(w, @"Bring All to Front", @selector(arrangeInFront:), @"", 0); app.windowsMenu = w;
		NSMenu *h = Top(bar, @"Help"); Add(h, @"Notes Help", @selector(showHelp:), @"?", 0); app.helpMenu = h;
		[app run];
	}
	return 0;
}
