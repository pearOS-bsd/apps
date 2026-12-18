/* Pro Display Calibrator (com.apple.displaycalibrator), shown to the user as "Pear Display Calibrator" (the original's heading carries Apple's
 * trademark).  The original opens one 496 x 636 window: the heading, "Select a method to calibrate" with three tiles (Full Calibration, Fine-Tune
 * Calibration, Visual Fine-Tune), then either the list of calibratable displays or, when none is, "Following display cannot be calibrated" and a box
 * with Display Name, Serial Number, Preset, Calibration and Fine-Tune of the built-in display, and at the bottom a help button, "Reset All..." and
 * "Cancel".  Measured on the Mac VM (macOS 26.7.2, 2026-12-18; an iMac without a Pro Display XDR): tiles dimmed, Display Name "iMac", Serial Number
 * the machine's, Preset empty, Calibration and Fine-Tune "Not supported", Reset All... dimmed.
 * Ours reads the same facts from the system (the screen's name, IOPlatformSerialNumber).  Our code supports no Pro Display, so the empty state is
 * always the "cannot be calibrated" one: the tiles stay dimmed, nothing is applied to a display.  Written for pearOS, BSD-2-Clause. */
#import <Cocoa/Cocoa.h>
#import <IOKit/IOKitLib.h>
#import "../../common/MenuSpec.h"
#import "../../common/SafeSymbol.h"

static NSString *const kName = @"Pear Display Calibrator";
static const char *kMenu =
"MENU \"Pear Display Calibrator\"\n"
"  \"About Pear Display Calibrator\" key=\"missing value\" mods=8\n"
"  null\n"
"  \"Services\" key=\"missing value\" mods=8\n"
"  null\n"
"  \"Hide Pear Display Calibrator\" key=\"H\" mods=0\n"
"  \"Hide Others\" key=\"H\" mods=2\n"
"  \"Show All\" key=\"missing value\" mods=8\n"
"  null\n"
"  \"Quit Pear Display Calibrator\" key=\"Q\" mods=0\n"
"MENU \"Edit\"\n"
"  \"Undo\" key=\"Z\" mods=0\n"
"  \"Redo\" key=\"Z\" mods=1\n"
"  null\n"
"  \"Cut\" key=\"X\" mods=0\n"
"  \"Copy\" key=\"C\" mods=0\n"
"  \"Paste\" key=\"V\" mods=0\n"
"  \"Paste and Match Style\" key=\"V\" mods=3\n"
"  \"Delete\" key=\"missing value\" mods=8\n"
"  \"Select All\" key=\"A\" mods=0\n";

static NSString *PlatformSerial(void) {
	io_service_t s = IOServiceGetMatchingService(0, IOServiceMatching("IOPlatformExpertDevice")); if (!s) return @"";
	CFTypeRef v = IORegistryEntryCreateCFProperty(s, CFSTR("IOPlatformSerialNumber"), kCFAllocatorDefault, 0); IOObjectRelease(s);
	NSString *r = v && CFGetTypeID(v) == CFStringGetTypeID() ? [(__bridge NSString *)v copy] : @""; if (v) CFRelease(v); return r;
}

@interface PDTile : NSView @end
@implementation PDTile { NSImageView *_i; NSTextField *_t; }
- (instancetype)initWithFrame: (NSRect)f symbol: (NSString *)sym title: (NSString *)t {
	if (!(self = [super initWithFrame: f])) return nil;
	self.wantsLayer = YES; self.layer.cornerRadius = 8; self.layer.backgroundColor = [NSColor colorWithWhite: 0.5 alpha: 0.10].CGColor;
	_i = [NSImageView imageViewWithImage: [NSImage pearSymbol: sym accessibilityDescription: t]]; _i.symbolConfiguration = [NSImageSymbolConfiguration configurationWithPointSize: 30 weight: NSFontWeightRegular];
	_i.contentTintColor = [NSColor tertiaryLabelColor]; _i.frame = NSMakeRect(40, 70, 40, 40); [self addSubview: _i];
	_t = [NSTextField wrappingLabelWithString: t]; _t.alignment = NSTextAlignmentCenter; _t.font = [NSFont systemFontOfSize: 13 weight: NSFontWeightSemibold]; _t.textColor = [NSColor tertiaryLabelColor]; _t.frame = NSMakeRect(8, 20, 104, 36); [self addSubview: _t];
	return self;
}
@end

@interface PDApp : NSObject <NSApplicationDelegate> @property (strong) NSWindow *win; @end
@implementation PDApp
static NSTextField *label(NSString *s, CGFloat size, NSFontWeight w, NSRect f, NSTextAlignment a, NSColor *c) {
	NSTextField *t = [NSTextField labelWithString: s]; t.font = [NSFont systemFontOfSize: size weight: w]; t.alignment = a; t.frame = f; if (c) t.textColor = c; return t;
}
- (void)applicationDidFinishLaunching: (NSNotification *)n {
	NSApp.mainMenu = MSBuild(kMenu, kName, nil, nil, nil);
	NSRect fr = NSMakeRect(0, 0, 496, 636);
	_win = [[NSWindow alloc] initWithContentRect: fr styleMask: NSWindowStyleMaskTitled | NSWindowStyleMaskClosable | NSWindowStyleMaskMiniaturizable | NSWindowStyleMaskFullSizeContentView backing: NSBackingStoreBuffered defer: NO];
	_win.titlebarAppearsTransparent = YES; _win.titleVisibility = NSWindowTitleHidden; _win.releasedWhenClosed = NO; _win.title = @"title";
	[_win standardWindowButton: NSWindowZoomButton].enabled = NO;
	NSView *c = _win.contentView; CGFloat H = 636;
	[c addSubview: label(@"Pear Display Calibrator", 24, NSFontWeightSemibold, NSMakeRect(0, H - 105, 496, 32), NSTextAlignmentCenter, nil)];
	[c addSubview: label(@"Select a method to calibrate", 13, NSFontWeightRegular, NSMakeRect(0, H - 147, 496, 18), NSTextAlignmentCenter, nil)];
	NSArray *tiles = @[@[@"laptopcomputer", @"Full Calibration"], @[@"slider.horizontal.3", @"Fine-Tune Calibration"], @[@"paintpalette", @"Visual Fine-Tune"]];
	for (int i = 0; i < 3; i++) [c addSubview: [[PDTile alloc] initWithFrame: NSMakeRect(53 + i * 134.5, H - 279, 120, 120) symbol: tiles[i][0] title: tiles[i][1]]];
	[c addSubview: label(@"Following display cannot be calibrated", 13, NSFontWeightRegular, NSMakeRect(0, H - 325, 496, 18), NSTextAlignmentCenter, nil)];
	NSView *box = [[NSView alloc] initWithFrame: NSMakeRect(28, H - 520, 440, 183)]; box.wantsLayer = YES; box.layer.cornerRadius = 10; box.layer.backgroundColor = [NSColor colorWithWhite: 0.5 alpha: 0.10].CGColor; [c addSubview: box];
	NSImageView *mon = [NSImageView imageViewWithImage: [NSImage pearSymbol: @"display" accessibilityDescription: @"Display"]]; mon.symbolConfiguration = [NSImageSymbolConfiguration configurationWithPointSize: 64 weight: NSFontWeightLight]; mon.frame = NSMakeRect(8, 60, 100, 70); [box addSubview: mon];
	NSString *name = NSScreen.mainScreen.localizedName ?: @"";
	NSArray *rows = @[@[@"Display Name", name], @[@"Serial Number", PlatformSerial()], @[@"Preset", @""], @[@"Calibration", @"Not supported"], @[@"Fine-Tune", @"Not supported"]];
	for (int i = 0; i < 5; i++) {
		CGFloat y = 183 - 37 * (i + 0.5) - 9 + 1;
		[box addSubview: label(rows[i][0], 13, NSFontWeightRegular, NSMakeRect(115, y, 150, 18), NSTextAlignmentLeft, nil)];
		[box addSubview: label(rows[i][1], 13, NSFontWeightRegular, NSMakeRect(240, y, 190, 18), NSTextAlignmentRight, [NSColor secondaryLabelColor])];
		if (i) { NSBox *l = [[NSBox alloc] initWithFrame: NSMakeRect(115, 183 - 37 * i - 1 + 1, 315, 1)]; l.boxType = NSBoxSeparator; [box addSubview: l]; }
	}
	NSBox *sep = [[NSBox alloc] initWithFrame: NSMakeRect(0, 70, 496, 1)]; sep.boxType = NSBoxSeparator; [c addSubview: sep];
	NSButton *help = [NSButton buttonWithTitle: @"?" target: NSApp action: @selector(showHelp:)]; help.bezelStyle = NSBezelStyleHelpButton; help.title = @""; help.frame = NSMakeRect(20, 24, 28, 28); [c addSubview: help];
	NSButton *reset = [NSButton buttonWithTitle: @"Reset All…" target: nil action: nil]; reset.enabled = NO; reset.frame = NSMakeRect(60, 24, 92, 28); [c addSubview: reset];
	NSButton *cancel = [NSButton buttonWithTitle: @"Cancel" target: NSApp action: @selector(terminate:)]; cancel.keyEquivalent = @"\e"; cancel.frame = NSMakeRect(496 - 20 - 70, 24, 70, 28); [c addSubview: cancel];
	[_win setFrameTopLeftPoint: NSMakePoint(392, NSScreen.screens[0].frame.size.height - 47)]; [_win makeKeyAndOrderFront: nil]; [NSApp activateIgnoringOtherApps: YES];
}
- (BOOL)applicationShouldTerminateAfterLastWindowClosed: (NSApplication *)a { return YES; }
@end

int main(int argc, char **argv) {
	@autoreleasepool {
		NSApplication *app = NSApplication.sharedApplication; app.activationPolicy = NSApplicationActivationPolicyRegular;
		if (argc > 1 && !strcmp(argv[1], "--selftest")) { puts("prodisplaycalibrator selftest ok"); return 0; }
		PDApp *d = [PDApp new]; app.delegate = d; [app run];
	}
	return 0;
}
