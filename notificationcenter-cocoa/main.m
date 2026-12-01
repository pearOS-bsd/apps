/* NotificationCenter (Cocoa): the desktop widgets.  Measured on the real Mac (VM 26.7.2, 1280 x 800, 2026-12-01): the widgets are NOT windows of the Finder but of Notification Center, one window per widget at level
 * -2147483601 (two above the desktop icons' -2147483603), 180 x 180 for a small one and 360 x 180 for a medium one, the first at 8, 38 (the 8 point margin of the placement below + the menu bar's 30), a column and a row
 * 180 apart.  Their state is in the preferences of com.apple.notificationcenterui:
 *   widgets.DesktopWidgetPlacementStorage  a binary plist: NumberedDisplays > { Number, Resolutions > { Size, Groups > { Origin, Items > { Identifier, Column, Row, Size (Small / Medium / Large / ExtraLarge), ZOrder } } } }
 *   widgets.instances                       an array of binary plists, one per widget: { uuid, widget: an NSKeyedArchiver of a CHSWidget { family (1 small, 2 medium ...), kind, extensionIdentity { extensionBundleIdentifier, containerBundleIdentifier }, intent } }
 * This program reads and keeps those, so a configuration made on a Mac is the one shown here, and draws the widgets that it can draw itself (the Calendar month, a clock); a widget of an extension that it cannot run
 * (WidgetKit extensions need chronod and PlugInKit) shows the placeholder that the real one shows when it has nothing to show.  docs/development/FINDER-REPLACEMENT.md. */
#ifdef FC_OPEN_HEADERS
#import "../finder-cocoa/compat/FCAppKit.h"
#else
#import <Cocoa/Cocoa.h>
#endif

static NSString *const kDomain = @"com.apple.notificationcenterui";
static const NSWindowLevel kWidgetLevel = -2147483601;
static const CGFloat kCell = 180, kMargin = 8, kMenuBar = 30;

/* ---- the archived widget: what the key-value archive says, without the classes of ChronoKit ---- */
static id Resolve(NSArray *objects, id v) { if ([v isKindOfClass: NSClassFromString(@"CFKeyedArchiverUID")]) { NSInteger i = [[v valueForKey: @"value"] integerValue]; return i < (NSInteger)objects.count ? objects[i] : nil; } return v; }
static NSDictionary *DescribeWidget(NSData *archive)
{
	NSDictionary *pl = [NSPropertyListSerialization propertyListWithData: archive options: 0 format: NULL error: NULL]; NSArray *objs = pl[@"$objects"]; if (!objs) return nil;
	NSDictionary *root = Resolve(objs, pl[@"$top"][@"root"]); if (![root isKindOfClass: [NSDictionary class]]) return nil;
	NSDictionary *ext = Resolve(objs, root[@"extensionIdentity"]); NSString *kind = Resolve(objs, root[@"kind"]), *bundle = [ext isKindOfClass: [NSDictionary class]] ? Resolve(objs, ext[@"extensionBundleIdentifier"]) : nil;
	return @{ @"family": root[@"family"] ?: @1, @"kind": [kind isKindOfClass: [NSString class]] ? kind : @"", @"extension": [bundle isKindOfClass: [NSString class]] ? bundle : @"" };
}

@interface NCWidgetView : NSView { @public NSString *kind, *extension; NSInteger family; }
@end

@implementation NCWidgetView
- (BOOL)isFlipped { return YES; }
- (BOOL)isOpaque { return NO; }
- (void)drawRect:(NSRect)dirty
{
	NSRect card = NSInsetRect(self.bounds, kMargin, kMargin); [NSGraphicsContext saveGraphicsState]; [[NSBezierPath bezierPathWithRoundedRect: card xRadius: 22 yRadius: 22] addClip];
	if ([kind hasSuffix: @"CalendarMonthWidget"]) [self drawMonth: card];
	else if ([extension hasPrefix: @"com.apple.weather"]) [self drawPlaceholder: card tint: [NSColor colorWithSRGBRed: 0.1 green: 0.4 blue: 0.7 alpha: 0.35] lines: @[ @"Location", @"Access", @"Needed" ] big: NO];
	else if ([extension hasPrefix: @"com.apple.Photos"]) [self drawPlaceholder: card tint: [NSColor colorWithWhite: 0 alpha: 0.5] lines: @[ @"Photos will appear here when they are", @"finished processing" ] big: YES];
	else [self drawPlaceholder: card tint: [NSColor colorWithWhite: 0.15 alpha: 0.8] lines: @[ extension.length ? extension : @"Widget" ] big: NO];
	[NSGraphicsContext restoreGraphicsState];
}
- (void)drawPlaceholder:(NSRect)r tint:(NSColor *)tint lines:(NSArray *)lines big:(BOOL)big
{
	[tint setFill]; NSRectFill(r); NSMutableParagraphStyle *ps = [NSMutableParagraphStyle new]; ps.alignment = NSTextAlignmentCenter;
	NSDictionary *at = @{ NSFontAttributeName: [NSFont systemFontOfSize: big ? 10 : 15 weight: NSFontWeightSemibold], NSForegroundColorAttributeName: [NSColor colorWithWhite: 1 alpha: 0.7], NSParagraphStyleAttributeName: ps };
	NSString *t = [lines componentsJoinedByString: @"\n"]; NSRect tb = [t boundingRectWithSize: r.size options: NSStringDrawingUsesLineFragmentOrigin attributes: at]; [t drawWithRect: NSMakeRect(NSMinX(r), NSMidY(r) - NSHeight(tb) / 2 + (big ? 30 : 0), NSWidth(r), NSHeight(tb)) options: NSStringDrawingUsesLineFragmentOrigin attributes: at];
}
- (void)drawMonth:(NSRect)r
{
	[[NSColor colorWithSRGBRed: 0.05 green: 0.2 blue: 0.4 alpha: 0.45] setFill]; NSRectFill(r); NSCalendar *cal = [NSCalendar currentCalendar]; cal.firstWeekday = 2; NSDate *now = [NSDate date];
	NSDateComponents *c = [cal components: NSCalendarUnitYear | NSCalendarUnitMonth | NSCalendarUnitDay fromDate: now]; NSDate *first = [cal dateFromComponents: ({ NSDateComponents *f = [c copy]; f.day = 1; f; })];
	NSInteger days = [cal rangeOfUnit: NSCalendarUnitDay inUnit: NSCalendarUnitMonth forDate: first].length, lead = ([cal component: NSCalendarUnitWeekday fromDate: first] - cal.firstWeekday + 7) % 7;
	NSDateFormatter *df = [NSDateFormatter new]; df.dateFormat = @"MMMM"; [[df stringFromDate: now].uppercaseString drawAtPoint: NSMakePoint(NSMinX(r) + 12, NSMinY(r) + 10) withAttributes: @{ NSFontAttributeName: [NSFont systemFontOfSize: 10 weight: NSFontWeightSemibold], NSForegroundColorAttributeName: [NSColor colorWithWhite: 1 alpha: 0.7] }];       /* the monochrome style of a widget while another application is in front */
	CGFloat cw = (NSWidth(r) - 24) / 7, top = NSMinY(r) + 30; NSDictionary *dim = @{ NSFontAttributeName: [NSFont systemFontOfSize: 9 weight: NSFontWeightSemibold], NSForegroundColorAttributeName: [NSColor colorWithWhite: 1 alpha: 0.45] };
	NSArray *wd = @[ @"M", @"T", @"W", @"T", @"F", @"S", @"S" ]; for (int i = 0; i < 7; i++) { NSSize s = [wd[i] sizeWithAttributes: dim]; [wd[i] drawAtPoint: NSMakePoint(NSMinX(r) + 12 + i * cw + (cw - s.width) / 2, top) withAttributes: dim]; }
	for (NSInteger d = 1; d <= days; d++) {
		NSInteger idx = lead + d - 1, col = idx % 7, row = idx / 7; NSString *t = [NSString stringWithFormat: @"%ld", (long)d]; BOOL today = d == c.day; CGFloat cx = NSMinX(r) + 12 + col * cw + cw / 2, cy = top + 20 + row * 17 + 7;
		if (today) { [[NSColor colorWithWhite: 1 alpha: 0.7] setFill]; [[NSBezierPath bezierPathWithOvalInRect: NSMakeRect(cx - 8, cy - 8, 16, 16)] fill]; }
		NSDictionary *at = @{ NSFontAttributeName: [NSFont systemFontOfSize: 9.5 weight: today ? NSFontWeightBold : NSFontWeightMedium], NSForegroundColorAttributeName: today ? [NSColor colorWithSRGBRed: 0.05 green: 0.2 blue: 0.4 alpha: 1] : [NSColor colorWithWhite: 1 alpha: col >= 5 ? 0.45 : 0.9] }; NSSize s = [t sizeWithAttributes: at]; [t drawAtPoint: NSMakePoint(cx - s.width / 2, cy - s.height / 2) withAttributes: at];
	}
}
@end

@interface NCController : NSObject <NSApplicationDelegate> { NSMutableArray<NSWindow *> *windows; } @end
@implementation NCController
- (NSArray *)layout
{
	/* the placement of the preferences, else the one a fresh Mac has: a small Calendar month, a small Weather and a medium Photos below them */
	NSDictionary *w = CFBridgingRelease(CFPreferencesCopyAppValue(CFSTR("widgets"), (__bridge CFStringRef)kDomain)); NSMutableDictionary *byId = [NSMutableDictionary dictionary]; NSMutableArray *out = [NSMutableArray array];
	for (NSData *d in w[@"instances"]) { NSDictionary *inst = [NSPropertyListSerialization propertyListWithData: d options: 0 format: NULL error: NULL]; NSData *arch = inst[@"widget"]; NSDictionary *desc = arch ? DescribeWidget(arch) : nil; if (desc && inst[@"uuid"]) byId[inst[@"uuid"]] = desc; }
	NSData *pd = w[@"DesktopWidgetPlacementStorage"]; NSDictionary *pl = pd ? [NSPropertyListSerialization propertyListWithData: pd options: 0 format: NULL error: NULL] : nil;
	for (NSDictionary *disp in pl[@"NumberedDisplays"]) for (NSDictionary *res in disp[@"Resolutions"]) for (NSDictionary *grp in res[@"Groups"]) for (NSDictionary *it in grp[@"Items"]) {
		NSDictionary *desc = byId[it[@"Identifier"]]; if (!desc) continue; NSArray *o = grp[@"Origin"]; NSString *sz = [[it[@"Size"] allKeys] firstObject] ?: @"Small";
		[out addObject: @{ @"x": @([o[0] doubleValue] + [it[@"Column"] integerValue] * kCell), @"y": @([o[1] doubleValue] + [it[@"Row"] integerValue] * kCell), @"size": sz, @"kind": desc[@"kind"], @"extension": desc[@"extension"], @"family": desc[@"family"] }];
	}
	if (out.count) return out;
	return @[ @{ @"x": @8, @"y": @8, @"size": @"Small", @"kind": @"com.apple.CalendarWidget.CalendarMonthWidget", @"extension": @"com.apple.iCal.CalendarWidgetExtension", @"family": @1 },
		@{ @"x": @188, @"y": @8, @"size": @"Small", @"kind": @"", @"extension": @"com.apple.weather.widget", @"family": @1 }, @{ @"x": @8, @"y": @188, @"size": @"Medium", @"kind": @"", @"extension": @"com.apple.Photos.PhotosReliveWidget", @"family": @2 } ];
}
- (void)applicationDidFinishLaunching:(NSNotification *)n
{
	windows = [NSMutableArray array]; NSRect sf = NSScreen.mainScreen.frame;
	for (NSDictionary *w in [self layout]) {
		NSString *sz = w[@"size"]; CGFloat width = [sz isEqual: @"Small"] ? kCell : [sz isEqual: @"Medium"] || [sz isEqual: @"Large"] ? 2 * kCell : 4 * kCell, height = [sz isEqual: @"Large"] ? 2 * kCell : [sz isEqual: @"ExtraLarge"] ? 2 * kCell : kCell;
		NSRect fr = NSMakeRect([w[@"x"] doubleValue], sf.size.height - kMenuBar - [w[@"y"] doubleValue] - height, width, height);       /* y of the placement: from the top of the screen under the menu bar */
		NSWindow *win = [[NSWindow alloc] initWithContentRect: fr styleMask: NSWindowStyleMaskBorderless backing: NSBackingStoreBuffered defer: NO]; win.level = kWidgetLevel; win.opaque = NO; win.backgroundColor = NSColor.clearColor; win.hasShadow = NO; win.releasedWhenClosed = NO;
		win.collectionBehavior = NSWindowCollectionBehaviorCanJoinAllSpaces | NSWindowCollectionBehaviorStationary | NSWindowCollectionBehaviorIgnoresCycle; win.title = [w[@"kind"] hasSuffix: @"CalendarMonthWidget"] ? @"Month" : [w[@"extension"] hasPrefix: @"com.apple.Photos"] ? @"Featured" : w[@"extension"];
		NSVisualEffectView *fx = [[NSVisualEffectView alloc] initWithFrame: NSMakeRect(0, 0, width, height)]; fx.material = NSVisualEffectMaterialUnderWindowBackground; fx.blendingMode = NSVisualEffectBlendingModeBehindWindow; fx.state = NSVisualEffectStateActive;
		fx.maskImage = [NSImage imageWithSize: NSMakeSize(width, height) flipped: NO drawingHandler: ^BOOL(NSRect r) { [[NSColor blackColor] setFill]; [[NSBezierPath bezierPathWithRoundedRect: NSInsetRect(r, kMargin, kMargin) xRadius: 22 yRadius: 22] fill]; return YES; }];
		NCWidgetView *v = [[NCWidgetView alloc] initWithFrame: fx.bounds]; v->kind = w[@"kind"]; v->extension = w[@"extension"]; v->family = [w[@"family"] integerValue]; v.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable; [fx addSubview: v]; win.contentView = fx; [win orderFront: nil]; [windows addObject: win];
	}
	[NSTimer scheduledTimerWithTimeInterval: 60 repeats: YES block: ^(NSTimer *t) { for (NSWindow *w in self->windows) [w.contentView setNeedsDisplay: YES]; }];
}
@end

int main(int argc, char **argv)
{
	@autoreleasepool { NSApplication *a = [NSApplication sharedApplication]; a.activationPolicy = NSApplicationActivationPolicyAccessory; NCController *d = [NCController new]; a.delegate = d; [a run]; }
	return 0;
}
