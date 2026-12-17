/* Display Calibrator (com.apple.ColorSyncCalibrator 4.19): the "Display Calibrator Assistant" window, 620 x 455, with the step
 * list on the left (Introduction, Set Up, Target White Point, Admin, Name, Conclusion), the pane in a framed box and Go Back /
 * Continue below.  Layout, texts and menu titles measured on the Mac VM (macOS 26.7.2, 2026-12-17); the artwork is our own.
 * Written for pearOS, BSD-2-Clause.  Which panes exist beyond Introduction: see docs/development/apps/displaycalibrator.md. */
#import <Cocoa/Cocoa.h>
#import "../../common/MenuSpec.h"

static const char *kMenu =
"MENU \"Display Calibrator\"\n"
"  \"About Display Calibrator\" key=\"missing value\" mods=8\n"
"  null\n"
"  \"Services\" key=\"missing value\" mods=0\n"
"  null\n"
"  \"Hide Display Calibrator\" key=\"H\" mods=0\n"
"  \"Hide Others\" key=\"H\" mods=2\n"
"  \"Show All\" key=\"missing value\" mods=0\n"
"  null\n"
"  \"Quit Display Calibrator\" key=\"Q\" mods=0\n"
"MENU \"Edit\"\n"
"  \"Undo\" key=\"Z\" mods=0\n"
"  \"Redo\" key=\"Z\" mods=1\n"
"  null\n"
"  \"Cut\" key=\"X\" mods=0\n"
"  \"Copy\" key=\"C\" mods=0\n"
"  \"Paste\" key=\"V\" mods=0\n"
"  \"Delete\" key=\"missing value\" mods=0\n"
"  \"Select All\" key=\"A\" mods=0\n"
"MENU \"Window\"\n"
"  \"Close\" key=\"W\" mods=0\n"
"  \"Minimize\" key=\"M\" mods=0\n"
"  \"Zoom\" key=\"missing value\" mods=8\n"
"  null\n"
"  \"Bring All to Front\" key=\"missing value\" mods=0\n";

static NSArray<NSString *> *Steps(void) { return @[@"Introduction", @"Set Up", @"Target White Point", @"Admin", @"Name", @"Conclusion"]; }

@interface DCBackdrop : NSView @end
@implementation DCBackdrop /* the big pale wheel behind the step list (our own drawing: four tinted quadrants) */
- (void)drawRect: (NSRect)r {
	NSPoint c = NSMakePoint(40, NSMidY(self.bounds)); CGFloat R = 215;
	NSArray *cols = @[[NSColor colorWithRed: 0.55 green: 0.8 blue: 0.95 alpha: 0.25], [NSColor colorWithRed: 0.95 green: 0.85 blue: 0.5 alpha: 0.25], [NSColor colorWithRed: 0.95 green: 0.6 blue: 0.75 alpha: 0.25], [NSColor colorWithWhite: 0.5 alpha: 0.15]];
	for (int q = 0; q < 4; q++) { NSBezierPath *p = [NSBezierPath bezierPath]; [p moveToPoint: c]; [p appendBezierPathWithArcWithCenter: c radius: R startAngle: -90 + q * 90 endAngle: q * 90 clockwise: NO]; [p closePath]; [cols[q] setFill]; [p fill]; }
	[[NSColor whiteColor] setFill]; [[NSBezierPath bezierPathWithOvalInRect: NSMakeRect(c.x - 170, c.y - 170, 340, 340)] fill];
}
@end
@interface DCMonitor : NSView @end
@implementation DCMonitor /* our own monitor drawing */
- (void)drawRect: (NSRect)r {
	NSRect b = NSInsetRect(self.bounds, 2, 12); b.size.height -= 6; b.origin.y += 12;
	[[NSColor colorWithWhite: 0.78 alpha: 1] setFill]; [[NSBezierPath bezierPathWithRoundedRect: b xRadius: 4 yRadius: 4] fill];
	NSGradient *g = [[NSGradient alloc] initWithStartingColor: [NSColor colorWithRed: 0.35 green: 0.5 blue: 0.75 alpha: 1] endingColor: [NSColor colorWithRed: 0.9 green: 0.7 blue: 0.85 alpha: 1]]; [g drawInRect: NSInsetRect(b, 5, 5) angle: 90];
	[[NSColor colorWithWhite: 0.7 alpha: 1] setFill]; NSRectFill(NSMakeRect(NSMidX(self.bounds) - 14, 2, 28, 12));
}
@end

@interface DCApp : NSObject <NSApplicationDelegate>
@property (strong) NSWindow *win; @property (strong) NSView *pane; @property (strong) NSButton *back, *next; @property (strong) NSMutableArray<NSTextField *> *stepLabels; @property (strong) NSMutableArray<NSView *> *dots; @property (strong) NSTextField *header;
@property NSInteger step;
@end
@implementation DCApp
static NSTextField *T(NSString *s, CGFloat x, CGFloat y, CGFloat w, CGFloat h, CGFloat size, BOOL bold) {
	NSTextField *t = [NSTextField wrappingLabelWithString: s]; t.frame = NSMakeRect(x, y, w, h); t.font = bold ? [NSFont boldSystemFontOfSize: size] : [NSFont systemFontOfSize: size]; return t;
}
- (void)applicationDidFinishLaunching: (NSNotification *)n {
	NSApp.mainMenu = MSBuild(kMenu, @"Display Calibrator", nil, nil, nil);
	_win = [[NSWindow alloc] initWithContentRect: NSMakeRect(330, 270, 620, 423) styleMask: NSWindowStyleMaskTitled | NSWindowStyleMaskClosable | NSWindowStyleMaskMiniaturizable backing: NSBackingStoreBuffered defer: NO];
	_win.title = @"Display Calibrator Assistant"; _win.releasedWhenClosed = NO; NSView *c = _win.contentView;
	DCBackdrop *bd = [[DCBackdrop alloc] initWithFrame: NSMakeRect(0, 0, 200, 423)]; [c addSubview: bd];
	_stepLabels = [NSMutableArray array]; _dots = [NSMutableArray array]; NSArray *st = Steps();
	for (NSUInteger i = 0; i < st.count; i++) {
		CGFloat y = 423 - 56 - i * 22; NSView *dot = [[NSView alloc] initWithFrame: NSMakeRect(20, y + 3, 8, 8)]; dot.wantsLayer = YES; dot.layer.cornerRadius = 4; [c addSubview: dot]; [_dots addObject: dot];
		NSTextField *l = [NSTextField labelWithString: st[i]]; l.frame = NSMakeRect(32, y, 150, 16); l.font = [NSFont systemFontOfSize: 13]; [c addSubview: l]; [_stepLabels addObject: l];
	}
	_header = [NSTextField labelWithString: @""]; _header.frame = NSMakeRect(205, 423 - 66, 390, 24); _header.font = [NSFont systemFontOfSize: 18]; [c addSubview: _header];
	NSBox *box = [[NSBox alloc] initWithFrame: NSMakeRect(180, 56, 420, 330)]; box.boxType = NSBoxCustom; box.borderColor = [NSColor colorWithWhite: 0.55 alpha: 1]; box.borderWidth = 1; box.fillColor = NSColor.whiteColor; box.titlePosition = NSNoTitle; box.contentViewMargins = NSZeroSize; [c addSubview: box];
	_pane = box.contentView;
	_back = [NSButton buttonWithTitle: @"Go Back" target: self action: @selector(goBack:)]; _back.frame = NSMakeRect(432, 14, 78, 28); _next = [NSButton buttonWithTitle: @"Continue" target: self action: @selector(goNext:)]; _next.frame = NSMakeRect(521, 14, 79, 28); _next.keyEquivalent = @"\r";
	for (NSButton *b in @[_back, _next]) { b.bezelStyle = NSBezelStyleRounded; b.controlSize = NSControlSizeRegular; [c addSubview: b]; }
	[self show: 0]; [_win setFrameTopLeftPoint: NSMakePoint(330, NSScreen.screens[0].frame.size.height - 173)]; [_win makeKeyAndOrderFront: nil]; [NSApp activateIgnoringOtherApps: YES];
}
- (void)show: (NSInteger)i {
	_step = i; _header.stringValue = Steps()[i];
	for (NSUInteger k = 0; k < _dots.count; k++) { _dots[k].layer.backgroundColor = (NSInteger)k == i ? NSColor.systemBlueColor.CGColor : [NSColor colorWithWhite: 0.45 alpha: 1].CGColor; _stepLabels[k].textColor = NSColor.labelColor; }
	for (NSView *v in [_pane.subviews copy]) [v removeFromSuperview];
	/* only the Introduction pane is built: Continue stays disabled (the original's later panes need the display driver; see the doc) */
	_back.enabled = i > 0; _next.enabled = NO;
	if (i == 0) {
		/* our own wording (the original's paragraphs are not copied); the layout is the measured one */
		[_pane addSubview: T(@"Welcome to the Display Calibrator Assistant.", 20, 290, 380, 18, 13, YES)];
		[_pane addSubview: T(@"This assistant calibrates your display and saves a ColorSync profile, so that colors are shown as intended.", 20, 232, 385, 56, 11, NO)];
		DCMonitor *m = [[DCMonitor alloc] initWithFrame: NSMakeRect(20, 118, 100, 90)]; [_pane addSubview: m];
		[_pane addSubview: T(@"The steps (some may be skipped on some displays):", 138, 170, 270, 32, 11, NO)];
		[_pane addSubview: T(@"• Brightness and contrast\n• The display's native response curve\n• The target gamma\n• The target white point", 138, 90, 270, 78, 11, NO)];
		NSTextField *t = T(@"Click Continue to begin.", 20, 12, 385, 16, 11, NO); t.alignment = NSTextAlignmentRight; [_pane addSubview: t];
	}
}
- (void)goBack: (id)s { if (_step > 0) [self show: _step - 1]; }
- (void)goNext: (id)s { if (_step < (NSInteger)Steps().count - 1) [self show: _step + 1]; }
- (BOOL)applicationShouldTerminateAfterLastWindowClosed: (NSApplication *)a { return YES; }
@end

int main(int argc, char **argv) {
	@autoreleasepool { NSApplication *app = NSApplication.sharedApplication; app.activationPolicy = NSApplicationActivationPolicyRegular; DCApp *d = [DCApp new]; app.delegate = d; [app run]; }
	return 0;
}
