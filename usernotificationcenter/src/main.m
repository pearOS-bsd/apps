/* UserNotificationCenter (com.apple.UserNotificationCenter 82): the window that shows CFUserNotification alerts for other programs.
 *
 * Measured on the Mac VM (macOS 26.7.2, 2026-12-18; docs development/apps/usernotificationcenter.md):
 *   client (CFUserNotificationCreate / DisplayAlert / DisplayNotice, Apple's CF open source) --Mach message, XML plist-->
 *   com.apple.UNCUserNotification (the daemon /System/Library/CoreServices/uncd) --same plist plus AlertSource-->
 *   com.apple.UNCUserNotificationAgent (this application) --reply on the send-once port of the client-->
 * Message: msgh_id = the CFUserNotification flags (low 3 bits: alert level 0 stop, 1 note, 2 caution, 3 plain; 1<<3 cancel; 1<<4 update;
 * 1<<6 radio buttons; 1<<(16+i) text field i is secure), body = 4 bytes (descriptor count 0) and an XML plist: AlertHeader, AlertMessage,
 * DefaultButtonTitle, AlternateButtonTitle, OtherButtonTitle, TextFieldTitles, TextFieldValues, PopUpTitles, CheckBoxTitles,
 * ProgressIndicatorValue, IconURL, SoundURL, LocalizationURL, AlertTopMost, Token, Timeout, AlertSource.  Reply: msgh_id = response flags (button 0..3,
 * check box i = 1 << (8+i), pop-up n = n << 24), body = descriptor count 0 and a plist with TextFieldValues when there are text fields.
 * The window is an alert panel 260 wide (349 with text fields), level 8, subrole AXSystemDialog; icons: stop, note (CoreTypes), caution
 * (the caution image), plain (this application's icon).  Order in the accessory area: progress, pop-up, text fields, check boxes.
 *
 * This program serves the agent name and, when its job also lists it, the daemon name com.apple.UNCUserNotification (so it can stand in for uncd
 * on pearOS, where there is none).  Not done: the login window instance's differences, UpdateFlag on anything but the texts and the progress value,
 * AlertTopMost over the screen saver, the sound's volume rules.  NoDefaultButtonFlag has no visible effect on the Mac either (measured).
 * Written for pearOS, BSD-2-Clause. */
#import <Cocoa/Cocoa.h>
#include <mach/mach.h>
#include <servers/bootstrap.h>
#include <pthread.h>

enum { kLevelMask = 3, kCancelFlag = 1 << 3, kUpdateFlag = 1 << 4, kRadioFlag = 1 << 6 };
static BOOL gLog;

@interface UNCRequest : NSObject
@property (nonatomic) uint32_t flags;
@property (nonatomic) mach_port_t reply;
@property (nonatomic, strong) NSDictionary *dict;
@property (nonatomic) NSInteger token;
@property (nonatomic) NSTimeInterval timeout;
@property (nonatomic, strong) NSAlert *alert;
@property (nonatomic, strong) NSTimer *timer;
@property (nonatomic, strong) NSArray *fields, *checks;
@property (nonatomic, strong) NSPopUpButton *popup;
@property (nonatomic, strong) NSProgressIndicator *progress;
@property (nonatomic) BOOL answered;
@end
@implementation UNCRequest @end

static void SendReply(UNCRequest *r, uint32_t flags, NSDictionary *dict) {
	if (r.reply == MACH_PORT_NULL || r.answered) return;
	r.answered = YES;
	NSData *pl = dict.count ? [NSPropertyListSerialization dataWithPropertyList: dict format: NSPropertyListXMLFormat_v1_0 options: 0 error: nil] : nil;
	size_t bl = (pl.length + 3) & ~(size_t)3, size = sizeof(mach_msg_header_t) + 4 + bl;
	mach_msg_header_t *m = calloc(1, size);
	m->msgh_bits = MACH_MSGH_BITS(MACH_MSG_TYPE_MOVE_SEND_ONCE, 0);
	m->msgh_size = (mach_msg_size_t)size; m->msgh_remote_port = r.reply; m->msgh_id = (mach_msg_id_t)flags;
	if (pl.length) memcpy((char *)m + sizeof(mach_msg_header_t) + 4, pl.bytes, pl.length);
	kern_return_t kr = mach_msg(m, MACH_SEND_MSG | MACH_SEND_TIMEOUT, (mach_msg_size_t)size, 0, MACH_PORT_NULL, 1000, MACH_PORT_NULL);
	if (gLog) fprintf(stderr, "UNC: reply token %ld flags %#x kr %d\n", (long)r.token, flags, kr);
	free(m); r.reply = MACH_PORT_NULL;
}

@interface UNCServer : NSObject <NSApplicationDelegate>
@property (nonatomic, strong) NSMutableArray<UNCRequest *> *queue;
@property (nonatomic, strong) UNCRequest *current;
@end

@implementation UNCServer
- (instancetype)init { if ((self = [super init])) _queue = [NSMutableArray array]; return self; }

static NSString *Loc(NSBundle *b, id s) {
	if (![s isKindOfClass: [NSString class]]) return nil;
	return b ? [b localizedStringForKey: s value: s table: nil] : s;
}
static NSArray *LocArray(NSBundle *b, id a) {
	if (![a isKindOfClass: [NSArray class]]) return nil;
	NSMutableArray *o = [NSMutableArray array];
	for (id s in a) [o addObject: Loc(b, s) ?: @""];
	return o;
}
static NSBundle *LocBundle(id v) {
	NSURL *u = [v isKindOfClass: [NSURL class]] ? v : ([v isKindOfClass: [NSString class]] && [v length] ? [NSURL URLWithString: v] : nil);
	return u ? [NSBundle bundleWithURL: u] : nil;
}

- (void)enqueue: (UNCRequest *)r {
	if (r.flags & kCancelFlag) {
		UNCRequest *hit = nil;
		for (UNCRequest *q in self.queue) if (q.token == r.token) hit = q;
		if (hit == self.current) { SendReply(hit, 3, nil); [hit.timer invalidate]; [NSApp abortModal]; }
		else if (hit) { [self.queue removeObject: hit]; SendReply(hit, 3, nil); }
		return;
	}
	if (r.flags & kUpdateFlag) {
		for (UNCRequest *q in self.queue) if (q.token == r.token) { [self update: q with: r]; return; }
		return;
	}
	[self.queue addObject: r];
	if (!self.current) [self pump];
}

- (void)update: (UNCRequest *)q with: (UNCRequest *)u {
	NSBundle *lb = LocBundle(u.dict[@"LocalizationURL"] ?: q.dict[@"LocalizationURL"]);
	NSString *h = Loc(lb, u.dict[@"AlertHeader"]), *m = Loc(lb, u.dict[@"AlertMessage"]);
	if (q.alert) { if (h) q.alert.messageText = h; if (m) q.alert.informativeText = m; }
	id pv = u.dict[@"ProgressIndicatorValue"];
	if ([pv isKindOfClass: [NSNumber class]] && q.progress) q.progress.doubleValue = [pv doubleValue];
	if (u.timeout > 0 && q == self.current) { [q.timer invalidate]; q.timer = [self timerFor: q seconds: u.timeout]; }
}

- (NSTimer *)timerFor: (UNCRequest *)r seconds: (NSTimeInterval)s {
	NSTimer *t = [NSTimer timerWithTimeInterval: s repeats: NO block: ^(NSTimer *x) { SendReply(r, 3, nil); [NSApp abortModal]; }];
	[[NSRunLoop currentRunLoop] addTimer: t forMode: NSRunLoopCommonModes];
	return t;
}

- (void)pump {
	if (self.current || !self.queue.count) return;
	UNCRequest *r = self.queue.firstObject; self.current = r;
	[self show: r];
	[self.queue removeObject: r]; self.current = nil;
	dispatch_async(dispatch_get_main_queue(), ^{ [self pump]; });
}

- (void)show: (UNCRequest *)r {
	NSDictionary *d = r.dict;
	NSBundle *lb = LocBundle(d[@"LocalizationURL"]);
	NSAlert *a = [NSAlert new]; r.alert = a;
	a.messageText = Loc(lb, d[@"AlertHeader"]) ?: @"";
	a.informativeText = Loc(lb, d[@"AlertMessage"]) ?: @"";
	NSString *def = Loc(lb, d[@"DefaultButtonTitle"]), *alt = Loc(lb, d[@"AlternateButtonTitle"]), *oth = Loc(lb, d[@"OtherButtonTitle"]);
	if (!def.length && !alt.length && !oth.length) def = @"OK";
	NSMutableArray<NSNumber *> *map = [NSMutableArray array];   /* button index -> response 0, 1, 2 */
	if (def.length) { [a addButtonWithTitle: def]; [map addObject: @0]; }
	if (alt.length) { [a addButtonWithTitle: alt]; [map addObject: @1]; }
	if (oth.length) { [a addButtonWithTitle: oth]; [map addObject: @2]; }
	if (!def.length && map.count) a.buttons.firstObject.keyEquivalent = @"";
	NSImage *icon = nil;
	id iu = d[@"IconURL"]; NSURL *iurl = [iu isKindOfClass: [NSURL class]] ? iu : ([iu isKindOfClass: [NSString class]] ? [NSURL URLWithString: iu] : nil);
	if (iurl) icon = [[NSImage alloc] initWithContentsOfURL: iurl];
	if (!icon) {
		NSString *core = @"/System/Library/CoreServices/CoreTypes.bundle/Contents/Resources/";
		switch (r.flags & kLevelMask) {
		case 0: icon = [[NSImage alloc] initWithContentsOfFile: [core stringByAppendingString: @"AlertStopIcon.icns"]]; break;
		case 1: icon = [[NSImage alloc] initWithContentsOfFile: [core stringByAppendingString: @"AlertNoteIcon.icns"]]; break;
		case 2: icon = [[NSImage alloc] initWithContentsOfFile: [core stringByAppendingString: @"AlertCautionBadgeIcon.icns"]] ?: [NSImage imageNamed: NSImageNameCaution]; break;
		default: icon = NSApp.applicationIconImage; break;
		}
	}
	if (icon) a.icon = icon;

	NSArray *tfTitles = LocArray(lb, d[@"TextFieldTitles"]), *tfValues = d[@"TextFieldValues"], *puTitles = LocArray(lb, d[@"PopUpTitles"]), *cbTitles = LocArray(lb, d[@"CheckBoxTitles"]);
	id pv = d[@"ProgressIndicatorValue"];
	BOOL radio = (r.flags & kRadioFlag) != 0;
	CGFloat W = tfTitles.count ? 317 : 226, y = 0, gap = 4;
	NSMutableArray<NSView *> *rows = [NSMutableArray array];
	if ([pv isKindOfClass: [NSNumber class]]) {
		NSProgressIndicator *p = [[NSProgressIndicator alloc] initWithFrame: NSMakeRect(0, 0, W, 20)];
		p.style = NSProgressIndicatorStyleBar; p.minValue = 0; p.maxValue = 100;
		if ([pv doubleValue] < 0) { p.indeterminate = YES; [p startAnimation: nil]; } else { p.indeterminate = NO; p.doubleValue = [pv doubleValue]; }
		r.progress = p; [rows addObject: p];
	}
	if (puTitles.count) {
		NSPopUpButton *pu = [[NSPopUpButton alloc] initWithFrame: NSMakeRect(0, 0, W, 26) pullsDown: NO];
		[pu addItemsWithTitles: puTitles]; r.popup = pu; [rows addObject: pu];
	}
	NSMutableArray *fields = [NSMutableArray array];
	CGFloat labelW = 0;
	for (NSString *t in tfTitles) { NSTextField *l = [NSTextField labelWithString: t]; [l sizeToFit]; labelW = MAX(labelW, NSWidth(l.frame)); }
	labelW = MAX(labelW, 61);
	for (NSUInteger i = 0; i < tfTitles.count; i++) {
		NSView *row = [[NSView alloc] initWithFrame: NSMakeRect(0, 0, W, 23)];
		NSTextField *l = [NSTextField labelWithString: tfTitles[i]]; l.alignment = NSTextAlignmentRight; l.frame = NSMakeRect(0, 2, labelW, 19);
		BOOL secure = (r.flags & (1u << (16 + i))) != 0;
		NSTextField *f = secure ? [[NSSecureTextField alloc] initWithFrame: NSZeroRect] : [[NSTextField alloc] initWithFrame: NSZeroRect];
		f.frame = NSMakeRect(labelW + 6, 0, W - labelW - 6, 23);
		if (i < tfValues.count && [tfValues[i] isKindOfClass: [NSString class]]) f.stringValue = tfValues[i];
		[row addSubview: l]; [row addSubview: f]; [fields addObject: f]; [rows addObject: row];
	}
	r.fields = fields;
	NSMutableArray *checks = [NSMutableArray array];
	for (NSString *t in cbTitles) {
		NSButton *b = [NSButton checkboxWithTitle: t target: nil action: nil];
		if (radio) b = [NSButton radioButtonWithTitle: t target: self action: @selector(radioPicked:)];
		b.frame = NSMakeRect(0, 0, W, 18); [checks addObject: b]; [rows addObject: b];
	}
	r.checks = checks;
	for (NSView *v in rows) {   /* text fields and pop-ups: small size as on the Mac; check boxes keep the regular text */
		if ([v isKindOfClass: [NSControl class]] && (![v isKindOfClass: [NSButton class]] || [v isKindOfClass: [NSPopUpButton class]])) [(NSControl *)v setControlSize: NSControlSizeSmall];
		for (NSView *s in v.subviews) if ([s isKindOfClass: [NSControl class]]) [(NSControl *)s setControlSize: NSControlSizeSmall];
	}
	if (rows.count) {
		CGFloat H = 0; for (NSView *v in rows) H += NSHeight(v.frame) + (v == rows.firstObject ? 0 : gap);
		NSView *acc = [[NSView alloc] initWithFrame: NSMakeRect(0, 0, W, H)]; y = H;
		for (NSView *v in rows) { y -= NSHeight(v.frame); v.frame = NSMakeRect(NSMinX(v.frame), y, NSWidth(v.frame) ?: W, NSHeight(v.frame)); [acc addSubview: v]; y -= gap; }
		a.accessoryView = acc;
		if (fields.count) a.window.initialFirstResponder = fields.firstObject;
	}
	if ([d[@"AlertTopMost"] boolValue]) a.window.level = NSScreenSaverWindowLevel;
	[a.window setAccessibilitySubrole: NSAccessibilitySystemDialogSubrole];   /* the Mac's alert window is AXSystemDialog */
	id su = d[@"SoundURL"]; NSURL *surl = [su isKindOfClass: [NSURL class]] ? su : ([su isKindOfClass: [NSString class]] ? [NSURL URLWithString: su] : nil);
	if (surl) [[[NSSound alloc] initWithContentsOfURL: surl byReference: YES] play];
	if (r.timeout > 0) r.timer = [self timerFor: r seconds: r.timeout];
	[a layout];
	if (fields.count) [a.window makeFirstResponder: fields.firstObject];
	[NSApp activateIgnoringOtherApps: YES];
	NSModalResponse rc = [a runModal];
	[r.timer invalidate];
	if (r.answered) return;
	NSInteger bi = rc - NSAlertFirstButtonReturn; uint32_t flags = (bi >= 0 && bi < (NSInteger)map.count) ? [map[bi] unsignedIntValue] : 3;
	for (NSUInteger i = 0; i < checks.count; i++) if ([checks[i] state] == NSControlStateValueOn) flags |= 1u << (8 + i);
	if (r.popup) flags |= (uint32_t)r.popup.indexOfSelectedItem << 24;
	NSMutableDictionary *resp = [NSMutableDictionary dictionary];
	if (fields.count) { NSMutableArray *vals = [NSMutableArray array]; for (NSTextField *f in fields) [vals addObject: f.stringValue]; resp[@"TextFieldValues"] = vals; }
	SendReply(r, flags, resp);
}
- (void)radioPicked: (NSButton *)b { for (NSView *v in b.superview.subviews) if ([v isKindOfClass: [NSButton class]] && v != b) [(NSButton *)v setState: NSControlStateValueOff]; }
@end

/* ---- the Mach side: one thread per service name, raw messages as CFUserNotification sends them ---- */
static UNCServer *gServer;
static void *Receive(void *arg) {
	mach_port_t port = (mach_port_t)(uintptr_t)arg;
	const size_t sz = 1 << 17;
	for (;;) {
		mach_msg_header_t *m = calloc(1, sz);
		kern_return_t kr = mach_msg(m, MACH_RCV_MSG | MACH_RCV_LARGE, 0, (mach_msg_size_t)sz, port, MACH_MSG_TIMEOUT_NONE, MACH_PORT_NULL);
		if (kr) { free(m); if (kr == MACH_RCV_PORT_DIED || kr == MACH_RCV_INVALID_NAME) break; continue; }
		UNCRequest *r = [UNCRequest new];
		r.flags = (uint32_t)m->msgh_id;
		if ((MACH_MSGH_BITS_REMOTE(m->msgh_bits) == MACH_MSG_TYPE_PORT_SEND_ONCE) && m->msgh_remote_port != MACH_PORT_NULL) r.reply = m->msgh_remote_port;
		size_t off = sizeof(mach_msg_header_t) + 4;
		if (m->msgh_size > off) {
			NSData *pl = [NSData dataWithBytes: (char *)m + off length: m->msgh_size - off];
			id o = [NSPropertyListSerialization propertyListWithData: pl options: NSPropertyListImmutable format: NULL error: nil];
			if ([o isKindOfClass: [NSDictionary class]]) r.dict = o;
		}
		r.token = [r.dict[@"Token"] integerValue]; r.timeout = [r.dict[@"Timeout"] doubleValue];
		if (gLog) fprintf(stderr, "UNC: request flags %#x token %ld timeout %g reply %u from %s\n", r.flags, (long)r.token, r.timeout, r.reply, [[r.dict[@"AlertSource"] description] UTF8String]);
		free(m);
		if (!r.dict && !(r.flags & kCancelFlag)) { SendReply(r, 3, nil); continue; }
		dispatch_async(dispatch_get_main_queue(), ^{ [gServer enqueue: r]; });
	}
	return NULL;
}

int main(int argc, const char *argv[]) {
	@autoreleasepool {
		gLog = getenv("UNC_LOG") != NULL;
		NSApplication *app = NSApplication.sharedApplication; app.activationPolicy = NSApplicationActivationPolicyAccessory;
		gServer = [UNCServer new]; app.delegate = gServer;
		int served = 0;
		const char *names[] = { "com.apple.UNCUserNotificationAgent", "com.apple.UNCUserNotification" };
		int uncd = argc > 1 && !strcmp(argv[1], "--uncd");   /* also the daemon's name, where the system has no uncd (pearOS) */
		for (int i = 0; i < (uncd ? 2 : 1); i++) {
			const char *name = names[i]; mach_port_t p = MACH_PORT_NULL;
			if (bootstrap_check_in(bootstrap_port, name, &p) != KERN_SUCCESS) continue;
			pthread_t t; pthread_create(&t, NULL, Receive, (void *)(uintptr_t)p); pthread_detach(t); served++;
			if (gLog) fprintf(stderr, "UNC: serving %s\n", name);
		}
		if (!served) { fprintf(stderr, "UserNotificationCenter: no service name in the launchd job (com.apple.UNCUserNotificationAgent)\n"); return 1; }
		[app run];
	}
	return 0;
}
