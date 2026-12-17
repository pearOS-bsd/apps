/* Calibration Assistant (com.apple.Calibration-Assistant 1.0): one 620 x 370 window titled with the name of the display, a black
 * disc with a vertical slider ("Adjust slider until you see only one rotating circle.") and a colour wheel with a white centre
 * ("Adjust color wheel until the white center appears neutral.").  Layout, texts and menu titles measured on the Mac VM
 * (macOS 26.7.2, 2026-12-17).  Written for pearOS, BSD-2-Clause.
 * Not done: the original applies the two settings to the display's hardware (DisplayServices); ours has no display driver
 * for it, so the controls move but nothing is applied (see docs/development/apps/calibrationassistant.md). */
#import <Cocoa/Cocoa.h>
#import "../../common/MenuSpec.h"

static const char *kMenu =
"MENU \"Calibration Assistant\"\n"
"  \"About Calibration Assistant\" key=\"missing value\" mods=8\n"
"  null\n"
"  \"Hide Calibration Assistant\" key=\"H\" mods=0\n"
"  \"Hide Others\" key=\"H\" mods=2\n"
"  \"Show All\" key=\"missing value\" mods=0\n"
"  null\n"
"  \"Quit Calibration Assistant\" key=\"Q\" mods=0\n"
"MENU \"Edit\"\n"
"  \"Undo\" key=\"Z\" mods=0\n"
"  \"Redo\" key=\"Z\" mods=1\n"
"  \"Reset to Default\" key=\"R\" mods=0\n"
"  null\n"
"  \"Cut\" key=\"X\" mods=0\n"
"  \"Copy\" key=\"C\" mods=0\n"
"  \"Paste\" key=\"V\" mods=0\n"
"  \"Paste and Match Style\" key=\"V\" mods=3\n"
"  \"Delete\" key=\"missing value\" mods=8\n"
"  \"Select All\" key=\"A\" mods=0\n";

/* the black disc: two dim discs circle inside it; the slider sets how far apart they are (at one end they coincide: one circle) */
@interface CADisc : NSView @property double sep; @property double phase; @end
@implementation CADisc
- (void)drawRect: (NSRect)r {
	NSRect b = self.bounds; [[NSColor blackColor] setFill]; [[NSBezierPath bezierPathWithOvalInRect: b] fill];
	[NSGraphicsContext saveGraphicsState]; [[NSBezierPath bezierPathWithOvalInRect: b] addClip];
	CGFloat R = b.size.width * 0.25, cx = NSMidX(b), cy = NSMidY(b), d = _sep * b.size.width * 0.2;
	for (int k = 0; k < 2; k++) { double a = _phase + k * M_PI; [[NSColor colorWithWhite: 0.14 alpha: 1] setFill];
		[[NSBezierPath bezierPathWithOvalInRect: NSMakeRect(cx + cos(a) * d - R, cy + sin(a) * d - R, 2 * R, 2 * R)] fill]; }
	[NSGraphicsContext restoreGraphicsState];
}
@end

/* the wheel: a hue ring, a white disc, and a small grey dot (the white point) that is dragged */
@interface CAWheel : NSView @property NSPoint dot; @property (copy) void (^changed)(void); @end
@implementation CAWheel
- (void)drawRect: (NSRect)r {
	NSRect b = self.bounds; NSPoint c = NSMakePoint(NSMidX(b), NSMidY(b)); CGFloat R = b.size.width / 2, w = 26;
	for (int i = 0; i < 360; i++) {
		NSBezierPath *p = [NSBezierPath bezierPath]; p.lineWidth = w; [p appendBezierPathWithArcWithCenter: c radius: R - w / 2 startAngle: i - 0.6 endAngle: i + 1.2 clockwise: NO];
		[[NSColor colorWithHue: i / 360.0 saturation: 1 brightness: 1 alpha: 1] setStroke]; [p stroke];
	}
	[[NSColor whiteColor] setFill]; [[NSBezierPath bezierPathWithOvalInRect: NSMakeRect(c.x - (R - w), c.y - (R - w), 2 * (R - w), 2 * (R - w))] fill];
	[[NSColor colorWithWhite: 0.9 alpha: 1] setFill]; NSPoint d = NSMakePoint(c.x + _dot.x * (R - w), c.y + _dot.y * (R - w));
	[[NSBezierPath bezierPathWithOvalInRect: NSMakeRect(d.x - 12, d.y - 12, 24, 24)] fill];
}
- (void)mouseDown: (NSEvent *)e { [self mouseDragged: e]; }
- (void)mouseDragged: (NSEvent *)e {
	NSPoint p = [self convertPoint: e.locationInWindow fromView: nil]; NSRect b = self.bounds; CGFloat R = b.size.width / 2 - 26;
	double x = (p.x - NSMidX(b)) / R, y = (p.y - NSMidY(b)) / R, l = hypot(x, y); if (l > 1) { x /= l; y /= l; }
	_dot = NSMakePoint(x, y); self.needsDisplay = YES; if (_changed) _changed();
}
@end

@interface CAApp : NSObject <NSApplicationDelegate>
@property (strong) CADisc *disc; @property (strong) CAWheel *wheel; @property (strong) NSSlider *slider; @property (strong) NSWindow *win;
@end
@implementation CAApp
- (void)applicationDidFinishLaunching: (NSNotification *)n {
	NSApp.mainMenu = MSBuild(kMenu, @"Calibration Assistant", @{ @"Reset to Default": @"resetDefault:" }, self, nil);
	NSString *display = NSScreen.mainScreen.localizedName ?: @"Display";
	_win = [[NSWindow alloc] initWithContentRect: NSMakeRect(330, 400, 620, 338) styleMask: NSWindowStyleMaskTitled | NSWindowStyleMaskClosable | NSWindowStyleMaskMiniaturizable backing: NSBackingStoreBuffered defer: NO];
	_win.title = display; _win.releasedWhenClosed = NO; NSView *c = _win.contentView;
	_disc = [[CADisc alloc] initWithFrame: NSMakeRect(20, 60, 256, 256)]; [c addSubview: _disc];
	_slider = [NSSlider sliderWithValue: 0.5 minValue: 0 maxValue: 1 target: self action: @selector(sliderMoved:)]; _slider.vertical = YES; _slider.frame = NSMakeRect(285, 70, 18, 222); [c addSubview: _slider];
	_wheel = [[CAWheel alloc] initWithFrame: NSMakeRect(310, 60, 254, 254)]; [c addSubview: _wheel];
	NSArray *caps = @[@[@"Adjust slider until you see only one rotating circle.", @20, @256], @[@"Adjust color wheel until the white center appears neutral.", @310, @254]];
	for (NSArray *k in caps) { NSTextField *t = [NSTextField wrappingLabelWithString: k[0]]; t.alignment = NSTextAlignmentCenter; t.font = [NSFont systemFontOfSize: 13]; t.frame = NSMakeRect([k[1] doubleValue] + 10, 14, [k[2] doubleValue] - 20, 38); [c addSubview: t]; }
	[self resetDefault: nil];
	[NSTimer scheduledTimerWithTimeInterval: 1.0 / 30 repeats: YES block: ^(NSTimer *t) { self.disc.phase += 0.08; self.disc.needsDisplay = YES; }];
	[_win setFrameTopLeftPoint: NSMakePoint(330, NSScreen.screens[0].frame.size.height - 195)]; [_win makeKeyAndOrderFront: nil]; [NSApp activateIgnoringOtherApps: YES];
}
- (void)sliderMoved: (id)s { _disc.sep = 1 - _slider.doubleValue; }
- (void)resetDefault: (id)s { _slider.doubleValue = 0; _disc.sep = 1; _wheel.dot = NSZeroPoint; _wheel.needsDisplay = YES; }
- (BOOL)applicationShouldTerminateAfterLastWindowClosed: (NSApplication *)a { return YES; }
@end

int main(int argc, char **argv) {
	@autoreleasepool { NSApplication *app = NSApplication.sharedApplication; app.activationPolicy = NSApplicationActivationPolicyRegular; CAApp *d = [CAApp new]; app.delegate = d; [app run]; }
	return 0;
}
