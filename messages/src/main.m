/* Messages (com.apple.MobileSMS) as a program on the Mac's AppKit: conversation list with search, the conversation with
 * bubbles, the New Message "To:" field, the message field, toolbar and Apple's menus.  Conversations are kept in a SQLite
 * database with the table and column names of Apple's ~/Library/Messages/chat.db (handle, chat, message, chat_message_join,
 * chat_handle_join; dates are nanoseconds since 2001-01-01), in ~/Library/Messages/pearOS-Local/chat.db.  Apple's own chat.db
 * (owned by imagent / IMDPersistenceAgent, protected by TCC) is neither read nor written.  The iMessage / SMS service is out of
 * scope: a sent message is stored and shown as "Not Delivered".  Written for pearOS (docs/development/apps/messages.md). */
#import <Cocoa/Cocoa.h>
#import <sqlite3.h>

#pragma mark Database

static const double kApple2001 = 978307200.0;
static long long AppleNow(void) { return (long long)((NSDate.date.timeIntervalSince1970 - kApple2001) * 1e9); }
static NSDate *AppleDate(long long ns) { return [NSDate dateWithTimeIntervalSince1970: ns / 1e9 + kApple2001]; }

@interface MSChat : NSObject @property long long rowid; @property (copy) NSString *ident, *last; @property (strong) NSDate *date; @property long long unread; @end
@implementation MSChat @end
@interface MSMsg : NSObject @property long long rowid, error; @property (copy) NSString *text; @property BOOL mine; @property (strong) NSDate *date; @end
@implementation MSMsg @end

@interface MSDB : NSObject @property (assign) sqlite3 *db;
- (NSArray<MSChat *> *)chats; - (NSArray<MSMsg *> *)messagesOf: (long long)chat; - (long long)chatFor: (NSString *)ident create: (BOOL)c; - (void)send: (NSString *)text to: (long long)chat; - (void)deleteChat: (long long)chat; - (void)markRead: (long long)chat;
@end
@implementation MSDB
- (instancetype)init {
	self = [super init]; NSString *dir = getenv("MESSAGES_DIR") ? @(getenv("MESSAGES_DIR")) : [NSHomeDirectory() stringByAppendingPathComponent: @"Library/Messages/pearOS-Local"]; [NSFileManager.defaultManager createDirectoryAtPath: dir withIntermediateDirectories: YES attributes: nil error: nil];
	sqlite3_open([dir stringByAppendingPathComponent: @"chat.db"].UTF8String, &_db);
	sqlite3_exec(_db, "CREATE TABLE IF NOT EXISTS handle (ROWID INTEGER PRIMARY KEY AUTOINCREMENT UNIQUE, id TEXT NOT NULL, country TEXT, service TEXT NOT NULL, uncanonicalized_id TEXT, UNIQUE (id, service));"
		"CREATE TABLE IF NOT EXISTS chat (ROWID INTEGER PRIMARY KEY AUTOINCREMENT, guid TEXT UNIQUE NOT NULL, style INTEGER, state INTEGER, account_id TEXT, properties BLOB, chat_identifier TEXT, service_name TEXT, room_name TEXT, display_name TEXT);"
		"CREATE TABLE IF NOT EXISTS message (ROWID INTEGER PRIMARY KEY AUTOINCREMENT, guid TEXT UNIQUE NOT NULL, text TEXT, handle_id INTEGER DEFAULT 0, service TEXT, account TEXT, date INTEGER, date_read INTEGER, date_delivered INTEGER, is_delivered INTEGER DEFAULT 0, is_finished INTEGER DEFAULT 0, is_from_me INTEGER DEFAULT 0, is_read INTEGER DEFAULT 0, is_sent INTEGER DEFAULT 0, error INTEGER DEFAULT 0, cache_has_attachments INTEGER DEFAULT 0);"
		"CREATE TABLE IF NOT EXISTS chat_message_join (chat_id INTEGER REFERENCES chat (ROWID) ON DELETE CASCADE, message_id INTEGER REFERENCES message (ROWID) ON DELETE CASCADE, message_date INTEGER DEFAULT 0, PRIMARY KEY (chat_id, message_id));"
		"CREATE TABLE IF NOT EXISTS chat_handle_join (chat_id INTEGER REFERENCES chat (ROWID) ON DELETE CASCADE, handle_id INTEGER REFERENCES handle (ROWID) ON DELETE CASCADE, UNIQUE (chat_id, handle_id));", NULL, NULL, NULL); return self;
}
- (void)dealloc { sqlite3_close(_db); }
- (NSArray<MSChat *> *)chats {
	NSMutableArray *r = [NSMutableArray array]; sqlite3_stmt *s;
	const char *q = "SELECT c.ROWID, c.chat_identifier, COALESCE(c.display_name,''), (SELECT m.text FROM message m JOIN chat_message_join j ON j.message_id=m.ROWID WHERE j.chat_id=c.ROWID ORDER BY m.date DESC LIMIT 1), COALESCE((SELECT MAX(m.date) FROM message m JOIN chat_message_join j ON j.message_id=m.ROWID WHERE j.chat_id=c.ROWID),0), (SELECT COUNT(*) FROM message m JOIN chat_message_join j ON j.message_id=m.ROWID WHERE j.chat_id=c.ROWID AND m.is_read=0 AND m.is_from_me=0) FROM chat c ORDER BY 5 DESC";
	if (sqlite3_prepare_v2(_db, q, -1, &s, NULL) == SQLITE_OK) while (sqlite3_step(s) == SQLITE_ROW) { MSChat *c = [MSChat new]; c.rowid = sqlite3_column_int64(s, 0); const char *i = (const char *)sqlite3_column_text(s, 1), *d = (const char *)sqlite3_column_text(s, 2), *t = (const char *)sqlite3_column_text(s, 3); c.ident = d && *d ? @(d) : (i ? @(i) : @""); c.last = t ? @(t) : @""; c.date = AppleDate(sqlite3_column_int64(s, 4)); c.unread = sqlite3_column_int64(s, 5); [r addObject: c]; }
	sqlite3_finalize(s); return r;
}
- (NSArray<MSMsg *> *)messagesOf: (long long)chat {
	NSMutableArray *r = [NSMutableArray array]; sqlite3_stmt *s;
	if (sqlite3_prepare_v2(_db, "SELECT m.ROWID, m.text, m.is_from_me, m.date, m.error FROM message m JOIN chat_message_join j ON j.message_id=m.ROWID WHERE j.chat_id=? ORDER BY m.date, m.ROWID", -1, &s, NULL) == SQLITE_OK) { sqlite3_bind_int64(s, 1, chat);
		while (sqlite3_step(s) == SQLITE_ROW) { MSMsg *m = [MSMsg new]; m.rowid = sqlite3_column_int64(s, 0); const char *t = (const char *)sqlite3_column_text(s, 1); m.text = t ? @(t) : @""; m.mine = sqlite3_column_int(s, 2); m.date = AppleDate(sqlite3_column_int64(s, 3)); m.error = sqlite3_column_int64(s, 4); [r addObject: m]; } }
	sqlite3_finalize(s); return r;
}
- (long long)chatFor: (NSString *)ident create: (BOOL)create {
	sqlite3_stmt *s; long long id_ = 0; if (sqlite3_prepare_v2(_db, "SELECT ROWID FROM chat WHERE chat_identifier=?", -1, &s, NULL) == SQLITE_OK) { sqlite3_bind_text(s, 1, ident.UTF8String, -1, SQLITE_TRANSIENT); if (sqlite3_step(s) == SQLITE_ROW) id_ = sqlite3_column_int64(s, 0); } sqlite3_finalize(s); if (id_ || !create) return id_;
	sqlite3_stmt *h; sqlite3_prepare_v2(_db, "INSERT OR IGNORE INTO handle (id, service, uncanonicalized_id) VALUES (?, 'iMessage', ?)", -1, &h, NULL); sqlite3_bind_text(h, 1, ident.UTF8String, -1, SQLITE_TRANSIENT); sqlite3_bind_text(h, 2, ident.UTF8String, -1, SQLITE_TRANSIENT); sqlite3_step(h); sqlite3_finalize(h);
	sqlite3_stmt *c; sqlite3_prepare_v2(_db, "INSERT INTO chat (guid, style, state, chat_identifier, service_name) VALUES (?, 45, 3, ?, 'iMessage')", -1, &c, NULL); NSString *g = [@"iMessage;-;" stringByAppendingString: ident]; sqlite3_bind_text(c, 1, g.UTF8String, -1, SQLITE_TRANSIENT); sqlite3_bind_text(c, 2, ident.UTF8String, -1, SQLITE_TRANSIENT); sqlite3_step(c); sqlite3_finalize(c); id_ = sqlite3_last_insert_rowid(_db);
	sqlite3_stmt *j; sqlite3_prepare_v2(_db, "INSERT OR IGNORE INTO chat_handle_join (chat_id, handle_id) SELECT ?, ROWID FROM handle WHERE id=?", -1, &j, NULL); sqlite3_bind_int64(j, 1, id_); sqlite3_bind_text(j, 2, ident.UTF8String, -1, SQLITE_TRANSIENT); sqlite3_step(j); sqlite3_finalize(j); return id_;
}
- (void)send: (NSString *)text to: (long long)chat {
	long long now = AppleNow(); sqlite3_stmt *m; sqlite3_prepare_v2(_db, "INSERT INTO message (guid, text, service, date, is_from_me, is_read, is_sent, error) VALUES (?, ?, 'iMessage', ?, 1, 1, 0, 1)", -1, &m, NULL); sqlite3_bind_text(m, 1, NSUUID.UUID.UUIDString.UTF8String, -1, SQLITE_TRANSIENT); sqlite3_bind_text(m, 2, text.UTF8String, -1, SQLITE_TRANSIENT); sqlite3_bind_int64(m, 3, now); sqlite3_step(m); sqlite3_finalize(m); long long mid = sqlite3_last_insert_rowid(_db);
	sqlite3_stmt *j; sqlite3_prepare_v2(_db, "INSERT INTO chat_message_join (chat_id, message_id, message_date) VALUES (?, ?, ?)", -1, &j, NULL); sqlite3_bind_int64(j, 1, chat); sqlite3_bind_int64(j, 2, mid); sqlite3_bind_int64(j, 3, now); sqlite3_step(j); sqlite3_finalize(j);
}
- (void)deleteChat: (long long)chat { NSString *q = [NSString stringWithFormat: @"DELETE FROM message WHERE ROWID IN (SELECT message_id FROM chat_message_join WHERE chat_id=%lld); DELETE FROM chat_message_join WHERE chat_id=%lld; DELETE FROM chat_handle_join WHERE chat_id=%lld; DELETE FROM chat WHERE ROWID=%lld;", chat, chat, chat, chat]; sqlite3_exec(_db, q.UTF8String, NULL, NULL, NULL); }
- (void)markRead: (long long)chat { NSString *q = [NSString stringWithFormat: @"UPDATE message SET is_read=1 WHERE ROWID IN (SELECT message_id FROM chat_message_join WHERE chat_id=%lld)", chat]; sqlite3_exec(_db, q.UTF8String, NULL, NULL, NULL); }
@end

#pragma mark Views

static NSImage *Avatar(NSString *name, CGFloat size) {
	return [NSImage imageWithSize: NSMakeSize(size, size) flipped: NO drawingHandler: ^BOOL(NSRect r) {
		[[NSBezierPath bezierPathWithOvalInRect: r] addClip]; [[[NSGradient alloc] initWithStartingColor: [NSColor colorWithWhite: 0.80 alpha: 1] endingColor: [NSColor colorWithWhite: 0.60 alpha: 1]] drawInRect: r angle: -90];
		NSString *s = name.length ? [[name substringToIndex: 1] uppercaseString] : @"?"; NSDictionary *at = @{ NSFontAttributeName: [NSFont systemFontOfSize: size * 0.42 weight: NSFontWeightMedium], NSForegroundColorAttributeName: NSColor.whiteColor }; NSSize ts = [s sizeWithAttributes: at]; [s drawAtPoint: NSMakePoint(NSMidX(r) - ts.width / 2, NSMidY(r) - ts.height / 2) withAttributes: at]; return YES; }];
}

@interface MSBubble : NSView @property (copy) NSString *text, *caption; @property BOOL mine, failed; @end
static NSDictionary *BubbleAttrs(void) { return @{ NSFontAttributeName: [NSFont systemFontOfSize: 13] }; }
static NSSize BubbleSize(NSString *t, CGFloat maxW) { NSRect r = [t boundingRectWithSize: NSMakeSize(maxW - 24, 1e5) options: NSStringDrawingUsesLineFragmentOrigin | NSStringDrawingUsesFontLeading attributes: BubbleAttrs()]; return NSMakeSize(ceil(r.size.width) + 24, ceil(r.size.height) + 14); }
@implementation MSBubble
- (void)drawRect: (NSRect)dirty {
	CGFloat maxW = self.bounds.size.width * 0.66; NSSize s = BubbleSize(self.text, maxW); CGFloat capH = self.caption.length ? 16 : 0; NSRect r = NSMakeRect(self.mine ? self.bounds.size.width - s.width - 12 : 12, capH + 3, s.width, s.height);
	NSColor *fill = self.mine ? (self.failed ? NSColor.systemRedColor : NSColor.systemBlueColor) : [NSColor colorWithName: nil dynamicProvider: ^NSColor *(NSAppearance *a) { return [a.name containsString: @"Dark"] ? [NSColor colorWithWhite: 0.24 alpha: 1] : [NSColor colorWithWhite: 0.91 alpha: 1]; }];
	[fill setFill]; [[NSBezierPath bezierPathWithRoundedRect: r xRadius: MIN(17, s.height / 2) yRadius: MIN(17, s.height / 2)] fill];
	NSMutableDictionary *at = [BubbleAttrs() mutableCopy]; at[NSForegroundColorAttributeName] = self.mine ? NSColor.whiteColor : NSColor.labelColor; [self.text drawWithRect: NSInsetRect(r, 12, 7) options: NSStringDrawingUsesLineFragmentOrigin attributes: at];
	if (self.caption.length) { NSDictionary *ca = @{ NSFontAttributeName: [NSFont systemFontOfSize: 11], NSForegroundColorAttributeName: self.failed ? NSColor.systemRedColor : NSColor.secondaryLabelColor }; NSSize cs = [self.caption sizeWithAttributes: ca]; [self.caption drawAtPoint: NSMakePoint(self.mine ? self.bounds.size.width - cs.width - 14 : 14, 1) withAttributes: ca]; }
}
@end

@interface MSController : NSObject <NSApplicationDelegate, NSTableViewDataSource, NSTableViewDelegate, NSToolbarDelegate, NSTextFieldDelegate, NSMenuItemValidation, NSSearchFieldDelegate>
@property (strong) MSDB *db; @property (strong) NSWindow *window; @property (strong) NSTableView *chatTable, *msgTable; @property (strong) NSArray<MSChat *> *chats, *shownChats; @property (strong) NSArray<MSMsg *> *msgs; @property long long current; @property BOOL composing; @property (copy) NSString *query;
@property (strong) NSTextField *toField, *input; @property (strong) NSView *pane, *toBar; @property (strong) NSSearchField *search; @property (strong) NSView *side; @property (strong) NSWindow *signIn; @property (strong) NSTextField *signField; @property (strong) NSButton *signButton; @property (strong) NSScrollView *msScroll; @property (strong) NSSplitViewController *splitVC; @property (strong) NSSplitViewItem *sideItem;
@end

@implementation MSController
- (void)applicationDidFinishLaunching: (NSNotification *)n {
	self.db = [MSDB new]; self.query = @""; [NSApp setMainMenu: [self buildMenu]];
	NSWindow *w = [[NSWindow alloc] initWithContentRect: NSMakeRect(160, 100, 840, 580) styleMask: NSWindowStyleMaskTitled | NSWindowStyleMaskClosable | NSWindowStyleMaskMiniaturizable | NSWindowStyleMaskResizable | NSWindowStyleMaskFullSizeContentView backing: NSBackingStoreBuffered defer: NO];
	w.minSize = NSMakeSize(560, 320); w.releasedWhenClosed = NO; w.restorable = NO; w.titlebarAppearsTransparent = YES; w.title = @"Messages"; [w setFrameAutosaveName: @"MessagesMainWindow"]; self.window = w;
	NSVisualEffectView *side = [[NSVisualEffectView alloc] initWithFrame: NSMakeRect(0, 0, 276, 580)]; side.material = NSVisualEffectMaterialSidebar; side.blendingMode = NSVisualEffectBlendingModeBehindWindow; self.side = side;
	NSSearchField *sf = [[NSSearchField alloc] initWithFrame: NSMakeRect(10, 580 - 84, 256, 28)]; sf.placeholderString = @"Search"; sf.delegate = self; sf.autoresizingMask = NSViewWidthSizable | NSViewMinYMargin; [side addSubview: sf]; self.search = sf;
	NSScrollView *cs = [[NSScrollView alloc] initWithFrame: NSMakeRect(0, 0, 276, 580 - 92)]; cs.drawsBackground = NO; cs.hasVerticalScroller = YES; cs.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable;
	NSTableView *ct = [[NSTableView alloc] initWithFrame: cs.bounds]; ct.headerView = nil; ct.style = NSTableViewStyleSourceList; ct.backgroundColor = NSColor.clearColor; ct.rowHeight = 64; NSTableColumn *c1 = [[NSTableColumn alloc] initWithIdentifier: @"c"]; c1.resizingMask = NSTableColumnAutoresizingMask; c1.width = 250; ct.columnAutoresizingStyle = NSTableViewLastColumnOnlyAutoresizingStyle; [ct addTableColumn: c1]; ct.dataSource = self; ct.delegate = self; cs.documentView = ct; self.chatTable = ct; [side addSubview: cs];
	NSView *pane = [[NSView alloc] initWithFrame: NSMakeRect(0, 0, 564, 580)]; self.pane = pane; [self buildPane: pane];
	NSViewController *(^vcFor)(NSView *) = ^NSViewController *(NSView *v) { NSViewController *c = [NSViewController new]; c.view = v; return c; };
	NSSplitViewController *svc = [NSSplitViewController new]; NSSplitViewItem *si = [NSSplitViewItem sidebarWithViewController: vcFor(side)]; si.minimumThickness = 200; si.maximumThickness = 360; si.canCollapse = YES; self.sideItem = si; [svc addSplitViewItem: si];
	NSSplitViewItem *ci = [NSSplitViewItem splitViewItemWithViewController: vcFor(pane)]; ci.minimumThickness = 300; [svc addSplitViewItem: ci]; self.splitVC = svc; w.contentViewController = svc; [w setContentSize: NSMakeSize(840, 580)]; [w setFrameOrigin: NSMakePoint(160, 100)];
	NSToolbar *tb = [[NSToolbar alloc] initWithIdentifier: @"MessagesToolbar"]; tb.delegate = self; tb.displayMode = NSToolbarDisplayModeIconOnly; w.toolbar = tb; w.toolbarStyle = NSWindowToolbarStyleUnified;
	self.msgTable.enclosingScrollView.postsFrameChangedNotifications = YES; [NSNotificationCenter.defaultCenter addObserverForName: NSViewFrameDidChangeNotification object: self.msgTable.enclosingScrollView queue: nil usingBlock: ^(NSNotification *x) { [self.msgTable reloadData]; }];
	[self reload]; if (!self.chats.count) [self newMessage: nil]; else [self selectChat: self.chats.firstObject.rowid]; [self showSignIn];
}
- (BOOL)applicationShouldTerminateAfterLastWindowClosed: (NSApplication *)a { return NO; }
/* Not signed in (no iMessage service here, so always): the first window is the sign-in window of the original, laid out as
 * measured on the Mac VM (640 x 663, icon, heading, text, field, Forgot password?, Cancel / Sign In).  Cancel shows the
 * conversation window; Sign In cannot reach Apple's service and says so. */
- (void)showSignIn {
	NSWindow *s = [[NSWindow alloc] initWithContentRect: NSMakeRect(320, 74, 640, 663) styleMask: NSWindowStyleMaskTitled | NSWindowStyleMaskClosable | NSWindowStyleMaskMiniaturizable | NSWindowStyleMaskFullSizeContentView backing: NSBackingStoreBuffered defer: NO]; s.releasedWhenClosed = NO; s.restorable = NO; s.titlebarAppearsTransparent = YES; s.title = @"Messages"; s.titleVisibility = NSWindowTitleHidden; self.signIn = s; NSView *v = s.contentView; CGFloat W = 640;
	NSImageView *ic = [NSImageView imageViewWithImage: [NSImage imageWithSize: NSMakeSize(82, 82) flipped: NO drawingHandler: ^BOOL(NSRect r) { NSBezierPath *p = [NSBezierPath bezierPathWithRoundedRect: r xRadius: 19 yRadius: 19]; [[[NSGradient alloc] initWithStartingColor: [NSColor colorWithRed: 0.35 green: 0.9 blue: 0.4 alpha: 1] endingColor: [NSColor colorWithRed: 0.1 green: 0.75 blue: 0.25 alpha: 1]] drawInBezierPath: p angle: -90]; NSImage *g = [NSImage imageWithSystemSymbolName: @"message.fill" accessibilityDescription: nil]; NSImageSymbolConfiguration *c = [[NSImageSymbolConfiguration configurationWithPointSize: 46 weight: NSFontWeightRegular] configurationByApplyingConfiguration: [NSImageSymbolConfiguration configurationWithHierarchicalColor: NSColor.whiteColor]]; NSImage *t = [g imageWithSymbolConfiguration: c]; [t drawInRect: NSMakeRect(NSMidX(r) - t.size.width / 2, NSMidY(r) - t.size.height / 2, t.size.width, t.size.height)]; return YES; }]]; ic.frame = NSMakeRect((W - 82) / 2, 663 - 75 - 82, 82, 82); [v addSubview: ic];
	NSTextField *h = [NSTextField wrappingLabelWithString: @"Sign in to iMessage with your Apple Account"]; h.font = [NSFont systemFontOfSize: 28 weight: NSFontWeightBold]; h.alignment = NSTextAlignmentCenter; h.frame = NSMakeRect(87, 663 - 244 + 10 - 62, 466, 70); [v addSubview: h];
	NSTextField *b = [NSTextField wrappingLabelWithString: @"Sign in with your Apple Account to send unlimited messages to any device right from your Mac."]; b.font = [NSFont systemFontOfSize: 13]; b.alignment = NSTextAlignmentCenter; b.frame = NSMakeRect(87, 663 - 320 - 34 + 8, 466, 40); [v addSubview: b];
	NSTextField *f = [NSTextField textFieldWithString: @""]; f.placeholderString = @"Email or Phone Number"; f.bezelStyle = NSTextFieldRoundedBezel; f.frame = NSMakeRect(212, 663 - 384 - 26, 216, 26); f.delegate = self; self.signField = f; [v addSubview: f];
	NSButton *fp = [NSButton buttonWithTitle: @"Forgot password?" target: self action: @selector(forgotPassword:)]; fp.bordered = NO; fp.contentTintColor = NSColor.linkColor; fp.frame = NSMakeRect(263, 663 - 458 - 20, 114, 20); [v addSubview: fp];
	NSBox *sep = [[NSBox alloc] initWithFrame: NSMakeRect(0, 56, W, 1)]; sep.boxType = NSBoxSeparator; [v addSubview: sep];
	NSButton *c = [NSButton buttonWithTitle: @"Cancel" target: self action: @selector(cancelSignIn:)]; c.frame = NSMakeRect(W - 232 - 20, 13, 72, 30); c.keyEquivalent = @"\033"; [v addSubview: c];
	NSButton *si = [NSButton buttonWithTitle: @"Sign In" target: self action: @selector(doSignIn:)]; si.frame = NSMakeRect(W - 92 - 8, 13, 72, 30); si.keyEquivalent = @"\r"; si.enabled = NO; self.signButton = si; [v addSubview: si];
	[s makeKeyAndOrderFront: nil]; [s makeFirstResponder: f];
}
- (void)forgotPassword: (id)s { [NSWorkspace.sharedWorkspace openURL: [NSURL URLWithString: @"https://iforgot.apple.com"]]; }
- (void)cancelSignIn: (id)s { [self.signIn orderOut: nil]; [self.window makeKeyAndOrderFront: nil]; }
- (void)doSignIn: (id)s { NSAlert *a = [NSAlert new]; a.messageText = @"Could not sign in to iMessage."; a.informativeText = @"This Messages has no connection to Apple's iMessage service, so no account can be signed in. Cancel shows the local conversations."; [a addButtonWithTitle: @"OK"]; [a beginSheetModalForWindow: self.signIn completionHandler: nil]; }
- (void)application: (NSApplication *)a openURLs: (NSArray<NSURL *> *)urls { for (NSURL *u in urls) { NSString *to = [[u.resourceSpecifier componentsSeparatedByString: @"?"][0] stringByRemovingPercentEncoding]; to = [to stringByReplacingOccurrencesOfString: @"//" withString: @""]; if (to.length) { long long c = [self.db chatFor: to create: YES]; [self reload]; [self selectChat: c]; } } }

- (void)buildPane: (NSView *)p {
	CGFloat W = 564, H = 580; NSView *bar = [[NSView alloc] initWithFrame: NSMakeRect(0, H - 88, W, 36)]; bar.autoresizingMask = NSViewWidthSizable | NSViewMinYMargin; self.toBar = bar;
	NSTextField *l = [NSTextField labelWithString: @"To:"]; l.textColor = NSColor.secondaryLabelColor; l.frame = NSMakeRect(16, 9, 30, 18); [bar addSubview: l];
	NSTextField *t = [NSTextField textFieldWithString: @""]; t.bordered = NO; t.drawsBackground = NO; t.focusRingType = NSFocusRingTypeNone; t.frame = NSMakeRect(46, 8, W - 60, 20); t.autoresizingMask = NSViewWidthSizable; t.placeholderString = @"Name, phone number or email"; self.toField = t; [bar addSubview: t];
	NSBox *sep = [[NSBox alloc] initWithFrame: NSMakeRect(0, 0, W, 1)]; sep.boxType = NSBoxSeparator; sep.autoresizingMask = NSViewWidthSizable; [bar addSubview: sep]; [p addSubview: bar];
	NSScrollView *ms = [[NSScrollView alloc] initWithFrame: NSMakeRect(0, 52, W, H - 52 - 52)]; ms.hasVerticalScroller = YES; self.msScroll = ms; ms.drawsBackground = NO; ms.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable; 
	NSTableView *mt = [[NSTableView alloc] initWithFrame: ms.bounds]; mt.headerView = nil; mt.backgroundColor = NSColor.clearColor; mt.selectionHighlightStyle = NSTableViewSelectionHighlightStyleNone; mt.intercellSpacing = NSMakeSize(0, 0); NSTableColumn *c = [[NSTableColumn alloc] initWithIdentifier: @"m"]; c.resizingMask = NSTableColumnAutoresizingMask; c.width = 540; mt.columnAutoresizingStyle = NSTableViewLastColumnOnlyAutoresizingStyle; [mt addTableColumn: c]; mt.dataSource = self; mt.delegate = self; ms.documentView = mt; self.msgTable = mt; [p addSubview: ms];
	NSTextField *in = [NSTextField textFieldWithString: @""]; in.placeholderString = @"iMessage"; in.frame = NSMakeRect(16, 12, W - 32, 28); in.autoresizingMask = NSViewWidthSizable; in.bezelStyle = NSTextFieldRoundedBezel; in.delegate = self; in.target = self; in.action = @selector(sendMessage:); in.font = [NSFont systemFontOfSize: 13]; self.input = in; [p addSubview: in];
}
- (void)reload {
	self.chats = [self.db chats]; NSMutableArray *r = [NSMutableArray array]; for (MSChat *c in self.chats) { if (self.query.length && [[c.ident stringByAppendingString: c.last] rangeOfString: self.query options: NSCaseInsensitiveSearch].location == NSNotFound) continue; [r addObject: c]; } self.shownChats = r; [self.chatTable reloadData];
	self.msgs = self.current ? [self.db messagesOf: self.current] : @[]; [self.msgTable reloadData]; if (self.msgs.count) [self.msgTable scrollRowToVisible: self.msgs.count - 1];
	self.toBar.hidden = !self.composing; { NSRect f = self.msScroll.frame; CGFloat top = self.composing ? 36 : 0; f.size.height = self.pane.bounds.size.height - 52 - 52 - top; self.msScroll.frame = f; }
	[self updateTitle];
}
- (void)updateTitle { MSChat *c = nil; for (MSChat *x in self.chats) if (x.rowid == self.current) c = x; self.window.title = self.composing ? @"New Message" : (c ? c.ident : @"Messages"); self.window.subtitle = @""; }
- (void)selectChat: (long long)rowid { self.current = rowid; self.composing = NO; [self.db markRead: rowid]; [self reload]; NSUInteger i = 0; for (MSChat *c in self.shownChats) { if (c.rowid == rowid) { [self.chatTable selectRowIndexes: [NSIndexSet indexSetWithIndex: i] byExtendingSelection: NO]; break; } i++; } [self.window makeFirstResponder: self.input]; }

#pragma mark tables
- (NSInteger)numberOfRowsInTableView: (NSTableView *)t { return t == self.chatTable ? (NSInteger)self.shownChats.count : (NSInteger)self.msgs.count; }
- (CGFloat)tableView: (NSTableView *)t heightOfRow: (NSInteger)r { if (t == self.chatTable) return 64; MSMsg *m = self.msgs[r]; return BubbleSize(m.text, MAX(t.enclosingScrollView.contentSize.width, 200) * 0.66).height + 6 + (m.error ? 16 : 0); }
- (NSView *)tableView: (NSTableView *)t viewForTableColumn: (NSTableColumn *)col row: (NSInteger)r {
	if (t == self.msgTable) { MSBubble *b = [MSBubble new]; MSMsg *m = self.msgs[r]; b.text = m.text; b.mine = m.mine; b.failed = m.error != 0; b.caption = m.error ? @"Not Delivered" : nil; return b; }
	MSChat *c = self.shownChats[r]; NSTableCellView *v = [[NSTableCellView alloc] initWithFrame: NSMakeRect(0, 0, 250, 64)]; NSImageView *im = [NSImageView imageViewWithImage: Avatar(c.ident, 40)]; im.frame = NSMakeRect(4, 12, 40, 40); [v addSubview: im];
	NSTextField *n = [NSTextField labelWithString: c.ident]; n.font = [NSFont systemFontOfSize: 13 weight: c.unread ? NSFontWeightBold : NSFontWeightSemibold]; n.frame = NSMakeRect(52, 38, 130, 17); [v addSubview: n];
	NSDateFormatter *df = [NSDateFormatter new]; df.dateStyle = [NSCalendar.currentCalendar isDateInToday: c.date] ? NSDateFormatterNoStyle : NSDateFormatterShortStyle; df.timeStyle = [NSCalendar.currentCalendar isDateInToday: c.date] ? NSDateFormatterShortStyle : NSDateFormatterNoStyle;
	NSTextField *d = [NSTextField labelWithString: [df stringFromDate: c.date]]; d.font = [NSFont systemFontOfSize: 11]; d.textColor = NSColor.secondaryLabelColor; d.alignment = NSTextAlignmentRight; d.frame = NSMakeRect(184, 39, 62, 14); [v addSubview: d];
	NSTextField *p = [NSTextField wrappingLabelWithString: c.last]; p.font = [NSFont systemFontOfSize: 12]; p.textColor = NSColor.secondaryLabelColor; p.maximumNumberOfLines = 2; p.frame = NSMakeRect(52, 6, 190, 30); p.preferredMaxLayoutWidth = 190; [v addSubview: p]; return v;
}
- (BOOL)tableView: (NSTableView *)t shouldSelectRow: (NSInteger)r { return t == self.chatTable; }
- (void)tableViewSelectionDidChange: (NSNotification *)n { if (n.object != self.chatTable) return; NSInteger r = self.chatTable.selectedRow; if (r >= 0 && r < (NSInteger)self.shownChats.count && self.shownChats[r].rowid != self.current) [self selectChat: self.shownChats[r].rowid]; }
- (void)tableViewColumnDidResize: (NSNotification *)n {}

#pragma mark actions
- (void)newMessage: (id)s { self.current = 0; self.composing = YES; self.toField.stringValue = @""; [self.chatTable deselectAll: nil]; [self reload]; [self.window makeFirstResponder: self.toField]; }
- (void)sendMessage: (id)s {
	NSString *t = [self.input.stringValue stringByTrimmingCharactersInSet: NSCharacterSet.whitespaceAndNewlineCharacterSet]; if (!t.length) return; long long chat = self.current;
	if (self.composing) { NSString *to = [self.toField.stringValue stringByTrimmingCharactersInSet: NSCharacterSet.whitespaceCharacterSet]; if (!to.length) { NSBeep(); [self.window makeFirstResponder: self.toField]; return; } chat = [self.db chatFor: to create: YES]; }
	if (!chat) return; [self.db send: t to: chat]; self.input.stringValue = @""; self.composing = NO; self.current = chat; [self reload]; [self selectChat: chat];
}
- (void)deleteConversation: (id)s { if (!self.current) return; NSAlert *a = [NSAlert new]; a.messageText = @"Are you sure you want to delete this conversation?"; a.informativeText = @"This conversation will be deleted from this Mac."; [a addButtonWithTitle: @"Delete"]; [a addButtonWithTitle: @"Cancel"]; if ([a runModal] != NSAlertFirstButtonReturn) return; [self.db deleteChat: self.current]; self.current = 0; [self reload]; if (self.chats.count) [self selectChat: self.chats.firstObject.rowid]; else [self newMessage: nil]; }
- (void)goNext: (id)s { [self step: 1]; } - (void)goPrev: (id)s { [self step: -1]; }
- (void)step: (NSInteger)d { NSInteger r = self.chatTable.selectedRow + d; if (r >= 0 && r < (NSInteger)self.shownChats.count) [self selectChat: self.shownChats[r].rowid]; }
- (void)focusSearch: (id)s { [self.window makeFirstResponder: self.search]; }
- (void)controlTextDidChange: (NSNotification *)n { if (n.object == self.signField) { self.signButton.enabled = self.signField.stringValue.length > 0; return; } if (n.object == self.search) { self.query = self.search.stringValue; [self reload]; } }
- (void)toggleSidebar: (id)s { [self.splitVC toggleSidebar: nil]; }
- (BOOL)validateMenuItem: (NSMenuItem *)m { SEL a = m.action; if (a == @selector(deleteConversation:)) return self.current != 0; if (a == @selector(sendMessage:)) return self.input.stringValue.length > 0; return YES; }

#pragma mark toolbar
- (NSArray<NSToolbarItemIdentifier> *)toolbarDefaultItemIdentifiers: (NSToolbar *)t { return @[ @"sidebar", @"compose", NSToolbarFlexibleSpaceItemIdentifier ]; }
- (NSArray<NSToolbarItemIdentifier> *)toolbarAllowedItemIdentifiers: (NSToolbar *)t { return [self toolbarDefaultItemIdentifiers: t]; }
- (NSToolbarItem *)toolbar: (NSToolbar *)t itemForItemIdentifier: (NSString *)i willBeInsertedIntoToolbar: (BOOL)f {
	NSToolbarItem *it = [[NSToolbarItem alloc] initWithItemIdentifier: i]; it.target = self; it.bordered = YES;
	if ([i isEqual: @"sidebar"]) { it.image = [NSImage imageWithSystemSymbolName: @"sidebar.left" accessibilityDescription: @"Sidebar"]; it.label = @"Sidebar"; it.action = @selector(toggleSidebar:); }
	else { it.image = [NSImage imageWithSystemSymbolName: @"square.and.pencil" accessibilityDescription: @"New Message"]; it.label = @"New Message"; it.action = @selector(newMessage:); }
	return it;
}

#pragma mark menu
- (NSMenu *)buildMenu {
	NSMenu *bar = [NSMenu new]; NSMenuItem *mi; NSMenu *m;
	NSMenu *(^top)(NSString *) = ^NSMenu *(NSString *t) { NSMenuItem *i = [bar addItemWithTitle: t action: nil keyEquivalent: @""]; NSMenu *s = [[NSMenu alloc] initWithTitle: t]; i.submenu = s; return s; };
	NSMenuItem *(^it)(NSMenu *, NSString *, SEL, NSString *, id) = ^NSMenuItem *(NSMenu *mm, NSString *t, SEL a, NSString *k, id target) { NSMenuItem *i = [mm addItemWithTitle: t action: a keyEquivalent: k]; if (target) i.target = target; return i; };
	void (^sep)(NSMenu *) = ^(NSMenu *mm) { [mm addItem: NSMenuItem.separatorItem]; };
	m = top(@"Messages"); it(m, @"About Messages", @selector(orderFrontStandardAboutPanel:), @"", NSApp); sep(m); it(m, @"Settings…", nil, @",", nil); sep(m); NSMenu *svc = [NSMenu new]; mi = [m addItemWithTitle: @"Services" action: nil keyEquivalent: @""]; mi.submenu = svc; NSApp.servicesMenu = svc; sep(m);
	it(m, @"Hide Messages", @selector(hide:), @"h", NSApp); mi = it(m, @"Hide Others", @selector(hideOtherApplications:), @"h", NSApp); mi.keyEquivalentModifierMask = NSEventModifierFlagCommand | NSEventModifierFlagOption; it(m, @"Show All", @selector(unhideAllApplications:), @"", NSApp); sep(m); it(m, @"Quit Messages", @selector(terminate:), @"q", NSApp);
	m = top(@"File"); it(m, @"New Message", @selector(newMessage:), @"n", self); sep(m); it(m, @"Close", @selector(performClose:), @"w", nil); mi = it(m, @"Close All", @selector(closeAll:), @"w", nil); mi.keyEquivalentModifierMask = NSEventModifierFlagCommand | NSEventModifierFlagOption; it(m, @"Open Conversation in New Window", nil, @"", nil); sep(m); it(m, @"Quick Look", nil, @"", nil); sep(m); it(m, @"Print…", @selector(print:), @"p", nil);
	m = top(@"Edit"); it(m, @"Undo", @selector(undo:), @"z", nil); it(m, @"Redo", @selector(redo:), @"Z", nil); sep(m); it(m, @"Cut", @selector(cut:), @"x", nil); it(m, @"Copy", @selector(copy:), @"c", nil); it(m, @"Paste", @selector(paste:), @"v", nil); it(m, @"Paste and Match Style", @selector(pasteAsPlainText:), @"V", nil).keyEquivalentModifierMask = NSEventModifierFlagCommand | NSEventModifierFlagOption | NSEventModifierFlagShift; it(m, @"Delete", @selector(delete:), @"", nil); it(m, @"Select All", @selector(selectAll:), @"a", nil); sep(m);
	it(m, @"Find", @selector(focusSearch:), @"f", self); sep(m); it(m, @"Send Message", @selector(sendMessage:), @"\r", self); it(m, @"Reply to Message…", nil, @"", nil); it(m, @"Tapback Message…", nil, @"", nil); sep(m); it(m, @"Start Dictation…", @selector(startDictation:), @"", nil); it(m, @"Emoji & Symbols", @selector(orderFrontCharacterPalette:), @"", nil);
	m = top(@"View"); it(m, @"Show Tab Bar", nil, @"", nil); sep(m); it(m, @"Make Text Bigger", nil, @"+", nil); it(m, @"Make Text Normal Size", nil, @"0", nil); it(m, @"Make Text Smaller", nil, @"-", nil); sep(m); it(m, @"Show Times", nil, @"", nil); sep(m); mi = it(m, @"Enter Full Screen", @selector(toggleFullScreen:), @"f", nil); mi.keyEquivalentModifierMask = NSEventModifierFlagCommand | NSEventModifierFlagControl;
	m = top(@"Conversation"); it(m, @"Show Details", nil, @"i", nil); it(m, @"Show Contact Card", nil, @"", nil); sep(m); it(m, @"Mark as Unread", nil, @"", nil); it(m, @"Mark All as Read", nil, @"", nil); sep(m); it(m, @"Delete Conversation…", @selector(deleteConversation:), @"\b", self); sep(m); it(m, @"Go to Next Conversation", @selector(goNext:), @"]", self).keyEquivalentModifierMask = NSEventModifierFlagCommand | NSEventModifierFlagShift; it(m, @"Go to Previous Conversation", @selector(goPrev:), @"[", self).keyEquivalentModifierMask = NSEventModifierFlagCommand | NSEventModifierFlagShift;
	m = top(@"Format"); it(m, @"Bold", nil, @"b", nil); it(m, @"Italic", nil, @"i", nil); it(m, @"Underline", nil, @"u", nil); it(m, @"Strikethrough", nil, @"", nil);
	m = top(@"Window"); NSApp.windowsMenu = m; it(m, @"Minimize", @selector(performMiniaturize:), @"m", nil); it(m, @"Zoom", @selector(performZoom:), @"", nil); sep(m); it(m, @"Bring All to Front", @selector(arrangeInFront:), @"", NSApp);
	m = top(@"Help"); NSApp.helpMenu = m; it(m, @"Messages Help", @selector(showHelp:), @"?", NSApp);
	return bar;
}
@end

int main(int argc, char **argv) { @autoreleasepool { NSApplication *app = NSApplication.sharedApplication; app.activationPolicy = NSApplicationActivationPolicyRegular; MSController *c = [MSController new]; app.delegate = c; [app run]; } return 0; }
