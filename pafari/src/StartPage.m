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


#pragma mark Sections (the preference StartPageSections: an NSKeyedArchiver array of WBSStartPageSectionDescriptor {Identifier, IsEnabled}, as Safari writes it)
@interface WBSStartPageSectionDescriptor : NSObject <NSSecureCoding>
@property (copy) NSString *Identifier; @property BOOL IsEnabled;
@end
@implementation WBSStartPageSectionDescriptor
+ (BOOL)supportsSecureCoding { return YES; }
- (void)encodeWithCoder: (NSCoder *)c { [c encodeObject: self.Identifier forKey: @"Identifier"]; [c encodeBool: self.IsEnabled forKey: @"IsEnabled"]; }
- (instancetype)initWithCoder: (NSCoder *)c { if ((self = [super init])) { _Identifier = [c decodeObjectOfClass: NSString.class forKey: @"Identifier"]; _IsEnabled = [c decodeBoolForKey: @"IsEnabled"]; } return self; }
@end

static NSArray<WBSStartPageSectionDescriptor *> *Sections(void) {
	NSData *d = [PPrefs() dataForKey: @"StartPageSections"]; NSArray *a = nil;
	if (d) a = [NSKeyedUnarchiver unarchivedObjectOfClasses: [NSSet setWithObjects: NSArray.class, WBSStartPageSectionDescriptor.class, nil] fromData: d error: nil];
	if (a.count) return a;
	/* the defaults of a new profile (read from the original's preferences on the Mac VM) */
	NSMutableArray *r = [NSMutableArray array];
	for (NSArray *s in @[@[@"favoritesItemIdentifier", @YES], @[@"suggestionsItemIdentifier", @NO], @[@"frequentlyVisitedItemIdentifier", @YES], @[@"highlightsItemIdentifier", @YES], @[@"privacyReportIdentifier", @YES], @[@"readingListItemIdentifier", @YES], @[@"recentlyClosedTabsInTabGroupItemIdentifier", @YES], @[@"cloudTabsItemIdentifier", @YES]]) {
		WBSStartPageSectionDescriptor *x = [WBSStartPageSectionDescriptor new]; x.Identifier = s[0]; x.IsEnabled = [s[1] boolValue]; [r addObject: x];
	}
	return r;
}
static void SaveSections(NSArray *a) { NSData *d = [NSKeyedArchiver archivedDataWithRootObject: a requiringSecureCoding: YES error: nil]; if (d) [PPrefs() setObject: d forKey: @"StartPageSections"]; }

/* a check row of the Customize popover */
@interface PSectionCheck : NSButton @property (copy) NSString *ident; @end
@implementation PSectionCheck @end

@interface PCustomizeController : NSViewController
@property (weak) PStartPage *page;
@end
@implementation PCustomizeController
- (void)loadView {
	NSView *v = [[PFlipView alloc] initWithFrame: NSMakeRect(0, 0, 230, 218)]; self.view = v;
	NSTextField *h = [NSTextField labelWithString: @"Drag to Reorder"]; h.font = [NSFont systemFontOfSize: 11 weight: NSFontWeightSemibold]; h.textColor = NSColor.secondaryLabelColor; h.frame = NSMakeRect(10, 12, 200, 14); [v addSubview: h];
	NSDictionary *names = @{@"favoritesItemIdentifier": @[@"Favorites", @"star"], @"suggestionsItemIdentifier": @[@"Suggestions", @"globe"], @"privacyReportIdentifier": @[@"Privacy Report", @"shield.lefthalf.filled"], @"readingListItemIdentifier": @[@"Reading List", @"eyeglasses"], @"recentlyClosedTabsInTabGroupItemIdentifier": @[@"Recently Closed Tabs", @"square.on.square"]};
	CGFloat y = 35;
	for (WBSStartPageSectionDescriptor *s in Sections()) {
		NSArray *n = names[s.Identifier]; if (!n) continue;
		PSectionCheck *b = [PSectionCheck checkboxWithTitle: @"" target: self action: @selector(toggle:)]; b.ident = s.Identifier; b.state = s.IsEnabled ? NSControlStateValueOn : NSControlStateValueOff; b.frame = NSMakeRect(8, y, 20, 18); [v addSubview: b];
		NSImageView *iv = [NSImageView imageViewWithImage: PSym(n[1], nil)]; iv.frame = NSMakeRect(32, y, 16, 18); iv.contentTintColor = NSColor.secondaryLabelColor; [v addSubview: iv];
		NSTextField *t = [NSTextField labelWithString: n[0]]; t.font = [NSFont systemFontOfSize: 13]; t.frame = NSMakeRect(52, y, 170, 18); [v addSubview: t]; y += 25;
	}
	NSBox *sep = [[NSBox alloc] initWithFrame: NSMakeRect(10, y + 4, 210, 1)]; sep.boxType = NSBoxSeparator; [v addSubview: sep]; y += 14;
	NSButton *bg = [NSButton checkboxWithTitle: @"" target: self action: @selector(toggleBackground:)]; bg.state = ([PPrefs() objectForKey: @"ShowStartPageBackgroundImage"] ? [PPrefs() boolForKey: @"ShowStartPageBackgroundImage"] : YES) ? NSControlStateValueOn : NSControlStateValueOff; bg.frame = NSMakeRect(8, y, 20, 18); [v addSubview: bg];
	NSImageView *iv = [NSImageView imageViewWithImage: PSym(@"photo", nil)]; iv.frame = NSMakeRect(32, y, 16, 18); iv.contentTintColor = NSColor.secondaryLabelColor; [v addSubview: iv];
	NSTextField *t = [NSTextField labelWithString: @"Background Image"]; t.font = [NSFont systemFontOfSize: 13]; t.frame = NSMakeRect(52, y, 170, 18); [v addSubview: t];
}
- (void)toggle: (PSectionCheck *)b {
	NSArray *a = Sections(); for (WBSStartPageSectionDescriptor *s in a) if ([s.Identifier isEqual: b.ident]) s.IsEnabled = b.state == NSControlStateValueOn;
	SaveSections(a); [self.page reload];
}
- (void)toggleBackground: (NSButton *)b { [PPrefs() setBool: b.state == NSControlStateValueOn forKey: @"ShowStartPageBackgroundImage"]; [NSNotificationCenter.defaultCenter postNotificationName: @"PafariStartPageChanged" object: nil]; }
@end

@implementation PStartPage {
	NSScrollView *_scroll; PFlipView *_doc; NSButton *_edit; BOOL _priv; NSPopover *_pop;
}
- (instancetype)initWithFrame: (NSRect)f priv: (BOOL)priv {
	if (!(self = [super initWithFrame: f])) return nil;
	_priv = priv; self.wantsLayer = YES;
	_scroll = [[NSScrollView alloc] initWithFrame: self.bounds]; _scroll.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable; _scroll.drawsBackground = NO; _scroll.hasVerticalScroller = YES; _scroll.scrollerStyle = NSScrollerStyleOverlay; [self addSubview: _scroll];
	_doc = [[PFlipView alloc] initWithFrame: NSMakeRect(0, 0, f.size.width, 1000)]; _scroll.documentView = _doc;
	_edit = [NSButton buttonWithTitle: @"Edit" target: self action: @selector(showCustomize:)]; _edit.bordered = NO; _edit.wantsLayer = YES; _edit.layer.cornerRadius = 12; _edit.layer.backgroundColor = [NSColor colorWithWhite: .5 alpha: .85].CGColor;
	_edit.attributedTitle = [[NSAttributedString alloc] initWithString: @"Edit" attributes: @{NSForegroundColorAttributeName: NSColor.whiteColor, NSFontAttributeName: [NSFont systemFontOfSize: 13]}];
	_edit.frame = NSMakeRect(f.size.width - 74, f.size.height - 43, 56, 24); _edit.autoresizingMask = NSViewMinXMargin | NSViewMaxYMargin | NSViewMinYMargin; _edit.toolTip = @"Customize Start Page"; [self addSubview: _edit];
	if (priv) _edit.hidden = YES;
	[self reload]; return self;
}
- (BOOL)isFlipped { return YES; }
- (void)resizeSubviewsWithOldSize: (NSSize)o { [super resizeSubviewsWithOldSize: o]; [self layoutColumn]; }
- (void)layoutColumn {
	CGFloat w = NSWidth(self.bounds), cw = 728, x0 = MAX(20, (w - 19 - cw) / 2);    /* centered in the area left of the 19 pt scroll bar, as measured */
	for (NSView *v in _doc.subviews) { NSRect fr = v.frame; fr.origin.x = x0 + [objc_getAssociatedObject(v, "dx") doubleValue]; v.frame = fr; }
	_doc.frame = NSMakeRect(0, 0, w, NSHeight(_doc.frame));
}
- (void)place: (NSView *)v x: (CGFloat)dx y: (CGFloat)y { objc_setAssociatedObject(v, "dx", @(dx), OBJC_ASSOCIATION_RETAIN); NSRect f = v.frame; f.origin = NSMakePoint(dx, y); v.frame = f; [_doc addSubview: v]; }
- (NSTextField *)label: (NSString *)t size: (CGFloat)sz weight: (NSFontWeight)wt color: (NSColor *)c {
	NSTextField *l = [NSTextField labelWithString: t]; l.font = [NSFont systemFontOfSize: sz weight: wt]; l.textColor = c; [l sizeToFit]; return l;
}
- (CGFloat)header: (NSString *)t at: (CGFloat)y { NSTextField *h = [self label: t size: 22 weight: NSFontWeightBold color: Dyn(.2, .75, .95, .75)]; h.frame = NSMakeRect(0, 0, 260, 28); [self place: h x: 0 y: y]; return y + 43; }
- (void)reload {
	for (NSView *v in [_doc.subviews copy]) [v removeFromSuperview];
	CGFloat y = 64;
	if (_priv) {
		/* the Private Browsing card: dark, centered text (read from the original) */
		NSView *c = [[PFlipView alloc] initWithFrame: NSMakeRect(0, 0, 728, 130)]; c.wantsLayer = YES; c.layer.backgroundColor = [NSColor colorWithWhite: .12 alpha: 1].CGColor; c.layer.cornerRadius = 26;
		NSTextField *h = [NSTextField labelWithString: @"Private Browsing"]; h.font = [NSFont systemFontOfSize: 24 weight: NSFontWeightBold]; h.textColor = NSColor.whiteColor; h.alignment = NSTextAlignmentCenter; h.frame = NSMakeRect(0, 15, 728, 32); [c addSubview: h];
		NSTextField *b = [NSTextField wrappingLabelWithString: @"Pafari is designed with privacy in mind by preventing tracking by default. Private Browsing adds additional privacy protections for all tabs in this window. After you close this window, Pafari won’t remember the pages you visited, your search history, or your AutoFill information."]; b.font = [NSFont systemFontOfSize: 13]; b.textColor = [NSColor colorWithWhite: .7 alpha: 1]; b.alignment = NSTextAlignmentCenter; b.frame = NSMakeRect(60, 52, 608, 66); [c addSubview: b];
		[self place: c x: 0 y: y]; y += 130 + 37;
	} else if (![self onboardingClosed]) {
		PCard *c = [[PCard alloc] initWithFrame: NSMakeRect(0, 0, 728, 170)];
		NSButton *x = [NSButton buttonWithImage: PSym(@"xmark.circle.fill", @"Close") target: self action: @selector(closeOnboarding:)]; x.bordered = NO; x.frame = NSMakeRect(15, 15, 18, 18); x.contentTintColor = NSColor.labelColor; [c addSubview: x];
		PStack *st = [[PStack alloc] initWithFrame: NSMakeRect(106, 19, 202, 132)]; [c addSubview: st];
		NSTextField *h = [self label: @"Start Page" size: 22 weight: NSFontWeightSemibold color: Dyn(.2, .85, .95, .85)]; h.frame = NSMakeRect(334, 27, 300, 28); [c addSubview: h];
		NSTextField *b = [NSTextField wrappingLabelWithString: @"Customize your wallpaper and sections that appear when creating new tabs."]; b.font = [NSFont systemFontOfSize: 13]; b.textColor = NSColor.secondaryLabelColor; b.frame = NSMakeRect(334, 67, 289, 36); [c addSubview: b];
		NSButton *cb = [NSButton buttonWithTitle: @"Customize Start Page" target: self action: @selector(showCustomize:)]; cb.bezelStyle = NSBezelStyleRounded; cb.controlSize = NSControlSizeLarge; cb.bezelColor = NSColor.controlAccentColor; cb.frame = NSMakeRect(334, 113, 162, 30); [c addSubview: cb];
		[self place: c x: 0 y: y]; y += 170 + 36;
	}
	for (WBSStartPageSectionDescriptor *s in Sections()) {
		if (!s.IsEnabled) continue;
		if ([s.Identifier isEqual: @"favoritesItemIdentifier"]) {
			NSArray *fav = PBookmarks.shared.favorites; if (!fav.count) continue;
			y = [self header: @"Favorites" at: y]; __weak PStartPage *ws = self; int i = 0;
			for (NSDictionary *f in fav) {
				if (![f[@"URLString"] length]) continue;
				PTile *t = [[PTile alloc] initWithFrame: NSMakeRect(0, 0, 74, 110)]; t.name = [PBookmarks titleOf: f]; t.url = [NSURL URLWithString: f[@"URLString"]]; t.click = ^(NSURL *u, BOOL nt) { if (ws.openURL) ws.openURL(u, nt); };
				[self place: t x: 94 * (i % 8) - 1 y: y + 131 * (i / 8)]; i++;
			}
			y += 131 * ((i + 7) / 8) + 24;
		} else if ([s.Identifier isEqual: @"privacyReportIdentifier"]) {
			y = [self header: @"Privacy Report" at: y];
			if (_priv) {
				PCard *pc = [[PCard alloc] initWithFrame: NSMakeRect(0, 0, 728, 56)]; PShield *sh = [[PShield alloc] initWithFrame: NSMakeRect(25, 14, 22, 26)]; [pc addSubview: sh];
				NSTextField *pt = [NSTextField labelWithString: @"Pafari has not blocked any connections yet in Private Browsing."]; pt.font = [NSFont systemFontOfSize: 13]; pt.frame = NSMakeRect(80, 19, 500, 18); [pc addSubview: pt]; [self place: pc x: 0 y: y]; y += 56 + 50;
			} else {
				PCard *pc = [[PCard alloc] initWithFrame: NSMakeRect(0, 0, 728, 260)];
				PShield *sh = [[PShield alloc] initWithFrame: NSMakeRect(45, 41, 42, 48)]; [pc addSubview: sh];
				NSTextField *pt = [NSTextField wrappingLabelWithString: @"Pafari has not encountered any trackers in the last thirty days. Pafari can hide your IP address from known trackers."]; pt.font = [NSFont systemFontOfSize: 16]; pt.textColor = NSColor.labelColor; pt.frame = NSMakeRect(39, 109, 650, 42); [pc addSubview: pt];
				NSButton *more = [NSButton buttonWithTitle: @"Show More" target: self action: @selector(showMore:)]; more.bordered = NO; more.contentTintColor = NSColor.controlAccentColor; more.font = [NSFont systemFontOfSize: 13]; more.frame = NSMakeRect(39, 221, 74, 20); [pc addSubview: more];
				[self place: pc x: 0 y: y]; y += 260 + 50;
			}
		} else if ([s.Identifier isEqual: @"readingListItemIdentifier"]) {
			NSArray *rl = PBookmarks.shared.readingList; if (!rl.count) continue;       /* an empty Reading List draws no section */
			y = [self header: @"Reading List" at: y]; CGFloat h = 56 * MIN(rl.count, 4) + 20;
			PCard *c = [[PCard alloc] initWithFrame: NSMakeRect(0, 0, 728, h)]; NSUInteger i = 0;
			for (NSDictionary *it in rl) { if (i >= 4) break; NSTextField *t = [NSTextField labelWithString: [PBookmarks titleOf: it]]; t.font = [NSFont systemFontOfSize: 14 weight: NSFontWeightMedium]; t.frame = NSMakeRect(24, 14 + 56 * i, 680, 18); [c addSubview: t]; NSTextField *u = [NSTextField labelWithString: [NSURL URLWithString: it[@"URLString"]].host ?: @""]; u.font = [NSFont systemFontOfSize: 12]; u.textColor = NSColor.secondaryLabelColor; u.frame = NSMakeRect(24, 34 + 56 * i, 680, 16); [c addSubview: u]; i++; }
			[self place: c x: 0 y: y]; y += h + 36;
		}
	}
	_doc.frame = NSMakeRect(0, 0, NSWidth(self.bounds), y + 40); [self layoutColumn];
}
- (BOOL)onboardingClosed { return [[PPrefs() dictionaryForKey: @"WBSOnboardingStatesDefaultsKeyV0.2"][@"CustomizeStartPage"] integerValue] >= 2; }
- (void)showMore: (id)s { /* the longer Privacy Report (trackers by site): empty, as with no trackers seen */ }
- (void)closeOnboarding: (id)s {
	NSMutableDictionary *d = [([PPrefs() dictionaryForKey: @"WBSOnboardingStatesDefaultsKeyV0.2"] ?: @{}) mutableCopy]; d[@"CustomizeStartPage"] = @2; [PPrefs() setObject: d forKey: @"WBSOnboardingStatesDefaultsKeyV0.2"]; [self reload];
}
- (void)showCustomize: (id)sender {
	if (_pop.shown) { [_pop close]; return; }
	PCustomizeController *vc = [PCustomizeController new]; vc.page = self; _pop = [NSPopover new]; _pop.contentViewController = vc; _pop.behavior = NSPopoverBehaviorTransient;
	[_pop showRelativeToRect: _edit.bounds ofView: _edit preferredEdge: NSRectEdgeMinY];
}
@end
