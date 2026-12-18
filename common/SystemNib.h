/* SystemNib.h: windows of a stock Apple app, loaded at run time from the nib in the Mac's own bundle (never copied into a repository), so the layout is the
 * original's by construction.  PearSystemNib(@"/System/Library/CoreServices/BluetoothUIServer.app", @"JustWorksWindowController") returns the top-level objects of
 * the nib (windows, panels, views), or nil when the bundle or the nib is missing (pearOS without Apple files): then the caller draws its own fallback.
 * The nib's File's Owner is a dummy that ignores every outlet and action, so the caller finds controls itself: PearFind(view, [NSButton class], @"Connect").
 * Custom classes of the app that cannot be loaded come in as their superclasses (AppKit logs a warning).  Header-only, static functions.
 * Written for pearOS, BSD-2-Clause. */
#import <Cocoa/Cocoa.h>
#import "PearApple.h"

@interface PearNibOwner : NSObject @end
@implementation PearNibOwner
- (void)setValue: (id)v forUndefinedKey: (NSString *)k {}
- (id)valueForUndefinedKey: (NSString *)k { return nil; }
- (NSMethodSignature *)methodSignatureForSelector: (SEL)s { return [NSMethodSignature signatureWithObjCTypes: "v@:@"]; }
- (void)forwardInvocation: (NSInvocation *)i {}
@end

__attribute__((unused)) static NSArray *PearSystemNib(NSString *bundlePath, NSString *name) {
	if (!PearAppleResources()) return nil;   /* default: our own layout files (PearLayout.h); PEAR_APPLE_RESOURCES=1 loads Apple's nib to compare */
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

/* Our own window with the MEASURED geometry (the frames come from the Mac's nibs, read on the Mac VM; the texts are ours): used where the Mac's bundle is not there.
 * Each line of `spec`:  kind|x,y,w,h|text   in the content view's coordinates (origin at the bottom left, as in the nib).
 * kinds: b button, db default button, l label, lw wrapping label, big large label (bold 28), f field, s secure field, i image (SF symbol name in text), p progress
 * (bar or spinner when w == h; hidden when text is "hidden"), c check box, r radio button, pop pop-up (text = items separated by ;), seg segmented control (text = labels separated by ;). */
__attribute__((unused)) static NSWindow *PearFallbackWindow(NSString *title, NSSize content, NSUInteger style, NSArray<NSString *> *spec) {
	NSWindow *w = [[NSWindow alloc] initWithContentRect: NSMakeRect(0, 0, content.width, content.height) styleMask: style backing: NSBackingStoreBuffered defer: NO];
	w.title = title; w.releasedWhenClosed = NO; NSView *c = w.contentView;
	for (NSString *line in spec) {
		NSArray *p = [line componentsSeparatedByString: @"|"]; if (p.count < 2) continue;
		NSArray *n = [p[1] componentsSeparatedByString: @","]; NSRect f = NSMakeRect([n[0] doubleValue], [n[1] doubleValue], [n[2] doubleValue], [n[3] doubleValue]);
		NSString *k = p[0], *t = p.count > 2 ? p[2] : @""; NSView *v = nil;
		if ([k isEqual: @"b"] || [k isEqual: @"db"]) { NSButton *b = [NSButton buttonWithTitle: t target: nil action: nil]; b.bezelStyle = NSBezelStyleRounded; if ([k isEqual: @"db"]) b.keyEquivalent = @"\r"; v = b; }
		else if ([k isEqual: @"c"]) v = [NSButton checkboxWithTitle: t target: nil action: nil];
		else if ([k isEqual: @"r"]) v = [NSButton radioButtonWithTitle: t target: nil action: nil];
		else if ([k isEqual: @"l"]) v = [NSTextField labelWithString: t];
		else if ([k isEqual: @"lw"]) v = [NSTextField wrappingLabelWithString: t];
		else if ([k isEqual: @"big"]) { NSTextField *l = [NSTextField labelWithString: t]; l.font = [NSFont boldSystemFontOfSize: 28]; l.alignment = NSTextAlignmentCenter; v = l; }
		else if ([k isEqual: @"f"]) v = [[NSTextField alloc] initWithFrame: f];
		else if ([k isEqual: @"s"]) v = [[NSSecureTextField alloc] initWithFrame: f];
		else if ([k isEqual: @"i"]) { NSImageView *i = [[NSImageView alloc] initWithFrame: f]; i.image = [NSImage imageWithSystemSymbolName: t accessibilityDescription: nil]; v = i; }
		else if ([k isEqual: @"p"]) { NSProgressIndicator *pi = [[NSProgressIndicator alloc] initWithFrame: f]; pi.style = f.size.width == f.size.height ? NSProgressIndicatorStyleSpinning : NSProgressIndicatorStyleBar; pi.indeterminate = YES; pi.hidden = [t isEqual: @"hidden"]; v = pi; }
		else if ([k isEqual: @"pop"]) { NSPopUpButton *pb = [[NSPopUpButton alloc] initWithFrame: f pullsDown: NO]; [pb addItemsWithTitles: [t componentsSeparatedByString: @";"]]; v = pb; }
		else if ([k isEqual: @"seg"]) { NSArray *ls = [t componentsSeparatedByString: @";"]; NSSegmentedControl *s = [NSSegmentedControl segmentedControlWithLabels: ls trackingMode: NSSegmentSwitchTrackingMomentary target: nil action: nil]; v = s; }
		if (!v) continue;
		v.frame = f; [c addSubview: v];
	}
	return w;
}
