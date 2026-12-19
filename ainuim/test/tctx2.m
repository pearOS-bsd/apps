#import <Cocoa/Cocoa.h>
#include <objc/message.h>
#import <Carbon/Carbon.h>
/* tctx2: what does the text input machinery think, without any key from outside?  A text view in a window; after the window is up it prints
 *   - the class chosen by +[IMKClient subclass] and +[IMKInputSession subclass] (HIToolbox: Modern needs imklaunchagent and its plist on disk),
 *   - the input context, its selected source,
 *   - the result of handleEvent: for a synthesised key 'a' (YES = the input method took it), and the text view's marked text,
 *   - the TSM document of the process.
 * One line per fact on stderr. */
@interface TV2 : NSTextView @end
@implementation TV2
- (void)setMarkedText:(id)s selectedRange:(NSRange)r replacementRange:(NSRange)rr { fprintf(stderr, "setMarkedText %s\n", [[s description] UTF8String]); [super setMarkedText:s selectedRange:r replacementRange:rr]; }
- (void)insertText:(id)s replacementRange:(NSRange)rr { fprintf(stderr, "insertText %s\n", [[s description] UTF8String]); [super insertText:s replacementRange:rr]; }
@end
static void Probe(NSWindow *w, TV2 *tv) {
	Class k = NSClassFromString(@"IMKClient"), s = NSClassFromString(@"IMKInputSession");
	fprintf(stderr, "IMKClient class %p, IMKInputSession class %p\n", k, s);
	if (k && [k respondsToSelector:NSSelectorFromString(@"subclass")]) fprintf(stderr, "+[IMKClient subclass] = %s\n", [NSStringFromClass(((Class (*)(id, SEL))objc_msgSend)(k, NSSelectorFromString(@"subclass"))) UTF8String]);
	if (s && [s respondsToSelector:NSSelectorFromString(@"subclass")]) fprintf(stderr, "+[IMKInputSession subclass] = %s\n", [NSStringFromClass(((Class (*)(id, SEL))objc_msgSend)(s, NSSelectorFromString(@"subclass"))) UTF8String]);
	{	/* HIToolbox decides "is the TSM front process" from the Process Manager (HLTBIsCurrentProcessFrontProcess): ask the same API */
		ProcessSerialNumber front = { 0, 0 }, cur = { 0, 0 }; Boolean same = false;
		OSStatus e1 = GetFrontProcess(&front), e2 = GetCurrentProcess(&cur), e3 = SameProcess(&front, &cur, &same);
		fprintf(stderr, "GetFrontProcess %d (%u,%u)  GetCurrentProcess %d (%u,%u)  SameProcess %d -> %d   NSApp active %d  frontmost app %s\n", (int)e1, (unsigned)front.highLongOfPSN, (unsigned)front.lowLongOfPSN, (int)e2, (unsigned)cur.highLongOfPSN, (unsigned)cur.lowLongOfPSN, (int)e3, same, [NSApp isActive], [[[[NSWorkspace sharedWorkspace] frontmostApplication] localizedName] UTF8String]);
	}
	NSTextInputContext *c = [tv inputContext];
	fprintf(stderr, "ctx %p selected %s\n", c, [[c selectedKeyboardInputSource] UTF8String]);
	[c activate];
	static const unsigned short codes[26] = { 0, 11, 8, 2, 14, 3, 5, 4, 34, 38, 40, 37, 46, 45, 31, 35, 12, 15, 1, 17, 32, 9, 13, 7, 16, 6 };
	NSString *keys = getenv("KEYS") ? @(getenv("KEYS")) : @"as ik ow ";
	for (NSUInteger i = 0; i < keys.length; i++) {
		NSString *ch = [keys substringWithRange:NSMakeRange(i, 1)]; unichar u = [ch characterAtIndex:0]; unsigned short kc = (u >= 'a' && u <= 'z') ? codes[u - 'a'] : 49;
		NSEvent *e = [NSEvent keyEventWithType:NSEventTypeKeyDown location:NSZeroPoint modifierFlags:0 timestamp:0 windowNumber:[w windowNumber] context:nil characters:ch charactersIgnoringModifiers:ch isARepeat:NO keyCode:kc];
		BOOL handled = [c handleEvent:e]; CFRunLoopRunInMode(kCFRunLoopDefaultMode, 0.4, false);
		fprintf(stderr, "handleEvent '%s' -> %d hasMarkedText %d string '%s'\n", [ch UTF8String], handled, [tv hasMarkedText], [[tv string] UTF8String]);
	}
	[c deactivate];
	fprintf(stderr, "probe done\n");
}
int main(int argc, char **argv) { @autoreleasepool {
	NSApplication *app = [NSApplication sharedApplication]; [app setActivationPolicy:NSApplicationActivationPolicyRegular];
	NSWindow *w = [[NSWindow alloc] initWithContentRect:NSMakeRect(100, 300, 500, 300) styleMask:NSWindowStyleMaskTitled | NSWindowStyleMaskClosable backing:NSBackingStoreBuffered defer:NO];
	TV2 *tv = [[TV2 alloc] initWithFrame:NSMakeRect(0, 0, 500, 300)]; [w setContentView:tv]; [w setTitle:@"tctx2"]; [w makeKeyAndOrderFront:nil]; [w makeFirstResponder:tv]; [app activateIgnoringOtherApps:YES];
	[NSTimer scheduledTimerWithTimeInterval:3.0 repeats:NO block:^(NSTimer *t) { Probe(w, tv); }];
	[NSTimer scheduledTimerWithTimeInterval:12.0 repeats:NO block:^(NSTimer *t) { exit(0); }];
	[app run]; } return 0; }
