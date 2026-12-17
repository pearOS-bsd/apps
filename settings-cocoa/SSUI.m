// SPDX-License-Identifier: BSD-2-Clause
#import "SSUI.h"

id SSPrefGet(NSString *d, NSString *k)
{
	CFStringRef app = [d isEqualToString: @"NSGlobalDomain"] ? kCFPreferencesAnyApplication : (__bridge CFStringRef)d;
	return CFBridgingRelease(CFPreferencesCopyValue((__bridge CFStringRef)k, app, kCFPreferencesCurrentUser, kCFPreferencesAnyHost));
}
void SSPrefSet(NSString *d, NSString *k, id v)
{
	CFStringRef app = [d isEqualToString: @"NSGlobalDomain"] ? kCFPreferencesAnyApplication : (__bridge CFStringRef)d;
	CFPreferencesSetValue((__bridge CFStringRef)k, (__bridge CFPropertyListRef)v, app, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
	CFPreferencesSynchronize(app, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
}
BOOL SSPrefBool(NSString *d, NSString *k, BOOL dflt) { id v = SSPrefGet(d, k); return [v respondsToSelector: @selector(boolValue)] ? [v boolValue] : dflt; }
NSInteger SSPrefInt(NSString *d, NSString *k, NSInteger dflt) { id v = SSPrefGet(d, k); return [v respondsToSelector: @selector(integerValue)] ? [v integerValue] : dflt; }

/* Our own pictures (assets/*.png, copied into Contents/Resources by the build scripts); nil when the bundle does not have the file. */
NSImage *SSAsset(NSString *name)
{
	static NSMutableDictionary *cache; if (!cache) cache = [NSMutableDictionary dictionary];
	id c = cache[name]; if (c) return c == NSNull.null ? nil : c;
	NSString *p = [NSBundle.mainBundle pathForResource: name ofType: @"png"];
	NSImage *i = p ? [[NSImage alloc] initWithContentsOfFile: p] : nil;
	cache[name] = i ?: NSNull.null; return i;
}

NSTextField *SSLabel(NSString *s, CGFloat size, NSFontWeight w, NSColor *c)
{
	NSTextField *f = [NSTextField labelWithString: s ?: @""];
	f.font = [NSFont systemFontOfSize: size weight: w]; f.textColor = c ?: NSColor.labelColor; f.lineBreakMode = NSLineBreakByTruncatingTail;
	f.translatesAutoresizingMaskIntoConstraints = YES;
	return f;
}
NSSwitch *SSSwitch(BOOL on, id target, SEL action)
{
	NSSwitch *s = [[NSSwitch alloc] initWithFrame: NSMakeRect(0, 0, 38, 22)]; s.state = on ? NSControlStateValueOn : NSControlStateValueOff; s.target = target; s.action = action; return s;
}

@implementation SSFlip
- (BOOL)isFlipped { return YES; }
@end

@implementation SSRow
{ NSImageView *iconView; NSImageView *chevron; }
+ (instancetype)rowWithTitle:(NSString *)t subtitle:(NSString *)sub accessory:(NSView *)a
{
	SSRow *r = [[SSRow alloc] initWithFrame: NSMakeRect(0, 0, 460, sub.length ? 52 : 37)];
	r->_titleField = SSLabel(t, 13, NSFontWeightRegular, nil); [r addSubview: r->_titleField];
	if (sub.length) { r->_subtitleField = SSLabel(sub, 11, NSFontWeightRegular, NSColor.secondaryLabelColor); r->_subtitleField.maximumNumberOfLines = 2; [r addSubview: r->_subtitleField]; }
	r.accessory = a; return r;
}
- (void)setAccessory:(NSView *)a { [_accessory removeFromSuperview]; _accessory = a; if (a) [self addSubview: a]; [self setNeedsLayout: YES]; }
- (void)setShowsChevron:(BOOL)c
{
	_showsChevron = c;
	if (c && !chevron) {
		chevron = [NSImageView imageViewWithImage: [NSImage imageWithSystemSymbolName: @"chevron.right" accessibilityDescription: nil] ?: [NSImage new]];
		chevron.contentTintColor = NSColor.tertiaryLabelColor; chevron.symbolConfiguration = [NSImageSymbolConfiguration configurationWithPointSize: 11 weight: NSFontWeightSemibold];
		[self addSubview: chevron];
	}
	chevron.hidden = !c; [self setNeedsLayout: YES];
}
- (void)setIcon:(NSImage *)i
{
	_icon = i; if (!iconView) { iconView = [NSImageView imageViewWithImage: i]; [self addSubview: iconView]; } iconView.image = i; [self setNeedsLayout: YES];
}
- (BOOL)isFlipped { return YES; }
- (void)layout
{
	[super layout];
	CGFloat w = NSWidth(self.bounds), h = NSHeight(self.bounds), x = 10, right = w - 10;
	if (iconView && _icon) { iconView.frame = NSMakeRect(10, (h - 28) / 2, 28, 28); x = 48; }
	if (chevron && _showsChevron) { chevron.frame = NSMakeRect(w - 26, (h - 14) / 2, 14, 14); right = w - 30; }
	if (_accessory) { NSSize s = _accessory.frame.size; _accessory.frame = NSMakeRect(right - s.width, floor((h - s.height) / 2), s.width, s.height); right -= s.width + 8; }
	CGFloat tw = MAX(40, right - x);
	if (_subtitleField) { _titleField.frame = NSMakeRect(x, 8, tw, 16); _subtitleField.frame = NSMakeRect(x, 25, tw, 24); }
	else _titleField.frame = NSMakeRect(x, (h - 16) / 2, tw, 16);
}
- (void)mouseDown:(NSEvent *)e { if (_onClick) _onClick(); else [super mouseDown: e]; }
@end

@implementation SSGroup
{ NSArray<NSView *> *items; }
+ (instancetype)groupWithRows:(NSArray<NSView *> *)rows
{
	SSGroup *g = [[SSGroup alloc] initWithFrame: NSMakeRect(0, 0, 460, 0)]; g->items = rows; CGFloat h = 0; for (NSView *r in rows) { [g addSubview: r]; h += NSHeight(r.frame) + 1; }
	g.frame = NSMakeRect(0, 0, 460, h - 1); g.wantsLayer = YES; g.layer.cornerRadius = 10; return g;
}
- (BOOL)isFlipped { return YES; }
- (void)layout
{
	[super layout]; CGFloat y = 0;
	for (NSView *r in items) { r.frame = NSMakeRect(0, y, NSWidth(self.bounds), NSHeight(r.frame)); y += NSHeight(r.frame) + 1; }
}
- (void)updateLayer { self.layer.backgroundColor = [[NSColor.labelColor colorWithAlphaComponent: 0.05] CGColor]; }
- (BOOL)wantsUpdateLayer { return YES; }
- (void)drawRect:(NSRect)d
{
	[[NSColor.separatorColor colorWithAlphaComponent: 0.6] setFill]; CGFloat y = 0;
	for (NSUInteger i = 0; i + 1 < items.count; i++) { y += NSHeight(items[i].frame); NSRectFill(NSMakeRect(10, y, NSWidth(self.bounds) - 20, 1)); y += 1; }
}
@end

@implementation SSPage
{ NSMutableArray<NSView *> *content; NSMutableArray<NSNumber *> *kinds; }
- (instancetype)initWithFrame:(NSRect)f { self = [super initWithFrame: f]; content = [NSMutableArray array]; kinds = [NSMutableArray array]; return self; }
- (BOOL)isFlipped { return YES; }
- (void)addItem:(NSView *)v kind:(int)k { [content addObject: v]; [kinds addObject: @(k)]; [self addSubview: v]; [self setNeedsLayout: YES]; }
- (void)addHeading:(NSString *)t { [self addItem: SSLabel(t, 13, NSFontWeightSemibold, nil) kind: 1]; }
- (void)addGroup:(SSGroup *)g { [self addItem: g kind: 2]; }
- (void)addView:(NSView *)v { [self addItem: v kind: 0]; }
- (void)clear { for (NSView *v in content) [v removeFromSuperview]; [content removeAllObjects]; [kinds removeAllObjects]; }
- (void)layout
{
	[super layout]; CGFloat w = NSWidth(self.bounds), y = 0;
	for (NSUInteger i = 0; i < content.count; i++) {
		NSView *v = content[i]; int k = [kinds[i] intValue];
		if (k == 0) { v.frame = NSMakeRect(0, y, w, NSHeight(v.frame)); y += NSHeight(v.frame) + 10; }
		else if (k == 1) { v.frame = NSMakeRect(30, y + 3, w - 60, 16); y += 26; }
		else { v.frame = NSMakeRect(20, y, w - 40, NSHeight(v.frame)); y += NSHeight(v.frame) + 10; }
	}
	NSRect f = self.frame; CGFloat want = y + 10; if (fabs(f.size.height - want) > 0.5) { f.size.height = want; self.frame = f; }
}
@end
