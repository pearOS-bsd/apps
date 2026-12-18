/* SystemNib.h: windows of a stock Apple app, loaded at run time from the nib in the Mac's own bundle (never copied into a repository), so the layout is the
 * original's by construction.  PearSystemNib(@"/System/Library/CoreServices/BluetoothUIServer.app", @"JustWorksWindowController") returns the top-level objects of
 * the nib (windows, panels, views), or nil when the bundle or the nib is missing (pearOS without Apple files): then the caller draws its own fallback.
 * The nib's File's Owner is a dummy that ignores every outlet and action, so the caller finds controls itself: PearFind(view, [NSButton class], @"Connect").
 * Custom classes of the app that cannot be loaded come in as their superclasses (AppKit logs a warning).  Header-only, static functions.
 * Written for pearOS, BSD-2-Clause. */
#import <Cocoa/Cocoa.h>

@interface PearNibOwner : NSObject @end
@implementation PearNibOwner
- (void)setValue: (id)v forUndefinedKey: (NSString *)k {}
- (id)valueForUndefinedKey: (NSString *)k { return nil; }
- (NSMethodSignature *)methodSignatureForSelector: (SEL)s { return [NSMethodSignature signatureWithObjCTypes: "v@:@"]; }
- (void)forwardInvocation: (NSInvocation *)i {}
@end

__attribute__((unused)) static NSArray *PearSystemNib(NSString *bundlePath, NSString *name) {
	NSBundle *b = [NSBundle bundleWithPath: bundlePath]; if (!b) return nil;
	NSNib *nib = [[NSNib alloc] initWithNibNamed: name bundle: b]; if (!nib) return nil;
	NSArray *objs = nil; PearNibOwner *o = [PearNibOwner new];
	if (![nib instantiateWithOwner: o topLevelObjects: &objs]) return nil;
	return objs;
}
/* the first window of the objects */
__attribute__((unused)) static NSWindow *PearNibWindow(NSArray *objs, NSUInteger n) {
	NSUInteger i = 0; for (id x in objs) if ([x isKindOfClass: [NSWindow class]]) { if (i++ == n) return x; } return nil;
}
/* every subview, depth first */
__attribute__((unused)) static void PearWalk(NSView *v, void (^f)(NSView *)) { f(v); for (NSView *s in [v.subviews copy]) PearWalk(s, f); }
/* the first control of that class whose title or string value equals `text` (nil text: the first of the class) */
__attribute__((unused)) static id PearFind(NSView *root, Class c, NSString *text) {
	__block id hit = nil;
	PearWalk(root, ^(NSView *v) {
		if (hit || ![v isKindOfClass: c]) return;
		NSString *t = [v respondsToSelector: @selector(title)] ? [(id)v title] : nil, *s = [v respondsToSelector: @selector(stringValue)] ? [(id)v stringValue] : nil;
		if (!text || [t isEqual: text] || [s isEqual: text]) hit = v;
	});
	return hit;
}
