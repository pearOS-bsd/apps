#import <Cocoa/Cocoa.h>
#import <Carbon/Carbon.h>
#include <dlfcn.h>
#include <unistd.h>
/* tsmact: why does TSM not become active?  A window with a text view; logs (stderr)
 *  - every event AppKit gets in -sendEvent: (type, subtype), so the AppKit-defined activation event (13 / 1) shows when it arrives,
 *  - the Carbon events kEventAppActivated / kEventAppDeactivated seen by an application event handler,
 *  - GetFrontProcess / SameProcess with the current process (what TSMAppActivationHandler asks), and HIToolbox's private TSM state a few times.
 * TSMSIM=1: after 3 s call HIToolbox's TSMSimulateAppActivated itself (private, found by its distance from the exported TSMProcessRawKeyEvent). */
static const long kBase = 0x7ff80fd14e8aL;	/* TSMProcessRawKeyEvent in the extracted macOS 26.7.2 cache */
static unsigned char CallB(const char *n, long addr) { void *b = dlsym(RTLD_DEFAULT, "TSMProcessRawKeyEvent"); unsigned char (*f)(void) = (void *)((char *)b + (addr - kBase)); (void)n; return f() & 0xff; }
static void State(const char *why) {
	ProcessSerialNumber f = { 0, 0 }, c = { 0, 0 }; Boolean same = 0; OSErr e1 = GetFrontProcess(&f); OSErr e2 = GetCurrentProcess(&c); OSErr e3 = SameProcess(&f, &c, &same);
	{ int (*kf)(ProcessSerialNumber *, unsigned char *) = dlsym(RTLD_DEFAULT, "SLPSGetKeyFocusProcess"); unsigned char (*eq)(ProcessSerialNumber *, ProcessSerialNumber *) = dlsym(RTLD_DEFAULT, "SLPSEqualProcess");
	ProcessSerialNumber k = { 7, 7 }, cur2 = { 0, 2 }; unsigned char dflt = 9, same2 = 9; int e = kf ? kf(&k, &dflt) : -1; int e2 = 0; same2 = eq ? eq(&k, &cur2) : 99;
	fprintf(stderr, "  SLPSGetKeyFocusProcess -> %d psn %u/%u flag %d; SLPSEqualProcess(kf, kCurrentProcess) -> %d same %d; CurrentProcessHasKeyFocus %d\n", e, (unsigned)k.highLongOfPSN, (unsigned)k.lowLongOfPSN, dflt, e2, same2, CallB("kf", 0x7ff80fd16eaaL)); }
	fprintf(stderr, "pid %d ", (int)getpid()); fprintf(stderr, "[%s] front %u/%u (%d) cur %u/%u (%d) same %d (%d); IsTSMContextActive %d ProcessHasKeyFocus %d IsTSMFrontProcess %d NSApp active %d\n", why, (unsigned)f.highLongOfPSN, (unsigned)f.lowLongOfPSN, e1, (unsigned)c.highLongOfPSN, (unsigned)c.lowLongOfPSN, e2, same, e3,
		CallB("a", 0x7ff80fd147d2L), CallB("b", 0x7ff80fd14801L), CallB("c", 0x7ff80fd13f90L), [NSApp isActive]); }
static OSStatus Handler(EventHandlerCallRef next, EventRef ev, void *ud) { fprintf(stderr, "Carbon event class %08x kind %u (%s)\n", (unsigned)GetEventClass(ev), (unsigned)GetEventKind(ev), GetEventKind(ev) == 1 ? "AppActivated" : GetEventKind(ev) == 2 ? "AppDeactivated" : "other"); State("in handler"); return eventNotHandledErr; }
@interface App : NSApplication @end
@implementation App
- (void)sendEvent:(NSEvent *)e { if ([e type] != NSEventTypeMouseMoved) fprintf(stderr, "sendEvent type %d subtype %d\n", (int)[e type], (int)[e subtype]); [super sendEvent:e]; }
@end
@interface TV : NSTextView @end
@implementation TV
- (void)setMarkedText:(id)s selectedRange:(NSRange)r replacementRange:(NSRange)rr { fprintf(stderr, "setMarkedText %s\n", [[s description] UTF8String]); [super setMarkedText:s selectedRange:r replacementRange:rr]; }
- (void)insertText:(id)s replacementRange:(NSRange)rr { fprintf(stderr, "insertText %s\n", [[s description] UTF8String]); [super insertText:s replacementRange:rr]; }
@end
int main(int argc, char **argv) { @autoreleasepool {
	NSApplication *app = [App sharedApplication]; [app setActivationPolicy:NSApplicationActivationPolicyRegular];
	EventTypeSpec ts[2] = { { kEventClassApplication, kEventAppActivated }, { kEventClassApplication, kEventAppDeactivated } };
	OSStatus ih = InstallApplicationEventHandler(NewEventHandlerUPP(Handler), 2, ts, NULL, NULL); fprintf(stderr, "InstallApplicationEventHandler %d\n", (int)ih);
	NSWindow *w = [[NSWindow alloc] initWithContentRect:NSMakeRect(100, 300, 500, 300) styleMask:NSWindowStyleMaskTitled | NSWindowStyleMaskClosable backing:NSBackingStoreBuffered defer:NO];
	TV *tv = [[TV alloc] initWithFrame:NSMakeRect(0, 0, 500, 300)]; [w setContentView:tv]; [w setTitle:@"tsmact"]; [w makeKeyAndOrderFront:nil]; [w makeFirstResponder:tv]; [app activateIgnoringOtherApps:YES];
	{ void *b = dlsym(RTLD_DEFAULT, "TSMProcessRawKeyEvent"); long slots[] = { 0x7ff84000d540L, 0x7ff84000d550L, 0x7ff84000b7b8L }; for (int i = 0; i < 3; i++) { void **p = (void **)((char *)b + (slots[i] - kBase)); Dl_info di; memset(&di, 0, sizeof di); dladdr(*p, &di); fprintf(stderr, "import slot %lx -> %p %s\n", slots[i], *p, di.dli_sname ? di.dli_sname : "?"); } }
	State("start");
	for (int i = 1; i <= 6; i++) [NSTimer scheduledTimerWithTimeInterval:i * 1.5 repeats:NO block:^(NSTimer *t) { State("timer"); }];
	if (getenv("TSMSIM")) [NSTimer scheduledTimerWithTimeInterval:3.0 repeats:NO block:^(NSTimer *t) { fprintf(stderr, "calling TSMSimulateAppActivated\n"); CallB("sim", 0x7ff80fd1aee9L); State("after sim"); }];
	[app run]; } return 0; }
