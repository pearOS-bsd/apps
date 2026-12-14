/* The status items of the other applications.  On macOS 26 an application's NSStatusItem is a FrontBoard scene that AppKit sends to the BoardServices domain
 * "com.apple.controlcenter" (Mach name com.apple.controlcenter.statusitems, Info.plist BSServiceDomains of ControlCenter.app, copied in ours); ControlCenter
 * takes it with AppKit's NSStatusItemHostListener (default local service "com.apple.controlcenter"), activates each NSStatusItemHost and makes its status
 * item, which shows the client's replicant (NSStatusItemHostingView).  Evidence: docs/development/CONTROLCENTER-REPLACEMENT.md "Other applications' items".
 * Our own code (BSD-2-Clause). */
#import "CCAppStatusItems.h"
#import <objc/message.h>
#ifdef __arm64__	/* arm64 has no _stret entry: structures come back through objc_msgSend (the CI runner builds for arm64) */
#define objc_msgSend_stret objc_msgSend
#endif
#import <objc/runtime.h>
#import <unistd.h>

@interface CCAppStatusItems : NSObject
@property (strong) id listener;
@property (strong) NSMutableArray *hosts, *items;
@end

@implementation CCAppStatusItems
- (void)start
{
	Class L = NSClassFromString(@"NSStatusItemHostListener");
	if (!L) { fprintf(stderr, "CC: no NSStatusItemHostListener: the other applications' status items are not shown\n"); return; }
	self.hosts = [NSMutableArray array]; self.items = [NSMutableArray array];
	self.listener = ((id (*)(id, SEL))objc_msgSend)([L alloc], sel_registerName("init"));
	((void (*)(id, SEL, id))objc_msgSend)(self.listener, sel_registerName("activateWithDelegate:"), self);
	if ((getenv("CC_SI_LOG") || access("/tmp/cc_si_log", 0) == 0)) fprintf(stderr, "CC: status-item listener %s (service %s)\n", [[self.listener description] UTF8String], [[[self.listener valueForKey: @"localServiceIdentifier"] description] UTF8String]);
}
- (void)statusItemListener:(id)l addedStatusItemHost:(id)h
{
	(void)l;
	[self.hosts addObject: h];
	((void (*)(id, SEL, id))objc_msgSend)(h, sel_registerName("activateWithDelegate:"), self);
	id item = ((id (*)(id, SEL))objc_msgSend)(h, sel_registerName("createStatusItem"));
	if (item) [self.items addObject: item];
	if (item && (getenv("CC_SI_LOG") || access("/tmp/cc_si_log", 0) == 0)) {
		id w = [[item valueForKey: @"button"] valueForKey: @"window"];
		NSRect fr = w ? ((NSRect (*)(id, SEL))objc_msgSend_stret)(w, sel_registerName("frame"))	/* a 32-byte struct: returned through memory on x86_64 */ : NSZeroRect;
		id pr = nil; @try { pr = [item valueForKey: @"_priority"]; } @catch (id e) { (void)e; }
		fprintf(stderr, "CC: item window %ld frame %.0f,%.0f %.0fx%.0f priority %s length %.0f\n", w ? (long)((NSInteger (*)(id, SEL))objc_msgSend)(w, sel_registerName("windowNumber")) : -1L, fr.origin.x, fr.origin.y, fr.size.width, fr.size.height, [[pr description] UTF8String], ((CGFloat (*)(id, SEL))objc_msgSend)(item, sel_registerName("length")));
	}
	if ((getenv("CC_SI_LOG") || access("/tmp/cc_si_log", 0) == 0)) fprintf(stderr, "CC: status item of %s (pid %d): %s\n", [[h valueForKey: @"bundleIdentifier"] UTF8String], [[h valueForKey: @"pid"] intValue], [[item description] UTF8String]);
}
- (void)didInvalidateStatusItemHost:(id)h
{
	NSUInteger i = [self.hosts indexOfObjectIdenticalTo: h];
	if (i == NSNotFound) return;
	if (i < self.items.count) { id item = self.items[i]; Class B = NSClassFromString(@"NSStatusBar"); id bar = ((id (*)(id, SEL))objc_msgSend)(B, sel_registerName("systemStatusBar")); ((void (*)(id, SEL, id))objc_msgSend)(bar, sel_registerName("removeStatusItem:"), item); [self.items removeObjectAtIndex: i]; }
	[self.hosts removeObjectAtIndex: i];
}
- (void)clearPersistentStateForHost:(id)h { (void)h; }
- (void)didNavigateLeftForHost:(id)h { (void)h; }
- (void)didNavigateRightForHost:(id)h { (void)h; }
- (void)didCancelNavigationForHost:(id)h timestamp:(double)t { (void)h; (void)t; }
- (void)didRequestNavigationForHost:(id)h { (void)h; }
- (void)willBeginDecodingClientState:(id)h { (void)h; }
- (void)didCompleteDecodingClientState:(id)h { (void)h; }
@end

/* libsystem_trace's hook (private, used by test tools): every os_log message of the process; with /tmp/cc_os_log the messages of FrontBoard, BoardServices,
 * RunningBoardServices and AppKit go to stderr (pearOS has no logd: this is how the scene hosting is followed) */
extern void *os_log_set_hook(uint8_t level, void (^hook)(uint8_t type, void *msg));
extern char *os_log_copy_message_string(void *msg);

void CCAppStatusItemsStart(void)
{
	if (access("/tmp/cc_os_log", 0) == 0) os_log_set_hook(2, ^(uint8_t t, void *m) { char *x = os_log_copy_message_string(m); if (x) { fprintf(stderr, "oslog[%u]: %s\n", t, x); free(x); } });
	static CCAppStatusItems *s;
	if (access("/tmp/cc_si_log", 0) == 0) fprintf(stderr, "CC: starting the status-item host\n");
	s = [CCAppStatusItems new];
	[s start];
}
