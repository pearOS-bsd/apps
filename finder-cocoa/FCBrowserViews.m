/* The views of a Finder window: the icon view of a folder and the sidebar.  Measured on the real Finder (icon view, Mac VM 26.7.2): the list of cells starts 10 from the scroll area's corner, a cell is 112 x 112,
 * the icon 64 x 64 sits 24 from the cell's left edge and 4 from its top, the label (12 pt, up to two lines, the middle of a long name cut with an ellipsis) under it. */
#import "FCBrowser.h"
#import "FCEntry.h"
#import "FCViewOptions.h"
#import "../controlcenter-cocoa/CCSymbols.h"
#import <objc/message.h>
#include <unistd.h>

/* a symbol of the system's set: CoreGlyphs through CoreUI as the Control Center does (pearOS); on a Mac the system's own call when that gives nothing */
/* the ink of a baked glyph: callers pass the grey of the light appearance (60 toolbar and menus, 90 preview rows); in Dark it is the real Finder's 233 (measured on real-02-window-icon.png, the Share glyph).  Grey 0 (sidebar, disclosure) is black in Light and the same 233 in Dark: a template image's tint (NSImageView contentTintColor, a toolbar button's) is not applied by AppKit on pearOS, the ink is baked */
BOOL FCDarkAppearance(void)
{
	for (NSString *kp in @[ @"appearance.name", @"effectiveAppearance.name" ]) { NSString *n = nil; @try { n = [NSApp valueForKeyPath: kp]; } @catch (id e) {} if (n) return [n rangeOfString: @"Dark"].length > 0; }
	return NO;
}
/* a baked glyph is a template image only in Light: on pearOS AppKit draws a template with the Aqua control colour even in a Dark application (the tint is not applied), the baked light ink must stay as it is */
void FCMarkTemplate(NSImage *im) { [im setTemplate: !FCDarkAppearance()]; }
NSImage *FCSymbolForAppearance(NSString *name, CGFloat size, CGFloat grey, BOOL dk);
NSImage *FCSymbol(NSString *name, CGFloat size, CGFloat grey) { return FCSymbolForAppearance(name, size, grey, FCDarkAppearance()); }
/* dk: bake the Dark ink.  Menus ask with the SYSTEM theme (FCMenu.m MenuDark): a menu follows SLSGetAppearanceThemeLegacy, not NSApp.appearance / NSMenu.appearance (docs MENUS.md section 8) */
NSImage *FCSymbolForAppearance(NSString *name, CGFloat size, CGFloat grey, BOOL dk)
{
	if (dk) grey = 233; static int last = -1; if (last != (int)dk) { last = dk; FCDebug(@"FCSymbol %@: dark %d grey %.0f (appearance %@ / effective %@)", name, dk, grey, [NSApp valueForKeyPath: @"appearance.name"], [NSApp valueForKeyPath: @"effectiveAppearance.name"]); }
	CGImageRef g = CCSymbolImage(name, size, grey, 1); NSImage *sys = nil;
	if (!g) {      /* AppKit's own symbol (a name the catalogs read here do not have) */
		Class C = NSClassFromString(@"NSImage"); SEL s = NSSelectorFromString(@"imageWithSystemSymbolName:accessibilityDescription:");
		if ([C respondsToSelector: s]) sys = ((id (*)(id, SEL, id, id))objc_msgSend)(C, s, name, nil);
		if (sys && dk) { NSRect r = NSMakeRect(0, 0, size * 2, size * 2); g = ((CGImageRef (*)(id, SEL, NSRect *, id, id))objc_msgSend)(sys, NSSelectorFromString(@"CGImageForProposedRect:context:hints:"), &r, nil, nil); }
		else if (sys) return sys;
	}
	if (g && dk) {      /* one solid ink: a symbol keeps colour layers (an orange clock, a blue house: AppKit also paints a sidebar's own symbols in its sidebar colours) that a template image would drop */
		size_t w = CGImageGetWidth(g), h = CGImageGetHeight(g); CGColorSpaceRef cs = CGColorSpaceCreateDeviceRGB(); CGContextRef c = CGBitmapContextCreate(NULL, w, h, 8, 0, cs, kCGImageAlphaPremultipliedLast); CGColorSpaceRelease(cs);
		if (c) { CGContextDrawImage(c, CGRectMake(0, 0, w, h), g); CGContextSetBlendMode(c, kCGBlendModeSourceIn); CGContextSetRGBFillColor(c, grey / 255, grey / 255, grey / 255, 1); CGContextFillRect(c, CGRectMake(0, 0, w, h)); CGImageRef m = CGBitmapContextCreateImage(c); CGContextRelease(c);
			if (m) { NSImage *im = [[NSImage alloc] initWithCGImage: m size: NSMakeSize(size, size)]; CGImageRelease(m); return im; } }
	}
	if (g) return [[NSImage alloc] initWithCGImage: g size: NSMakeSize(size, size)];
	return sys;
}

/* A system symbol of AppKit (its size, its weight) in the ink of the Dark appearance: AppKit draws a template symbol with the colour its layer is given, and on pearOS that colour never reaches the window server (a template image is black whatever contentTintColor says, measured with the tintprobe aid: a red tint, a white tint and labelColor in a Dark window all draw black), so in Dark
 * the glyph is rendered once and filled with the grey of the Dark ink.  Light keeps the template image (black ink is right there). */
NSImage *FCInkedSymbol(NSImage *sys, CGFloat grey)
{
	if (!sys) return nil; NSSize sz = sys.size; if (sz.width < 1 || sz.height < 1) return sys;
	NSRect r = NSMakeRect(0, 0, sz.width * 2, sz.height * 2); CGImageRef g = ((CGImageRef (*)(id, SEL, NSRect *, id, id))objc_msgSend)(sys, NSSelectorFromString(@"CGImageForProposedRect:context:hints:"), &r, nil, nil); if (!g) return sys;
	size_t w = CGImageGetWidth(g), h = CGImageGetHeight(g); CGColorSpaceRef cs = CGColorSpaceCreateDeviceRGB(); CGContextRef c = CGBitmapContextCreate(NULL, w, h, 8, 0, cs, kCGImageAlphaPremultipliedLast); CGColorSpaceRelease(cs); if (!c) return sys;
	CGContextDrawImage(c, CGRectMake(0, 0, w, h), g); CGContextSetBlendMode(c, kCGBlendModeSourceIn); CGContextSetRGBFillColor(c, grey / 255, grey / 255, grey / 255, 1); CGContextFillRect(c, CGRectMake(0, 0, w, h)); CGImageRef m = CGBitmapContextCreateImage(c); CGContextRelease(c); if (!m) return sys;
	NSImage *im = [[NSImage alloc] initWithCGImage: m size: sz]; CGImageRelease(m); [im setTemplate: NO]; return im;
}

static const CGFloat kPad = 10;
/* the icon view's grid as the Mac draws it (measured on 26.7.2, 64 pt icons, 720 wide): a cell is 118 x 116 (gridSpacing 54 + the icon), the first cell starts 5 pt in and 20 pt down, the icon is 24 pt below the top, the label 7 pt below the icon */
static const CGFloat kGridX = 6, kGridY = 20;

@interface FCIconGrid : NSView <NSTextFieldDelegate, NSDraggingSource, NSDraggingDestination>
{ @public NSMutableArray<FCEntry *> *entries, *all; NSString *folder, *filter, *sortKey; CGFloat isize, gridExtra, tsize; BOOL labelRight, showInfo; NSColor *bgColor; NSMutableDictionary *infoCache; NSMutableString *typed; NSTimeInterval typedAt; NSString *springPath, *groupKey; NSMutableArray *cellRects, *headers; __weak FCIconContent *content; NSTextField *editor; FCEntry *editing; BOOL startingEdit; NSPoint dragStart; NSRect rubber; BOOL rubbering; NSInteger dragCandidate; }
- (void)reload;
@end

@implementation FCIconGrid
- (BOOL)isFlipped { return YES; }
- (BOOL)acceptsFirstResponder { return YES; }
- (BOOL)acceptsFirstMouse:(NSEvent *)e { return YES; }
- (void)viewDidMoveToWindow { [self registerForDraggedTypes: @[ NSPasteboardTypeFileURL ]]; }
/* View Options: grid spacing (the default 54 is the real Finder's 112 pt cell for a 64 pt icon), the label under (default) or right of the icon, the text size, the info line */
- (CGFloat)lineH { return ceil((tsize ?: 12) * 1.2); }
- (CGFloat)cellW { return (labelRight ? isize + 124 : isize + 54) + gridExtra; }
- (CGFloat)cellH { return (labelRight ? MAX(isize + 16, 52) : isize + 52 + (showInfo ? [self lineH] : 0)) + gridExtra; }
- (CGFloat)labelW { return labelRight ? 100 : isize + 36; }
- (NSInteger)columns { return MAX(1, (NSInteger)floor((NSWidth(self.superview.bounds) - 2 * kGridX) / [self cellW])); }
- (NSRect)cellRect:(NSUInteger)i { if (cellRects.count == entries.count && i < cellRects.count) return [cellRects[i] rectValue]; NSInteger c = [self columns]; return NSMakeRect(kGridX + (i % c) * [self cellW], kGridY + (i / c) * [self cellH], [self cellW], [self cellH]); }
- (NSRect)iconRect:(NSUInteger)i { NSRect r = [self cellRect: i]; if (labelRight) return NSMakeRect(NSMinX(r) + 8, NSMinY(r) + floor((NSHeight(r) - gridExtra - isize) / 2), isize, isize); return NSMakeRect(NSMinX(r) + floor((NSWidth(r) - gridExtra - isize) / 2), NSMinY(r) + 4, isize, isize); }
- (void)reload
{
	FCHeapPhase("reload begins"); NSArray *old = entries; NSMutableDictionary *byPath = [NSMutableDictionary dictionary]; for (FCEntry *e in old) byPath[e->path] = e; NSMutableArray *next = [NSMutableArray array];
	NSArray *listed = [FCEntry entriesOfFolder: folder showHidden: NO]; FCHeapPhase("reload listed");
	for (FCEntry *e in listed) { FCEntry *o = byPath[e->path]; FCEntry *x = o ?: e; if (o) [x refreshAttributes]; [next addObject: x]; if (!x->asked) { __weak FCIconGrid *w = self; [x loadIconPixels: 128 changed: ^{ FCIconGrid *g = w; if (g && g.window) [g setNeedsDisplay: YES]; }]; } }
	FCHeapPhase("reload icons asked"); all = next; [self applyFilter]; [self layoutSize]; FCHeapPhase("reload laid out"); [self setNeedsDisplay: YES]; [content.owner selectionChanged]; FCHeapPhase("reload done");
}
- (void)applyFilter
{
	NSMutableArray *a = [NSMutableArray array]; for (FCEntry *e in all) if (!filter.length || [e->name rangeOfString: filter options: NSCaseInsensitiveSearch].location != NSNotFound) [a addObject: e];
	[FCEntry sortEntries: a byKey: sortKey];
	entries = a; cellRects = nil; headers = nil;
	if (groupKey.length && ![groupKey isEqualToString: @"none"]) {      /* Group By: the items of a section stay together, in the sort order; the sections' titles are drawn by layoutSize / drawRect: */
		NSArray *gs = FCGroupEntries(a, groupKey); if (gs.count) { NSMutableArray *flat = [NSMutableArray array], *hs = [NSMutableArray array]; for (NSDictionary *d in gs) { [hs addObject: @{ @"title": d[@"title"], @"first": @(flat.count), @"count": @([d[@"entries"] count]) }]; [flat addObjectsFromArray: d[@"entries"]]; } entries = flat; headers = hs; }
	}
}
- (void)layoutSize
{
	if (NSWidth(self.superview.bounds) < 1) return; NSInteger c = [self columns]; NSUInteger rows = entries.count ? (entries.count + c - 1) / c : 0; CGFloat h = MAX(NSHeight(self.superview.bounds), kGridY + kPad + rows * [self cellH]);
	if (headers.count) {
		cellRects = [NSMutableArray array]; CGFloat y = kPad; NSMutableArray *hs = [NSMutableArray array];
		for (NSDictionary *g in headers) { NSUInteger n = [g[@"count"] unsignedIntegerValue], r = (n + c - 1) / c; NSMutableDictionary *m = [g mutableCopy]; m[@"y"] = @(y); [hs addObject: m]; y += 26;
			for (NSUInteger k = 0; k < n; k++) [cellRects addObject: [NSValue valueWithRect: NSMakeRect(kPad + (k % c) * [self cellW], y + (k / c) * [self cellH], [self cellW], [self cellH])]]; y += r * [self cellH] + 6; }
		headers = hs; h = MAX(NSHeight(self.superview.bounds), y + kPad);
	}
	if (access("/tmp/finder-debug", F_OK) == 0) NSLog(@"icon grid: %lu entries, %ld columns, %lu rows, clip %@, frame %@ -> height %.0f", (unsigned long)entries.count, (long)c, (unsigned long)rows, NSStringFromRect(self.superview.bounds), NSStringFromRect(self.frame), h);
	[self setFrameSize: NSMakeSize(NSWidth(self.superview.bounds), h)];
}
- (NSDictionary *)labelAttributes:(BOOL)sel
{
	NSMutableParagraphStyle *ps = [NSMutableParagraphStyle new]; ps.alignment = NSTextAlignmentCenter; ps.lineBreakMode = NSLineBreakByWordWrapping;
	ps.alignment = labelRight ? NSTextAlignmentLeft : NSTextAlignmentCenter;
	return @{ NSFontAttributeName: [NSFont systemFontOfSize: tsize ?: 12], NSForegroundColorAttributeName: sel ? NSColor.alternateSelectedControlTextColor : NSColor.labelColor, NSParagraphStyleAttributeName: ps };
}
- (CGFloat)labelH { return ceil([self lineH] * 2 + 2); }
- (NSRect)labelRect:(NSUInteger)i { NSRect ir = [self iconRect: i]; if (labelRight) return NSMakeRect(NSMaxX(ir) + 8, NSMidY(ir) - [self labelH] / 2 - (showInfo ? [self lineH] / 2 : 0), [self labelW], [self labelH]); return NSMakeRect(NSMidX(ir) - [self labelW] / 2, NSMaxY(ir) + 7, [self labelW], [self labelH]); }
/* "Show item info": folders show their item count, pictures their size in pixels (the real Finder shows the same under the name) */
- (NSString *)infoLine:(FCEntry *)e
{
	if (!infoCache) infoCache = [NSMutableDictionary dictionary]; id c = infoCache[e->path]; if (c) return [c length] ? c : nil; NSString *t = @"";
	if (FCPathIsFolderLike(e->path)) { NSUInteger n = 0; for (NSString *x in [[NSFileManager defaultManager] contentsOfDirectoryAtPath: e->path error: NULL]) if (![x hasPrefix: @"."]) n++; t = [NSString stringWithFormat: @"%lu item%@", (unsigned long)n, n == 1 ? @"" : @"s"]; }
	else if (e->thumb) { CGImageSourceRef src = CGImageSourceCreateWithURL((__bridge CFURLRef)[NSURL fileURLWithPath: e->path], NULL); if (src) { NSDictionary *pr = CFBridgingRelease(CGImageSourceCopyPropertiesAtIndex(src, 0, NULL)); CFRelease(src); if (pr[@"PixelWidth"]) t = [NSString stringWithFormat: @"%@ × %@", pr[@"PixelWidth"], pr[@"PixelHeight"]]; } }
	infoCache[e->path] = t; return t.length ? t : nil;
}
/* the name as the Finder shows it: wrapped to two lines; a name that needs more keeps its beginning and its end (and the extension) with an ellipsis in the middle */
- (NSString *)shownName:(NSString *)n attributes:(NSDictionary *)at
{
	NSStringDrawingOptions o = NSStringDrawingUsesLineFragmentOrigin; CGFloat one = ceil([@"Ag" boundingRectWithSize: NSMakeSize([self labelW], 100) options: o attributes: at].size.height);
	if (ceil([n boundingRectWithSize: NSMakeSize([self labelW], 100) options: o attributes: at].size.height) <= one * 2 + 1) return n;
	NSInteger keep = (NSInteger)n.length; while (keep > 4) { keep--; NSInteger tail = MIN(keep / 2, 12), head = keep - tail; NSString *t = [[n substringToIndex: head] stringByAppendingFormat: @"…%@", [n substringFromIndex: n.length - tail]];
		if (ceil([t boundingRectWithSize: NSMakeSize([self labelW], 100) options: o attributes: at].size.height) <= one * 2 + 1) return t; }
	return n;
}
/* the label's lines as the Finder breaks them: words wrapped to the label width, at most two lines; a name that needs more keeps the first line and the last line is cut in the MIDDLE with an ellipsis ("A rather long file" / "name th…raps.txt": the tail gets the odd character) */
- (NSArray<NSString *> *)labelLines:(NSString *)n attributes:(NSDictionary *)at
{
	CGFloat W = [self labelW]; CGFloat (^wd)(NSString *) = ^CGFloat(NSString *t) { return [t sizeWithAttributes: at].width; };
	if (wd(n) <= W) return @[ n ];
	NSArray *words = [n componentsSeparatedByString: @" "]; NSMutableString *l1 = [NSMutableString string]; NSUInteger i = 0;
	for (; i < words.count; i++) { NSString *t = l1.length ? [l1 stringByAppendingFormat: @" %@", words[i]] : words[i]; if (wd(t) <= W) [l1 setString: t]; else break; }
	NSString *rest;
	if (!l1.length) { NSUInteger k = n.length; while (k > 1 && wd([n substringToIndex: k]) > W) k--; [l1 setString: [n substringToIndex: k]]; rest = [n substringFromIndex: k]; }
	else rest = [[words subarrayWithRange: NSMakeRange(i, words.count - i)] componentsJoinedByString: @" "];
	if (!rest.length) return @[ l1 ];
	if (wd(rest) <= W) return @[ l1, rest ];
	NSUInteger len = rest.length; for (NSUInteger removed = 1; removed < len; removed++) { NSUInteger keep = len - removed, left = keep / 2, right = keep - left; NSString *t = [[rest substringToIndex: left] stringByAppendingFormat: @"…%@", [rest substringFromIndex: len - right]]; if (wd(t) <= W) return @[ l1, t ]; }
	return @[ l1, @"…" ];
}
- (void)drawRect:(NSRect)dirty
{
	BOOL key = self.window.isKeyWindow; if (bgColor) { [bgColor setFill]; NSRectFill(dirty); }
	for (NSDictionary *g in headers) { CGFloat y = [g[@"y"] doubleValue]; if (y + 26 < NSMinY(dirty) || y > NSMaxY(dirty)) continue; [g[@"title"] drawAtPoint: NSMakePoint(kPad + 4, y + 3) withAttributes: @{ NSFontAttributeName: [NSFont systemFontOfSize: 13 weight: NSFontWeightSemibold], NSForegroundColorAttributeName: NSColor.labelColor }];
		NSString *n = [NSString stringWithFormat: @"%@", g[@"count"]]; NSSize z = [n sizeWithAttributes: @{ NSFontAttributeName: [NSFont systemFontOfSize: 11] }]; [n drawAtPoint: NSMakePoint(NSWidth(self.bounds) - kPad - z.width - 4, y + 5) withAttributes: @{ NSFontAttributeName: [NSFont systemFontOfSize: 11], NSForegroundColorAttributeName: NSColor.secondaryLabelColor }]; [[NSColor.separatorColor colorWithAlphaComponent: 0.6] setFill]; NSRectFill(NSMakeRect(kPad, y + 23, NSWidth(self.bounds) - 2 * kPad, 1)); }
	for (NSUInteger i = 0; i < entries.count; i++) {
		FCEntry *e = entries[i]; NSRect cr = [self cellRect: i]; if (!NSIntersectsRect(cr, dirty)) continue; NSRect ir = [self iconRect: i];
		if (e->selected) { NSBezierPath *box = [NSBezierPath bezierPathWithRoundedRect: NSInsetRect(ir, -4, -4) xRadius: 8 yRadius: 8]; [[NSColor colorWithWhite: FCDarkAppearance() ? 1 : 0 alpha: 0.1] setFill]; [box fill]; }       /* the selected icon's tile: (230,230,230) over white, (63,62,63) over the Dark window on the Mac = the label colour at 10 % */
		if (e->icon) { NSSize s = e->icon.size; if (e->thumb && MAX(s.width, s.height) > 0) { CGFloat f = isize * 0.875 / MAX(s.width, s.height); s = NSMakeSize(s.width * f, s.height * f); }       /* a picture's thumbnail: its long side is 7/8 of the icon (56 of 64 on the Mac) */
		NSRect dr = e->thumb ? NSMakeRect(NSMidX(ir) - s.width / 2, NSMidY(ir) - s.height / 2, s.width, s.height) : ir; NSGraphicsContext *gcx = NSGraphicsContext.currentContext; if (e->thumb) { [gcx saveGraphicsState]; NSShadow *shd = [NSShadow new]; shd.shadowOffset = NSMakeSize(0, -1); shd.shadowBlurRadius = 3; shd.shadowColor = [NSColor colorWithWhite: 0 alpha: 0.3]; [shd set]; }       /* a picture's thumbnail carries a soft shadow */
		[e->icon drawInRect: dr fromRect: NSZeroRect operation: NSCompositingOperationSourceOver fraction: 1 respectFlipped: YES hints: nil]; if (e->thumb) [gcx restoreGraphicsState]; }
		if (e == editing) continue;
		NSDictionary *at = [self labelAttributes: e->selected && key]; NSRect lr = [self labelRect: i]; NSArray<NSString *> *lines = [self labelLines: e->name attributes: at];
		CGFloat lh = ceil([@"A\nA" boundingRectWithSize: NSMakeSize(100, 100) options: NSStringDrawingUsesLineFragmentOrigin attributes: at].size.height - [@"A" boundingRectWithSize: NSMakeSize(100, 100) options: NSStringDrawingUsesLineFragmentOrigin attributes: at].size.height); if (lh < 1) lh = 16;
		CGFloat h = lh * lines.count;
		if (e->selected) { [(key ? NSColor.selectedContentBackgroundColor : [NSColor colorWithWhite: 0.5 alpha: 0.3]) setFill];       /* one pill per line, each as wide as its text + 5 pt either side (the stepped selection of the real Finder) */
			for (NSUInteger k = 0; k < lines.count; k++) { CGFloat lw = ceil([lines[k] sizeWithAttributes: at].width); NSRect pill = labelRight ? NSMakeRect(NSMinX(lr) - 5, NSMinY(lr) - 1 + k * lh, lw + 10, lh + (k + 1 == lines.count ? 1 : 0)) : NSMakeRect(NSMidX(lr) - lw / 2 - 5, NSMinY(lr) - 1 + k * lh, lw + 10, lh + (k + 1 == lines.count ? 1 : 0)); [[NSBezierPath bezierPathWithRoundedRect: pill xRadius: 5 yRadius: 5] fill]; } }
		for (NSUInteger k = 0; k < lines.count; k++) [lines[k] drawWithRect: NSMakeRect(NSMinX(lr), NSMinY(lr) + k * lh, NSWidth(lr), lh) options: NSStringDrawingUsesLineFragmentOrigin attributes: at];
		if (showInfo) { NSString *info = [self infoLine: e]; if (info) { NSMutableDictionary *ia = [at mutableCopy]; ia[NSFontAttributeName] = [NSFont systemFontOfSize: (tsize ?: 12) - 1]; ia[NSForegroundColorAttributeName] = e->selected && key ? NSColor.alternateSelectedControlTextColor : NSColor.secondaryLabelColor; [info drawWithRect: NSMakeRect(NSMinX(lr), NSMinY(lr) + h + 2, NSWidth(lr), [self lineH]) options: NSStringDrawingUsesLineFragmentOrigin attributes: ia]; } }
	}
	if (rubbering) { [[NSColor colorWithWhite: 0.5 alpha: 0.15] setFill]; NSRectFillUsingOperation(rubber, NSCompositingOperationSourceOver); [[NSColor colorWithWhite: 0.5 alpha: 0.6] setStroke]; NSFrameRect(rubber); }
}
- (NSInteger)indexAt:(NSPoint)p
{
	for (NSUInteger i = 0; i < entries.count; i++) { if (NSPointInRect(p, NSInsetRect([self iconRect: i], -2, -2)) || NSPointInRect(p, NSInsetRect([self labelRect: i], 0, -2))) return (NSInteger)i; }
	return -1;
}
- (void)endEditing
{
	if (!editor) return; FCEntry *e = editing; NSString *n = editor.stringValue; NSTextField *ed = editor; editor = nil; editing = nil;
	/* the field gives up the first responder BEFORE it leaves the view tree: AppKit's automatic focus ring is hidden when its view resigns; a field taken out of the window first left the ring on the screen at the place of the
	 * field (110 x 32), drawn over the next window that appears (the Connect to Server list, the desktop next to the widgets: glass e2e s30-favorite, s15-newfolder-item) */
	[self.window makeFirstResponder: self]; [ed removeFromSuperview];
	if (e && n.length && ![n isEqualToString: e->name]) { NSString *to = FCRenamePath(e->path, n); if (to) { e->path = to; e->name = n; } }
	[self reload]; [self.window makeFirstResponder: self];
}
- (void)mouseDown:(NSEvent *)ev
{
	if (editor) [self endEditing]; [self.window makeFirstResponder: self];
	NSPoint p = [self convertPoint: ev.locationInWindow fromView: nil]; NSInteger i = [self indexAt: p]; BOOL cmd = (ev.modifierFlags & NSEventModifierFlagCommand) != 0, shift = (ev.modifierFlags & NSEventModifierFlagShift) != 0;
	if (i >= 0 && ev.clickCount == 2) { if (cmd && FCPathIsFolderLike(entries[i]->path)) [[FCController shared] openFolderCommandDouble: entries[i]->path]; else [content.owner openItem: entries[i]->path]; return; }
	dragCandidate = i; dragStart = p;
	if (i >= 0) { FCEntry *e = entries[i]; if (cmd) e->selected = !e->selected; else if (shift) e->selected = YES; else if (!e->selected) { for (FCEntry *o in entries) o->selected = NO; e->selected = YES; } }
	else { if (!cmd && !shift) for (FCEntry *o in entries) o->selected = NO; dragStart = p; rubbering = YES; rubber = NSMakeRect(p.x, p.y, 0, 0); }
	[self setNeedsDisplay: YES]; [content.owner selectionChanged];
}
- (void)draggingSession:(id)s willBeginAtPoint:(NSPoint)p { FCHeapPhase("session begins"); FCDebug(@"drag: session begins"); }
- (void)draggingSession:(id)s endedAtPoint:(NSPoint)p operation:(NSDragOperation)op { if (getenv("FC_KEEPSESSION")) (void)CFBridgingRetain(s); /* test: the session (and with it CoreDrag's drag info) is never released */
	/* The session is released by AppKit right after this call and CoreDrag (HIServices) frees its drag info with it, but its CFMessagePort handler still has two messages queued for that drag info
	 * (LeaveApplication and Completed, sent by CoreDragEndDragging to its own port) and writes into it when they arrive.  On a Mac they come within microseconds, while the freed block is still
	 * the allocator's last free; here the main thread is busy for 40-140 ms first, the block is on a free list by then and libmalloc aborts at the next allocation of that size ("Incorrect checksum
	 * for freed object", DRAG-AND-DROP.md, round 3).  Keeping the session for a few seconds lets the two messages find a live drag info. */
	/* (the block must use `keep`, or the compiler drops the capture and nothing is held; FC_NOHOLD is a test switch: the session is released at once, as AppKit does) */
	if (!getenv("FC_NOHOLD")) { id keep = s; dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 3 * NSEC_PER_SEC), dispatch_get_main_queue(), ^{ FCDebug(@"drag: session %p released", keep); }); }
	FCHeapPhase("session ended"); FCDebug(@"drag: session ended, operation %lu", (unsigned long)op); FCHeapWatchStopSoon(8); }
- (NSDragOperation)draggingSession:(id)s sourceOperationMaskForDraggingContext:(NSDraggingContext)c { return NSDragOperationCopy | NSDragOperationMove | (NSDragOperation)2; }
- (NSString *)dropTargetAt:(NSPoint)p { NSInteger i = [self indexAt: p]; if (i >= 0 && FCPathIsFolderLike(entries[i]->path)) return entries[i]->path; return folder; }
- (NSDragOperation)draggingEntered:(id<NSDraggingInfo>)info { FCDebug(@"drag: entered with %@", FCPathsOfDrag(info)); return FCDropOperation(info, [self dropTargetAt: [self convertPoint: info.draggingLocation fromView: nil]]); }
- (NSDragOperation)draggingUpdated:(id<NSDraggingInfo>)info
{
	NSPoint p = [self convertPoint: info.draggingLocation fromView: nil]; NSInteger i = [self indexAt: p]; NSString *t = i >= 0 && FCPathIsFolderLike(entries[i]->path) ? entries[i]->path : nil;
	if (![t isEqualToString: springPath]) { [NSObject cancelPreviousPerformRequestsWithTarget: self selector: @selector(springOpen:) object: springPath]; springPath = t; id en = CFBridgingRelease(CFPreferencesCopyValue(CFSTR("com.apple.springing.enabled"), kCFPreferencesAnyApplication, kCFPreferencesCurrentUser, kCFPreferencesAnyHost)), dl = CFBridgingRelease(CFPreferencesCopyValue(CFSTR("com.apple.springing.delay"), kCFPreferencesAnyApplication, kCFPreferencesCurrentUser, kCFPreferencesAnyHost)); if (t && (!en || [en boolValue])) [self performSelector: @selector(springOpen:) withObject: t afterDelay: dl ? [dl doubleValue] : 0.5]; }       /* spring-loaded folders: a drag that rests on a folder opens it */
	return [self draggingEntered: info];
}
- (void)springOpen:(NSString *)path { if (![path isEqualToString: springPath]) return; springPath = nil; [content.owner navigateTo: path history: YES]; }
- (void)draggingExited:(id<NSDraggingInfo>)info { [NSObject cancelPreviousPerformRequestsWithTarget: self selector: @selector(springOpen:) object: springPath]; springPath = nil; }
- (void)draggingEnded:(id<NSDraggingInfo>)info { [NSObject cancelPreviousPerformRequestsWithTarget: self selector: @selector(springOpen:) object: springPath]; springPath = nil; }
- (BOOL)performDragOperation:(id<NSDraggingInfo>)info { { NSPoint dl = info.draggingLocation; NSPoint vp = [self convertPoint: dl fromView: nil]; FCDebug(@"drag: perform draggingLocation %@ window frame %@ view point %@ target %@", NSStringFromPoint(dl), NSStringFromRect(self.window.frame), NSStringFromPoint(vp), [self dropTargetAt: vp]); } FCHeapWatchStart(); FCHeapPhase("perform begins"); BOOL ok = FCPerformDrop(info, [self dropTargetAt: [self convertPoint: info.draggingLocation fromView: nil]]); FCHeapPhase("perform dropped"); [self reload]; FCHeapPhase("perform reloaded"); return ok; }
- (void)mouseDragged:(NSEvent *)ev
{
	if (dragCandidate >= 0 && !rubbering) {
		NSPoint p = [self convertPoint: ev.locationInWindow fromView: nil]; if (fabs(p.x - dragStart.x) < 4 && fabs(p.y - dragStart.y) < 4) return; dragCandidate = -1;
		NSMutableArray *paths = [NSMutableArray array], *imgs = [NSMutableArray array], *frames = [NSMutableArray array];
		for (NSUInteger i = 0; i < entries.count; i++) if (entries[i]->selected) { [paths addObject: entries[i]->path]; [imgs addObject: entries[i]->icon ?: (id)NSNull.null]; [frames addObject: [NSValue valueWithRect: [self iconRect: i]]]; }
		FCStartDrag(self, paths, imgs, frames, ev, self); return;
	}
	if (!rubbering) return; NSPoint p = [self convertPoint: ev.locationInWindow fromView: nil]; rubber = NSMakeRect(MIN(p.x, dragStart.x), MIN(p.y, dragStart.y), fabs(p.x - dragStart.x), fabs(p.y - dragStart.y));
	for (NSUInteger i = 0; i < entries.count; i++) entries[i]->selected = NSIntersectsRect(rubber, NSInsetRect([self iconRect: i], -4, -4)); [self setNeedsDisplay: YES]; [content.owner selectionChanged];
}
- (void)mouseUp:(NSEvent *)ev { dragCandidate = -1; rubbering = NO; [self setNeedsDisplay: YES]; }
- (NSMenu *)menuForEvent:(NSEvent *)ev
{
	NSPoint p = [self convertPoint: ev.locationInWindow fromView: nil]; NSInteger i = [self indexAt: p]; if (i >= 0 && !entries[i]->selected) { for (FCEntry *o in entries) o->selected = NO; entries[i]->selected = YES; [self setNeedsDisplay: YES]; }
	NSMutableArray *sel = [NSMutableArray array]; for (FCEntry *e in entries) if (e->selected) [sel addObject: e->path];
	return FCBuildContextMenu(i >= 0 ? 1 : 2, i >= 0 ? sel : @[], [FCController shared]);       /* FCMenu.m */
}
- (void)keyDown:(NSEvent *)ev
{
	NSString *k = ev.charactersIgnoringModifiers; unichar c = k.length ? [k characterAtIndex: 0] : 0; BOOL cmd = (ev.modifierFlags & NSEventModifierFlagCommand) != 0;
	NSInteger cols = [self columns], cur = -1; for (NSUInteger i = 0; i < entries.count; i++) if (entries[i]->selected) cur = (NSInteger)i;
	NSInteger to = -1; if (c == 0xF702) to = cur - 1; else if (c == 0xF703) to = cur + 1; else if (c == 0xF700 && !cmd) to = cur - cols; else if (c == 0xF701) to = cur + cols;
	if (c == 0xF700 && cmd) { [content.owner goEnclosing]; return; }
	if (c == 0xF701 && cmd) { [self openSelected]; return; }
	if (to >= 0 || (cur < 0 && (c == 0xF702 || c == 0xF703 || c == 0xF700 || c == 0xF701))) { if (cur < 0) to = 0; if (to >= 0 && to < (NSInteger)entries.count) { for (FCEntry *e in entries) e->selected = NO; entries[to]->selected = YES; [self setNeedsDisplay: YES]; [content.owner selectionChanged]; } return; }
	if (c == '\r' && !cmd) { [self beginRename]; return; } if (c == ' ' && !typed.length) return;
	/* type to select: the characters typed within a second of each other select the first item whose name begins with them (the real Finder's type-ahead) */
	if (!cmd && !(ev.modifierFlags & (NSEventModifierFlagControl | NSEventModifierFlagOption)) && c >= 0x20 && c < 0xF700) {
		NSTimeInterval now = [NSDate timeIntervalSinceReferenceDate]; if (!typed || now - typedAt > 1.0) typed = [NSMutableString string]; typedAt = now; [typed appendString: ev.characters];
		for (NSUInteger i = 0; i < entries.count; i++) if ([entries[i]->name rangeOfString: typed options: NSCaseInsensitiveSearch | NSAnchoredSearch].location != NSNotFound) { for (FCEntry *e in entries) e->selected = NO; entries[i]->selected = YES; [self scrollRectToVisible: NSInsetRect([self cellRect: i], -4, -4)]; [self setNeedsDisplay: YES]; [content.owner selectionChanged]; break; }
		return; }
	[super keyDown: ev];
}
- (void)openSelected { for (FCEntry *e in entries) if (e->selected) [content.owner openItem: e->path]; }
- (void)beginRename
{
	FCEntry *e = nil; NSUInteger idx = 0; for (NSUInteger i = 0; i < entries.count; i++) if (entries[i]->selected) { e = entries[i]; idx = i; break; } if (!e) return; [self endEditing];
	NSRect lr = [self labelRect: idx]; editor = [[NSTextField alloc] initWithFrame: labelRight ? NSMakeRect(NSMinX(lr) - 2, NSMinY(lr) - 2, 108, [self labelH]) : NSMakeRect(NSMidX(lr) - 54, NSMinY(lr) - 2, 108, [self labelH])]; editing = e; editor.stringValue = e->name; editor.font = [NSFont systemFontOfSize: tsize ?: 12]; editor.alignment = labelRight ? NSTextAlignmentLeft : NSTextAlignmentCenter; editor.delegate = self; editor.target = self; editor.action = @selector(endEditing);
	/* making the field the first responder replaces the window's field editor, which posts controlTextDidEndEditing of the field itself before the editing has begun (as on the desktop): ignore that one */
	startingEdit = YES; [self addSubview: editor]; [self.window makeFirstResponder: editor]; [editor selectText: nil]; startingEdit = NO; [self setNeedsDisplay: YES];
}
- (void)controlTextDidEndEditing:(NSNotification *)n { if (startingEdit) return; [self endEditing]; }
- (void)setFrameSize:(NSSize)s { [super setFrameSize: s]; }
@end

@implementation FCIconContent
{ FCIconGrid *grid; NSScrollView *scroll; CGFloat topInset; }
@synthesize owner;
- (instancetype)initWithFrame:(NSRect)f
{
	if ((self = [super initWithFrame: f])) {
		grid = [[FCIconGrid alloc] initWithFrame: NSMakeRect(0, 0, f.size.width, f.size.height)]; grid->content = self; grid->isize = 64; grid->tsize = 12; self.accessibilityLabel = @"icon view";
		if (access("/tmp/finder-noscroll", F_OK) == 0) { grid.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable; [self addSubview: grid]; }
		else { scroll = [[NSScrollView alloc] initWithFrame: NSMakeRect(0, 0, f.size.width, f.size.height)]; scroll.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable; scroll.hasVerticalScroller = YES; scroll.scrollerStyle = NSScrollerStyleOverlay; scroll.drawsBackground = NO; scroll.documentView = grid; [self addSubview: scroll]; }
	}
	return self;
}
/* the toolbar's height as the scroll view's top content inset (the view runs under the toolbar, FCBrowser relayout); the first row stays where it was, scrolled content passes under the toolbar */
- (void)setTopInset:(CGFloat)t
{
	if (!scroll || t == topInset) return;
	CGFloat was = topInset; topInset = t; struct { CGFloat t, l, b, r; } ei = { t, 0, 0, 0 };
	NSValue *v = [NSValue valueWithBytes: &ei objCType: "{NSEdgeInsets=dddd}"];
	[scroll setValue: @NO forKey: @"automaticallyAdjustsContentInsets"]; [scroll setValue: v forKey: @"contentInsets"]; [scroll setValue: v forKey: @"scrollerInsets"];
	NSView *cv = [scroll valueForKey: @"contentView"]; NSPoint o = cv.bounds.origin;
	if (o.y <= -was + 0.5) { ((void (*)(id, SEL, NSPoint))objc_msgSend)(cv, NSSelectorFromString(@"scrollToPoint:"), NSMakePoint(o.x, -t)); [scroll performSelector: NSSelectorFromString(@"reflectScrolledClipView:") withObject: cv]; }
}
- (void)setFolder:(NSString *)path { grid->folder = [path copy]; grid->entries = nil; grid->all = nil; [grid reload]; [grid scrollPoint: NSMakePoint(0, -topInset)]; }
- (void)setFilter:(NSString *)t { grid->filter = [t copy]; [grid applyFilter]; [grid layoutSize]; [grid setNeedsDisplay: YES]; [owner selectionChanged]; }
- (void)setSortKey:(NSString *)k { grid->sortKey = [k copy]; [grid applyFilter]; [grid setNeedsDisplay: YES]; }
- (void)setIconSize:(CGFloat)s { grid->isize = MAX(16, MIN(128, s)); [grid layoutSize]; [grid setNeedsDisplay: YES]; }
- (void)applyViewSettings:(NSDictionary *)s
{
	grid->isize = MAX(16, MIN(128, [s[@"iconSize"] doubleValue] ?: 64)); grid->gridExtra = [s[@"gridSpacing"] doubleValue] - 54; grid->tsize = [s[@"textSize"] doubleValue] ?: 12; grid->labelRight = s[@"labelOnBottom"] && ![s[@"labelOnBottom"] boolValue]; grid->showInfo = [s[@"showItemInfo"] boolValue];
	grid->bgColor = [s[@"backgroundType"] intValue] == 1 ? [NSColor colorWithSRGBRed: [s[@"backgroundColorRed"] doubleValue] green: [s[@"backgroundColorGreen"] doubleValue] blue: [s[@"backgroundColorBlue"] doubleValue] alpha: 1] : nil;
	grid->sortKey = FCSortKeyName(s[@"arrangeBy"]); grid->groupKey = s[@"groupBy"]; grid->infoCache = nil; [grid applyFilter]; [grid layoutSize]; [grid setNeedsDisplay: YES];
}
- (void)reload { [grid reload]; }
- (void)resizeSubviewsWithOldSize:(NSSize)o { [super resizeSubviewsWithOldSize: o]; [grid layoutSize]; [grid setNeedsDisplay: YES]; }
- (NSUInteger)itemCount { return grid->entries.count; }
- (NSArray<NSString *> *)selectedPaths { NSMutableArray *a = [NSMutableArray array]; for (FCEntry *e in grid->entries) if (e->selected) [a addObject: e->path]; return a; }
- (void)selectPaths:(NSArray<NSString *> *)paths { for (FCEntry *e in grid->entries) e->selected = [paths containsObject: e->path]; [grid setNeedsDisplay: YES]; }
- (NSRect)quickLookWindowRectForPath:(NSString *)p
{
	for (NSUInteger i = 0; i < grid->entries.count; i++) { FCEntry *e = grid->entries[i]; if (![e->path isEqualToString: p]) continue; NSRect r = [grid iconRect: i]; if (e->thumb && e->icon) { NSSize s = e->icon.size; r = NSMakeRect(NSMidX(r) - s.width / 2, NSMidY(r) - s.height / 2, s.width, s.height); }
		return NSIntersectsRect(r, grid.visibleRect) ? [grid convertRect: r toView: nil] : NSZeroRect; }
	return NSZeroRect;
}
- (NSImage *)quickLookImageForPath:(NSString *)p { for (FCEntry *e in grid->entries) if ([e->path isEqualToString: p]) return e->icon; return nil; }
- (void)beginRename { [grid beginRename]; }
- (void)selectAll { for (FCEntry *e in grid->entries) e->selected = YES; [grid setNeedsDisplay: YES]; }
- (void)deselectAll { for (FCEntry *e in grid->entries) e->selected = NO; [grid setNeedsDisplay: YES]; }
@end

/* ---- the sidebar: the material is the NSVisualEffectView's own, the rows are drawn by a view inside it ---- */
@interface FCSidebarList : NSView { @public NSMutableArray<NSDictionary *> *rows; NSString *current; __weak FCBrowser *owner; } @end
@implementation FCSidebarList
- (BOOL)isFlipped { return YES; }
- (CGFloat)rowY:(NSUInteger)i { CGFloat y = 52; for (NSUInteger k = 0; k < i; k++) y += rows[k][@"header"] ? 30 : 32; return y; }
- (void)drawRect:(NSRect)dirty
{
	for (NSUInteger i = 0; i < rows.count; i++) {
		NSDictionary *r = rows[i]; CGFloat y = [self rowY: i];
		if (r[@"header"]) { [r[@"header"] drawAtPoint: NSMakePoint(22, y + 8) withAttributes: @{ NSFontAttributeName: [NSFont systemFontOfSize: 11 weight: NSFontWeightSemibold], NSForegroundColorAttributeName: NSColor.secondaryLabelColor }]; continue; }
		BOOL sel = [r[@"path"] isEqualToString: current];
		if (sel) { [[NSColor colorWithWhite: 0.5 alpha: 0.22] setFill]; [[NSBezierPath bezierPathWithRoundedRect: NSMakeRect(10, y, NSWidth(self.bounds) - 20, 30) xRadius: 10 yRadius: 10] fill]; }
		NSImage *im = FCSymbol(r[@"symbol"], 16, 90); if (im) [im drawInRect: NSMakeRect(22, y + 7, 16, 16) fromRect: NSZeroRect operation: NSCompositingOperationSourceOver fraction: 1 respectFlipped: YES hints: nil];
		[r[@"name"] drawAtPoint: NSMakePoint(48, y + 7) withAttributes: @{ NSFontAttributeName: [NSFont systemFontOfSize: 13], NSForegroundColorAttributeName: NSColor.labelColor }];
	}
}
- (void)mouseDown:(NSEvent *)e
{
	NSPoint p = [self convertPoint: e.locationInWindow fromView: nil];
	for (NSUInteger i = 0; i < rows.count; i++) { if (rows[i][@"header"]) continue; CGFloat y = [self rowY: i]; if (p.y >= y && p.y < y + 30) { [owner navigateTo: rows[i][@"path"] history: YES]; return; } }
}
@end

@implementation FCSidebar
{ FCSidebarList *list; }
@synthesize owner;
- (instancetype)initWithFrame:(NSRect)f
{
	if ((self = [super initWithFrame: f])) {
		self.material = NSVisualEffectMaterialSidebar; self.blendingMode = NSVisualEffectBlendingModeBehindWindow; self.state = NSVisualEffectStateFollowsWindowActiveState;
		NSString *home = NSHomeDirectory(); NSMutableArray *rows = [NSMutableArray array];
		[rows addObject: @{ @"header": @"Favorites" }];
		for (NSArray *r in @[ @[ @"Applications", @"/Applications", @"app" ], @[ @"Desktop", [home stringByAppendingPathComponent: @"Desktop"], @"menubar.dock.rectangle" ], @[ @"Documents", [home stringByAppendingPathComponent: @"Documents"], @"doc" ],
			@[ @"Downloads", [home stringByAppendingPathComponent: @"Downloads"], @"arrow.down.circle" ], @[ home.lastPathComponent, home, @"house" ] ]) [rows addObject: @{ @"name": r[0], @"path": r[1], @"symbol": r[2] }];
		[rows addObject: @{ @"header": @"Locations" }]; [rows addObject: @{ @"name": @"Macintosh HD", @"path": @"/", @"symbol": @"internaldrive" }];
		for (NSString *n in [[NSFileManager defaultManager] contentsOfDirectoryAtPath: @"/Volumes" error: NULL]) { if ([n hasPrefix: @"."]) continue; [rows addObject: @{ @"name": n, @"path": [@"/Volumes" stringByAppendingPathComponent: n], @"symbol": @"externaldrive" }]; }
		list = [[FCSidebarList alloc] initWithFrame: NSMakeRect(0, 0, f.size.width, f.size.height)]; list.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable; list->rows = rows; [self addSubview: list];
	}
	return self;
}
- (void)setOwner:(FCBrowser *)o { owner = o; list->owner = o; }
- (void)setCurrent:(NSString *)path { list->current = [path copy]; [list setNeedsDisplay: YES]; }
@end

/* ---- the path bar: the folders from the root to the window's folder, a click goes there ---- */
@implementation FCPathBar
{ NSString *folder; __weak FCBrowser *owner; NSMutableArray<NSValue *> *rects; NSMutableArray<NSString *> *paths; }
- (BOOL)isFlipped { return YES; }
- (void)setFolder:(NSString *)path owner:(FCBrowser *)b { folder = [path copy]; owner = b; [self setNeedsDisplay: YES]; }
- (void)drawRect:(NSRect)dirty
{
	rects = [NSMutableArray array]; paths = [NSMutableArray array]; NSMutableArray *parts = [NSMutableArray array]; NSString *p = folder; while (p.length && ![p isEqualToString: @"/"]) { [parts insertObject: p atIndex: 0]; p = p.stringByDeletingLastPathComponent; } [parts insertObject: @"/" atIndex: 0];
	NSDictionary *at = @{ NSFontAttributeName: [NSFont systemFontOfSize: 11], NSForegroundColorAttributeName: NSColor.secondaryLabelColor }; CGFloat x = 12;
	for (NSString *q in parts) { NSString *t = [q isEqualToString: @"/"] ? @"Macintosh HD" : q.lastPathComponent; NSSize s = [t sizeWithAttributes: at]; [t drawAtPoint: NSMakePoint(x, 5) withAttributes: at]; [rects addObject: [NSValue valueWithRect: NSMakeRect(x, 0, s.width, 24)]]; [paths addObject: q]; x += s.width; if (q != parts.lastObject) { [@"  ›  " drawAtPoint: NSMakePoint(x, 5) withAttributes: at]; x += [@"  ›  " sizeWithAttributes: at].width; } }
}
- (void)mouseDown:(NSEvent *)e { NSPoint p = [self convertPoint: e.locationInWindow fromView: nil]; for (NSUInteger i = 0; i < rects.count; i++) if (NSPointInRect(p, rects[i].rectValue)) { [owner navigateTo: paths[i] history: YES]; return; } }
@end
