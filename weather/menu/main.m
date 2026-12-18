/* WeatherMenu (com.apple.weather.menu): the login item of Weather.app that puts the temperature in the menu bar.  Measured on the Mac VM
 * (macOS 26.7.2, 2026-12-18): LSUIElement, one status item; with data the item is a condition symbol and "4°C" and the window under it
 * (300 x ~275) lists the main location (name, temperature, condition, high and low), five hours, "Other Locations" and "Open Weather";
 * with no connection to WeatherKit (measured with HTTPS blocked) the item is "--°" and the window (300 x 107 at x = the item's left
 * edge, y = 31) shows two rows of grey placeholders and "Open Weather" under a separator.
 * Ours is that second state, always: the forecasts come from Apple's WeatherKit, which needs credentials and entitlements we do not have
 * (the same limit as apps/weather), so there is no data to show and none is made up.  "Open Weather" opens Weather.app.
 * Texts ("Open Weather") come from WeatherMenu's own bundle at run time (common/SystemBundle.h).
 * Written for pearOS, BSD-2-Clause. */
#import <Cocoa/Cocoa.h>
#import "../../common/SystemBundle.h"
#import "../../common/MenuExtraPanel.h"

static NSString *kBundle = @"/System/Applications/Weather.app/Contents/Library/LoginItems/WeatherMenu.app";

@interface WMRows : NSView @end
@implementation WMRows
- (BOOL)isFlipped { return YES; }
- (void)drawRect: (NSRect)r {
	/* the redacted rows: a 17 point square and a 19 x 8 bar each (positions relative to the window, measured) */
	for (NSNumber *y in @[@14, @44]) {
		[[NSColor colorWithWhite: 0 alpha: 0.2] setFill]; [[NSBezierPath bezierPathWithRoundedRect: NSMakeRect(6, y.doubleValue, 17, 17) xRadius: 1 yRadius: 1] fill];
		[[NSColor colorWithWhite: 0 alpha: 0.18] setFill]; [[NSBezierPath bezierPathWithRoundedRect: NSMakeRect(267, y.doubleValue + 4, 19, 8) xRadius: 3 yRadius: 3] fill];
	}
	[[NSColor colorWithWhite: 0 alpha: 0.12] setFill]; NSRectFill(NSMakeRect(14, 72, 272, 1));
}
@end

@interface WMApp : NSObject <NSApplicationDelegate>
@property (strong) NSStatusItem *item; @property (strong) MEPanel *panel;
@end
@implementation WMApp
- (void)applicationDidFinishLaunching: (NSNotification *)n {
	_item = [NSStatusBar.systemStatusBar statusItemWithLength: NSVariableStatusItemLength];
	_item.button.title = @"--°"; _item.button.target = self; _item.button.action = @selector(toggle:);
	_panel = [MEPanel panelWithSize: NSMakeSize(300, 107) glass: YES];
	NSView *c = _panel.contentView; c.wantsLayer = YES;
	NSView *tint = [[NSView alloc] initWithFrame: c.bounds]; tint.wantsLayer = YES; tint.layer.backgroundColor = [NSColor colorWithRed: 0.45 green: 0.68 blue: 0.92 alpha: 0.45].CGColor; [c addSubview: tint];
	WMRows *rows = [[WMRows alloc] initWithFrame: NSMakeRect(0, 0, 300, 107)]; [c addSubview: rows];
	NSButton *open = [NSButton buttonWithTitle: PearBundleString(kBundle, @"Localizable", @"Open Weather", @"Open Weather") target: self action: @selector(openWeather:)];
	open.bordered = NO; open.alignment = NSTextAlignmentLeft; open.font = [NSFont systemFontOfSize: 13]; open.frame = NSMakeRect(14, 107 - 80 - 20, 272, 20); [c addSubview: open];
}
- (void)toggle: (id)s { if (_panel.visible) [_panel orderOut: nil]; else [_panel showUnderStatusItem: _item]; }
- (void)openWeather: (id)s {
	[_panel orderOut: nil];
	NSURL *u = [NSWorkspace.sharedWorkspace URLForApplicationWithBundleIdentifier: @"com.apple.weather"];
	if (u) [NSWorkspace.sharedWorkspace openApplicationAtURL: u configuration: [NSWorkspaceOpenConfiguration configuration] completionHandler: nil];
}
@end

int main(int argc, char **argv) {
	@autoreleasepool {
		if (argc > 1 && !strcmp(argv[1], "--selftest")) { printf("Open Weather = %s\n", PearBundleString(kBundle, @"Localizable", @"Open Weather", @"Open Weather").UTF8String); return 0; }
		NSApplication *a = NSApplication.sharedApplication; a.activationPolicy = NSApplicationActivationPolicyAccessory; WMApp *d = [WMApp new]; a.delegate = d; [a run];
	}
	return 0;
}
