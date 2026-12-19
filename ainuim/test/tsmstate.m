#import <Cocoa/Cocoa.h>
#include <dlfcn.h>
/* tsmstate: the private state of HIToolbox's TSM in this process, a few seconds after a window with a text view is key:
 * IsTSMContextActive (set by the app activation event), IsTSMFrontProcess, ProcessHasKeyFocus, IsTextInputMenuLoaded.
 * dlsym on the exported names; prints (null) when a name is not exported. */
/* the functions are local to HIToolbox: found by their distance from the exported TSMProcessRawKeyEvent (0x7ff80fd14e8a in the extracted copy of the macOS 26.7.2 dyld cache; the Mac VM and the cache disk of pearOS have the same cache) */
static void Show(const char *n, long addr) { void *base = dlsym(RTLD_DEFAULT, "TSMProcessRawKeyEvent"); if (!base) { fprintf(stderr, "no TSMProcessRawKeyEvent\n"); return; } unsigned char (*f)(void) = (void *)((char *)base + (addr - 0x7ff80fd14e8aL)); fprintf(stderr, "%s() = %d\n", n, (int)f() & 0xff); }
int main(int argc, char **argv) { @autoreleasepool {
	NSApplication *app = [NSApplication sharedApplication]; [app setActivationPolicy:NSApplicationActivationPolicyRegular];
	NSWindow *w = [[NSWindow alloc] initWithContentRect:NSMakeRect(100, 300, 500, 300) styleMask:NSWindowStyleMaskTitled | NSWindowStyleMaskClosable backing:NSBackingStoreBuffered defer:NO];
	NSTextView *tv = [[NSTextView alloc] initWithFrame:NSMakeRect(0, 0, 500, 300)]; [w setContentView:tv]; [w setTitle:@"tsmstate"]; [w makeKeyAndOrderFront:nil]; [w makeFirstResponder:tv]; [app activateIgnoringOtherApps:YES];
	[NSTimer scheduledTimerWithTimeInterval:4.0 repeats:NO block:^(NSTimer *t) {
		fprintf(stderr, "NSApp active %d, key window %d\n", [NSApp isActive], [w isKeyWindow]);
		Show("IsTSMContextActive", 0x7ff80fd147d2L); Show("IsTSMFrontProcess", 0x7ff80fd13f90L); Show("ProcessHasKeyFocus", 0x7ff80fd14801L); Show("IsTextInputMenuLoaded", 0x7ff80fd1e684L); Show("HLTBIsCurrentProcessFrontProcess", 0x7ff80fd31e7dL); Show("HaveOnlyOneKeyboardInputSource", 0x7ff80fe3493cL);
		fprintf(stderr, "done\n"); exit(0); }];
	[app run]; } return 0; }
