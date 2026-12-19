/* Mail (com.apple.mail) as a program on the Mac's AppKit: viewer window (mailbox sidebar, message list, message pane),
 * compose window, Apple's menus.  Messages are RFC 5322 / MIME stored as .emlx files (byte count line, message, flags
 * plist) in ~/Library/Mail/V10/pearOS-Local/<Mailbox>.mbox/Messages, the layout Apple's Mail uses.  No account, no IMAP / SMTP
 * (no mail-account daemons here): messages arrive by Import Mailboxes (mbox), Open Message (.eml / .emlx) or by copying
 * .emlx files in; Send cannot deliver and offers to save a draft.  Written for pearOS (docs/development/apps/mail.md). */
#import <Cocoa/Cocoa.h>
#import "../../common/SafeSymbol.h"

#pragma mark MIME

static NSString *L1(NSData *d) { return [[NSString alloc] initWithData: d encoding: NSISOLatin1StringEncoding] ?: @""; }
static NSData *D1(NSString *s) { return [s dataUsingEncoding: NSISOLatin1StringEncoding allowLossyConversion: YES]; }
static NSString *Charset(NSData *d, NSString *cs) {
	NSStringEncoding e = NSUTF8StringEncoding; if (cs.length) { CFStringEncoding ce = CFStringConvertIANACharSetNameToEncoding((__bridge CFStringRef)cs); if (ce != kCFStringEncodingInvalidId) e = CFStringConvertEncodingToNSStringEncoding(ce); }
	return [[NSString alloc] initWithData: d encoding: e] ?: [[NSString alloc] initWithData: d encoding: NSISOLatin1StringEncoding] ?: @"";
}
static NSData *QPDecode(NSString *s, BOOL header) {
	NSMutableData *o = [NSMutableData data]; const char *p = s.UTF8String; if (!p) p = ""; size_t n = strlen(p);
	for (size_t i = 0; i < n; i++) { unsigned char c = p[i]; if (header && c == '_') { c = ' '; [o appendBytes: &c length: 1]; } else if (c == '=' && i + 1 < n && (p[i + 1] == '\n' || p[i + 1] == '\r')) { i++; if (p[i] == '\r' && i + 1 < n && p[i + 1] == '\n') i++; } else if (c == '=' && i + 2 < n && isxdigit(p[i + 1]) && isxdigit(p[i + 2])) { char h[3] = { p[i + 1], p[i + 2], 0 }; unsigned char v = (unsigned char)strtol(h, NULL, 16); [o appendBytes: &v length: 1]; i += 2; } else [o appendBytes: &c length: 1]; }
	return o;
}
/* RFC 2047 encoded words */
static NSString *DecodeWords(NSString *s) {
	if (![s containsString: @"=?"]) return s; NSMutableString *r = [NSMutableString string]; NSScanner *sc = [NSScanner scannerWithString: s]; sc.charactersToBeSkipped = nil; BOOL lastEnc = NO;
	while (!sc.atEnd) {
		NSString *pre = nil; [sc scanUpToString: @"=?" intoString: &pre];
		if (sc.atEnd) { if (pre) [r appendString: pre]; break; }
		NSUInteger save = sc.scanLocation; [sc scanString: @"=?" intoString: nil]; NSString *cs = nil, *enc = nil, *txt = nil;
		BOOL ok = [sc scanUpToString: @"?" intoString: &cs] && [sc scanString: @"?" intoString: nil] && [sc scanUpToString: @"?" intoString: &enc] && [sc scanString: @"?" intoString: nil] && [sc scanUpToString: @"?=" intoString: &txt] && [sc scanString: @"?=" intoString: nil];
		if (!ok) { if (pre) [r appendString: pre]; sc.scanLocation = save + 2; [r appendString: @"=?"]; lastEnc = NO; continue; }
		if (pre && !(lastEnc && [[pre stringByTrimmingCharactersInSet: NSCharacterSet.whitespaceAndNewlineCharacterSet] length] == 0)) [r appendString: pre];
		NSData *d = [enc.uppercaseString isEqual: @"B"] ? [[NSData alloc] initWithBase64EncodedString: txt options: NSDataBase64DecodingIgnoreUnknownCharacters] : QPDecode(txt, YES);
		[r appendString: Charset(d ?: NSData.data, [cs componentsSeparatedByString: @"*"][0])]; lastEnc = YES;
	}
	return r;
}
static NSString *HTMLText(NSString *h) {
	NSMutableString *s = [h mutableCopy]; for (NSString *p in @[ @"<style[^>]*>.*?</style>", @"<script[^>]*>.*?</script>", @"<head[^>]*>.*?</head>" ]) [s replaceOccurrencesOfString: p withString: @"" options: NSRegularExpressionSearch | NSCaseInsensitiveSearch range: NSMakeRange(0, s.length)];
	[s replaceOccurrencesOfString: @"<(br|/p|/div|/tr|/h[1-6]|/li)[^>]*>" withString: @"\n" options: NSRegularExpressionSearch | NSCaseInsensitiveSearch range: NSMakeRange(0, s.length)];
	[s replaceOccurrencesOfString: @"<[^>]*>" withString: @"" options: NSRegularExpressionSearch range: NSMakeRange(0, s.length)];
	for (NSArray *e in @[ @[ @"&nbsp;", @" " ], @[ @"&amp;", @"&" ], @[ @"&lt;", @"<" ], @[ @"&gt;", @">" ], @[ @"&quot;", @"\"" ], @[ @"&#39;", @"'" ] ]) [s replaceOccurrencesOfString: e[0] withString: e[1] options: 0 range: NSMakeRange(0, s.length)];
	return [s stringByTrimmingCharactersInSet: NSCharacterSet.whitespaceAndNewlineCharacterSet];
}
/* headers: lower-case name -> decoded value; returns offset of the body in s */
static NSUInteger SplitHeaders(NSString *s, NSMutableDictionary *h, NSMutableArray *order) {
	NSUInteger pos = 0, n = s.length; __block NSString *curName = nil; __block NSMutableString *cur = nil;
	void (^flush)(void) = ^{ if (curName) { NSString *v = [cur stringByTrimmingCharactersInSet: NSCharacterSet.whitespaceCharacterSet]; if (!h[curName]) h[curName] = v; [order addObject: @[ curName, v ]]; } curName = nil; };
	while (pos < n) {
		NSRange nl = [s rangeOfCharacterFromSet: NSCharacterSet.newlineCharacterSet options: 0 range: NSMakeRange(pos, n - pos)]; NSUInteger end = nl.location == NSNotFound ? n : nl.location; NSString *line = [s substringWithRange: NSMakeRange(pos, end - pos)];
		NSUInteger next = end; if (nl.location != NSNotFound) { next = end + 1; if ([s characterAtIndex: end] == '\r' && next < n && [s characterAtIndex: next] == '\n') next++; }
		pos = next; if (line.length == 0) { flush(); return pos; }
		unichar c0 = [line characterAtIndex: 0]; if ((c0 == ' ' || c0 == '\t') && curName) { [cur appendFormat: @" %@", [line stringByTrimmingCharactersInSet: NSCharacterSet.whitespaceCharacterSet]]; continue; }
		flush(); NSRange col = [line rangeOfString: @":"]; if (col.location == NSNotFound) continue; curName = [[line substringToIndex: col.location] lowercaseString]; cur = [[line substringFromIndex: col.location + 1] mutableCopy];
	}
	flush(); return n;
}
static NSString *Param(NSString *hv, NSString *name) {
	NSRegularExpression *re = [NSRegularExpression regularExpressionWithPattern: [NSString stringWithFormat: @"(?:^|;)\\s*%@\\s*=\\s*(?:\"([^\"]*)\"|([^;\\s]*))", name] options: NSRegularExpressionCaseInsensitive error: nil]; NSTextCheckingResult *m = [re firstMatchInString: hv options: 0 range: NSMakeRange(0, hv.length)]; if (!m) return nil;
	NSRange r = [m rangeAtIndex: 1].location != NSNotFound ? [m rangeAtIndex: 1] : [m rangeAtIndex: 2]; return [hv substringWithRange: r];
}
static void Entity(NSString *s, NSMutableString *plain, NSMutableString *html, NSMutableArray *atts) {
	NSMutableDictionary *h = [NSMutableDictionary dictionary]; NSUInteger off = SplitHeaders(s, h, [NSMutableArray array]); NSString *body = [s substringFromIndex: MIN(off, s.length)];
	NSString *ct = h[@"content-type"] ?: @"text/plain; charset=us-ascii"; NSString *type = [[[ct componentsSeparatedByString: @";"][0] stringByTrimmingCharactersInSet: NSCharacterSet.whitespaceCharacterSet] lowercaseString]; NSString *cte = [h[@"content-transfer-encoding"] lowercaseString] ?: @"7bit"; cte = [cte stringByTrimmingCharactersInSet: NSCharacterSet.whitespaceCharacterSet];
	if ([type hasPrefix: @"multipart/"]) {
		NSString *b = Param(ct, @"boundary"); if (!b) return; NSString *delim = [@"--" stringByAppendingString: b]; NSArray *parts = [body componentsSeparatedByString: delim];
		for (NSUInteger i = 1; i < parts.count; i++) { NSString *p = parts[i]; if ([p hasPrefix: @"--"]) break; if ([p hasPrefix: @"\r\n"]) p = [p substringFromIndex: 2]; else if ([p hasPrefix: @"\n"]) p = [p substringFromIndex: 1]; Entity(p, plain, html, atts); }
		return;
	}
	NSString *disp = h[@"content-disposition"] ?: @""; NSString *fn = Param(disp, @"filename") ?: Param(ct, @"name");
	if (fn || ![type hasPrefix: @"text/"] || [disp.lowercaseString hasPrefix: @"attachment"]) { if (fn) [atts addObject: DecodeWords(fn)]; else if (![type hasPrefix: @"text/"]) [atts addObject: type]; return; }
	NSData *raw = [cte isEqual: @"base64"] ? [[NSData alloc] initWithBase64EncodedString: body options: NSDataBase64DecodingIgnoreUnknownCharacters] : [cte isEqual: @"quoted-printable"] ? QPDecode(body, NO) : D1(body);
	NSString *t = Charset(raw ?: NSData.data, Param(ct, @"charset")); if ([type isEqual: @"text/html"]) { if (!html.length) [html appendString: t]; } else if (!plain.length) [plain appendString: t];
}
static NSDate *ParseDate(NSString *s) {
	static NSArray *fs; static NSDateFormatter *df; if (!df) { df = [NSDateFormatter new]; df.locale = [NSLocale localeWithLocaleIdentifier: @"en_US_POSIX"]; fs = @[ @"EEE, d MMM yyyy HH:mm:ss Z", @"d MMM yyyy HH:mm:ss Z", @"EEE, d MMM yyyy HH:mm Z", @"EEE, d MMM yyyy HH:mm:ss zzz", @"EEE MMM d HH:mm:ss yyyy" ]; }
	NSString *c = [[s componentsSeparatedByString: @" ("][0] stringByTrimmingCharactersInSet: NSCharacterSet.whitespaceCharacterSet]; for (NSString *f in fs) { df.dateFormat = f; NSDate *d = [df dateFromString: c]; if (d) return d; } return nil;
}
static NSString *DisplayName(NSString *addr) { /* "Name <a@b>" -> Name, "<a@b>" -> a@b */
	NSString *a = [addr stringByTrimmingCharactersInSet: NSCharacterSet.whitespaceCharacterSet]; NSRange lt = [a rangeOfString: @"<"]; if (lt.location != NSNotFound && lt.location > 0) { NSString *n = [[a substringToIndex: lt.location] stringByTrimmingCharactersInSet: [NSCharacterSet characterSetWithCharactersInString: @" \"'"]]; if (n.length) return n; }
	return [[a stringByTrimmingCharactersInSet: [NSCharacterSet characterSetWithCharactersInString: @"<>"]] copy];
}

#pragma mark Message and store

enum { FRead = 1, FDeleted = 2, FAnswered = 4, FFlagged = 16, FDraft = 64, FForwarded = 256 };
@interface MLMsg : NSObject
@property (copy) NSString *path, *from, *to, *cc, *subject, *messageID, *plain, *preview; @property (strong) NSDate *date; @property (strong) NSMutableArray *atts; @property long long flags; @property (copy) NSString *raw; @property (copy) NSString *box;
@end
@implementation MLMsg
- (BOOL)unread { return !(self.flags & FRead); }
@end

static MLMsg *MsgFromRaw(NSString *raw, long long flags) {
	MLMsg *m = [MLMsg new]; NSMutableDictionary *h = [NSMutableDictionary dictionary]; SplitHeaders(raw, h, [NSMutableArray array]); m.raw = raw; m.flags = flags;
	m.from = DecodeWords(h[@"from"] ?: @""); m.to = DecodeWords(h[@"to"] ?: @""); m.cc = DecodeWords(h[@"cc"] ?: @""); m.subject = DecodeWords(h[@"subject"] ?: @"(no subject)"); m.messageID = h[@"message-id"]; m.date = ParseDate(h[@"date"] ?: @"") ?: [NSDate dateWithTimeIntervalSince1970: 0];
	NSMutableString *pl = [NSMutableString string], *ht = [NSMutableString string]; m.atts = [NSMutableArray array]; Entity(raw, pl, ht, m.atts); NSString *t = pl.length ? pl : (ht.length ? HTMLText(ht) : @""); m.plain = t;
	NSString *flat = [[t stringByReplacingOccurrencesOfString: @"\r" withString: @""] stringByReplacingOccurrencesOfString: @"\n" withString: @" "]; flat = [flat stringByReplacingOccurrencesOfString: @"\\s+" withString: @" " options: NSRegularExpressionSearch range: NSMakeRange(0, flat.length)]; m.preview = flat.length > 200 ? [flat substringToIndex: 200] : flat; return m;
}
static MLMsg *MsgFromEMLX(NSString *path) {
	NSData *d = [NSData dataWithContentsOfFile: path]; if (!d.length) return nil; const char *b = d.bytes; NSUInteger i = 0; while (i < d.length && b[i] != '\n') i++; if (i >= d.length) return nil;
	NSUInteger len = (NSUInteger)atol([[NSString alloc] initWithBytes: b length: i encoding: NSASCIIStringEncoding].UTF8String); NSUInteger st = i + 1; if (len == 0 || st + len > d.length) { len = d.length - st; }
	NSString *raw = L1([d subdataWithRange: NSMakeRange(st, len)]); long long fl = 0; if (st + len < d.length) { NSData *pd = [d subdataWithRange: NSMakeRange(st + len, d.length - st - len)]; NSDictionary *pl = [NSPropertyListSerialization propertyListWithData: pd options: 0 format: NULL error: nil]; fl = [pl[@"flags"] longLongValue]; }
	MLMsg *m = MsgFromRaw(raw, fl); m.path = path; return m;
}
static BOOL WriteEMLX(NSString *raw, long long flags, NSString *path) {
	NSData *msg = D1(raw); NSMutableData *o = [NSMutableData data]; [o appendData: [[NSString stringWithFormat: @"%lu\n", (unsigned long)msg.length] dataUsingEncoding: NSASCIIStringEncoding]]; [o appendData: msg];
	[o appendData: [NSPropertyListSerialization dataWithPropertyList: @{ @"flags": @(flags) } format: NSPropertyListXMLFormat_v1_0 options: 0 error: nil]]; return [o writeToFile: path atomically: YES];
}

@interface MLStore : NSObject
@property (copy) NSString *root; @property (strong) NSArray<NSString *> *boxes;
- (NSString *)dirFor: (NSString *)box; - (NSArray<MLMsg *> *)messagesIn: (NSString *)box; - (NSString *)add: (NSString *)raw flags: (long long)f to: (NSString *)box;
- (void)move: (MLMsg *)m to: (NSString *)box; - (void)setFlags: (long long)f of: (MLMsg *)m; - (void)remove: (MLMsg *)m;
@end
@implementation MLStore
- (instancetype)init {
	self = [super init]; _root = getenv("MAIL_DIR") ? @(getenv("MAIL_DIR")) : [NSHomeDirectory() stringByAppendingPathComponent: @"Library/Mail/V10/pearOS-Local"]; _boxes = @[ @"Inbox", @"Drafts", @"Sent Messages", @"Junk", @"Deleted Messages", @"Archive" ];
	for (NSString *b in _boxes) [NSFileManager.defaultManager createDirectoryAtPath: [self dirFor: b] withIntermediateDirectories: YES attributes: nil error: nil]; return self;
}
- (NSString *)dirFor: (NSString *)box { return [[_root stringByAppendingPathComponent: [box stringByAppendingString: @".mbox"]] stringByAppendingPathComponent: @"Messages"]; }
- (NSArray<MLMsg *> *)messagesIn: (NSString *)box {
	NSMutableArray *r = [NSMutableArray array]; NSString *d = [self dirFor: box];
	for (NSString *f in [NSFileManager.defaultManager contentsOfDirectoryAtPath: d error: nil]) { if (![f hasSuffix: @".emlx"]) continue; MLMsg *m = MsgFromEMLX([d stringByAppendingPathComponent: f]); if (m) { m.box = box; [r addObject: m]; } }
	[r sortUsingComparator: ^NSComparisonResult(MLMsg *a, MLMsg *b) { return [b.date compare: a.date]; }]; return r;
}
- (NSString *)add: (NSString *)raw flags: (long long)f to: (NSString *)box {
	NSString *d = [self dirFor: box]; [NSFileManager.defaultManager createDirectoryAtPath: d withIntermediateDirectories: YES attributes: nil error: nil]; long n = 1; for (NSString *x in [NSFileManager.defaultManager contentsOfDirectoryAtPath: d error: nil]) n = MAX(n, atol(x.UTF8String) + 1);
	NSString *p = [d stringByAppendingPathComponent: [NSString stringWithFormat: @"%ld.emlx", n]]; WriteEMLX(raw, f, p); return p;
}
- (void)move: (MLMsg *)m to: (NSString *)box { [self add: m.raw flags: m.flags to: box]; [self remove: m]; }
- (void)setFlags: (long long)f of: (MLMsg *)m { m.flags = f; WriteEMLX(m.raw, f, m.path); }
- (void)remove: (MLMsg *)m { [NSFileManager.defaultManager removeItemAtPath: m.path error: nil]; }
@end

static NSString *FormatList(NSDate *d) {
	static NSDateFormatter *t, *dd; if (!t) { t = [NSDateFormatter new]; t.timeStyle = NSDateFormatterShortStyle; t.dateStyle = NSDateFormatterNoStyle; dd = [NSDateFormatter new]; dd.dateStyle = NSDateFormatterShortStyle; dd.timeStyle = NSDateFormatterNoStyle; }
	if ([NSCalendar.currentCalendar isDateInToday: d]) return [t stringFromDate: d]; if ([NSCalendar.currentCalendar isDateInYesterday: d]) return @"Yesterday"; return [dd stringFromDate: d];
}

#pragma mark Compose

@interface MLCompose : NSWindowController <NSWindowDelegate>
@property (strong) NSTextField *to, *cc, *subject, *from; @property (strong) NSTextView *body; @property (weak) id mailOwner; @property (copy) NSString *inReplyTo;
+ (MLCompose *)open: (id)owner to: (NSString *)to cc: (NSString *)cc subject: (NSString *)s body: (NSString *)b inReplyTo: (NSString *)irt;
@end
@interface MLController : NSObject <NSApplicationDelegate> @property (strong, nonatomic) MLStore *store; - (void)composeRetain: (MLCompose *)c; - (void)composeDone: (MLCompose *)c; - (void)reloadBoxes; @end

@implementation MLCompose
+ (MLCompose *)open: (MLController *)owner to: (NSString *)to cc: (NSString *)cc subject: (NSString *)s body: (NSString *)b inReplyTo: (NSString *)irt {
	NSWindow *w = [[NSWindow alloc] initWithContentRect: NSMakeRect(300, 120, 668, 566) styleMask: NSWindowStyleMaskTitled | NSWindowStyleMaskClosable | NSWindowStyleMaskMiniaturizable | NSWindowStyleMaskResizable backing: NSBackingStoreBuffered defer: NO]; w.releasedWhenClosed = NO; w.minSize = NSMakeSize(420, 300); w.title = s.length ? s : @"New Message";
	MLCompose *c = [[MLCompose alloc] initWithWindow: w]; c.mailOwner = owner; c.inReplyTo = irt; w.delegate = c; NSView *v = w.contentView; CGFloat W = 668; __block CGFloat y = 566;
	NSTextField *(^row)(NSString *, NSString *, BOOL) = ^NSTextField *(NSString *lab, NSString *val, BOOL editable) {
		y -= 30; NSTextField *l = [NSTextField labelWithString: [lab stringByAppendingString: @":"]]; l.alignment = NSTextAlignmentRight; l.textColor = NSColor.secondaryLabelColor; l.frame = NSMakeRect(8, y + 4, 62, 18); l.autoresizingMask = NSViewMinYMargin; [v addSubview: l];
		NSTextField *t = [NSTextField textFieldWithString: val ?: @""]; t.bordered = NO; t.drawsBackground = NO; t.focusRingType = NSFocusRingTypeNone; t.editable = editable; t.frame = NSMakeRect(76, y + 3, W - 90, 20); t.autoresizingMask = NSViewWidthSizable | NSViewMinYMargin; [v addSubview: t];
		NSBox *sep = [[NSBox alloc] initWithFrame: NSMakeRect(0, y, W, 1)]; sep.boxType = NSBoxSeparator; sep.autoresizingMask = NSViewWidthSizable | NSViewMinYMargin; [v addSubview: sep]; return t; };
	c.to = row(@"To", to, YES); c.cc = row(@"Cc", cc, YES); c.subject = row(@"Subject", s, YES); c.from = row(@"From", [NSString stringWithFormat: @"%@ <%@@%@>", NSFullUserName(), NSUserName(), NSProcessInfo.processInfo.hostName], NO); c.from.textColor = NSColor.secondaryLabelColor;
	NSScrollView *sv = [[NSScrollView alloc] initWithFrame: NSMakeRect(0, 0, W, y)]; sv.hasVerticalScroller = YES; sv.drawsBackground = NO; sv.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable; NSTextView *tv = [[NSTextView alloc] initWithFrame: NSMakeRect(0, 0, W, y)]; tv.autoresizingMask = NSViewWidthSizable; tv.font = [NSFont systemFontOfSize: 13]; tv.textContainerInset = NSMakeSize(10, 8); tv.string = b ?: @""; tv.allowsUndo = YES; tv.verticallyResizable = YES; tv.minSize = NSMakeSize(0, y); tv.maxSize = NSMakeSize(1e7, 1e7); tv.textContainer.widthTracksTextView = YES; sv.documentView = tv; c.body = tv; [v addSubview: sv];
	NSToolbar *tb = [[NSToolbar alloc] initWithIdentifier: @"Mail.compose"]; tb.delegate = (id)c; tb.displayMode = NSToolbarDisplayModeIconOnly; w.toolbar = tb; w.toolbarStyle = NSWindowToolbarStyleUnified;
	[owner composeRetain: c]; [w makeKeyAndOrderFront: nil]; [w makeFirstResponder: to.length ? (s.length ? tv : c.subject) : c.to]; return c;
}
- (NSArray<NSToolbarItemIdentifier> *)toolbarDefaultItemIdentifiers: (NSToolbar *)t { return @[ NSToolbarFlexibleSpaceItemIdentifier, @"send" ]; }
- (NSArray<NSToolbarItemIdentifier> *)toolbarAllowedItemIdentifiers: (NSToolbar *)t { return [self toolbarDefaultItemIdentifiers: t]; }
- (NSToolbarItem *)toolbar: (NSToolbar *)t itemForItemIdentifier: (NSString *)i willBeInsertedIntoToolbar: (BOOL)f { NSToolbarItem *it = [[NSToolbarItem alloc] initWithItemIdentifier: i]; it.image = [NSImage pearSymbol: @"paperplane" accessibilityDescription: @"Send"]; it.label = @"Send"; it.target = self; it.action = @selector(send:); return it; }
- (NSString *)rfc822 {
	NSDateFormatter *df = [NSDateFormatter new]; df.locale = [NSLocale localeWithLocaleIdentifier: @"en_US_POSIX"]; df.dateFormat = @"EEE, d MMM yyyy HH:mm:ss Z"; NSMutableString *m = [NSMutableString string];
	[m appendFormat: @"From: %@\r\nTo: %@\r\n", self.from.stringValue, self.to.stringValue]; if (self.cc.stringValue.length) [m appendFormat: @"Cc: %@\r\n", self.cc.stringValue];
	NSString *sub = self.subject.stringValue; BOOL ascii = [sub canBeConvertedToEncoding: NSASCIIStringEncoding]; [m appendFormat: @"Subject: %@\r\n", ascii ? sub : [NSString stringWithFormat: @"=?UTF-8?B?%@?=", [[sub dataUsingEncoding: NSUTF8StringEncoding] base64EncodedStringWithOptions: 0]]];
	[m appendFormat: @"Date: %@\r\nMessage-ID: <%@@%@>\r\nMIME-Version: 1.0\r\n", [df stringFromDate: NSDate.date], NSUUID.UUID.UUIDString, NSProcessInfo.processInfo.hostName]; if (self.inReplyTo.length) [m appendFormat: @"In-Reply-To: %@\r\n", self.inReplyTo];
	NSData *b = [[self.body.string stringByReplacingOccurrencesOfString: @"\n" withString: @"\r\n"] dataUsingEncoding: NSUTF8StringEncoding]; [m appendFormat: @"Content-Type: text/plain; charset=UTF-8\r\nContent-Transfer-Encoding: base64\r\n\r\n"];
	NSString *b64 = [b base64EncodedStringWithOptions: NSDataBase64Encoding76CharacterLineLength | NSDataBase64EncodingEndLineWithCarriageReturn | NSDataBase64EncodingEndLineWithLineFeed]; [m appendString: b64]; return m;
}
- (void)saveDraft: (id)s { [[self.mailOwner store] add: [self rfc822] flags: FRead | FDraft to: @"Drafts"]; [self.mailOwner reloadBoxes]; }
- (void)send: (id)s {
	NSAlert *a = [NSAlert new]; a.messageText = @"The message cannot be sent."; a.informativeText = @"There is no mail account set up in this Mail (no SMTP server is available here). The message can be saved in Drafts."; [a addButtonWithTitle: @"Save Draft"]; [a addButtonWithTitle: @"Cancel"];
	if ([a runModal] == NSAlertFirstButtonReturn) { [self saveDraft: nil]; [self.window close]; }
}
- (void)windowWillClose: (NSNotification *)n { [self.mailOwner composeDone: self]; }
@end

#pragma mark Controller

@interface MLRow : NSObject @property (copy) NSString *title, *box, *symbol; @property BOOL header; @property (strong) NSMutableArray<MLRow *> *kids; @end
@implementation MLRow @end

@interface MLCell : NSTableCellView @property (strong) NSTextField *from, *date, *subj, *prev; @property (strong) NSView *dot; @end
@implementation MLCell
- (instancetype)initWithFrame: (NSRect)f {
	self = [super initWithFrame: f]; _dot = [[NSView alloc] initWithFrame: NSMakeRect(8, 51, 9, 9)]; _dot.wantsLayer = YES; _dot.layer.cornerRadius = 4.5; _dot.layer.backgroundColor = NSColor.controlAccentColor.CGColor; [self addSubview: _dot];
	_from = [NSTextField labelWithString: @""]; _from.font = [NSFont systemFontOfSize: 13 weight: NSFontWeightSemibold]; _from.frame = NSMakeRect(22, 46, f.size.width - 90, 18); _from.autoresizingMask = NSViewWidthSizable | NSViewMinYMargin; [self addSubview: _from];
	_date = [NSTextField labelWithString: @""]; _date.font = [NSFont systemFontOfSize: 12]; _date.textColor = NSColor.secondaryLabelColor; _date.alignment = NSTextAlignmentRight; _date.frame = NSMakeRect(f.size.width - 70, 46, 62, 16); _date.autoresizingMask = NSViewMinXMargin | NSViewMinYMargin; [self addSubview: _date];
	_subj = [NSTextField labelWithString: @""]; _subj.font = [NSFont systemFontOfSize: 13]; _subj.frame = NSMakeRect(22, 28, f.size.width - 30, 17); _subj.autoresizingMask = NSViewWidthSizable | NSViewMinYMargin; [self addSubview: _subj];
	_prev = [NSTextField wrappingLabelWithString: @""]; _prev.font = [NSFont systemFontOfSize: 12]; _prev.textColor = NSColor.secondaryLabelColor; _prev.maximumNumberOfLines = 2; _prev.frame = NSMakeRect(22, 4, f.size.width - 30, 32); _prev.autoresizingMask = NSViewWidthSizable; [self addSubview: _prev]; return self;
}
@end

@interface MLController () <NSOutlineViewDataSource, NSOutlineViewDelegate, NSTableViewDataSource, NSTableViewDelegate, NSToolbarDelegate, NSMenuItemValidation, NSSearchFieldDelegate, NSSplitViewDelegate>
@property (strong) NSWindow *addSheet; @property (strong) NSWindow *window; @property (strong) NSOutlineView *outline; @property (strong) NSTableView *table; @property (strong) NSSplitViewController *splitVC; @property (strong) NSSplitViewItem *sideItem; @property (strong) NSView *sideView;
@property (strong) NSArray<MLRow *> *rootRows; @property (copy) NSString *box; @property (strong) NSArray<MLMsg *> *msgs, *shown; @property (copy) NSString *query; @property (strong) NSTextView *bodyView; @property (strong) NSView *pane, *emptyLabel; @property (strong) NSTextField *hFrom, *hSubj, *hTo, *hDate, *hAtts;
@property (strong) NSMutableArray<MLCompose *> *composers; @property (strong) NSSearchToolbarItem *searchItem; @property BOOL unreadOnly;
@end

@implementation MLController
- (void)composeRetain: (MLCompose *)c { [self.composers addObject: c]; } - (void)composeDone: (MLCompose *)c { [self.composers removeObject: c]; }
- (void)applicationDidFinishLaunching: (NSNotification *)n {
	self.store = [MLStore new]; self.composers = [NSMutableArray array]; self.query = @""; self.box = @"Inbox"; [NSApp setMainMenu: [self buildMenu]];
	MLRow *(^hd)(NSString *) = ^MLRow *(NSString *t) { MLRow *r = [MLRow new]; r.title = t; r.header = YES; r.kids = [NSMutableArray array]; return r; };
	MLRow *(^it)(NSString *, NSString *, NSString *) = ^MLRow *(NSString *t, NSString *b, NSString *s) { MLRow *r = [MLRow new]; r.title = t; r.box = b; r.symbol = s; return r; };
	MLRow *fav = hd(@"Favorites"); [fav.kids addObjectsFromArray: @[ it(@"Inbox", @"Inbox", @"tray"), it(@"Sent", @"Sent Messages", @"paperplane") ]]; MLRow *sm = hd(@"Smart Mailboxes"); MLRow *acc = hd(@"On My Mac");
	[acc.kids addObjectsFromArray: @[ it(@"Inbox", @"Inbox", @"tray"), it(@"Drafts", @"Drafts", @"doc"), it(@"Sent", @"Sent Messages", @"paperplane"), it(@"Junk", @"Junk", @"xmark.bin"), it(@"Trash", @"Deleted Messages", @"trash"), it(@"Archive", @"Archive", @"archivebox") ]]; self.rootRows = @[ fav, sm, acc ];
	NSWindow *w = [[NSWindow alloc] initWithContentRect: NSMakeRect(192, 174, 896, 560) styleMask: NSWindowStyleMaskTitled | NSWindowStyleMaskClosable | NSWindowStyleMaskMiniaturizable | NSWindowStyleMaskResizable | NSWindowStyleMaskFullSizeContentView backing: NSBackingStoreBuffered defer: NO];
	w.minSize = NSMakeSize(620, 340); w.releasedWhenClosed = NO; w.restorable = NO; w.titlebarAppearsTransparent = YES; [w setFrameAutosaveName: @"Mail.messageViewer.window.1"]; self.window = w;
	NSScrollView *ss = [[NSScrollView alloc] initWithFrame: NSMakeRect(0, 0, 208, 508)]; ss.drawsBackground = NO; ss.hasVerticalScroller = YES; ss.autohidesScrollers = YES; ss.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable;
	NSOutlineView *o = [[NSOutlineView alloc] initWithFrame: ss.bounds]; o.style = NSTableViewStyleSourceList; o.headerView = nil; o.backgroundColor = NSColor.clearColor; o.identifier = @"MailboxesOutlineView"; NSTableColumn *col = [[NSTableColumn alloc] initWithIdentifier: @"c"]; col.resizingMask = NSTableColumnAutoresizingMask; [o addTableColumn: col]; o.outlineTableColumn = col; o.dataSource = self; o.delegate = self; ss.documentView = o; self.outline = o; self.sideView = ss;
	NSScrollView *ls = [[NSScrollView alloc] initWithFrame: NSMakeRect(0, 0, 327, 560)]; ls.hasVerticalScroller = YES; ls.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable;
	NSTableView *tv = [[NSTableView alloc] initWithFrame: ls.bounds]; tv.headerView = nil; tv.rowHeight = 70; tv.identifier = @"Mail.messageList"; NSTableColumn *tc = [[NSTableColumn alloc] initWithIdentifier: @"m"]; tc.resizingMask = NSTableColumnAutoresizingMask; tc.width = 327; tv.columnAutoresizingStyle = NSTableViewLastColumnOnlyAutoresizingStyle; [tv addTableColumn: tc]; tv.dataSource = self; tv.delegate = self; tv.doubleAction = @selector(openSelected:); tv.target = self; ls.documentView = tv; self.table = tv;
	NSView *pane = [[NSView alloc] initWithFrame: NSMakeRect(0, 0, 360, 560)]; self.pane = pane; [self buildPane: pane];
	NSViewController *(^vcFor)(NSView *) = ^NSViewController *(NSView *v) { NSViewController *c = [NSViewController new]; c.view = v; return c; };
	NSSplitViewController *svc = [NSSplitViewController new]; NSSplitViewItem *si = [NSSplitViewItem sidebarWithViewController: vcFor(ss)]; si.minimumThickness = 150; si.maximumThickness = 300; si.canCollapse = YES; self.sideItem = si; [svc addSplitViewItem: si];
	NSSplitViewItem *li = [NSSplitViewItem splitViewItemWithViewController: vcFor(ls)]; li.minimumThickness = 250; [svc addSplitViewItem: li]; NSSplitViewItem *ci = [NSSplitViewItem splitViewItemWithViewController: vcFor(pane)]; ci.minimumThickness = 280; [svc addSplitViewItem: ci]; self.splitVC = svc; w.contentViewController = svc; [w setContentSize: NSMakeSize(896, 560)]; [w setFrameOrigin: NSMakePoint(192, 174)];
	NSToolbar *tb = [[NSToolbar alloc] initWithIdentifier: @"Mail.viewer"]; tb.delegate = self; tb.displayMode = NSToolbarDisplayModeIconOnly; w.toolbar = tb; w.toolbarStyle = NSWindowToolbarStyleUnified;
	[self.outline reloadData]; for (MLRow *r in self.rootRows) [self.outline expandItem: r]; [self.outline selectRowIndexes: [NSIndexSet indexSetWithIndex: 1] byExtendingSelection: NO]; [self reloadBoxes]; [w makeKeyAndOrderFront: nil];
	if (getenv("PEAR_DEBUG")) dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 3 * NSEC_PER_SEC), dispatch_get_main_queue(), ^{ NSLog(@"win visible=%d frame=%@ alpha=%f level=%ld occ=%lu key=%d screen=%@ appActive=%d hidden=%d", w.visible, NSStringFromRect(w.frame), w.alphaValue, (long)w.level, (unsigned long)w.occlusionState, w.keyWindow, w.screen, NSApp.active, NSApp.hidden); });
	w.title = @"Inbox (Read Only)"; dispatch_async(dispatch_get_main_queue(), ^{ [self showAddAccount]; });
}
/* No account is set up: as the original, the viewer is read only ("Inbox (Read Only)") and the Add Account sheet is shown
 * (470 x 416 as measured on the Mac VM).  Continue cannot reach a provider and says so; Cancel closes the sheet. */
- (void)showAddAccount {
	NSWindow *sh = [[NSWindow alloc] initWithContentRect: NSMakeRect(0, 0, 470, 416) styleMask: NSWindowStyleMaskTitled backing: NSBackingStoreBuffered defer: NO]; sh.titlebarAppearsTransparent = YES; NSView *v = sh.contentView; CGFloat W = 470, H = 416;
	NSTextField *hd = [NSTextField labelWithString: @"Add Account"]; hd.font = [NSFont systemFontOfSize: 22 weight: NSFontWeightBold]; hd.alignment = NSTextAlignmentCenter; hd.frame = NSMakeRect(0, H - 20 - 30, W, 30); [v addSubview: hd];
	NSTextField *l = [NSTextField labelWithString: @"Enter your email address"]; l.font = [NSFont systemFontOfSize: 13 weight: NSFontWeightMedium]; l.frame = NSMakeRect(30, H - 47 - 16, 250, 16); [v addSubview: l];
	NSTextField *f = [NSTextField textFieldWithString: @""]; f.placeholderString = @"user@example.com"; f.bezelStyle = NSTextFieldRoundedBezel; f.frame = NSMakeRect(30, H - 78 - 28, 410, 28); f.identifier = @"emailAddressTextField"; [v addSubview: f];
	NSTextField *t = [NSTextField wrappingLabelWithString: @"Sign in to your mail account provider\nor choose from a list."]; t.font = [NSFont systemFontOfSize: 11]; t.textColor = NSColor.secondaryLabelColor; t.frame = NSMakeRect(30, H - 135 - 30, 230, 30); [v addSubview: t];
	NSButton *c = [NSButton buttonWithTitle: @"Continue" target: self action: @selector(addAccountContinue:)]; c.frame = NSMakeRect(W - 30 - 79, H - 123 - 24, 79, 24); c.keyEquivalent = @"\r"; [v addSubview: c];
	NSBox *sep = [[NSBox alloc] initWithFrame: NSMakeRect(0, 56, W, 1)]; sep.boxType = NSBoxSeparator; [v addSubview: sep];
	NSButton *hp = [NSButton buttonWithTitle: @"?" target: nil action: @selector(showHelp:)]; hp.bezelStyle = NSBezelStyleHelpButton; hp.title = @""; hp.frame = NSMakeRect(20, 16, 24, 24); [v addSubview: hp];
	NSButton *ca = [NSButton buttonWithTitle: @"Cancel" target: self action: @selector(addAccountCancel:)]; ca.frame = NSMakeRect(W - 20 - 66, 16, 66, 24); ca.keyEquivalent = @"\033"; [v addSubview: ca];
	self.addSheet = sh; [self.window beginSheet: sh completionHandler: nil];
}
- (void)addAccountCancel: (id)s { [self.window endSheet: self.addSheet]; self.addSheet = nil; }
- (void)addAccountContinue: (id)s { NSAlert *a = [NSAlert new]; a.messageText = @"No account can be added."; a.informativeText = @"This Mail has no IMAP or SMTP client yet, so it cannot sign in to a provider. Messages can be imported with File > Import Mailboxes."; [a addButtonWithTitle: @"OK"]; [a beginSheetModalForWindow: self.addSheet completionHandler: nil]; }
- (BOOL)applicationShouldTerminateAfterLastWindowClosed: (NSApplication *)a { return NO; }
- (BOOL)application: (NSApplication *)a openFile: (NSString *)f { [self openFile: f]; return YES; }
- (void)application: (NSApplication *)a openURLs: (NSArray<NSURL *> *)urls { for (NSURL *u in urls) if ([u.scheme isEqual: @"mailto"]) { NSString *to = [u.resourceSpecifier componentsSeparatedByString: @"?"][0]; NSURLComponents *c = [NSURLComponents componentsWithString: u.absoluteString]; NSString *subj = nil, *body = nil; for (NSURLQueryItem *q in c.queryItems) { if ([q.name.lowercaseString isEqual: @"subject"]) subj = q.value; if ([q.name.lowercaseString isEqual: @"body"]) body = q.value; } [MLCompose open: self to: to.stringByRemovingPercentEncoding cc: nil subject: subj body: body inReplyTo: nil]; } }
- (void)buildPane: (NSView *)p {
	NSTextField *e = [NSTextField labelWithString: @"No Message Selected"]; e.font = [NSFont systemFontOfSize: 26 weight: NSFontWeightMedium]; e.textColor = NSColor.tertiaryLabelColor; e.alignment = NSTextAlignmentCenter; e.frame = NSMakeRect(0, 262, 360, 35); e.autoresizingMask = NSViewWidthSizable | NSViewMinYMargin | NSViewMaxYMargin; [p addSubview: e]; self.emptyLabel = e;
	CGFloat W = 360; NSView *hdr = [[NSView alloc] initWithFrame: NSMakeRect(0, 378, W, 130)]; hdr.autoresizingMask = NSViewWidthSizable | NSViewMinYMargin; hdr.identifier = @"hdr";
	self.hFrom = [NSTextField labelWithString: @""]; self.hFrom.font = [NSFont systemFontOfSize: 15 weight: NSFontWeightSemibold]; self.hFrom.frame = NSMakeRect(16, 82, W - 32, 20); self.hSubj = [NSTextField labelWithString: @""]; self.hSubj.font = [NSFont systemFontOfSize: 13 weight: NSFontWeightMedium]; self.hSubj.frame = NSMakeRect(16, 60, W - 32, 18);
	self.hTo = [NSTextField labelWithString: @""]; self.hTo.font = [NSFont systemFontOfSize: 12]; self.hTo.textColor = NSColor.secondaryLabelColor; self.hTo.frame = NSMakeRect(16, 40, W - 32, 16); self.hDate = [NSTextField labelWithString: @""]; self.hDate.font = [NSFont systemFontOfSize: 12]; self.hDate.textColor = NSColor.secondaryLabelColor; self.hDate.frame = NSMakeRect(16, 22, W - 32, 16);
	self.hAtts = [NSTextField labelWithString: @""]; self.hAtts.font = [NSFont systemFontOfSize: 12]; self.hAtts.textColor = NSColor.secondaryLabelColor; self.hAtts.frame = NSMakeRect(16, 4, W - 32, 16);
	for (NSView *x in @[ self.hFrom, self.hSubj, self.hTo, self.hDate, self.hAtts ]) { x.autoresizingMask = NSViewWidthSizable; [hdr addSubview: x]; } [p addSubview: hdr];
	NSScrollView *sv = [[NSScrollView alloc] initWithFrame: NSMakeRect(0, 0, W, 378)]; sv.hasVerticalScroller = YES; sv.drawsBackground = NO; sv.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable; sv.identifier = @"body"; NSTextView *tv = [[NSTextView alloc] initWithFrame: NSMakeRect(0, 0, W, 430)]; tv.editable = NO; tv.drawsBackground = NO; tv.font = [NSFont systemFontOfSize: 13]; tv.textContainerInset = NSMakeSize(12, 8); tv.autoresizingMask = NSViewWidthSizable; tv.verticallyResizable = YES; tv.minSize = NSMakeSize(0, 0); tv.maxSize = NSMakeSize(1e7, 1e7); tv.textContainer.widthTracksTextView = YES; tv.automaticLinkDetectionEnabled = YES; sv.documentView = tv; self.bodyView = tv; [p addSubview: sv]; [self showMessage: nil];
}
- (void)showMessage: (MLMsg *)m {
	for (NSView *v in self.pane.subviews) if (v != self.emptyLabel) v.hidden = (m == nil); self.emptyLabel.hidden = (m != nil); if (!m) return;
	self.hFrom.stringValue = DisplayName(m.from); self.hSubj.stringValue = m.subject; self.hTo.stringValue = [@"To: " stringByAppendingString: m.to]; NSDateFormatter *df = [NSDateFormatter new]; df.dateStyle = NSDateFormatterLongStyle; df.timeStyle = NSDateFormatterShortStyle; self.hDate.stringValue = m.date.timeIntervalSince1970 > 0 ? [df stringFromDate: m.date] : @""; self.hAtts.stringValue = m.atts.count ? [@"Attachments: " stringByAppendingString: [m.atts componentsJoinedByString: @", "]] : @"";
	self.bodyView.string = m.plain ?: @"";
	if (m.unread && ![m.box isEqual: @"Drafts"]) { [self.store setFlags: m.flags | FRead of: m]; [self.table reloadDataForRowIndexes: [NSIndexSet indexSetWithIndex: [self.shown indexOfObject: m]] columnIndexes: [NSIndexSet indexSetWithIndex: 0]]; [self.outline reloadData]; [self updateBadge]; }
}
- (void)updateBadge { NSUInteger n = 0; for (MLMsg *m in [self.store messagesIn: @"Inbox"]) if (m.unread) n++; NSApp.dockTile.badgeLabel = n ? [NSString stringWithFormat: @"%lu", (unsigned long)n] : nil; }

#pragma mark data
- (void)reloadBoxes { [self reload]; [self.outline reloadData]; [self updateBadge]; }
- (void)reload {
	self.msgs = [self.store messagesIn: self.box]; NSMutableArray *r = [NSMutableArray array];
	for (MLMsg *m in self.msgs) { if (self.unreadOnly && !m.unread) continue; if (self.query.length) { NSString *h = [NSString stringWithFormat: @"%@ %@ %@ %@", m.from, m.to, m.subject, m.plain]; if ([h rangeOfString: self.query options: NSCaseInsensitiveSearch | NSDiacriticInsensitiveSearch].location == NSNotFound) continue; } [r addObject: m]; }
	self.shown = r; [self.table reloadData]; self.window.title = [[self boxTitle] stringByAppendingString: @" (Read Only)"]; self.window.subtitle = [NSString stringWithFormat: @"%lu %@", (unsigned long)r.count, r.count == 1 ? @"message" : @"messages"]; [self showMessage: nil];
}
- (NSString *)boxTitle { for (MLRow *h in self.rootRows) for (MLRow *r in h.kids) if ([r.box isEqual: self.box]) return r.title; return self.box; }
- (MLMsg *)current { NSInteger r = self.table.selectedRow; return r >= 0 && r < (NSInteger)self.shown.count ? self.shown[r] : nil; }

#pragma mark outline
- (NSInteger)outlineView: (NSOutlineView *)o numberOfChildrenOfItem: (MLRow *)i { return i ? i.kids.count : self.rootRows.count; }
- (id)outlineView: (NSOutlineView *)o child: (NSInteger)k ofItem: (MLRow *)i { return i ? i.kids[k] : self.rootRows[k]; }
- (BOOL)outlineView: (NSOutlineView *)o isItemExpandable: (MLRow *)i { return i.header; }
- (BOOL)outlineView: (NSOutlineView *)o isGroupItem: (MLRow *)i { return i.header; }
- (BOOL)outlineView: (NSOutlineView *)o shouldSelectItem: (MLRow *)i { return !i.header; }
- (CGFloat)outlineView: (NSOutlineView *)o heightOfRowByItem: (MLRow *)i { return i.header ? 19 : 32; }
- (NSView *)outlineView: (NSOutlineView *)o viewForTableColumn: (NSTableColumn *)c item: (MLRow *)i {
	NSTableCellView *v = [[NSTableCellView alloc] initWithFrame: NSMakeRect(0, 0, 200, i.header ? 19 : 32)]; NSTextField *t = [NSTextField labelWithString: i.title]; t.identifier = @"mailbox_title"; [v addSubview: t]; v.textField = t;
	if (i.header) { t.font = [NSFont systemFontOfSize: 11 weight: NSFontWeightSemibold]; t.textColor = NSColor.secondaryLabelColor; t.frame = NSMakeRect(2, 1, 180, 16); return v; }
	NSImageView *im = [NSImageView imageViewWithImage: [NSImage pearSymbol: i.symbol accessibilityDescription: nil]]; im.frame = NSMakeRect(4, 6, 20, 20); [v addSubview: im]; t.font = [NSFont systemFontOfSize: 13]; t.frame = NSMakeRect(34, 7, 120, 18);
	if ([i.box isEqual: @"Inbox"]) { NSUInteger n = 0; for (MLMsg *m in [self.store messagesIn: @"Inbox"]) if (m.unread) n++; if (n) { NSTextField *b = [NSTextField labelWithString: [NSString stringWithFormat: @"%lu", (unsigned long)n]]; b.font = [NSFont systemFontOfSize: 11]; b.textColor = NSColor.secondaryLabelColor; b.alignment = NSTextAlignmentRight; b.frame = NSMakeRect(150, 8, 40, 16); [v addSubview: b]; } }
	return v;
}
- (void)outlineViewSelectionDidChange: (NSNotification *)n { MLRow *r = [self.outline itemAtRow: self.outline.selectedRow]; if (r && !r.header) { self.box = r.box; [self reload]; } }

#pragma mark table
- (NSInteger)numberOfRowsInTableView: (NSTableView *)t { return self.shown.count; }
- (NSView *)tableView: (NSTableView *)t viewForTableColumn: (NSTableColumn *)c row: (NSInteger)r {
	MLCell *v = [t makeViewWithIdentifier: @"mc" owner: self]; if (!v) { v = [[MLCell alloc] initWithFrame: NSMakeRect(0, 0, 327, 70)]; v.identifier = @"mc"; }
	MLMsg *m = self.shown[r]; BOOL sent = [self.box isEqual: @"Sent Messages"] || [self.box isEqual: @"Drafts"]; v.from.stringValue = sent ? DisplayName(m.to.length ? m.to : @"(no recipient)") : DisplayName(m.from); v.date.stringValue = m.date.timeIntervalSince1970 > 0 ? FormatList(m.date) : @""; v.subj.stringValue = m.subject; v.prev.stringValue = m.preview ?: @""; v.dot.hidden = !m.unread; if (m.flags & FFlagged) v.subj.textColor = NSColor.systemOrangeColor; else v.subj.textColor = NSColor.labelColor; return v;
}
- (void)tableViewSelectionDidChange: (NSNotification *)n { [self showMessage: self.current]; }
- (void)openSelected: (id)s { MLMsg *m = self.current; if (!m) return; if ([m.box isEqual: @"Drafts"]) { [MLCompose open: self to: m.to cc: m.cc subject: m.subject body: m.plain inReplyTo: nil]; [self.store remove: m]; [self reload]; } }
- (void)keyDown: (NSEvent *)e {}

#pragma mark actions
- (void)newMessage: (id)s { [MLCompose open: self to: nil cc: nil subject: nil body: nil inReplyTo: nil]; }
/* the services of Info.plist (NSServices, as Mail.app's): "New Email With Selection" = mailSelection (the compose window with the selected text as the body), "New Email To Address" = mailTo */
- (void)mailSelection: (NSPasteboard *)pb userData: (NSString *)ud error: (NSString **)err {
	NSString *t = [pb stringForType: NSPasteboardTypeString];
	if (!t.length) { if (err) *err = @"Mail could not read the selection."; return; }
	[MLCompose open: self to: nil cc: nil subject: nil body: t inReplyTo: nil]; [NSApp activateIgnoringOtherApps: YES];
}
- (void)mailTo: (NSPasteboard *)pb userData: (NSString *)ud error: (NSString **)err {
	NSString *t = [[pb stringForType: NSPasteboardTypeString] stringByTrimmingCharactersInSet: NSCharacterSet.whitespaceAndNewlineCharacterSet];
	if (!t.length) { if (err) *err = @"Mail could not read the address."; return; }
	[MLCompose open: self to: t cc: nil subject: nil body: nil inReplyTo: nil]; [NSApp activateIgnoringOtherApps: YES];
}
- (NSString *)quoted: (MLMsg *)m { NSDateFormatter *df = [NSDateFormatter new]; df.dateStyle = NSDateFormatterLongStyle; df.timeStyle = NSDateFormatterShortStyle; NSMutableString *q = [NSMutableString stringWithFormat: @"\n\nOn %@, %@ wrote:\n", [df stringFromDate: m.date], DisplayName(m.from)]; for (NSString *l in [m.plain componentsSeparatedByString: @"\n"]) [q appendFormat: @"> %@\n", [l stringByTrimmingCharactersInSet: NSCharacterSet.newlineCharacterSet]]; return q; }
- (NSString *)prefix: (NSString *)p of: (NSString *)s { return [s.lowercaseString hasPrefix: p.lowercaseString] ? s : [p stringByAppendingString: s]; }
- (void)reply: (id)s { MLMsg *m = self.current; if (!m) return; [MLCompose open: self to: m.from cc: nil subject: [self prefix: @"Re: " of: m.subject] body: [self quoted: m] inReplyTo: m.messageID]; [self.store setFlags: m.flags | FAnswered of: m]; }
- (void)replyAll: (id)s { MLMsg *m = self.current; if (!m) return; NSString *cc = [@[ m.to, m.cc ] componentsJoinedByString: @", "]; [MLCompose open: self to: m.from cc: [cc stringByTrimmingCharactersInSet: [NSCharacterSet characterSetWithCharactersInString: @", "]] subject: [self prefix: @"Re: " of: m.subject] body: [self quoted: m] inReplyTo: m.messageID]; }
- (void)forward: (id)s { MLMsg *m = self.current; if (!m) return; [MLCompose open: self to: nil cc: nil subject: [self prefix: @"Fwd: " of: m.subject] body: [NSString stringWithFormat: @"\n\nBegin forwarded message:\n\nFrom: %@\nSubject: %@\nTo: %@\n\n%@", m.from, m.subject, m.to, m.plain] inReplyTo: nil]; }
- (void)moveTo: (NSString *)box { MLMsg *m = self.current; if (!m) return; [self.store move: m to: box]; [self reloadBoxes]; }
- (void)archive: (id)s { [self moveTo: @"Archive"]; } - (void)junk: (id)s { [self moveTo: @"Junk"]; }
- (void)deleteMessage: (id)s { MLMsg *m = self.current; if (!m) return; if ([m.box isEqual: @"Deleted Messages"]) { [self.store remove: m]; [self reloadBoxes]; } else [self moveTo: @"Deleted Messages"]; }
- (void)toggleRead: (id)s { MLMsg *m = self.current; if (!m) return; [self.store setFlags: m.flags ^ FRead of: m]; [self.table reloadData]; [self.outline reloadData]; [self updateBadge]; }
- (void)toggleFlag: (id)s { MLMsg *m = self.current; if (!m) return; [self.store setFlags: m.flags ^ FFlagged of: m]; [self.table reloadData]; }
- (void)getMail: (id)s { [self reloadBoxes]; }
- (void)toggleFilter: (NSButton *)b { self.unreadOnly = !self.unreadOnly; [self reload]; }
- (void)focusSearch: (id)s { [self.window makeFirstResponder: self.searchItem.searchField]; }
- (void)controlTextDidChange: (NSNotification *)n { if (n.object == self.searchItem.searchField) { self.query = self.searchItem.searchField.stringValue; [self reload]; } }
- (void)toggleSidebar: (id)s { [self.splitVC toggleSidebar: nil]; }
- (void)openFile: (NSString *)f {
	NSString *raw = nil; if ([f.pathExtension isEqual: @"emlx"]) { MLMsg *m = MsgFromEMLX(f); raw = m.raw; } else raw = L1([NSData dataWithContentsOfFile: f]); if (!raw.length) return;
	[self.store add: raw flags: 0 to: @"Inbox"]; [self reloadBoxes];
}
- (void)importMailboxes: (id)s {
	NSOpenPanel *p = [NSOpenPanel openPanel]; p.canChooseDirectories = NO; if ([p runModal] != NSModalResponseOK) return; NSString *t = L1([NSData dataWithContentsOfURL: p.URL]); NSMutableArray<NSMutableString *> *msgs = [NSMutableArray array]; NSMutableString *cur = nil;
	for (NSString *line in [t componentsSeparatedByString: @"\n"]) { if ([line hasPrefix: @"From "]) { cur = [NSMutableString string]; [msgs addObject: cur]; continue; } if (!cur) continue; NSString *l = [line hasPrefix: @">From "] ? [line substringFromIndex: 1] : line; [cur appendFormat: @"%@\n", l]; }
	for (NSString *m in msgs) [self.store add: m flags: 0 to: @"Inbox"]; [self reloadBoxes];
}
- (BOOL)validateMenuItem: (NSMenuItem *)m {
	SEL a = m.action; BOOL has = self.current != nil; if (a == @selector(reply:) || a == @selector(replyAll:) || a == @selector(forward:) || a == @selector(archive:) || a == @selector(junk:) || a == @selector(deleteMessage:) || a == @selector(toggleRead:) || a == @selector(toggleFlag:)) { if (a == @selector(toggleRead:)) m.title = (has && self.current.unread) ? @"Mark as Read" : @"Mark as Unread"; if (a == @selector(toggleFlag:)) m.title = (has && (self.current.flags & FFlagged)) ? @"Unflag" : @"Flag"; return has; }
	if (a == @selector(toggleSidebar:)) m.title = !self.sideItem.collapsed ? @"Hide Sidebar" : @"Show Sidebar"; return YES;
}

#pragma mark toolbar
- (NSArray<NSToolbarItemIdentifier> *)toolbarDefaultItemIdentifiers: (NSToolbar *)t { return @[ @"sidebar", NSToolbarFlexibleSpaceItemIdentifier, @"filter", @"new", @"reply", @"archive", NSToolbarSpaceItemIdentifier, @"search" ]; }
- (NSArray<NSToolbarItemIdentifier> *)toolbarAllowedItemIdentifiers: (NSToolbar *)t { return [self toolbarDefaultItemIdentifiers: t]; }
- (NSToolbarItem *)toolbar: (NSToolbar *)t itemForItemIdentifier: (NSString *)i willBeInsertedIntoToolbar: (BOOL)f {
	NSImage *(^sym)(NSString *, NSString *) = ^NSImage *(NSString *n, NSString *d) { return [NSImage pearSymbol: n accessibilityDescription: d]; };
	if ([i isEqual: @"search"]) { NSSearchToolbarItem *s = [[NSSearchToolbarItem alloc] initWithItemIdentifier: i]; s.searchField.placeholderString = @"Search"; s.searchField.delegate = self; self.searchItem = s; return s; }
	if ([i isEqual: @"reply"]) { NSToolbarItemGroup *g = [NSToolbarItemGroup groupWithItemIdentifier: i images: @[ sym(@"arrowshape.turn.up.left", @"Reply"), sym(@"arrowshape.turn.up.left.2", @"Reply All"), sym(@"arrowshape.turn.up.right", @"Forward") ] selectionMode: NSToolbarItemGroupSelectionModeMomentary labels: @[ @"Reply", @"Reply All", @"Forward" ] target: self action: @selector(groupAction:)]; g.label = @"Reply"; g.tag = 0; return g; }
	if ([i isEqual: @"archive"]) { NSToolbarItemGroup *g = [NSToolbarItemGroup groupWithItemIdentifier: i images: @[ sym(@"archivebox", @"Archive"), sym(@"trash", @"Delete"), sym(@"xmark.bin", @"Junk") ] selectionMode: NSToolbarItemGroupSelectionModeMomentary labels: @[ @"Archive", @"Delete", @"Junk" ] target: self action: @selector(groupAction:)]; g.label = @"Archive"; g.tag = 1; return g; }
	NSToolbarItem *it = [[NSToolbarItem alloc] initWithItemIdentifier: i]; it.target = self; it.bordered = YES;
	if ([i isEqual: @"sidebar"]) { it.image = sym(@"sidebar.left", @"Sidebar"); it.label = @"Sidebar"; it.action = @selector(toggleSidebar:); }
	else if ([i isEqual: @"filter"]) { it.image = sym(@"line.3.horizontal.decrease.circle", @"Filter"); it.label = @"Filter"; it.action = @selector(toggleFilter:); }
	else if ([i isEqual: @"new"]) { it.image = sym(@"square.and.pencil", @"New Message"); it.label = @"New Message"; it.action = @selector(newMessage:); }
	return it;
}
- (void)groupAction: (NSToolbarItemGroup *)g { NSInteger s = g.selectedIndex; if (g.tag == 0) { if (s == 0) [self reply: nil]; else if (s == 1) [self replyAll: nil]; else [self forward: nil]; } else { if (s == 0) [self archive: nil]; else if (s == 1) [self deleteMessage: nil]; else [self junk: nil]; } }

#pragma mark menu
- (NSMenu *)buildMenu {
	NSMenu *bar = [NSMenu new]; NSMenuItem *mi; NSMenu *m;
	NSMenu *(^top)(NSString *) = ^NSMenu *(NSString *t) { NSMenuItem *i = [bar addItemWithTitle: t action: nil keyEquivalent: @""]; NSMenu *s = [[NSMenu alloc] initWithTitle: t]; i.submenu = s; return s; };
	NSMenuItem *(^it)(NSMenu *, NSString *, SEL, NSString *, id) = ^NSMenuItem *(NSMenu *mm, NSString *t, SEL a, NSString *k, id target) { NSMenuItem *i = [mm addItemWithTitle: t action: a keyEquivalent: k]; if (target) i.target = target; return i; };
	void (^sep)(NSMenu *) = ^(NSMenu *mm) { [mm addItem: NSMenuItem.separatorItem]; };
	m = top(@"Mail"); it(m, @"About Mail", @selector(orderFrontStandardAboutPanel:), @"", NSApp); sep(m); it(m, @"Settings\u2026", nil, @",", nil); it(m, @"Accounts\u2026", nil, @"", nil); sep(m); it(m, @"Add Account\u2026", nil, @"", nil); sep(m);
	NSMenu *svc = [NSMenu new]; mi = [m addItemWithTitle: @"Services" action: nil keyEquivalent: @""]; mi.submenu = svc; NSApp.servicesMenu = svc; sep(m);
	it(m, @"Hide Mail", @selector(hide:), @"h", NSApp); mi = it(m, @"Hide Others", @selector(hideOtherApplications:), @"h", NSApp); mi.keyEquivalentModifierMask = NSEventModifierFlagCommand | NSEventModifierFlagOption; it(m, @"Show All", @selector(unhideAllApplications:), @"", NSApp); sep(m); it(m, @"Quit Mail", @selector(terminate:), @"q", NSApp);
	m = top(@"File"); it(m, @"New Message", @selector(newMessage:), @"n", self); it(m, @"New Viewer Window", nil, @"N", nil); it(m, @"New Viewer Tab", nil, @"t", nil); it(m, @"Open Message", @selector(openSelected:), @"", self); sep(m);
	it(m, @"Close", @selector(performClose:), @"w", nil); mi = it(m, @"Close All", @selector(closeAll:), @"w", nil); mi.keyEquivalentModifierMask = NSEventModifierFlagCommand | NSEventModifierFlagOption; it(m, @"Save", @selector(saveDraft:), @"s", nil); it(m, @"Save As\u2026", nil, @"S", nil); sep(m);
	it(m, @"Attach Files\u2026", nil, @"A", nil); it(m, @"Save Attachments\u2026", nil, @"", nil); it(m, @"Insert From iPhone or iPad", nil, @"", nil); it(m, @"Quick Look Attachments\u2026", nil, @"", nil); sep(m); it(m, @"Import Mailboxes\u2026", @selector(importMailboxes:), @"", self); sep(m); it(m, @"Export as PDF\u2026", nil, @"", nil); sep(m); it(m, @"Print\u2026", @selector(print:), @"p", nil);
	m = top(@"Edit"); it(m, @"Undo", @selector(undo:), @"z", nil); it(m, @"Redo", @selector(redo:), @"Z", nil); sep(m); it(m, @"Cut", @selector(cut:), @"x", nil); it(m, @"Copy", @selector(copy:), @"c", nil); it(m, @"Paste", @selector(paste:), @"v", nil); mi = it(m, @"Delete", @selector(delete:), @"", nil); it(m, @"Select All", @selector(selectAll:), @"a", nil); sep(m);
	it(m, @"Find", @selector(focusSearch:), @"f", self); sep(m); it(m, @"Start Dictation\u2026", @selector(startDictation:), @"", nil); it(m, @"Emoji & Symbols", @selector(orderFrontCharacterPalette:), @"", nil);
	m = top(@"View"); it(m, @"Show Tab Bar", nil, @"", nil); sep(m); it(m, @"Sort By", nil, @"", nil); it(m, @"Filter", @selector(toggleFilter:), @"", self); sep(m); it(m, @"Use Column Layout", nil, @"", nil); it(m, @"Show Side Preview", nil, @"", nil); sep(m); it(m, @"Hide Sidebar", @selector(toggleSidebar:), @"s", self).keyEquivalentModifierMask = NSEventModifierFlagCommand | NSEventModifierFlagControl; it(m, @"Hide Toolbar", @selector(toggleToolbarShown:), @"t", nil).keyEquivalentModifierMask = NSEventModifierFlagCommand | NSEventModifierFlagOption; it(m, @"Customize Toolbar\u2026", @selector(runToolbarCustomizationPalette:), @"", nil); sep(m); mi = it(m, @"Enter Full Screen", @selector(toggleFullScreen:), @"f", nil); mi.keyEquivalentModifierMask = NSEventModifierFlagCommand | NSEventModifierFlagControl;
	m = top(@"Mailbox"); mi = it(m, @"Get New Mail", @selector(getMail:), @"N", self); mi.keyEquivalent = @"n"; mi.keyEquivalentModifierMask = NSEventModifierFlagCommand | NSEventModifierFlagShift; it(m, @"Synchronize", nil, @"", nil); it(m, @"Mark All Messages as Read", nil, @"", nil); sep(m); it(m, @"Erase Deleted Items", nil, @"", nil); it(m, @"Erase Junk Mail", nil, @"", nil); sep(m); it(m, @"New Mailbox\u2026", nil, @"", nil); it(m, @"New Smart Mailbox\u2026", nil, @"", nil); it(m, @"Rename Mailbox\u2026", nil, @"", nil); it(m, @"Delete Mailbox\u2026", nil, @"", nil); it(m, @"Export Mailbox\u2026", nil, @"", nil);
	m = top(@"Message"); it(m, @"Send", @selector(send:), @"D", nil); sep(m); it(m, @"Reply", @selector(reply:), @"r", self); it(m, @"Reply All", @selector(replyAll:), @"R", self); it(m, @"Forward", @selector(forward:), @"F", self); sep(m); it(m, @"Mark as Read", @selector(toggleRead:), @"U", self); it(m, @"Move to Junk", @selector(junk:), @"J", self); it(m, @"Flag", @selector(toggleFlag:), @"L", self); sep(m); it(m, @"Archive", @selector(archive:), @"e", self).keyEquivalentModifierMask = NSEventModifierFlagCommand | NSEventModifierFlagControl; it(m, @"Delete Message", @selector(deleteMessage:), @"\b", self);
	m = top(@"Format"); it(m, @"Show Fonts", @selector(orderFrontFontPanel:), @"t", nil); it(m, @"Show Colors", @selector(orderFrontColorPanel:), @"C", nil); sep(m); it(m, @"Make Rich Text", nil, @"T", nil);
	m = top(@"Window"); NSApp.windowsMenu = m; it(m, @"Minimize", @selector(performMiniaturize:), @"m", nil); it(m, @"Zoom", @selector(performZoom:), @"", nil); sep(m); it(m, @"Bring All to Front", @selector(arrangeInFront:), @"", NSApp);
	m = top(@"Help"); NSApp.helpMenu = m; it(m, @"Mail Help", @selector(showHelp:), @"?", NSApp);
	return bar;
}
@end

int main(int argc, char **argv) { @autoreleasepool { NSApplication *app = NSApplication.sharedApplication; app.activationPolicy = NSApplicationActivationPolicyRegular; MLController *c = [MLController new]; app.delegate = c; app.servicesProvider = c; [app run]; } return 0; }
