#import "NCHost.h"
#import "NCDraw.h"

/* Edit Widgets: a window with the widgets this host can really draw, grouped by application; a click on a preview puts that widget at the first free cell of the desktop.  Only what NCKind says is drawn here appears:
 * the extensions we cannot run (Weather, Photos, ...) are not offered. */
@interface NCGalleryView : NSView { @public __weak NCHost *host; __weak NSWindow *owner; NSArray<NCKind *> *kinds; NSInteger selected; NSString *status; NSMutableArray *hits; }
@end

#define NCLOG(...) do { if (getenv("NC_DEBUG")) NSLog(__VA_ARGS__); } while (0)

@implementation NCGalleryView
- (BOOL)isFlipped { return YES; }
- (BOOL)acceptsFirstMouse:(NSEvent *)e { return YES; }
- (void)setup { NSMutableArray *a = [NSMutableArray array]; for (NCKind *k in [NCKind all]) if (k.inGallery) [a addObject: k]; kinds = a; selected = 0; hits = [NSMutableArray array]; status = @""; }
static NSDictionary *Attr(CGFloat s, NSFontWeight w, NSColor *c) { return @{ NSFontAttributeName: [NSFont systemFontOfSize: s weight: w], NSForegroundColorAttributeName: c }; }
static const CGFloat kSide = 200, kScale = 0.62;

- (NSRect)doneRect { return NSMakeRect(NSWidth(self.bounds) - 100, NSHeight(self.bounds) - 46, 80, 28); }
- (NSRect)rowRect:(NSInteger)i { return NSMakeRect(10, 20 + i * 34, kSide - 20, 28); }
- (void)drawRect:(NSRect)dirty
{
	NCLOG(@"NC: gallery draw begin"); NSRect b = self.bounds; [hits removeAllObjects];
	[[NSColor colorWithWhite: 0.5 alpha: 0.08] setFill]; NSRectFill(NSMakeRect(0, 0, kSide, NSHeight(b)));
	for (NSInteger i = 0; i < (NSInteger)kinds.count; i++) {
		NSRect r = [self rowRect: i]; if (i == selected) { [[NSColor colorWithSRGBRed: 0.04 green: 0.52 blue: 1 alpha: 0.9] setFill]; [[NSBezierPath bezierPathWithRoundedRect: r xRadius: 7 yRadius: 7] fill]; }
		NSColor *tc = i == selected ? [NSColor whiteColor] : [NSColor labelColor]; NSDictionary *a1 = Attr(13, NSFontWeightMedium, tc), *a2 = Attr(10.5, NSFontWeightRegular, i == selected ? [NSColor colorWithWhite: 1 alpha: 0.8] : [NSColor secondaryLabelColor]);
		[kinds[i].name drawAtPoint: NSMakePoint(NSMinX(r) + 10, NSMinY(r) + 2) withAttributes: a1]; [kinds[i].app drawAtPoint: NSMakePoint(NSMinX(r) + 10, NSMinY(r) + 15) withAttributes: a2];
	}
	NCLOG(@"NC: gallery sidebar done"); if (!kinds.count) return;
	NCKind *k = kinds[selected]; [k.name drawAtPoint: NSMakePoint(kSide + 24, 20) withAttributes: Attr(22, NSFontWeightSemibold, [NSColor labelColor])];
	[[NSString stringWithFormat: @"%@. Click a size to add it to the desktop.", k.app] drawAtPoint: NSMakePoint(kSide + 24, 50) withAttributes: Attr(12, NSFontWeightRegular, [NSColor secondaryLabelColor])];
	CGFloat x = kSide + 24, y = 84, rowH = 0, right = NSWidth(b) - 24; NSDate *now = [NSDate date]; CGContextRef cg = [[NSGraphicsContext currentContext] CGContext];
	for (NCSize s = NCSizeSmall; s <= NCSizeExtraLarge; s++) {
		if (![k supports: s]) continue;
		CGFloat cw = NCSizeCols(s) * NCCell - 2 * NCCardInset, ch = NCSizeRows(s) * NCCell - 2 * NCCardInset, w = cw * kScale, h = ch * kScale;
		if (x + w > right && x > kSide + 24) { x = kSide + 24; y += rowH + 44; rowH = 0; }
		NSRect pr = NSMakeRect(x, y, w, h); [(NCIsDark() ? [NSColor colorWithSRGBRed: 0.1 green: 0.2 blue: 0.34 alpha: 1] : [NSColor colorWithSRGBRed: 0.74 green: 0.83 blue: 0.93 alpha: 1]) setFill];       /* the card as the glass makes it: dark in the dark appearance, light in the light one */ [[NSBezierPath bezierPathWithRoundedRect: pr xRadius: NCCardRadius * kScale yRadius: NCCardRadius * kScale] fill];
		NCLOG(@"NC: gallery preview %ld", (long)s); CGContextSaveGState(cg); CGContextTranslateCTM(cg, x, y); CGContextScaleCTM(cg, kScale, kScale); NCDrawWidget(k, k.extension, s, NSMakeRect(0, 0, cw, ch), YES, now); CGContextRestoreGState(cg);
		[NCSizeTitle(s) drawAtPoint: NSMakePoint(x, y + h + 8) withAttributes: Attr(11, NSFontWeightMedium, [NSColor secondaryLabelColor])];
		[hits addObject: @{ @"rect": [NSValue valueWithRect: pr], @"size": @(s) }]; x += w + 24; rowH = MAX(rowH, h);
	}
	NCLOG(@"NC: gallery previews done"); [status drawAtPoint: NSMakePoint(kSide + 24, NSHeight(b) - 38) withAttributes: Attr(12, NSFontWeightRegular, [NSColor secondaryLabelColor])];
	NSRect d = [self doneRect]; [[NSColor colorWithSRGBRed: 0.04 green: 0.52 blue: 1 alpha: 1] setFill]; [[NSBezierPath bezierPathWithRoundedRect: d xRadius: 7 yRadius: 7] fill];
	NSDictionary *da = Attr(13, NSFontWeightMedium, [NSColor whiteColor]); NSSize ds = [@"Done" sizeWithAttributes: da]; [@"Done" drawAtPoint: NSMakePoint(NSMidX(d) - ds.width / 2, NSMidY(d) - ds.height / 2) withAttributes: da];
}
- (void)mouseDown:(NSEvent *)e
{
	NSPoint p = [self convertPoint: e.locationInWindow fromView: nil]; NCLOG(@"NC: gallery mouseDown at %@ type %ld", NSStringFromPoint(p), (long)e.type);
	if (NSPointInRect(p, [self doneRect])) { [host endEditing]; [owner orderOut: nil]; return; }
	for (NSInteger i = 0; i < (NSInteger)kinds.count; i++) if (NSPointInRect(p, [self rowRect: i])) { selected = i; status = @""; [self setNeedsDisplay: YES]; return; }
	for (NSDictionary *h in hits) if (NSPointInRect(p, [h[@"rect"] rectValue])) {
		NCSize s = (NCSize)[h[@"size"] integerValue]; NCKind *k = kinds[selected]; NCWidget *w = [host addKind: k size: s];
		status = w ? [NSString stringWithFormat: @"%@ (%@) was added to the desktop.", k.name, NCSizeTitle(s)] : @"There is no room on the desktop for another widget of this size."; [self setNeedsDisplay: YES]; return;
	}
}
@end

@implementation NCGallery
{ NCHost *_host; NSWindow *_win; }
- (instancetype)initWithHost:(NCHost *)h { if ((self = [super init])) _host = h; return self; }
- (void)show
{
	if (!_win) {
		NSRect sf = NSScreen.mainScreen.frame, fr = NSMakeRect((sf.size.width - 760) / 2, (sf.size.height - 520) / 2, 760, 520);
		_win = [[NSWindow alloc] initWithContentRect: fr styleMask: NSWindowStyleMaskTitled | NSWindowStyleMaskClosable backing: NSBackingStoreBuffered defer: NO screen: NSScreen.mainScreen]; _win.title = @"Edit Widgets"; _win.releasedWhenClosed = NO;
		NCGalleryView *v = [[NCGalleryView alloc] initWithFrame: NSMakeRect(0, 0, 760, 520)]; v->host = _host; v->owner = _win; [v setup]; _win.contentView = v;
	}
	[[NSNotificationCenter defaultCenter] addObserverForName: @"NSWindowWillCloseNotification" object: _win queue: nil usingBlock: ^(NSNotification *n) { [self->_host endEditing]; }];       /* the close button ends edit mode too */
	[NSApp activateIgnoringOtherApps: YES]; [_win makeKeyAndOrderFront: nil];
}
@end
