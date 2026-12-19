#import <Cocoa/Cocoa.h>
#import <Carbon/Carbon.h>
extern OSStatus TSMProcessRawKeyEvent(EventRef ev);
/* tctx: a window with a text view that logs what the text input machinery of AppKit does (stderr): the input context, its selected source, every key event.
 * Used to see on pearOS whether keys reach the input method (IMK client) at all. */
@interface TV : NSTextView @end
@implementation TV
- (void)keyDown:(NSEvent *)e {
	NSTextInputContext *c = [self inputContext];
	fprintf(stderr, "keyDown '%s' ctx %p src %s\n", [[e characters] UTF8String], c, [[c selectedKeyboardInputSource] UTF8String]);
	if (getenv("TSMRAW")) { EventRef er = (EventRef)[e eventRef]; OSStatus r = er ? TSMProcessRawKeyEvent(er) : -1; fprintf(stderr, "TSMProcessRawKeyEvent(%p) -> %d  (0 = the input method took the key, -9874 = not handled)\n", er, (int)r); }
	[super keyDown:e];
}
- (void)setMarkedText:(id)s selectedRange:(NSRange)r replacementRange:(NSRange)rr { fprintf(stderr, "setMarkedText %s\n", [[s description] UTF8String]); [super setMarkedText:s selectedRange:r replacementRange:rr]; }
- (void)insertText:(id)s replacementRange:(NSRange)rr { fprintf(stderr, "insertText %s\n", [[s description] UTF8String]); [super insertText:s replacementRange:rr]; }
@end
int main(int argc, char **argv) { @autoreleasepool {
	NSApplication *app = [NSApplication sharedApplication]; [app setActivationPolicy:NSApplicationActivationPolicyRegular];
	NSWindow *w = [[NSWindow alloc] initWithContentRect:NSMakeRect(100, 300, 500, 300) styleMask:NSWindowStyleMaskTitled | NSWindowStyleMaskClosable backing:NSBackingStoreBuffered defer:NO];
	TV *tv = [[TV alloc] initWithFrame:NSMakeRect(0, 0, 500, 300)]; [w setContentView:tv]; [w setTitle:@"tctx"]; [w makeKeyAndOrderFront:nil]; [w makeFirstResponder:tv]; [app activateIgnoringOtherApps:YES];
	NSTextInputContext *c = [tv inputContext];
	fprintf(stderr, "tctx: ctx %p selected %s all %s\n", c, [[c selectedKeyboardInputSource] UTF8String], [[[c keyboardInputSources] description] UTF8String]);
	[app run]; } return 0; }
