/* The gallery view: a large preview of the selected item over a strip of thumbnails. */
#import "FCBrowser.h"
#import "FCEntry.h"

@interface FCGalleryStrip : NSView { @public NSMutableArray<FCEntry *> *entries; NSInteger selected; __weak id owner; } @end
@implementation FCGalleryStrip
- (BOOL)isFlipped { return YES; }
- (BOOL)acceptsFirstMouse:(NSEvent *)e { return YES; }
- (void)drawRect:(NSRect)dirty
{
	for (NSUInteger i = 0; i < entries.count; i++) {
		FCEntry *e = entries[i]; NSRect r = NSMakeRect(8 + i * 76, 8, 68, 68);
		if ((NSInteger)i == selected) { [[NSColor selectedContentBackgroundColor] setStroke]; NSBezierPath *p = [NSBezierPath bezierPathWithRoundedRect: NSInsetRect(r, -3, -3) xRadius: 8 yRadius: 8]; p.lineWidth = 3; [p stroke]; }
		if (e->icon) { NSSize s = e->icon.size; CGFloat k = MIN(1, MIN(64 / s.width, 64 / s.height)); NSRect dr = NSMakeRect(NSMidX(r) - s.width * k / 2, NSMidY(r) - s.height * k / 2, s.width * k, s.height * k); [e->icon drawInRect: dr fromRect: NSZeroRect operation: NSCompositingOperationSourceOver fraction: 1 respectFlipped: YES hints: nil]; }
	}
}
- (void)mouseDown:(NSEvent *)e { NSPoint p = [self convertPoint: e.locationInWindow fromView: nil]; NSInteger i = (NSInteger)floor((p.x - 8) / 76); if (i >= 0 && i < (NSInteger)entries.count) { selected = i; [self setNeedsDisplay: YES]; [owner performSelector: @selector(stripChanged)]; } }
@end

@interface FCGalleryContent ()
@end
@implementation FCGalleryContent
{ NSString *folder, *filter; NSMutableArray<FCEntry *> *entries; FCGalleryStrip *strip; NSImage *preview; NSTextField *caption; }
@synthesize owner;
- (instancetype)initWithFrame:(NSRect)f
{
	if ((self = [super initWithFrame: f])) {
		strip = [[FCGalleryStrip alloc] initWithFrame: NSMakeRect(0, 0, f.size.width, 84)]; strip->owner = self; strip.autoresizingMask = NSViewWidthSizable;
		caption = [[NSTextField alloc] initWithFrame: NSMakeRect(0, 88, f.size.width, 18)]; caption.alignment = NSTextAlignmentCenter; caption.editable = NO; caption.bordered = NO; caption.drawsBackground = NO; caption.autoresizingMask = NSViewWidthSizable;
		[self addSubview: strip]; [self addSubview: caption]; self.accessibilityLabel = @"gallery view";
	}
	return self;
}
- (void)drawRect:(NSRect)dirty
{
	NSRect area = NSMakeRect(20, 116, NSWidth(self.bounds) - 40, NSHeight(self.bounds) - 136); FCEntry *e = strip->selected >= 0 && strip->selected < (NSInteger)entries.count ? entries[strip->selected] : nil;
	if (e && e->icon) { NSSize s = e->icon.size; CGFloat k = MIN(MIN(NSWidth(area) / s.width, NSHeight(area) / s.height), e->thumb ? 4 : 2.5); NSRect dr = NSMakeRect(NSMidX(area) - s.width * k / 2, NSMidY(area) - s.height * k / 2, s.width * k, s.height * k); [e->icon drawInRect: dr fromRect: NSZeroRect operation: NSCompositingOperationSourceOver fraction: 1 respectFlipped: NO hints: nil]; }
}
- (void)stripChanged { FCEntry *e = strip->selected >= 0 && strip->selected < (NSInteger)entries.count ? entries[strip->selected] : nil; caption.stringValue = e ? e->name : @""; [self setNeedsDisplay: YES]; [owner selectionChanged]; }
- (void)setFolder:(NSString *)path { folder = [path copy]; entries = nil; [self reload]; }
- (void)reload
{
	entries = [[FCEntry entriesOfFolder: folder showHidden: NO] mutableCopy]; if (filter.length) { NSMutableArray *a = [NSMutableArray array]; for (FCEntry *e in entries) if ([e->name rangeOfString: filter options: NSCaseInsensitiveSearch].location != NSNotFound) [a addObject: e]; entries = a; } strip->entries = entries; if (strip->selected >= (NSInteger)entries.count) strip->selected = 0;
	for (FCEntry *e in entries) { __weak FCGalleryContent *w = self; [e loadIconPixels: 128 changed: ^{ FCGalleryContent *s = w; [s->strip setNeedsDisplay: YES]; [s setNeedsDisplay: YES]; }]; }
	[strip setNeedsDisplay: YES]; [self stripChanged];
}
- (void)setFilter:(NSString *)t { filter = [t copy]; [self reload]; }
- (NSUInteger)itemCount { return entries.count; }
- (NSArray<NSString *> *)selectedPaths { FCEntry *e = strip->selected >= 0 && strip->selected < (NSInteger)entries.count ? entries[strip->selected] : nil; return e ? @[ e->path ] : @[]; }
- (void)selectPaths:(NSArray<NSString *> *)paths { for (NSUInteger i = 0; i < entries.count; i++) if ([paths containsObject: entries[i]->path]) { strip->selected = (NSInteger)i; break; } [strip setNeedsDisplay: YES]; [self stripChanged]; }
- (void)beginRename { }
- (void)selectAll { }
- (void)deselectAll { }
@end
