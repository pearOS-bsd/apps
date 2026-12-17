/* Contacts (com.apple.AddressBook) as a program on the Mac's AppKit: list of cards (alphabetical sections), card
 * view with Edit, Lists sidebar, toolbar (sidebar, Edit, +, search) and menus with Apple's titles.  Cards are kept
 * as vCard 3.0, lists as vCard groups (X-ADDRESSBOOKSERVER-KIND:group, as CardDAV / Apple export them), in
 * ~/Library/Application Support/AddressBook/Sources/pearOS-Local/cards.vcf.  Apple's own store (AddressBook-v22.abcddb,
 * owned by contactsd / CardDAV accounts) is neither read nor written.  Written for pearOS (docs/development/apps/contacts.md). */
#import <Cocoa/Cocoa.h>

#pragma mark vCard

static NSString *Esc(NSString *s) { s = [s stringByReplacingOccurrencesOfString: @"\\" withString: @"\\\\"]; s = [s stringByReplacingOccurrencesOfString: @"\n" withString: @"\\n"]; s = [s stringByReplacingOccurrencesOfString: @"," withString: @"\\,"]; return [s stringByReplacingOccurrencesOfString: @";" withString: @"\\;"]; }
static NSString *Unesc(NSString *s) { NSMutableString *r = [NSMutableString string]; for (NSUInteger i = 0; i < s.length; i++) { unichar c = [s characterAtIndex: i]; if (c == '\\' && i + 1 < s.length) { unichar n = [s characterAtIndex: ++i]; [r appendString: (n == 'n' || n == 'N') ? @"\n" : [NSString stringWithCharacters: &n length: 1]]; } else [r appendFormat: @"%C", c]; } return r; }
/* split at unescaped separator */
static NSArray<NSString *> *SplitU(NSString *s, unichar sep) { NSMutableArray *a = [NSMutableArray array]; NSMutableString *cur = [NSMutableString string]; for (NSUInteger i = 0; i < s.length; i++) { unichar c = [s characterAtIndex: i]; if (c == '\\' && i + 1 < s.length) { [cur appendFormat: @"%C%C", c, [s characterAtIndex: ++i]]; continue; } if (c == sep) { [a addObject: cur]; cur = [NSMutableString string]; } else [cur appendFormat: @"%C", c]; } [a addObject: cur]; return a; }
static NSString *Fold(NSString *l) { if (l.length <= 75) return l; NSMutableString *r = [NSMutableString stringWithString: [l substringToIndex: 75]]; NSUInteger p = 75; while (p < l.length) { NSUInteger n = MIN(74, l.length - p); [r appendFormat: @"\r\n %@", [l substringWithRange: NSMakeRange(p, n)]]; p += n; } return r; }

/* label <-> TYPE parameters, as Apple writes them */
static NSString *LabelFromTypes(NSArray<NSString *> *t, NSString *custom) {
	if (custom.length) return custom; NSString *j = [[t componentsJoinedByString: @","] lowercaseString];
	if ([j containsString: @"iphone"]) return @"iPhone"; if ([j containsString: @"cell"]) return @"mobile"; if ([j containsString: @"home"] && [j containsString: @"fax"]) return @"home fax"; if ([j containsString: @"work"] && [j containsString: @"fax"]) return @"work fax";
	if ([j containsString: @"home"]) return @"home"; if ([j containsString: @"work"]) return @"work"; if ([j containsString: @"main"]) return @"main"; if ([j containsString: @"pager"]) return @"pager"; return @"other";
}
static NSString *TypesFromLabel(NSString *l, BOOL phone) {
	NSString *x = l.lowercaseString; NSString *v = phone ? @";type=VOICE" : @"";
	if ([x isEqual: @"mobile"]) return phone ? @";type=CELL;type=VOICE" : @";type=OTHER"; if ([x isEqual: @"iphone"]) return @";type=CELL;type=IPHONE;type=VOICE";
	if ([x isEqual: @"home"]) return [@";type=HOME" stringByAppendingString: v]; if ([x isEqual: @"work"]) return [@";type=WORK" stringByAppendingString: v];
	if ([x isEqual: @"main"]) return @";type=MAIN;type=VOICE"; if ([x isEqual: @"home fax"]) return @";type=HOME;type=FAX"; if ([x isEqual: @"work fax"]) return @";type=WORK;type=FAX"; if ([x isEqual: @"pager"]) return @";type=PAGER";
	return [@";type=OTHER" stringByAppendingString: v];
}
static BOOL IsStdLabel(NSString *l) { return [@[ @"mobile", @"iphone", @"home", @"work", @"main", @"home fax", @"work fax", @"pager", @"other" ] containsObject: l.lowercaseString]; }

#pragma mark Model

@interface CTCard : NSObject
@property (copy) NSString *uid, *first, *last, *org, *nick, *note, *bday; @property (strong) NSMutableArray<NSMutableDictionary *> *phones, *emails, *urls, *addrs; @property (strong) NSData *photo;
@property BOOL isGroup; @property (copy) NSString *groupName; @property (strong) NSMutableArray<NSString *> *members; @property BOOL company;
- (NSString *)displayName; - (NSString *)sortKey; - (NSString *)initials;
@end
@implementation CTCard
- (instancetype)init { self = [super init]; _uid = NSUUID.UUID.UUIDString; _first = _last = _org = _nick = _note = _bday = @""; _phones = [NSMutableArray array]; _emails = [NSMutableArray array]; _urls = [NSMutableArray array]; _addrs = [NSMutableArray array]; _members = [NSMutableArray array]; return self; }
- (NSString *)displayName {
	if (_isGroup) return _groupName; NSString *n = [[NSString stringWithFormat: @"%@ %@", _first, _last] stringByTrimmingCharactersInSet: NSCharacterSet.whitespaceCharacterSet];
	if (_company || !n.length) { if (_org.length) return _org; } if (n.length) return n; if (_emails.count) return _emails[0][@"value"]; if (_phones.count) return _phones[0][@"value"]; return @"No Name";
}
- (NSString *)sortKey { NSString *k = _last.length ? _last : (_first.length ? _first : [self displayName]); return k.lowercaseString; }
- (NSString *)initials { NSMutableString *r = [NSMutableString string]; for (NSString *p in @[ _first, _last ]) if (p.length) [r appendString: [[p substringToIndex: 1] uppercaseString]]; if (!r.length) { NSString *d = [self displayName]; [r appendString: [[d substringToIndex: MIN(1, d.length)] uppercaseString]]; } return r; }
@end

static NSString *Join(NSDictionary *d, NSArray *keys) { NSMutableArray *a = [NSMutableArray array]; for (NSString *k in keys) if ([d[k] length]) [a addObject: d[k]]; return [a componentsJoinedByString: @"\n"]; }

static NSString *VCardFor(CTCard *c) {
	NSMutableArray *L = [NSMutableArray arrayWithObjects: @"BEGIN:VCARD", @"VERSION:3.0", nil]; int item = 0;
	if (c.isGroup) { [L addObject: [@"N:" stringByAppendingString: Esc(c.groupName)]]; [L addObject: [@"FN:" stringByAppendingString: Esc(c.groupName)]]; [L addObject: @"X-ADDRESSBOOKSERVER-KIND:group"]; for (NSString *m in c.members) [L addObject: [@"X-ADDRESSBOOKSERVER-MEMBER:urn:uuid:" stringByAppendingString: m]]; }
	else {
		[L addObject: [NSString stringWithFormat: @"N:%@;%@;;;", Esc(c.last), Esc(c.first)]]; [L addObject: [@"FN:" stringByAppendingString: Esc([c displayName])]];
		if (c.nick.length) [L addObject: [@"NICKNAME:" stringByAppendingString: Esc(c.nick)]]; if (c.org.length) [L addObject: [@"ORG:" stringByAppendingString: Esc(c.org)]]; if (c.company) [L addObject: @"X-ABShowAs:COMPANY"];
		for (NSDictionary *p in c.phones) { NSString *lab = p[@"label"]; if (IsStdLabel(lab)) [L addObject: [NSString stringWithFormat: @"TEL%@:%@", TypesFromLabel(lab, YES), Esc(p[@"value"])]]; else { item++; [L addObject: [NSString stringWithFormat: @"item%d.TEL:%@", item, Esc(p[@"value"])]]; [L addObject: [NSString stringWithFormat: @"item%d.X-ABLabel:%@", item, Esc(lab)]]; } }
		for (NSDictionary *p in c.emails) { NSString *lab = p[@"label"]; if (IsStdLabel(lab)) [L addObject: [NSString stringWithFormat: @"EMAIL;type=INTERNET%@:%@", [TypesFromLabel(lab, NO) stringByReplacingOccurrencesOfString: @";type=OTHER" withString: @""], Esc(p[@"value"])]]; else { item++; [L addObject: [NSString stringWithFormat: @"item%d.EMAIL;type=INTERNET:%@", item, Esc(p[@"value"])]]; [L addObject: [NSString stringWithFormat: @"item%d.X-ABLabel:%@", item, Esc(lab)]]; } }
		for (NSDictionary *p in c.urls) { NSString *lab = p[@"label"]; if (IsStdLabel(lab)) [L addObject: [NSString stringWithFormat: @"URL%@:%@", [TypesFromLabel(lab, NO) stringByReplacingOccurrencesOfString: @";type=OTHER" withString: @""], Esc(p[@"value"])]]; else { item++; [L addObject: [NSString stringWithFormat: @"item%d.URL:%@", item, Esc(p[@"value"])]]; [L addObject: [NSString stringWithFormat: @"item%d.X-ABLabel:%@", item, Esc(lab)]]; } }
		for (NSDictionary *p in c.addrs) { NSString *lab = p[@"label"]; NSString *v = [NSString stringWithFormat: @";;%@;%@;%@;%@;%@", Esc(p[@"street"] ?: @""), Esc(p[@"city"] ?: @""), Esc(p[@"state"] ?: @""), Esc(p[@"zip"] ?: @""), Esc(p[@"country"] ?: @"")];
			if (IsStdLabel(lab)) [L addObject: [NSString stringWithFormat: @"ADR%@:%@", [TypesFromLabel(lab, NO) stringByReplacingOccurrencesOfString: @";type=OTHER" withString: @""], v]]; else { item++; [L addObject: [NSString stringWithFormat: @"item%d.ADR:%@", item, v]]; [L addObject: [NSString stringWithFormat: @"item%d.X-ABLabel:%@", item, Esc(lab)]]; } }
		if (c.bday.length) [L addObject: [@"BDAY:" stringByAppendingString: c.bday]]; if (c.note.length) [L addObject: [@"NOTE:" stringByAppendingString: Esc(c.note)]];
		if (c.photo) [L addObject: [@"PHOTO;ENCODING=b;TYPE=JPEG:" stringByAppendingString: [c.photo base64EncodedStringWithOptions: 0]]];
	}
	[L addObject: [@"UID:" stringByAppendingString: c.uid]]; [L addObject: @"END:VCARD"];
	NSMutableString *r = [NSMutableString string]; for (NSString *l in L) [r appendFormat: @"%@\r\n", Fold(l)]; return r;
}

static NSArray<CTCard *> *ParseVCards(NSString *text) {
	NSMutableArray *out = [NSMutableArray array]; NSMutableArray<NSString *> *lines = [NSMutableArray array];
	for (NSString *raw in [text componentsSeparatedByCharactersInSet: NSCharacterSet.newlineCharacterSet]) {
		if ((raw.length && ([raw characterAtIndex: 0] == ' ' || [raw characterAtIndex: 0] == '\t')) && lines.count) lines[lines.count - 1] = [lines.lastObject stringByAppendingString: [raw substringFromIndex: 1]]; else if (raw.length) [lines addObject: raw];
	}
	__block CTCard *c = nil; __block NSMutableDictionary<NSString *, NSMutableDictionary *> *grp = nil;
	void (^finish)(void) = ^{ if (!c) return; for (NSString *g in grp) { NSMutableDictionary *e = grp[g]; NSString *lab = e[@"X-ABLabel"]; NSString *kind = e[@"kind"]; NSMutableDictionary *d = e[@"item"]; if (!kind) continue;
			if (lab.length) { lab = [lab stringByReplacingOccurrencesOfString: @"_$!<" withString: @""]; lab = [lab stringByReplacingOccurrencesOfString: @">!$_" withString: @""]; d[@"label"] = lab.lowercaseString; }
			[[c valueForKey: kind] addObject: d]; }
		[out addObject: c]; c = nil; };
	for (NSString *l in lines) {
		if ([l caseInsensitiveCompare: @"BEGIN:VCARD"] == NSOrderedSame) { c = [CTCard new]; c.uid = NSUUID.UUID.UUIDString; grp = [NSMutableDictionary dictionary]; continue; }
		if ([l caseInsensitiveCompare: @"END:VCARD"] == NSOrderedSame) { finish(); continue; }
		if (!c) continue; NSRange col = [l rangeOfString: @":"]; if (col.location == NSNotFound) continue;
		NSString *left = [l substringToIndex: col.location], *val = [l substringFromIndex: col.location + 1]; NSArray *parts = [left componentsSeparatedByString: @";"]; NSString *name = parts[0], *group = nil;
		NSRange dot = [name rangeOfString: @"."]; if (dot.location != NSNotFound) { group = [name substringToIndex: dot.location]; name = [name substringFromIndex: dot.location + 1]; } name = name.uppercaseString;
		NSMutableArray *types = [NSMutableArray array]; for (NSString *p in [parts subarrayWithRange: NSMakeRange(1, parts.count - 1)]) { NSString *pl = p.lowercaseString; if ([pl hasPrefix: @"type="]) [types addObjectsFromArray: [[pl substringFromIndex: 5] componentsSeparatedByString: @","]]; else if (![pl containsString: @"="]) [types addObject: pl]; }
		NSMutableDictionary *ge = nil; if (group) { ge = grp[group]; if (!ge) grp[group] = ge = [NSMutableDictionary dictionary]; }
		void (^addItem)(NSString *, NSMutableDictionary *) = ^(NSString *kind, NSMutableDictionary *d) { d[@"label"] = LabelFromTypes(types, nil); if (ge) { ge[@"kind"] = kind; ge[@"item"] = d; } else [[c valueForKey: kind] addObject: d]; };
		if ([name isEqual: @"N"]) { NSArray *n = SplitU(val, ';'); c.last = n.count > 0 ? Unesc(n[0]) : @""; c.first = n.count > 1 ? Unesc(n[1]) : @""; if (c.isGroup || !c.groupName) c.groupName = Unesc(n.firstObject); }
		else if ([name isEqual: @"FN"]) { if (!c.groupName.length) c.groupName = Unesc(val); }
		else if ([name isEqual: @"NICKNAME"]) c.nick = Unesc(val); else if ([name isEqual: @"ORG"]) c.org = Unesc(SplitU(val, ';')[0]); else if ([name isEqual: @"NOTE"]) c.note = Unesc(val); else if ([name isEqual: @"BDAY"]) c.bday = val;
		else if ([name isEqual: @"UID"]) c.uid = val; else if ([name isEqual: @"X-ABSHOWAS"]) c.company = [val.uppercaseString isEqual: @"COMPANY"];
		else if ([name isEqual: @"X-ADDRESSBOOKSERVER-KIND"]) c.isGroup = [val.lowercaseString isEqual: @"group"]; else if ([name isEqual: @"X-ADDRESSBOOKSERVER-MEMBER"]) [c.members addObject: [val stringByReplacingOccurrencesOfString: @"urn:uuid:" withString: @""]];
		else if ([name isEqual: @"TEL"]) addItem(@"phones", [@{ @"value": Unesc(val) } mutableCopy]); else if ([name isEqual: @"EMAIL"]) addItem(@"emails", [@{ @"value": Unesc(val) } mutableCopy]); else if ([name isEqual: @"URL"]) addItem(@"urls", [@{ @"value": Unesc(val) } mutableCopy]);
		else if ([name isEqual: @"ADR"]) { NSArray *a = SplitU(val, ';'); NSString *(^g)(NSUInteger) = ^NSString *(NSUInteger i) { return i < a.count ? Unesc(a[i]) : @""; }; addItem(@"addrs", [@{ @"street": g(2), @"city": g(3), @"state": g(4), @"zip": g(5), @"country": g(6) } mutableCopy]); }
		else if ([name isEqual: @"PHOTO"]) { NSData *d = [[NSData alloc] initWithBase64EncodedString: val options: NSDataBase64DecodingIgnoreUnknownCharacters]; if (d.length) c.photo = d; }
		else if ([name isEqual: @"X-ABLABEL"] && ge) ge[@"X-ABLabel"] = Unesc(val);
	}
	return out;
}

#pragma mark Store

@interface CTStore : NSObject
@property (strong) NSMutableArray<CTCard *> *cards, *groups; @property (copy) NSString *path;
- (void)save; - (void)load; - (CTCard *)cardWithUID: (NSString *)u;
@end
@implementation CTStore
- (instancetype)init {
	self = [super init]; NSString *dir = [NSHomeDirectory() stringByAppendingPathComponent: @"Library/Application Support/AddressBook/Sources/pearOS-Local"];
	if (getenv("CONTACTS_DIR")) dir = @(getenv("CONTACTS_DIR")); [NSFileManager.defaultManager createDirectoryAtPath: dir withIntermediateDirectories: YES attributes: nil error: nil]; _path = [dir stringByAppendingPathComponent: @"cards.vcf"]; [self load]; return self;
}
- (void)load {
	_cards = [NSMutableArray array]; _groups = [NSMutableArray array]; NSString *t = [NSString stringWithContentsOfFile: _path encoding: NSUTF8StringEncoding error: nil]; if (t) for (CTCard *c in ParseVCards(t)) [(c.isGroup ? _groups : _cards) addObject: c];
}
- (void)save { NSMutableString *s = [NSMutableString string]; for (CTCard *c in _cards) [s appendString: VCardFor(c)]; for (CTCard *c in _groups) [s appendString: VCardFor(c)]; [s writeToFile: _path atomically: YES encoding: NSUTF8StringEncoding error: nil]; }
- (CTCard *)cardWithUID: (NSString *)u { for (CTCard *c in _cards) if ([c.uid isEqual: u]) return c; return nil; }
@end

#pragma mark Avatar

static NSImage *Avatar(CTCard *c, CGFloat size) {
	NSImage *im = [NSImage imageWithSize: NSMakeSize(size, size) flipped: NO drawingHandler: ^BOOL(NSRect r) {
		NSBezierPath *p = [NSBezierPath bezierPathWithOvalInRect: r]; [p addClip];
		if (c.photo) { NSImage *ph = [[NSImage alloc] initWithData: c.photo]; if (ph) { [ph drawInRect: r]; return YES; } }
		NSGradient *g = [[NSGradient alloc] initWithStartingColor: [NSColor colorWithWhite: 0.80 alpha: 1] endingColor: [NSColor colorWithWhite: 0.60 alpha: 1]]; [g drawInRect: r angle: -90];
		NSString *s = c.initials; NSDictionary *at = @{ NSFontAttributeName: [NSFont systemFontOfSize: size * 0.4 weight: NSFontWeightMedium], NSForegroundColorAttributeName: NSColor.whiteColor }; NSSize ts = [s sizeWithAttributes: at]; [s drawAtPoint: NSMakePoint(NSMidX(r) - ts.width / 2, NSMidY(r) - ts.height / 2) withAttributes: at]; return YES; }];
	return im;
}

#pragma mark Controller

typedef NS_ENUM(NSInteger, Row) { RowHeader, RowCard };
@interface CTRow : NSObject @property Row kind; @property (copy) NSString *title; @property (strong) CTCard *card; @end
@implementation CTRow @end

@interface CTController : NSObject <NSTableViewDataSource, NSTableViewDelegate, NSToolbarDelegate, NSApplicationDelegate, NSSearchFieldDelegate, NSMenuItemValidation, NSTextFieldDelegate>
@property (strong) CTStore *store; @property (strong) NSWindow *window; @property (strong) NSTableView *list, *lists; @property (strong) NSSplitViewController *splitVC; @property (strong) NSSplitViewItem *sideItem; @property (strong) NSView *sidebar, *cardHost; @property (strong) NSScrollView *cardScroll;
@property (strong) NSArray<CTRow *> *rows; @property (copy) NSString *query; @property (strong) CTCard *selected; @property (strong) CTCard *list_; /* current list, nil = All Contacts */ @property BOOL editing; @property (strong) NSButton *editButton;
@property (strong) NSMutableArray<NSTextField *> *editFields; @property (strong) NSTextView *noteView; @property (strong) NSSearchToolbarItem *searchItem; @property (strong) NSToolbarItem *editItem;
@end

@implementation CTController
- (instancetype)init { self = [super init]; _store = [CTStore new]; _query = @""; return self; }

/* which card is "My Card": kept next to the cards, so it survives a quit that does not flush preferences */
- (NSString *)myPath { return [self.store.path.stringByDeletingLastPathComponent stringByAppendingPathComponent: @"mycard.uid"]; }
- (NSString *)myUID { return [[NSString stringWithContentsOfFile: [self myPath] encoding: NSUTF8StringEncoding error: nil] stringByTrimmingCharactersInSet: NSCharacterSet.whitespaceAndNewlineCharacterSet]; }
- (void)setMyUID: (NSString *)u { [u writeToFile: [self myPath] atomically: YES encoding: NSUTF8StringEncoding error: nil]; }
- (void)ensureMyCard {
	if ([self.store cardWithUID: self.myUID] || self.store.cards.count) return; /* first run: a "My Card" from the account's full name */
	CTCard *c = [CTCard new]; NSString *fn = NSFullUserName(); NSArray *w = [fn componentsSeparatedByString: @" "]; c.first = w.firstObject ?: @""; c.last = w.count > 1 ? [[w subarrayWithRange: NSMakeRange(1, w.count - 1)] componentsJoinedByString: @" "] : @"";
	[self.store.cards addObject: c]; [self setMyUID: c.uid]; [self.store save];
}

- (void)applicationDidFinishLaunching: (NSNotification *)n {
	[self ensureMyCard]; [NSApp setMainMenu: [self buildMenu]];
	NSWindow *w = [[NSWindow alloc] initWithContentRect: NSMakeRect(144, 71, 931, 438) styleMask: NSWindowStyleMaskTitled | NSWindowStyleMaskClosable | NSWindowStyleMaskMiniaturizable | NSWindowStyleMaskResizable | NSWindowStyleMaskFullSizeContentView backing: NSBackingStoreBuffered defer: NO];
	w.minSize = NSMakeSize(620, 300); w.releasedWhenClosed = NO; w.title = @"Contacts"; w.titleVisibility = NSWindowTitleHidden; w.titlebarAppearsTransparent = YES; w.restorable = NO; [w setFrameAutosaveName: @"ABMainCleanWindowIdentifier"]; self.window = w;
	/* Lists sidebar (hidden at first, as the original) */
	NSVisualEffectView *side = [[NSVisualEffectView alloc] initWithFrame: NSMakeRect(0, 0, 180, 438)]; side.material = NSVisualEffectMaterialSidebar; side.blendingMode = NSVisualEffectBlendingModeBehindWindow; self.sidebar = side;
	NSScrollView *ss = [[NSScrollView alloc] initWithFrame: NSMakeRect(0, 0, 180, 386)]; ss.drawsBackground = NO; ss.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable; ss.hasVerticalScroller = YES;
	NSTableView *lt = [[NSTableView alloc] initWithFrame: ss.bounds]; lt.headerView = nil; lt.style = NSTableViewStyleSourceList; lt.backgroundColor = NSColor.clearColor; NSTableColumn *lc = [[NSTableColumn alloc] initWithIdentifier: @"l"]; lc.resizingMask = NSTableColumnAutoresizingMask; [lt addTableColumn: lc]; lt.dataSource = self; lt.delegate = self; ss.documentView = lt; self.lists = lt; [side addSubview: ss];
	/* list of cards */
	NSScrollView *ls = [[NSScrollView alloc] initWithFrame: NSMakeRect(0, 0, 460, 438)]; ls.hasVerticalScroller = YES; ls.drawsBackground = NO; ls.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable;
	NSTableView *tv = [[NSTableView alloc] initWithFrame: ls.bounds]; tv.headerView = nil; tv.style = NSTableViewStyleInset; tv.allowsEmptySelection = NO; tv.backgroundColor = NSColor.clearColor; tv.identifier = @"personList"; NSTableColumn *c = [[NSTableColumn alloc] initWithIdentifier: @"c"]; c.resizingMask = NSTableColumnAutoresizingMask; c.width = 440; tv.columnAutoresizingStyle = NSTableViewLastColumnOnlyAutoresizingStyle; [tv addTableColumn: c]; tv.dataSource = self; tv.delegate = self; ls.documentView = tv; self.list = tv;
	NSView *card = [[NSView alloc] initWithFrame: NSMakeRect(0, 0, 460, 438)]; self.cardHost = card;
	NSScrollView *cs = [[NSScrollView alloc] initWithFrame: card.bounds]; cs.hasVerticalScroller = YES; cs.drawsBackground = NO; cs.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable; self.cardScroll = cs; [card addSubview: cs];
	NSViewController *(^vcFor)(NSView *) = ^NSViewController *(NSView *v) { NSViewController *c = [NSViewController new]; c.view = v; return c; };
	NSSplitViewController *svc = [NSSplitViewController new]; NSSplitViewItem *si = [NSSplitViewItem sidebarWithViewController: vcFor(side)]; si.minimumThickness = 150; si.maximumThickness = 260; si.canCollapse = YES; si.collapsed = YES; self.sideItem = si; [svc addSplitViewItem: si];
	NSSplitViewItem *li = [NSSplitViewItem splitViewItemWithViewController: vcFor(ls)]; li.minimumThickness = 260; [svc addSplitViewItem: li]; NSSplitViewItem *ci = [NSSplitViewItem splitViewItemWithViewController: vcFor(card)]; ci.minimumThickness = 300; [svc addSplitViewItem: ci]; self.splitVC = svc; w.contentViewController = svc; [w setContentSize: NSMakeSize(931, 438)]; [w setFrameOrigin: NSMakePoint(144, 71)];
	NSToolbar *tb = [[NSToolbar alloc] initWithIdentifier: @"ABMainToolbar"]; tb.delegate = self; tb.displayMode = NSToolbarDisplayModeIconOnly; w.toolbar = tb; w.toolbarStyle = NSWindowToolbarStyleUnified;
	[self rebuildRows]; [self selectCard: [self.store cardWithUID: self.myUID] ?: self.store.cards.firstObject]; [w makeKeyAndOrderFront: nil];
	if (getenv("PEAR_DEBUG")) dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 3 * NSEC_PER_SEC), dispatch_get_main_queue(), ^{ NSLog(@"win visible=%d frame=%@ alpha=%f level=%ld occ=%lu key=%d screen=%@ appActive=%d hidden=%d", w.visible, NSStringFromRect(w.frame), w.alphaValue, (long)w.level, (unsigned long)w.occlusionState, w.keyWindow, w.screen, NSApp.active, NSApp.hidden); });
}
- (BOOL)applicationShouldTerminateAfterLastWindowClosed: (NSApplication *)a { return NO; }
- (BOOL)application: (NSApplication *)a openFile: (NSString *)f { [self importFile: f]; return YES; }

#pragma mark rows
- (void)rebuildRows {
	NSMutableArray<CTCard *> *cs = [NSMutableArray array];
	for (CTCard *c in self.store.cards) { if (self.list_ && ![self.list_.members containsObject: c.uid]) continue; if (self.query.length) { NSString *hay = [NSString stringWithFormat: @"%@ %@ %@ %@ %@", c.displayName, c.org, [[c.emails valueForKey: @"value"] componentsJoinedByString: @" "], [[c.phones valueForKey: @"value"] componentsJoinedByString: @" "], c.nick]; if ([hay rangeOfString: self.query options: NSCaseInsensitiveSearch | NSDiacriticInsensitiveSearch].location == NSNotFound) continue; } [cs addObject: c]; }
	[cs sortUsingComparator: ^NSComparisonResult(CTCard *a, CTCard *b) { return [a.sortKey localizedCaseInsensitiveCompare: b.sortKey]; }];
	NSMutableArray *r = [NSMutableArray array]; NSString *cur = nil;
	if (cs.count > 1) {
		for (CTCard *c in cs) { NSString *l = [[c.sortKey substringToIndex: MIN(1, c.sortKey.length)] uppercaseString]; if (![l rangeOfCharacterFromSet: NSCharacterSet.letterCharacterSet].length) l = @"#"; if (![l isEqual: cur]) { CTRow *h = [CTRow new]; h.kind = RowHeader; h.title = l; [r addObject: h]; cur = l; } CTRow *x = [CTRow new]; x.kind = RowCard; x.card = c; [r addObject: x]; }
	} else for (CTCard *c in cs) { CTRow *x = [CTRow new]; x.kind = RowCard; x.card = c; [r addObject: x]; }
	self.rows = r; [self.list reloadData]; [self.lists reloadData]; [self updateTitle];
}
- (void)updateTitle { NSUInteger n = 0; for (CTRow *r in self.rows) if (r.kind == RowCard) n++; self.window.title = @"Contacts"; if (@available(macOS 11.0, *)) self.window.subtitle = [NSString stringWithFormat: @"%@ – %lu %@", self.list_ ? self.list_.groupName : @"All Contacts", (unsigned long)n, n == 1 ? @"Card" : @"Cards"]; }
- (void)selectCard: (CTCard *)c {
	self.selected = c; NSUInteger i = 0; for (CTRow *r in self.rows) { if (r.kind == RowCard && r.card == c) { [self.list selectRowIndexes: [NSIndexSet indexSetWithIndex: i] byExtendingSelection: NO]; [self.list scrollRowToVisible: i]; break; } i++; }
	self.editing = NO; [self showCard];
}
- (NSInteger)numberOfRowsInTableView: (NSTableView *)t { return t == self.list ? (NSInteger)self.rows.count : (NSInteger)self.store.groups.count + 1; }
- (BOOL)tableView: (NSTableView *)t isGroupRow: (NSInteger)r { return t == self.list && self.rows[r].kind == RowHeader; }
- (BOOL)tableView: (NSTableView *)t shouldSelectRow: (NSInteger)r { return t != self.list || self.rows[r].kind == RowCard; }
- (CGFloat)tableView: (NSTableView *)t heightOfRow: (NSInteger)r { if (t != self.list) return 28; return self.rows[r].kind == RowHeader ? 24 : 52; }
- (NSView *)tableView: (NSTableView *)t viewForTableColumn: (NSTableColumn *)col row: (NSInteger)r {
	if (t == self.lists) { NSTableCellView *v = [[NSTableCellView alloc] initWithFrame: NSMakeRect(0, 0, 170, 28)]; NSTextField *tf = [NSTextField labelWithString: (r == 0 ? @"All Contacts" : self.store.groups[r - 1].groupName) ?: @"[nil list]"]; tf.frame = NSMakeRect(28, 4, 140, 18); [v addSubview: tf]; v.textField = tf; NSImageView *im = [NSImageView imageViewWithImage: [NSImage imageWithSystemSymbolName: r == 0 ? @"person.crop.circle" : @"person.2" accessibilityDescription: nil]]; im.frame = NSMakeRect(4, 4, 20, 20); [v addSubview: im]; return v; }
	CTRow *row = self.rows[r];
	if (row.kind == RowHeader) { NSTableCellView *v = [[NSTableCellView alloc] initWithFrame: NSMakeRect(0, 0, 440, 24)]; NSTextField *tf = [NSTextField labelWithString: row.title ?: @"[nil header]"]; tf.font = [NSFont systemFontOfSize: 13 weight: NSFontWeightSemibold]; tf.textColor = NSColor.secondaryLabelColor; tf.frame = NSMakeRect(6, 3, 200, 18); [v addSubview: tf]; return v; }
	NSTableCellView *v = [[NSTableCellView alloc] initWithFrame: NSMakeRect(0, 0, 440, 52)]; CTCard *c = row.card;
	NSImageView *im = [NSImageView imageViewWithImage: Avatar(c, 36)]; im.frame = NSMakeRect(6, 8, 36, 36); [v addSubview: im];
	BOOL mine = [c.uid isEqual: self.myUID]; NSTextField *nm = [NSTextField labelWithString: c.displayName ?: @"[nil name]"]; nm.font = [NSFont systemFontOfSize: 13 weight: NSFontWeightMedium]; nm.frame = NSMakeRect(49, mine ? 24 : 17, 380, 18); nm.lineBreakMode = NSLineBreakByTruncatingTail; [v addSubview: nm]; v.textField = nm;
	if (mine) { NSTextField *sub = [NSTextField labelWithString: @"My Card"]; sub.font = [NSFont systemFontOfSize: 11]; sub.textColor = NSColor.secondaryLabelColor; sub.frame = NSMakeRect(49, 8, 200, 15); [v addSubview: sub]; v.objectValue = nm; }
	return v;
}
- (void)tableViewSelectionDidChange: (NSNotification *)n {
	if (n.object == self.lists) { NSInteger r = self.lists.selectedRow; self.list_ = r <= 0 ? nil : self.store.groups[r - 1]; [self rebuildRows]; [self selectCard: ((CTRow *)[self.rows filteredArrayUsingPredicate: [NSPredicate predicateWithBlock: ^BOOL(CTRow *x, id b) { return x.kind == RowCard; }]].firstObject).card]; return; }
	NSInteger r = self.list.selectedRow; if (r < 0 || r >= (NSInteger)self.rows.count) return; if (self.editing) [self commitEdit]; self.selected = self.rows[r].card; self.editing = NO; [self showCard];
}

#pragma mark card view
static NSTextField *Lbl(NSString *s, NSFont *f, NSColor *c, NSRect r) { NSTextField *t = [NSTextField labelWithString: s]; t.font = f; t.textColor = c; t.frame = r; return t; }
- (void)showCard {
	[self commitEditFields]; CTCard *c = self.selected; CGFloat W = 460; NSView *v = [[NSView alloc] initWithFrame: NSMakeRect(0, 0, W, 800)]; v.wantsLayer = YES;
	if (!c) { NSTextField *t = Lbl(@"No Card Selected", [NSFont systemFontOfSize: 20 weight: NSFontWeightSemibold], NSColor.tertiaryLabelColor, NSMakeRect(0, 150, W, 26)); t.alignment = NSTextAlignmentCenter; [v addSubview: t]; v.frame = NSMakeRect(0, 0, W, 330); self.cardScroll.documentView = v; self.editButton.title = @"Edit"; return; }
	if (self.editing) { [self buildEditForm: v]; self.cardScroll.documentView = v; [v scrollPoint: NSMakePoint(0, v.frame.size.height)]; return; }
	__block CGFloat y = 12; /* top-down */ NSMutableArray<NSView *> *vs = [NSMutableArray array];
	NSImageView *im = [NSImageView imageViewWithImage: Avatar(c, 112)]; im.frame = NSMakeRect((W - 112) / 2, 0, 112, 112); [vs addObject: im]; y += 112;
	NSTextField *nm = Lbl(c.displayName, [NSFont systemFontOfSize: 24 weight: NSFontWeightBold], NSColor.labelColor, NSMakeRect(20, 0, W - 40, 30)); nm.alignment = NSTextAlignmentCenter; nm.lineBreakMode = NSLineBreakByTruncatingTail; [vs addObject: nm]; NSMutableArray<NSNumber *> *tops = [NSMutableArray arrayWithObject: @12]; [tops addObject: @(y + 8)]; y += 8 + 30;
	if (c.org.length && !c.company) { NSTextField *o = Lbl(c.org, [NSFont systemFontOfSize: 13], NSColor.labelColor, NSMakeRect(20, 0, W - 40, 18)); o.alignment = NSTextAlignmentCenter; [vs addObject: o]; [tops addObject: @(y + 2)]; y += 20; }
	y += 18;
	void (^row)(NSString *, NSString *, BOOL) = ^(NSString *label, NSString *value, BOOL link) {
		NSTextField *l = Lbl(label, [NSFont systemFontOfSize: 11], NSColor.secondaryLabelColor, NSMakeRect(60, 0, W - 120, 14)); NSTextField *vv = Lbl(value, [NSFont systemFontOfSize: 13], link ? NSColor.linkColor : NSColor.labelColor, NSMakeRect(60, 0, W - 120, 18)); vv.selectable = YES; vv.lineBreakMode = NSLineBreakByWordWrapping; vv.maximumNumberOfLines = 0; vv.preferredMaxLayoutWidth = W - 120;
		NSSize sz = [vv.cell cellSizeForBounds: NSMakeRect(0, 0, W - 120, 1000)]; vv.frame = NSMakeRect(60, 0, W - 120, MAX(18, sz.height)); [vs addObject: l]; [vs addObject: vv]; [tops addObject: @(y)]; [tops addObject: @(y + 14)]; y += 14 + vv.frame.size.height + 10; };
	/* tops[] for rows: label at y, value at y+14 */
	for (NSDictionary *p in c.phones) row(p[@"label"], p[@"value"], NO);
	for (NSDictionary *p in c.emails) row(p[@"label"], p[@"value"], YES);
	for (NSDictionary *p in c.urls) row(p[@"label"], p[@"value"], YES);
	for (NSDictionary *p in c.addrs) row(p[@"label"], Join(p, @[ @"street", @"city", @"state", @"zip", @"country" ]), NO);
	if (c.nick.length) row(@"nickname", c.nick, NO); if (c.bday.length) row(@"birthday", c.bday, NO);
	NSTextField *nl = Lbl(@"Notes", [NSFont systemFontOfSize: 11], NSColor.secondaryLabelColor, NSMakeRect(60, 0, 100, 14)); [vs addObject: nl]; [tops addObject: @(y)]; NSTextField *nv = Lbl(c.note.length ? c.note : @"", [NSFont systemFontOfSize: 13], NSColor.labelColor, NSMakeRect(60, 0, W - 120, 40)); nv.lineBreakMode = NSLineBreakByWordWrapping; nv.maximumNumberOfLines = 0; nv.selectable = YES; NSSize ns = [nv.cell cellSizeForBounds: NSMakeRect(0, 0, W - 120, 1000)]; nv.frame = NSMakeRect(60, 0, W - 120, MAX(40, ns.height)); [vs addObject: nv]; [tops addObject: @(y + 16)]; y += 16 + nv.frame.size.height + 16;
	NSButton *b1 = [NSButton buttonWithTitle: @"Share Contact" target: self action: @selector(exportCurrent:)]; b1.bordered = NO; b1.contentTintColor = NSColor.linkColor; b1.frame = NSMakeRect(60, 0, 200, 18); b1.alignment = NSTextAlignmentLeft; [vs addObject: b1]; [tops addObject: @(y)]; y += 26;
	NSButton *b2 = [NSButton buttonWithTitle: @"Delete Contact" target: self action: @selector(deleteCard:)]; b2.bordered = NO; b2.contentTintColor = NSColor.systemRedColor; b2.frame = NSMakeRect(60, 0, 200, 18); b2.alignment = NSTextAlignmentLeft; [vs addObject: b2]; [tops addObject: @(y)]; y += 34;
	CGFloat H = MAX(y, 330); v.frame = NSMakeRect(0, 0, W, H); for (NSUInteger i = 0; i < vs.count; i++) { NSView *s = vs[i]; NSRect f = s.frame; f.origin.y = H - tops[i].doubleValue - f.size.height; s.frame = f; [v addSubview: s]; }
	self.cardScroll.documentView = v; [v scrollPoint: NSMakePoint(0, H)];
}

#pragma mark edit form
- (void)toggleEdit: (id)s { if (!self.selected) return; if (self.editing) [self commitEdit]; else { self.editing = YES; [self showCard]; } [self updateEditTitle]; }
- (void)updateEditTitle { if (self.editItem) self.editItem.label = self.editing ? @"Done" : @"Edit"; if ([self.editItem.view isKindOfClass: NSButton.class]) ((NSButton *)self.editItem.view).title = self.editing ? @"Done" : @"Edit"; }
- (NSTextField *)field: (NSString *)v placeholder: (NSString *)p frame: (NSRect)f tag: (NSString *)tag { NSTextField *t = [NSTextField textFieldWithString: v ?: @""]; t.placeholderString = p; t.frame = f; t.identifier = tag; t.bezelStyle = NSTextFieldRoundedBezel; [self.editFields addObject: t]; return t; }
- (void)buildEditForm: (NSView *)v {
	CTCard *c = self.selected; CGFloat W = 460; self.editFields = [NSMutableArray array]; NSMutableArray *items = [NSMutableArray array]; /* @[ view, rowHeight ] built top down */ CGFloat y = 20;
	NSMutableArray<NSView *> *vs = [NSMutableArray array]; NSMutableArray<NSNumber *> *ys = [NSMutableArray array];
	void (^add)(NSView *, CGFloat) = ^(NSView *x, CGFloat top) { [vs addObject: x]; [ys addObject: @(top)]; };
	NSImageView *im = [NSImageView imageViewWithImage: Avatar(c, 80)]; im.frame = NSMakeRect((W - 80) / 2, 0, 80, 80); add(im, y); y += 92;
	add([self field: c.first placeholder: @"first" frame: NSMakeRect(60, 0, 160, 22) tag: @"first"], y); add([self field: c.last placeholder: @"last" frame: NSMakeRect(228, 0, 172, 22) tag: @"last"], y); y += 30;
	add([self field: c.org placeholder: @"company" frame: NSMakeRect(60, 0, 340, 22) tag: @"org"], y); y += 30;
	add([self field: c.nick placeholder: @"nickname" frame: NSMakeRect(60, 0, 340, 22) tag: @"nick"], y); y += 36;
	NSArray *secs = @[ @[ @"phones", @"phone", @"mobile" ], @[ @"emails", @"email", @"home" ], @[ @"urls", @"url", @"home" ] ];
	for (NSArray *s in secs) {
		NSArray *arr = [c valueForKey: s[0]]; NSUInteger i = 0;
		for (NSDictionary *p in arr) { add([self field: p[@"label"] placeholder: @"label" frame: NSMakeRect(60, 0, 80, 22) tag: [NSString stringWithFormat: @"%@.%lu.label", s[0], (unsigned long)i]], y); add([self field: p[@"value"] placeholder: s[1] frame: NSMakeRect(148, 0, 220, 22) tag: [NSString stringWithFormat: @"%@.%lu.value", s[0], (unsigned long)i]], y);
			NSButton *rm = [NSButton buttonWithTitle: @"−" target: self action: @selector(removeField:)]; rm.tag = i; rm.identifier = s[0]; rm.frame = NSMakeRect(374, 0, 26, 22); rm.bezelStyle = NSBezelStyleRounded; add(rm, y); y += 28; i++; }
		NSButton *ab = [NSButton buttonWithTitle: [@"＋ add " stringByAppendingString: s[1]] target: self action: @selector(addField:)]; ab.identifier = s[0]; ab.bordered = NO; ab.contentTintColor = NSColor.linkColor; ab.frame = NSMakeRect(60, 0, 200, 18); ab.alignment = NSTextAlignmentLeft; add(ab, y); y += 30;
	}
	{ NSUInteger i = 0; for (NSDictionary *p in c.addrs) { add([self field: p[@"label"] placeholder: @"label" frame: NSMakeRect(60, 0, 80, 22) tag: [NSString stringWithFormat: @"addrs.%lu.label", (unsigned long)i]], y);
			NSArray *ks = @[ @"street", @"city", @"state", @"zip", @"country" ]; for (NSString *k in ks) { add([self field: p[k] placeholder: k frame: NSMakeRect(148, 0, 220, 22) tag: [NSString stringWithFormat: @"addrs.%lu.%@", (unsigned long)i, k]], y); y += 26; }
			NSButton *rm = [NSButton buttonWithTitle: @"−" target: self action: @selector(removeField:)]; rm.tag = i; rm.identifier = @"addrs"; rm.frame = NSMakeRect(374, 0, 26, 22); add(rm, y - 130); y += 6; i++; }
		NSButton *ab = [NSButton buttonWithTitle: @"＋ add address" target: self action: @selector(addField:)]; ab.identifier = @"addrs"; ab.bordered = NO; ab.contentTintColor = NSColor.linkColor; ab.frame = NSMakeRect(60, 0, 200, 18); ab.alignment = NSTextAlignmentLeft; add(ab, y); y += 30; }
	add([self field: c.bday placeholder: @"birthday (YYYY-MM-DD)" frame: NSMakeRect(60, 0, 340, 22) tag: @"bday"], y); y += 34;
	NSScrollView *ns = [[NSScrollView alloc] initWithFrame: NSMakeRect(60, 0, 340, 80)]; ns.hasVerticalScroller = YES; ns.borderType = NSBezelBorder; NSTextView *tv = [[NSTextView alloc] initWithFrame: NSMakeRect(0, 0, 330, 80)]; tv.string = c.note ?: @""; tv.font = [NSFont systemFontOfSize: 13]; tv.autoresizingMask = NSViewWidthSizable; ns.documentView = tv; self.noteView = tv; add(ns, y); y += 100;
	CGFloat H = MAX(y, 330); v.frame = NSMakeRect(0, 0, W, H);
	for (NSUInteger i = 0; i < vs.count; i++) { NSView *s = vs[i]; NSRect f = s.frame; f.origin.y = H - ys[i].doubleValue - f.size.height; s.frame = f; [v addSubview: s]; }
	(void)items;
}
- (void)commitEditFields {
	if (!self.editFields.count || !self.selected) return; CTCard *c = self.selected;
	for (NSTextField *t in self.editFields) { NSArray *p = [t.identifier componentsSeparatedByString: @"."]; NSString *v = t.stringValue;
		if (p.count == 1) { if ([p[0] isEqual: @"first"]) c.first = v; else if ([p[0] isEqual: @"last"]) c.last = v; else if ([p[0] isEqual: @"org"]) c.org = v; else if ([p[0] isEqual: @"nick"]) c.nick = v; else if ([p[0] isEqual: @"bday"]) c.bday = v; }
		else { NSMutableArray *a = [c valueForKey: p[0]]; NSUInteger i = [p[1] integerValue]; if (i < a.count) a[i][p[2]] = v; } }
	if (self.noteView) c.note = self.noteView.string;
	for (NSString *k in @[ @"phones", @"emails", @"urls", @"addrs" ]) { NSMutableArray *a = [c valueForKey: k]; for (NSInteger i = (NSInteger)a.count - 1; i >= 0; i--) { NSDictionary *d = a[i]; BOOL empty = [k isEqual: @"addrs"] ? !Join(d, @[ @"street", @"city", @"state", @"zip", @"country" ]).length : ![d[@"value"] length]; if (empty) [a removeObjectAtIndex: i]; else if (![d[@"label"] length]) a[i][@"label"] = @"other"; } }
	self.editFields = nil; self.noteView = nil;
}
- (void)commitEdit { [self commitEditFields]; self.editing = NO; [self.store save]; [self rebuildRows]; [self selectCard: self.selected]; [self updateEditTitle]; }
- (void)addField: (NSButton *)b { [self commitEditFields]; self.editFields = nil; NSMutableArray *a = [self.selected valueForKey: b.identifier]; BOOL ad = [b.identifier isEqual: @"addrs"]; [a addObject: [(ad ? @{ @"label": @"home", @"street": @"", @"city": @"", @"state": @"", @"zip": @"", @"country": @"" } : @{ @"label": @"home", @"value": @"" }) mutableCopy]]; [self showCard]; }
- (void)removeField: (NSButton *)b { [self commitEditFields]; NSMutableArray *a = [self.selected valueForKey: b.identifier]; if ((NSUInteger)b.tag < a.count) [a removeObjectAtIndex: b.tag]; [self showCard]; }
- (void)addFieldMenu: (id)s { if (!self.selected) return; if (!self.editing) { self.editing = YES; [self showCard]; [self updateEditTitle]; } NSMutableArray *a = self.selected.phones; [self commitEditFields]; [a addObject: [@{ @"label": @"mobile", @"value": @"" } mutableCopy]]; [self showCard]; }

#pragma mark actions
- (void)newCard: (id)s { CTCard *c = [CTCard new]; [self.store.cards addObject: c]; if (self.list_) [self.list_.members addObject: c.uid]; self.query = @""; self.searchItem.searchField.stringValue = @""; [self rebuildRows]; [self selectCard: c]; self.editing = YES; [self showCard]; [self updateEditTitle]; }
- (void)newList: (id)s {
	NSAlert *a = [NSAlert new]; a.messageText = @"New List"; a.informativeText = @"Name for the new list."; [a addButtonWithTitle: @"OK"]; [a addButtonWithTitle: @"Cancel"]; NSTextField *t = [[NSTextField alloc] initWithFrame: NSMakeRect(0, 0, 240, 24)]; t.stringValue = @"untitled list"; a.accessoryView = t; if ([a runModal] != NSAlertFirstButtonReturn) return;
	CTCard *g = [CTCard new]; g.isGroup = YES; g.groupName = t.stringValue; [self.store.groups addObject: g]; [self.store save]; [self rebuildRows]; [self showSidebar: YES];
}
- (void)newListFromSelection: (id)s { if (!self.selected) return; [self newList: nil]; CTCard *g = self.store.groups.lastObject; if (g) { [g.members addObject: self.selected.uid]; [self.store save]; } }
- (void)deleteCard: (id)s { CTCard *c = self.selected; if (!c) return; NSAlert *a = [NSAlert new]; a.messageText = [NSString stringWithFormat: @"Do you want to delete the card for “%@”?", c.displayName]; [a addButtonWithTitle: @"Delete"]; [a addButtonWithTitle: @"Cancel"]; if ([a runModal] != NSAlertFirstButtonReturn) return;
	[self.store.cards removeObject: c]; for (CTCard *g in self.store.groups) [g.members removeObject: c.uid]; [self.store save]; self.editing = NO; [self rebuildRows]; CTRow *f = [self.rows filteredArrayUsingPredicate: [NSPredicate predicateWithBlock: ^BOOL(CTRow *x, id b) { return x.kind == RowCard; }]].firstObject; [self selectCard: f.card]; }
- (void)removeFromList: (id)s { if (self.list_ && self.selected) { [self.list_.members removeObject: self.selected.uid]; [self.store save]; [self rebuildRows]; [self selectCard: nil]; } }
- (void)makeMyCard: (id)s { if (self.selected) { [self setMyUID: self.selected.uid]; [self rebuildRows]; } }
- (void)goToMyCard: (id)s { CTCard *c = [self.store cardWithUID: self.myUID]; if (c) [self selectCard: c]; }
- (void)nextCard: (id)s { [self moveSel: 1]; } - (void)prevCard: (id)s { [self moveSel: -1]; }
- (void)moveSel: (NSInteger)d { NSInteger r = self.list.selectedRow + d; while (r >= 0 && r < (NSInteger)self.rows.count && self.rows[r].kind != RowCard) r += d; if (r >= 0 && r < (NSInteger)self.rows.count) [self.list selectRowIndexes: [NSIndexSet indexSetWithIndex: r] byExtendingSelection: NO]; }
- (void)importFile: (NSString *)f { NSString *t = [NSString stringWithContentsOfFile: f encoding: NSUTF8StringEncoding error: nil]; if (!t) return; NSArray *n = ParseVCards(t); for (CTCard *c in n) { if (c.isGroup) [self.store.groups addObject: c]; else { CTCard *o = [self.store cardWithUID: c.uid]; if (o) [self.store.cards removeObject: o]; [self.store.cards addObject: c]; } } [self.store save]; [self rebuildRows]; }
- (void)importCards: (id)s { NSOpenPanel *p = [NSOpenPanel openPanel]; p.allowedFileTypes = @[ @"vcf", @"vcard" ]; if ([p runModal] == NSModalResponseOK) [self importFile: p.URL.path]; }
- (void)exportAll: (id)s { NSSavePanel *p = [NSSavePanel savePanel]; p.nameFieldStringValue = @"Contacts.vcf"; if ([p runModal] != NSModalResponseOK) return; NSMutableString *r = [NSMutableString string]; for (CTCard *c in self.store.cards) [r appendString: VCardFor(c)]; [r writeToURL: p.URL atomically: YES encoding: NSUTF8StringEncoding error: nil]; }
- (void)exportCurrent: (id)s { if (!self.selected) return; NSSavePanel *p = [NSSavePanel savePanel]; p.nameFieldStringValue = [self.selected.displayName stringByAppendingString: @".vcf"]; if ([p runModal] == NSModalResponseOK) [VCardFor(self.selected) writeToURL: p.URL atomically: YES encoding: NSUTF8StringEncoding error: nil]; }
- (void)focusSearch: (id)s { [self.window makeFirstResponder: self.searchItem.searchField]; }
- (void)controlTextDidChange: (NSNotification *)n { if (n.object == self.searchItem.searchField) { self.query = self.searchItem.searchField.stringValue; [self rebuildRows]; } }
- (void)searchChanged: (NSSearchField *)f { self.query = f.stringValue; [self rebuildRows]; }
- (void)showSidebar: (BOOL)show { self.sideItem.animator.collapsed = !show; }
- (void)toggleSidebar: (id)s { [self showSidebar: self.sideItem.collapsed]; }
- (void)addMenuAction: (NSMenuItem *)m { if (m.tag == 0) [self newCard: nil]; else [self newList: nil]; }
- (BOOL)validateMenuItem: (NSMenuItem *)m {
	SEL a = m.action; if (a == @selector(deleteCard:) || a == @selector(makeMyCard:) || a == @selector(exportCurrent:) || a == @selector(newListFromSelection:)) return self.selected != nil; if (a == @selector(removeFromList:)) return self.list_ != nil && self.selected;
	if (a == @selector(toggleSidebar:)) { m.title = self.sideItem.collapsed ? @"Show Lists" : @"Hide Lists"; } return YES;
}

#pragma mark toolbar
- (NSArray<NSToolbarItemIdentifier> *)toolbarDefaultItemIdentifiers: (NSToolbar *)t { return @[ @"sidebar", NSToolbarFlexibleSpaceItemIdentifier, @"edit", @"add", NSToolbarSpaceItemIdentifier, @"search" ]; }
- (NSArray<NSToolbarItemIdentifier> *)toolbarAllowedItemIdentifiers: (NSToolbar *)t { return [self toolbarDefaultItemIdentifiers: t]; }
- (NSToolbarItem *)toolbar: (NSToolbar *)t itemForItemIdentifier: (NSString *)i willBeInsertedIntoToolbar: (BOOL)f {
	if ([i isEqual: @"search"]) { NSSearchToolbarItem *s = [[NSSearchToolbarItem alloc] initWithItemIdentifier: i]; s.searchField.placeholderString = @"Search"; s.searchField.delegate = self; s.searchField.identifier = @"ABBookSearchField"; self.searchItem = s; s.label = @"Search"; return s; }
	NSToolbarItem *it = [[NSToolbarItem alloc] initWithItemIdentifier: i]; it.bordered = YES;
	if ([i isEqual: @"sidebar"]) { it.image = [NSImage imageWithSystemSymbolName: @"sidebar.left" accessibilityDescription: @"Sidebar"]; it.label = @"Sidebar"; it.target = self; it.action = @selector(toggleSidebar:); }
	else if ([i isEqual: @"edit"]) { it.label = @"Edit"; it.title = @"Edit"; it.target = self; it.action = @selector(toggleEdit:); self.editItem = it; }
	else if ([i isEqual: @"add"]) { NSMenuToolbarItem *m = [[NSMenuToolbarItem alloc] initWithItemIdentifier: i]; m.image = [NSImage imageWithSystemSymbolName: @"plus" accessibilityDescription: @"add"]; m.label = @"add"; NSMenu *menu = [NSMenu new]; NSMenuItem *a = [menu addItemWithTitle: @"New Card" action: @selector(addMenuAction:) keyEquivalent: @""]; a.target = self; a.tag = 0; NSMenuItem *b = [menu addItemWithTitle: @"New List" action: @selector(addMenuAction:) keyEquivalent: @""]; b.target = self; b.tag = 1; m.menu = menu; m.showsIndicator = NO; return m; }
	return it;
}

#pragma mark menu
- (NSMenu *)buildMenu {
	NSMenu *bar = [NSMenu new]; NSMenuItem *mi; NSMenu *m; NSString *nm = @"Contacts";
	NSMenu *(^top)(NSString *) = ^NSMenu *(NSString *t) { NSMenuItem *i = [bar addItemWithTitle: t action: nil keyEquivalent: @""]; NSMenu *s = [[NSMenu alloc] initWithTitle: t]; i.submenu = s; return s; };
	NSMenuItem *(^it)(NSMenu *, NSString *, SEL, NSString *, id) = ^NSMenuItem *(NSMenu *mm, NSString *t, SEL a, NSString *k, id target) { NSMenuItem *i = [mm addItemWithTitle: t action: a keyEquivalent: k]; if (target) i.target = target; return i; };
	m = top(nm); it(m, @"About Contacts", @selector(orderFrontStandardAboutPanel:), @"", NSApp); [m addItem: NSMenuItem.separatorItem]; mi = it(m, @"Settings…", nil, @",", nil); it(m, @"Accounts...", nil, @"", nil); [m addItem: NSMenuItem.separatorItem];
	NSMenu *svc = [NSMenu new]; mi = [m addItemWithTitle: @"Services" action: nil keyEquivalent: @""]; mi.submenu = svc; NSApp.servicesMenu = svc; [m addItem: NSMenuItem.separatorItem];
	it(m, @"Hide Contacts", @selector(hide:), @"h", NSApp); mi = it(m, @"Hide Others", @selector(hideOtherApplications:), @"h", NSApp); mi.keyEquivalentModifierMask = NSEventModifierFlagCommand | NSEventModifierFlagOption; it(m, @"Show All", @selector(unhideAllApplications:), @"", NSApp); [m addItem: NSMenuItem.separatorItem]; it(m, @"Quit Contacts", @selector(terminate:), @"q", NSApp);
	m = top(@"File"); it(m, @"New Card", @selector(newCard:), @"n", self); mi = it(m, @"New List", @selector(newList:), @"N", self); it(m, @"New List From Selection", @selector(newListFromSelection:), @"", self); it(m, @"New Smart List…", nil, @"", nil); it(m, @"New Smart List from Current Search", nil, @"", nil); [m addItem: NSMenuItem.separatorItem];
	it(m, @"Close", @selector(performClose:), @"w", nil); mi = it(m, @"Close All", @selector(closeAll:), @"w", nil); mi.keyEquivalentModifierMask = NSEventModifierFlagCommand | NSEventModifierFlagOption; it(m, @"Save", nil, @"s", nil); [m addItem: NSMenuItem.separatorItem];
	it(m, @"Import…", @selector(importCards:), @"o", self); it(m, @"Export as PDF…", nil, @"", nil); it(m, @"Export vCard…", @selector(exportAll:), @"", self); [m addItem: NSMenuItem.separatorItem]; it(m, @"Print…", @selector(print:), @"p", nil);
	m = top(@"Edit"); it(m, @"Undo", @selector(undo:), @"z", nil); it(m, @"Redo", @selector(redo:), @"Z", nil); [m addItem: NSMenuItem.separatorItem]; it(m, @"Cut", @selector(cut:), @"x", nil); it(m, @"Copy", @selector(copy:), @"c", nil); it(m, @"Paste", @selector(paste:), @"v", nil);
	mi = it(m, @"Delete Card", @selector(deleteCard:), @"\b", self); mi.keyEquivalentModifierMask = NSEventModifierFlagCommand; it(m, @"Remove From List", @selector(removeFromList:), @"", self); it(m, @"Select All", @selector(selectAll:), @"a", nil); [m addItem: NSMenuItem.separatorItem];
	mi = it(m, @"Find", @selector(focusSearch:), @"f", self); [m addItem: NSMenuItem.separatorItem]; it(m, @"Edit Card", @selector(toggleEdit:), @"l", self); [m addItem: NSMenuItem.separatorItem]; it(m, @"Start Dictation…", @selector(startDictation:), @"", nil); it(m, @"Emoji & Symbols", @selector(orderFrontCharacterPalette:), @"", nil);
	m = top(@"View"); it(m, @"Show Lists", @selector(toggleSidebar:), @"1", self).keyEquivalentModifierMask = NSEventModifierFlagCommand | NSEventModifierFlagControl; it(m, @"Show Last Import", nil, @"", nil); [m addItem: NSMenuItem.separatorItem]; mi = it(m, @"Enter Full Screen", @selector(toggleFullScreen:), @"f", nil); mi.keyEquivalentModifierMask = NSEventModifierFlagCommand | NSEventModifierFlagControl;
	m = top(@"Card"); it(m, @"Go to Next Card", @selector(nextCard:), @"]", self); it(m, @"Go to Previous Card", @selector(prevCard:), @"[", self); [m addItem: NSMenuItem.separatorItem]; it(m, @"Merge Selected Cards", nil, @"", nil); it(m, @"Look for Duplicates…", nil, @"", nil); [m addItem: NSMenuItem.separatorItem]; it(m, @"Add Field", @selector(addFieldMenu:), @"", self); [m addItem: NSMenuItem.separatorItem];
	it(m, @"Mark as a Company", nil, @"", nil); it(m, @"Show Last Name Before First", nil, @"", nil); [m addItem: NSMenuItem.separatorItem]; it(m, @"Make This My Card", @selector(makeMyCard:), @"", self); it(m, @"Go to My Card", @selector(goToMyCard:), @"", self); it(m, @"Share My Card", nil, @"", nil); [m addItem: NSMenuItem.separatorItem]; it(m, @"Clear Custom Image", nil, @"", nil); it(m, @"Choose Custom Image…", nil, @"", nil);
	m = top(@"Window"); NSApp.windowsMenu = m; it(m, @"Minimize", @selector(performMiniaturize:), @"m", nil); it(m, @"Zoom", @selector(performZoom:), @"", nil); [m addItem: NSMenuItem.separatorItem]; it(m, @"Bring All to Front", @selector(arrangeInFront:), @"", NSApp);
	m = top(@"Help"); NSApp.helpMenu = m; it(m, @"Contacts Help", @selector(showHelp:), @"?", NSApp);
	return bar;
}
@end

int main(int argc, char **argv) { @autoreleasepool { NSApplication *app = NSApplication.sharedApplication; app.activationPolicy = NSApplicationActivationPolicyRegular; CTController *c = [CTController new]; app.delegate = c; [app run]; } return 0; }
