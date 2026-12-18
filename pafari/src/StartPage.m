/* The Start Page of a new tab, as Safari 26 draws it on a profile with no history and no services (measured on the Mac VM, 2026-12-17):
 * the Start Page card (onboarding for "Customize Start Page"), Favorites (the Favorites folder of Bookmarks.plist, letter tiles: the site icons are fetched from
 * the web and cached by Safari, none exist offline), Privacy Report (the empty "no trackers" state), and the Edit button.  Sections that need a service we do
 * not have (iCloud Tabs, Siri Suggestions, Shared with You) are not drawn, as on a Mac that is signed out and has them off.  Written for pearOS, BSD-2-Clause. */
#import "Pafari.h"
#include <objc/runtime.h>

static NSColor *Dyn(CGFloat lw, CGFloat la, CGFloat dw, CGFloat da) {
	return [NSColor colorWithName: nil dynamicProvider: ^NSColor *(NSAppearance *a) {
		BOOL dark = [a bestMatchFromAppearancesWithNames: @[NSAppearanceNameAqua, NSAppearanceNameDarkAqua]] == NSAppearanceNameDarkAqua;
		return dark ? [NSColor colorWithWhite: dw alpha: da] : [NSColor colorWithWhite: lw alpha: la];
	}];
}

@interface PFlipView : NSView @end
@implementation PFlipView - (BOOL)isFlipped { return YES; } @end

/* a favorite tile: rounded letter tile and the site name under it */
@interface PTile : NSView
@property (copy) NSString *name; @property (copy) NSURL *url; @property (copy) void (^click)(NSURL *, BOOL);
@end
@implementation PTile {
	BOOL _down;
}
- (BOOL)isFlipped { return YES; }
- (void)drawRect: (NSRect)r {
	static NSArray<NSColor *> *pal; if (!pal) pal = @[[NSColor colorWithSRGBRed: .13 green: .52 blue: .96 alpha: 1], [NSColor colorWithSRGBRed: .0 green: .47 blue: .68 alpha: 1], [NSColor colorWithSRGBRed: .38 green: .38 blue: .38 alpha: 1], [NSColor colorWithSRGBRed: .95 green: .45 blue: .15 alpha: 1], [NSColor colorWithSRGBRed: .45 green: .30 blue: .85 alpha: 1], [NSColor colorWithSRGBRed: .15 green: .68 blue: .45 alpha: 1]];
	NSRect t = NSMakeRect(0, 0, 74, 74); NSBezierPath *p = [NSBezierPath bezierPathWithRoundedRect: NSInsetRect(t, 1, 1) xRadius: 17 yRadius: 17];
	NSString *h = self.url.host ?: self.name; NSUInteger hash = 5381; for (NSUInteger i = 0; i < h.length; i++) hash = hash * 33 + [h characterAtIndex: i];
	[[pal[hash % pal.count] colorWithAlphaComponent: _down ? .7 : 1] setFill]; [p fill];
	NSString *L = self.name.length ? [[self.name substringToIndex: 1] uppercaseString] : @"";
	NSDictionary *a = @{NSFontAttributeName: [NSFont systemFontOfSize: 40 weight: NSFontWeightRegular], NSForegroundColorAttributeName: NSColor.whiteColor}; NSSize s = [L sizeWithAttributes: a];
	[L drawAtPoint: NSMakePoint((74 - s.width) / 2, (74 - s.height) / 2) withAttributes: a];
	NSMutableParagraphStyle *ps = [NSMutableParagraphStyle new]; ps.alignment = NSTextAlignmentCenter; ps.lineBreakMode = NSLineBreakByWordWrapping;
	[self.name drawInRect: NSMakeRect(-2, 79, 78, 30) withAttributes: @{NSFontAttributeName: [NSFont systemFontOfSize: 11], NSForegroundColorAttributeName: Dyn(.15, .85, .95, .85), NSParagraphStyleAttributeName: ps}];
}
- (void)mouseDown: (NSEvent *)e { _down = YES; [self setNeedsDisplay: YES]; }
- (void)mouseUp: (NSEvent *)e { _down = NO; [self setNeedsDisplay: YES]; if (NSPointInRect([self convertPoint: e.locationInWindow fromView: nil], self.bounds) && self.click) self.click(self.url, (e.modifierFlags & NSEventModifierFlagCommand) != 0); }
- (void)resetCursorRects { [self addCursorRect: self.bounds cursor: NSCursor.pointingHandCursor]; }
@end

/* the green shield of the Privacy Report (our own drawing) */
@interface PShield : NSView @end
@implementation PShield
- (BOOL)isFlipped { return YES; }
- (void)drawRect: (NSRect)r {
	NSBezierPath *p = [NSBezierPath bezierPath]; CGFloat w = NSWidth(self.bounds), h = NSHeight(self.bounds);
	[p moveToPoint: NSMakePoint(w / 2, 0)]; [p curveToPoint: NSMakePoint(w, h * .16) controlPoint1: NSMakePoint(w * .72, h * .13) controlPoint2: NSMakePoint(w * .9, h * .1)];
	[p lineToPoint: NSMakePoint(w, h * .5)]; [p curveToPoint: NSMakePoint(w / 2, h) controlPoint1: NSMakePoint(w, h * .78) controlPoint2: NSMakePoint(w * .72, h * .93)];
	[p curveToPoint: NSMakePoint(0, h * .5) controlPoint1: NSMakePoint(w * .28, h * .93) controlPoint2: NSMakePoint(0, h * .78)]; [p lineToPoint: NSMakePoint(0, h * .16)];
	[p curveToPoint: NSMakePoint(w / 2, 0) controlPoint1: NSMakePoint(w * .1, h * .1) controlPoint2: NSMakePoint(w * .28, h * .13)]; [p closePath];
	[[[NSGradient alloc] initWithStartingColor: [NSColor colorWithSRGBRed: .45 green: .85 blue: .35 alpha: 1] endingColor: [NSColor colorWithSRGBRed: .1 green: .7 blue: .35 alpha: 1]] drawInBezierPath: p angle: 90];
	NSBezierPath *left = [NSBezierPath bezierPath]; [left moveToPoint: NSMakePoint(w / 2, h * .08)]; [left lineToPoint: NSMakePoint(w / 2, h * .92)]; [left lineToPoint: NSMakePoint(w * .1, h * .6)]; [left lineToPoint: NSMakePoint(w * .06, h * .2)]; [left closePath];
	[[NSColor colorWithWhite: 1 alpha: .22] setFill]; [left fill];
}
@end

/* the illustration of the Start Page card: three stacked cards (our own drawing) */
@interface PStack : NSView @end
@implementation PStack
- (BOOL)isFlipped { return YES; }
- (void)drawRect: (NSRect)r {
	NSArray *cols = @[@[[NSColor colorWithSRGBRed: .86 green: .55 blue: .55 alpha: 1], [NSColor colorWithSRGBRed: .93 green: .68 blue: .55 alpha: 1]], @[[NSColor colorWithSRGBRed: .72 green: .55 blue: .75 alpha: 1], [NSColor colorWithSRGBRed: .55 green: .6 blue: .85 alpha: 1]], @[[NSColor colorWithSRGBRed: .45 green: .55 blue: .85 alpha: 1], [NSColor colorWithSRGBRed: .35 green: .7 blue: .75 alpha: 1]]];
	for (int i = 0; i < 3; i++) {
		NSRect c = NSMakeRect(60 - i * 20, 4 + i * 12, 140 + i * 5, 88 + i * 6);
		NSBezierPath *p = [NSBezierPath bezierPathWithRoundedRect: c xRadius: 8 yRadius: 8]; [[[NSGradient alloc] initWithStartingColor: cols[i][0] endingColor: cols[i][1]] drawInBezierPath: p angle: 300];
	}
	NSDictionary *a = @{NSFontAttributeName: [NSFont systemFontOfSize: 9 weight: NSFontWeightSemibold], NSForegroundColorAttributeName: NSColor.whiteColor};
	[@"Favorites" drawAtPoint: NSMakePoint(40, 40) withAttributes: a]; [@"Suggestions" drawAtPoint: NSMakePoint(40, 70) withAttributes: a];
	[[NSColor colorWithWhite: 1 alpha: .35] setFill]; for (int i = 0; i < 7; i++) [[NSBezierPath bezierPathWithRoundedRect: NSMakeRect(40 + i * 14, 54, 10, 10) xRadius: 2 yRadius: 2] fill];
	for (int i = 0; i < 4; i++) [[NSBezierPath bezierPathWithRoundedRect: NSMakeRect(40 + i * 28, 86, 24, 24) xRadius: 3 yRadius: 3] fill];
}
@end

/* a rounded translucent card */
@interface PCard : NSView @end
@implementation PCard
- (BOOL)isFlipped { return YES; }
- (void)drawRect: (NSRect)r { [Dyn(1, .55, 1, .08) setFill]; [[NSBezierPath bezierPathWithRoundedRect: self.bounds xRadius: 26 yRadius: 26] fill]; }
@end

@implementation PStartPage {
	NSScrollView *_scroll; PFlipView *_doc; NSButton *_edit; BOOL _priv; NSPopover *_pop;
}
- (instancetype)initWithFrame: (NSRect)f priv: (BOOL)priv {
	if (!(self = [super initWithFrame: f])) return nil;
	_priv = priv; self.wantsLayer = YES;
	_scroll = [[NSScrollView alloc] initWithFrame: self.bounds]; _scroll.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable; _scroll.drawsBackground = NO; _scroll.hasVerticalScroller = YES; _scroll.scrollerStyle = NSScrollerStyleOverlay; [self addSubview: _scroll];
	_doc = [[PFlipView alloc] initWithFrame: NSMakeRect(0, 0, f.size.width, 1000)]; _scroll.documentView = _doc;
	_edit = [NSButton buttonWithTitle: @"Edit" target: self action: @selector(showCustomize:)]; _edit.bezelStyle = NSBezelStyleRounded; _edit.controlSize = NSControlSizeRegular;
	_edit.frame = NSMakeRect(f.size.width - 70, f.size.height - 41, 56, 24); _edit.autoresizingMask = NSViewMinXMargin | NSViewMaxYMargin | NSViewMinYMargin; _edit.toolTip = @"Customize Start Page"; [self addSubview: _edit];
	if (priv) _edit.hidden = YES;
	[self reload]; return self;
}
- (BOOL)isFlipped { return YES; }
- (void)resizeSubviewsWithOldSize: (NSSize)o { [super resizeSubviewsWithOldSize: o]; [self layoutColumn]; }
- (void)layoutColumn {
	CGFloat w = NSWidth(self.bounds), cw = 728, x0 = MAX(20, (w - cw) / 2);
	for (NSView *v in _doc.subviews) { NSRect fr = v.frame; fr.origin.x = x0 + [objc_getAssociatedObject(v, "dx") doubleValue]; v.frame = fr; }
	_doc.frame = NSMakeRect(0, 0, w, NSHeight(_doc.frame));
}
- (void)place: (NSView *)v x: (CGFloat)dx y: (CGFloat)y { objc_setAssociatedObject(v, "dx", @(dx), OBJC_ASSOCIATION_RETAIN); NSRect f = v.frame; f.origin = NSMakePoint(dx, y); v.frame = f; [_doc addSubview: v]; }
- (NSTextField *)label: (NSString *)t size: (CGFloat)sz weight: (NSFontWeight)wt color: (NSColor *)c {
	NSTextField *l = [NSTextField labelWithString: t]; l.font = [NSFont systemFontOfSize: sz weight: wt]; l.textColor = c; [l sizeToFit]; return l;
}
- (void)reload {
	for (NSView *v in [_doc.subviews copy]) [v removeFromSuperview];
	if (_priv) { [self buildPrivate]; return; }
	NSDictionary *prefs = [PPrefs() dictionaryForKey: @"PafariStartPageHidden"];   /* (own key until StartPageSections is decoded) */
	(void)prefs;
	CGFloat y = 64;
	if (![PPrefs() boolForKey: @"PafariStartPageOnboardingClosed"]) {
		PCard *c = [[PCard alloc] initWithFrame: NSMakeRect(0, 0, 728, 170)];
		NSButton *x = [NSButton buttonWithImage: PSym(@"xmark.circle.fill", @"Close") target: self action: @selector(closeOnboarding:)]; x.bordered = NO; x.frame = NSMakeRect(15, 15, 18, 18); x.contentTintColor = NSColor.labelColor; [c addSubview: x];
		PStack *st = [[PStack alloc] initWithFrame: NSMakeRect(106, 19, 202, 132)]; [c addSubview: st];
		NSTextField *h = [self label: @"Start Page" size: 22 weight: NSFontWeightSemibold color: Dyn(.2, .85, .95, .85)]; h.frame = NSMakeRect(334, 27, 300, 28); [c addSubview: h];
		NSTextField *b = [NSTextField wrappingLabelWithString: @"Customize your wallpaper and sections that appear when creating new tabs."]; b.font = [NSFont systemFontOfSize: 13]; b.textColor = NSColor.secondaryLabelColor; b.frame = NSMakeRect(334, 67, 289, 36); [c addSubview: b];
		NSButton *cb = [NSButton buttonWithTitle: @"Customize Start Page" target: self action: @selector(showCustomize:)]; cb.bezelStyle = NSBezelStyleRounded; cb.controlSize = NSControlSizeLarge; cb.bezelColor = NSColor.controlAccentColor; cb.frame = NSMakeRect(334, 113, 162, 30); [c addSubview: cb];
		[self place: c x: 0 y: y]; y += 170 + 36;
	}
	NSArray *fav = PBookmarks.shared.favorites;
	if (fav.count) {
		NSTextField *h = [self label: @"Favorites" size: 22 weight: NSFontWeightBold color: Dyn(.2, .75, .95, .75)]; h.frame = NSMakeRect(0, 0, 200, 28); [self place: h x: 0 y: y]; y += 43;
		__weak PStartPage *ws = self; int i = 0;
		for (NSDictionary *f in fav) {
			if (![f[@"URLString"] length]) continue;
			PTile *t = [[PTile alloc] initWithFrame: NSMakeRect(0, 0, 74, 110)]; t.name = [PBookmarks titleOf: f]; t.url = [NSURL URLWithString: f[@"URLString"]]; t.click = ^(NSURL *u, BOOL nt) { if (ws.openURL) ws.openURL(u, nt); };
			[self place: t x: 94 * (i % 8) - 1 y: y + 131 * (i / 8)]; i++;
		}
		y += 131 * ((i + 7) / 8) + 24;
	}
	NSTextField *ph = [self label: @"Privacy Report" size: 22 weight: NSFontWeightBold color: Dyn(.2, .75, .95, .75)]; ph.frame = NSMakeRect(0, 0, 220, 28); [self place: ph x: 0 y: y]; y += 43;
	PCard *pc = [[PCard alloc] initWithFrame: NSMakeRect(0, 0, 728, 260)];
	PShield *sh = [[PShield alloc] initWithFrame: NSMakeRect(45, 41, 42, 48)]; [pc addSubview: sh];
	NSTextField *pt = [NSTextField wrappingLabelWithString: @"Safari has not encountered any trackers in the last thirty days. Safari can hide your IP address from known trackers."]; pt.font = [NSFont systemFontOfSize: 16]; pt.textColor = NSColor.labelColor; pt.frame = NSMakeRect(39, 109, 650, 42); [pc addSubview: pt];
	NSButton *more = [NSButton buttonWithTitle: @"Show More" target: self action: @selector(showMore:)]; more.bordered = NO; more.contentTintColor = NSColor.controlAccentColor; more.font = [NSFont systemFontOfSize: 13]; more.frame = NSMakeRect(39, 221, 74, 20); [pc addSubview: more];
	[self place: pc x: 0 y: y]; y += 260 + 90;
	_doc.frame = NSMakeRect(0, 0, NSWidth(self.bounds), y); [self layoutColumn];
}
- (void)buildPrivate { _doc.frame = NSMakeRect(0, 0, NSWidth(self.bounds), 400); }
- (void)showMore: (id)s { /* the longer Privacy Report (trackers by site): empty, as Safari with no trackers seen */ }
- (void)closeOnboarding: (id)s { [PPrefs() setBool: YES forKey: @"PafariStartPageOnboardingClosed"]; [self reload]; }
- (void)showCustomize: (id)sender { /* the Customize popover: filled in when its content was measured */ }
@end
