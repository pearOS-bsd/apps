#import "FCPreviewPane.h"
#import "FCEntry.h"
#import <ImageIO/ImageIO.h>
extern BOOL FCDarkAppearance(void);

@implementation FCPreviewPane
{ BOOL gallery; NSString *path; FCEntry *entry; NSString *textPreview; NSString *kindLine; NSArray<NSArray<NSString *> *> *rows; NSUInteger count; NSRect moreRect; }
- (BOOL)isFlipped { return YES; }
- (BOOL)acceptsFirstMouse:(NSEvent *)e { return YES; }
- (instancetype)initWithFrame:(NSRect)f gallery:(BOOL)g { if ((self = [super initWithFrame: f])) { gallery = g; self.accessibilityLabel = g ? @"inspector" : @"preview"; } return self; }

- (void)setPaths:(NSArray<NSString *> *)paths
{
	count = paths.count; path = paths.count == 1 ? paths[0] : nil; entry = nil; textPreview = nil; kindLine = nil; rows = nil;
	if (path) {
		entry = [FCEntry new]; entry->name = path.lastPathComponent; entry->path = path; [entry refreshAttributes]; BOOL folder = FCPathIsFolderLike(path); NSString *kind = gallery ? FCListKindString(path) : FCKindOfPath(path); NSMutableArray *r = [NSMutableArray array];
		if (folder) { NSUInteger n = [[NSFileManager defaultManager] contentsOfDirectoryAtPath: path error: NULL].count; kindLine = [NSString stringWithFormat: @"%@ - %lu item%@", kind, (unsigned long)n, n == 1 ? @"" : @"s"]; }
		else kindLine = [NSString stringWithFormat: @"%@ - %@", kind, FCByteString(entry->size)];
		[r addObject: @[ @"Created", FCRelativeDateString(entry->created) ]]; [r addObject: @[ @"Modified", FCRelativeDateString(entry->modified) ]];
		CGImageSourceRef src = folder ? NULL : CGImageSourceCreateWithURL((__bridge CFURLRef)[NSURL fileURLWithPath: path], NULL);
		if (src) { NSDictionary *pr = CFBridgingRelease(CGImageSourceCopyPropertiesAtIndex(src, 0, NULL)); CFRelease(src); id w = pr[@"PixelWidth"], h = pr[@"PixelHeight"]; if (w && h) [r insertObject: @[ @"Dimensions", [NSString stringWithFormat: @"%@ × %@", w, h] ] atIndex: 0]; }
		rows = r;
		if (!folder && entry->size < 4 * 1024 * 1024) {       /* a text file shows its beginning in the preview box */
			NSData *d = [NSData dataWithContentsOfFile: path options: NSDataReadingMappedIfSafe error: NULL]; if (d.length > 2048) d = [d subdataWithRange: NSMakeRange(0, 2048)];
			NSString *t = d.length ? [[NSString alloc] initWithData: d encoding: NSUTF8StringEncoding] : nil; if (t.length && [path.pathExtension.lowercaseString isEqualToString: @"txt"] | [kind hasPrefix: @"Plain Text"] | [kind hasPrefix: @"CSV"]) textPreview = t;
		}
		__weak FCPreviewPane *w = self; [entry loadIconPixels: 256 changed: ^{ [w setNeedsDisplay: YES]; }];
	} else if (count > 1) kindLine = [NSString stringWithFormat: @"%lu items selected", (unsigned long)count];
	[self setNeedsDisplay: YES];
}

static NSDictionary *Attr(CGFloat size, NSFontWeight w, NSColor *c, NSLineBreakMode lb, NSTextAlignment al)
{
	NSMutableParagraphStyle *p = [NSMutableParagraphStyle new]; p.lineBreakMode = lb; p.alignment = al;
	return @{ NSFontAttributeName: [NSFont systemFontOfSize: size weight: w], NSForegroundColorAttributeName: c, NSParagraphStyleAttributeName: p };
}
- (void)drawIcon:(NSImage *)im in:(NSRect)box
{
	if (!im) return; NSSize s = im.size; CGFloat k = MIN(NSWidth(box) / s.width, NSHeight(box) / s.height); NSRect dr = NSMakeRect(NSMidX(box) - s.width * k / 2, NSMidY(box) - s.height * k / 2, s.width * k, s.height * k);
	[im drawInRect: dr fromRect: NSZeroRect operation: NSCompositingOperationSourceOver fraction: 1 respectFlipped: YES hints: nil];
}
- (void)drawRect:(NSRect)dirty
{
	CGFloat W = NSWidth(self.bounds), x0 = gallery ? 9 : 10, top = gallery ? 24 : 9, y = top; moreRect = NSZeroRect;
	if (gallery) {      /* the inspector's glass on the Mac, sampled from the Mac VM (26.7.2): a vertical tint, light blue at the top to neutral, down to the rule above More..., and a 1 px highlight at its left edge */
		BOOL dk = FCDarkAppearance(); static const CGFloat ky[7] = { 0, 4, 34, 84, 184, 284, 384 };
		static const CGFloat lc[7][3] = { { 226, 241, 250 }, { 228, 242, 251 }, { 233, 246, 255 }, { 237, 246, 255 }, { 242, 246, 252 }, { 245, 246, 249 }, { 247, 245, 247 } };
		static const CGFloat dc[7][3] = { { 31, 40, 52 }, { 32, 41, 52 }, { 33, 41, 51 }, { 36, 42, 49 }, { 40, 42, 47 }, { 43, 44, 46 }, { 47, 45, 47 } };
		CGFloat endY = MAX(NSHeight(self.bounds) - 52, 100); for (CGFloat yy = 0; yy < endY; yy += 2) { int k = 0; while (k < 5 && yy >= ky[k + 1]) k++; CGFloat t = MIN(1, MAX(0, (yy - ky[k]) / (ky[k + 1] - ky[k]))); const CGFloat (*c)[3] = dk ? dc : lc;
			[[NSColor colorWithSRGBRed: (c[k][0] + (c[k + 1][0] - c[k][0]) * t) / 255 green: (c[k][1] + (c[k + 1][1] - c[k][1]) * t) / 255 blue: (c[k][2] + (c[k + 1][2] - c[k][2]) * t) / 255 alpha: 1] setFill]; NSRectFill(NSMakeRect(0, yy, W, 2)); }
		[[NSColor colorWithWhite: 1 alpha: 0.15] setFill]; NSRectFill(NSMakeRect(1, 0, 1, endY));
	}
	if (!path) { if (kindLine.length) [kindLine drawWithRect: NSMakeRect(x0, y + 40, W - 2 * x0, 18) options: NSStringDrawingUsesLineFragmentOrigin attributes: Attr(13, NSFontWeightRegular, NSColor.secondaryLabelColor, NSLineBreakByWordWrapping, NSTextAlignmentCenter)]; return; }
	NSString *name = entry->name; NSColor *sec = NSColor.secondaryLabelColor;
	if (gallery) {
		[self drawIcon: entry->icon in: NSMakeRect(x0 + 8, y, 32, 40)];
		[name drawWithRect: NSMakeRect(x0 + 57, y + 3, W - x0 - 57 - 8, 18) options: NSStringDrawingUsesLineFragmentOrigin attributes: Attr(15, NSFontWeightMedium, NSColor.labelColor, NSLineBreakByTruncatingMiddle, NSTextAlignmentLeft)];       /* 15 / 14 pt on the Mac (the name is 132 pt wide, ours was 121 at 14) */
		[kindLine drawWithRect: NSMakeRect(x0 + 57, y + 24, W - x0 - 57 - 8, 18) options: NSStringDrawingUsesLineFragmentOrigin attributes: Attr(14, NSFontWeightRegular, sec, NSLineBreakByTruncatingTail, NSTextAlignmentLeft)];
		y += 72;
	} else {
		NSRect box = NSMakeRect(x0, y, W - x0 - 27, 231); [NSColor.controlBackgroundColor setFill]; [[NSBezierPath bezierPathWithRoundedRect: box xRadius: 6 yRadius: 6] fill]; [[NSColor.separatorColor colorWithAlphaComponent: 0.5] setStroke]; [[NSBezierPath bezierPathWithRoundedRect: box xRadius: 6 yRadius: 6] stroke];
		if (textPreview && !entry->thumb) [textPreview drawWithRect: NSInsetRect(box, 8, 8) options: NSStringDrawingUsesLineFragmentOrigin attributes: Attr(11, NSFontWeightRegular, NSColor.labelColor, NSLineBreakByWordWrapping, NSTextAlignmentLeft)];
		else [self drawIcon: entry->icon in: NSInsetRect(box, 14, 14)];
		y = NSMaxY(box) + 36; [name drawWithRect: NSMakeRect(x0, y - 9, W - 2 * x0, 18) options: NSStringDrawingUsesLineFragmentOrigin attributes: Attr(14, NSFontWeightMedium, NSColor.labelColor, NSLineBreakByTruncatingMiddle, NSTextAlignmentLeft)];
		y += 21; [kindLine drawWithRect: NSMakeRect(x0, y - 9, W - 2 * x0, 18) options: NSStringDrawingUsesLineFragmentOrigin attributes: Attr(13, NSFontWeightRegular, sec, NSLineBreakByTruncatingTail, NSTextAlignmentLeft)];
		y += 15;
	}
	/* Information */
	[@"Information" drawWithRect: NSMakeRect(x0, y + 8, W - 2 * x0, 18) options: NSStringDrawingUsesLineFragmentOrigin attributes: Attr(13, NSFontWeightSemibold, NSColor.labelColor, NSLineBreakByTruncatingTail, NSTextAlignmentLeft)];
	y += 26; NSDictionary *la = Attr(11, NSFontWeightMedium, sec, NSLineBreakByTruncatingTail, NSTextAlignmentLeft), *va = Attr(11, NSFontWeightSemibold, NSColor.labelColor, NSLineBreakByTruncatingTail, NSTextAlignmentRight);
	BOOL first = YES; y -= 4;
	for (NSArray *r in rows) {
		if (!first) { [[NSColor.separatorColor colorWithAlphaComponent: 0.6] setFill]; NSRectFill(NSMakeRect(x0, y + 1, W - 2 * x0 - (gallery ? 0 : 27), 1)); } first = NO; y += 3;
		[r[0] drawWithRect: NSMakeRect(x0, y + 1, 80, 16) options: NSStringDrawingUsesLineFragmentOrigin attributes: la]; [r[1] drawWithRect: NSMakeRect(x0 + 70, y + 1, W - 2 * x0 - 70 - (gallery ? 8 : 27), 16) options: NSStringDrawingUsesLineFragmentOrigin attributes: va]; y += 20;
	}
	if (gallery) {
		y += 18; [@"Tags" drawWithRect: NSMakeRect(x0, y, W - 2 * x0, 18) options: NSStringDrawingUsesLineFragmentOrigin attributes: Attr(13, NSFontWeightSemibold, NSColor.labelColor, NSLineBreakByTruncatingTail, NSTextAlignmentLeft)];
		y += 20; [@"Add Tags..." drawWithRect: NSMakeRect(x0, y, W - 2 * x0, 18) options: NSStringDrawingUsesLineFragmentOrigin attributes: Attr(13, NSFontWeightRegular, NSColor.tertiaryLabelColor, NSLineBreakByTruncatingTail, NSTextAlignmentLeft)];
	}
	/* More... (a circle with an ellipsis over the label), at the bottom */
	CGFloat my = MAX(y + 30, NSHeight(self.bounds) - (gallery ? 52 : 76)); [[NSColor.separatorColor colorWithAlphaComponent: 0.6] setFill]; NSRectFill(NSMakeRect(0, my - 17, W, 1)); NSRect c = NSMakeRect(W / 2 - 8, my, 16, 16); moreRect = NSMakeRect(W / 2 - 34, my - 4, 68, 46);
	[sec setStroke]; NSBezierPath *o = [NSBezierPath bezierPathWithOvalInRect: c]; o.lineWidth = 1; [o stroke]; [sec setFill];
	for (int i = -1; i <= 1; i++) [[NSBezierPath bezierPathWithOvalInRect: NSMakeRect(NSMidX(c) - 1 + i * 4, NSMidY(c) - 1, 2, 2)] fill];
	[@"More..." drawWithRect: NSMakeRect(0, my + 22, W, 16) options: NSStringDrawingUsesLineFragmentOrigin attributes: Attr(11, NSFontWeightRegular, sec, NSLineBreakByTruncatingTail, NSTextAlignmentCenter)];
}
- (void)mouseDown:(NSEvent *)e { NSPoint p = [self convertPoint: e.locationInWindow fromView: nil]; if (path && NSPointInRect(p, moreRect)) FCShowGetInfo(path); }
@end
