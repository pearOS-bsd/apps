/* The gallery view: a large preview of the selected item in a bordered box (32 from the toolbar and from the sides) over a strip of 48 pt thumbnails, 59 apart (measured on the real Finder). */
#import "FCBrowser.h"
#import "FCEntry.h"
#import "FCViewOptions.h"
extern BOOL FCDarkAppearance(void);

@interface FCGalleryStrip : NSView { @public NSMutableArray<FCEntry *> *entries; NSInteger selected; __weak id owner; CGFloat thumb; BOOL showNames; } @end
@implementation FCGalleryStrip
- (BOOL)isFlipped { return NO; }
- (BOOL)acceptsFirstMouse:(NSEvent *)e { return YES; }
- (void)drawRect:(NSRect)dirty
{
	for (NSUInteger i = 0; i < entries.count; i++) {
		FCEntry *e = entries[i]; CGFloat T = thumb ?: 48; NSRect r = NSMakeRect(8 + i * (T + 11), showNames ? 16 : 0, T, T);
		if ((NSInteger)i == selected) { [[NSColor colorWithWhite: 0.45 alpha: 1] setStroke]; NSBezierPath *p = [NSBezierPath bezierPathWithRoundedRect: NSInsetRect(r, -2.5, -2.5) xRadius: 6 yRadius: 6]; p.lineWidth = 3; [p stroke]; }
		if (e->textPage) { [FCTextPageImage(e->thumbText, r.size, NO) drawInRect: r fromRect: NSZeroRect operation: NSCompositingOperationSourceOver fraction: 1 respectFlipped: YES hints: nil]; }       /* the Mac's strip shows a text file's thumbnail as a square with a hairline and square corners */
		else if (e->icon) { NSSize s = e->icon.size; CGFloat k = MIN(T / s.width, T / s.height); NSRect dr = NSMakeRect(NSMidX(r) - s.width * k / 2, NSMidY(r) - s.height * k / 2, s.width * k, s.height * k); [e->icon drawInRect: dr fromRect: NSZeroRect operation: NSCompositingOperationSourceOver fraction: 1 respectFlipped: YES hints: nil]; }
		if (showNames) { NSMutableParagraphStyle *ps = [NSMutableParagraphStyle new]; ps.alignment = NSTextAlignmentCenter; ps.lineBreakMode = NSLineBreakByTruncatingMiddle; [e->name drawInRect: NSMakeRect(NSMinX(r) - 4, 0, T + 8, 14) withAttributes: @{ NSFontAttributeName: [NSFont systemFontOfSize: 10], NSForegroundColorAttributeName: NSColor.secondaryLabelColor, NSParagraphStyleAttributeName: ps }]; }
	}
}
- (void)mouseDown:(NSEvent *)e { NSPoint p = [self convertPoint: e.locationInWindow fromView: nil]; NSInteger i = (NSInteger)floor((p.x - 8) / ((thumb ?: 48) + 11)); if (i >= 0 && i < (NSInteger)entries.count) { selected = i; [self setNeedsDisplay: YES]; [owner performSelector: @selector(stripChanged)]; } }
@end

@interface FCGalleryContent () <NSMenuDelegate>
@end
@implementation FCGalleryContent
{ NSString *folder, *filter, *sortKey; NSMutableArray<FCEntry *> *entries; FCGalleryStrip *strip; NSImage *preview; NSString *previewText; }
@synthesize owner;
- (instancetype)initWithFrame:(NSRect)f
{
	if ((self = [super initWithFrame: f])) {
		strip = [[FCGalleryStrip alloc] initWithFrame: NSMakeRect(0, 8, f.size.width, 48)]; strip->owner = self; strip.autoresizingMask = NSViewWidthSizable;
		[self addSubview: strip]; self.accessibilityLabel = @"gallery view"; self.menu = [NSMenu new]; self.menu.delegate = self;
	}
	return self;
}
- (CGFloat)boxBottom { return 44 + (strip->thumb ?: 48) + (strip->showNames ? 16 : 0); }
- (void)applyViewSettings:(NSDictionary *)st
{
	strip->thumb = [st[@"iconSize"] doubleValue] ?: 48; strip->showNames = [st[@"showFilename"] boolValue]; strip.frame = NSMakeRect(0, 8, NSWidth(self.bounds), strip->thumb + (strip->showNames ? 16 : 0)); sortKey = FCSortKeyName(st[@"arrangeBy"]);
	if (entries) { NSString *sel = [self selectedPaths].firstObject; [FCEntry sortEntries: entries byKey: sortKey]; strip->entries = entries; if (sel) [self selectPaths: @[ sel ]]; } [strip setNeedsDisplay: YES]; [self stripChanged]; [self setNeedsDisplay: YES];
}
- (void)drawRect:(NSRect)dirty
{
	CGFloat W = NSWidth(self.bounds), H = NSHeight(self.bounds); CGFloat bb = [self boxBottom]; NSRect box = NSMakeRect(32, bb, W - 64, H - 31 - bb); if (NSHeight(box) < 40) return; FCEntry *e = strip->selected >= 0 && strip->selected < (NSInteger)entries.count ? entries[strip->selected] : nil;
	[NSColor.controlBackgroundColor setFill]; [[NSBezierPath bezierPathWithRoundedRect: box xRadius: 6 yRadius: 6] fill];
	{ BOOL dk = FCDarkAppearance(); NSBezierPath *bp = [NSBezierPath bezierPathWithRoundedRect: NSInsetRect(box, 0.5, 0.5) xRadius: 6 yRadius: 6]; bp.lineWidth = 2; [[NSColor colorWithWhite: dk ? 1 : 0 alpha: 0.05] setStroke]; [bp stroke];       /* the box's rim on the Mac: 2 px of (242) in Light, (53 / 41) in Dark; and the text view's scroller track inside it, 11 pt wide, 3 pt from the right edge */
		[[NSColor colorWithWhite: dk ? 1 : 0 alpha: dk ? 0.1 : 0.047] setFill]; [[NSBezierPath bezierPathWithRoundedRect: NSMakeRect(NSMaxX(box) - 15, NSMinY(box) + 3, 11, NSHeight(box) - 6) xRadius: 0 yRadius: 0] fill]; }
	if (!e) return;
	if (previewText.length) { [previewText drawWithRect: NSInsetRect(box, 10, 10) options: NSStringDrawingUsesLineFragmentOrigin attributes: @{ NSFontAttributeName: [NSFont systemFontOfSize: 12], NSForegroundColorAttributeName: NSColor.labelColor }]; return; }
	if (e->icon) { NSRect area = NSInsetRect(box, 12, 12); NSSize s = e->icon.size; CGFloat k = MIN(MIN(NSWidth(area) / s.width, NSHeight(area) / s.height), e->thumb ? 4 : 2.5); NSRect dr = NSMakeRect(NSMidX(area) - s.width * k / 2, NSMidY(area) - s.height * k / 2, s.width * k, s.height * k); [e->icon drawInRect: dr fromRect: NSZeroRect operation: NSCompositingOperationSourceOver fraction: 1 respectFlipped: NO hints: nil]; }
}
/* the context menu (FCMenu.m): the selected item (a click on the strip selects it first), or the window background */
- (void)menuNeedsUpdate:(NSMenu *)m { NSArray *s = [self selectedPaths]; FCFillContextMenu(m, s.count ? s[0] : nil); }
- (void)stripChanged { FCEntry *e = strip->selected >= 0 && strip->selected < (NSInteger)entries.count ? entries[strip->selected] : nil; previewText = nil; if (e && !FCPathIsFolderLike(e->path) && e->size < 1000000 && ([e->path.pathExtension.lowercaseString isEqualToString: @"txt"] || [e->path.pathExtension.lowercaseString isEqualToString: @"csv"])) { NSData *d = [NSData dataWithContentsOfFile: e->path]; if (d.length > 4096) d = [d subdataWithRange: NSMakeRange(0, 4096)]; previewText = d.length ? [[NSString alloc] initWithData: d encoding: NSUTF8StringEncoding] : nil; } [self setNeedsDisplay: YES]; [owner selectionChanged]; }
- (void)setFolder:(NSString *)path { folder = [path copy]; entries = nil; [self reload]; }
- (void)reload
{
	entries = [[FCEntry entriesOfFolder: folder showHidden: NO] mutableCopy]; if (filter.length) { NSMutableArray *a = [NSMutableArray array]; for (FCEntry *e in entries) if ([e->name rangeOfString: filter options: NSCaseInsensitiveSearch].location != NSNotFound) [a addObject: e]; entries = a; } [FCEntry sortEntries: entries byKey: sortKey]; strip->entries = entries; if (strip->selected >= (NSInteger)entries.count) strip->selected = 0;
	for (FCEntry *e in entries) { __weak FCGalleryContent *w = self; [e loadIconPixels: 128 changed: ^{ FCGalleryContent *s = w; if (s && s.window) { [s->strip setNeedsDisplay: YES]; [s setNeedsDisplay: YES]; } }]; }
	[strip setNeedsDisplay: YES]; [self stripChanged];
}
- (void)setFilter:(NSString *)t { filter = [t copy]; [self reload]; }
- (NSUInteger)itemCount { return entries.count; }
- (NSArray<NSString *> *)selectedPaths { FCEntry *e = strip->selected >= 0 && strip->selected < (NSInteger)entries.count ? entries[strip->selected] : nil; return e ? @[ e->path ] : @[]; }
- (void)selectPaths:(NSArray<NSString *> *)paths { for (NSUInteger i = 0; i < entries.count; i++) if ([paths containsObject: entries[i]->path]) { strip->selected = (NSInteger)i; break; } [strip setNeedsDisplay: YES]; [self stripChanged]; }
- (NSRect)quickLookWindowRectForPath:(NSString *)p
{
	FCEntry *e = strip->selected >= 0 && strip->selected < (NSInteger)entries.count ? entries[strip->selected] : nil; if (!e || ![e->path isEqualToString: p]) return NSZeroRect;
	CGFloat W = NSWidth(self.bounds), H = NSHeight(self.bounds); CGFloat bb = [self boxBottom]; NSRect box = NSMakeRect(32, bb, W - 66, H - 32 - bb); if (NSHeight(box) < 40 || !e->icon) return NSZeroRect;       /* the large preview, as drawRect: lays it out */
	NSRect area = NSInsetRect(box, 12, 12); NSSize s = e->icon.size; CGFloat k = MIN(MIN(NSWidth(area) / s.width, NSHeight(area) / s.height), e->thumb ? 4 : 2.5); return [self convertRect: NSMakeRect(NSMidX(area) - s.width * k / 2, NSMidY(area) - s.height * k / 2, s.width * k, s.height * k) toView: nil];
}
- (NSImage *)quickLookImageForPath:(NSString *)p { for (FCEntry *e in entries) if ([e->path isEqualToString: p]) return e->icon; return nil; }
- (void)beginRename { NSArray *sel = [self selectedPaths]; if (sel.count != 1) return; __weak FCGalleryContent *w = self; FCShowRenamePanel(sel[0], ^(NSString *to) { FCGalleryContent *x = w; if (!x || !to) return; [x reload]; [x selectPaths: @[ to ]]; }); }
- (void)selectAll { }
- (void)deselectAll { }
@end
