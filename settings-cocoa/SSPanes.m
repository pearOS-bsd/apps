// SPDX-License-Identifier: BSD-2-Clause
/*
 * The panes of System Settings that are written so far.  Every control either changes the real setting (CFPreferences in the domain and key
 * Apple's pane writes, or the real service: CoreAudio, CoreGraphics) or is disabled.  Layout numbers (row heights, margins, group order) are
 * measured on the Mac VM (accessibility tree of macOS 26.7.2, docs/development/apps/systemsettings.md).  Preference keys marked "from memory"
 * in the doc were not traced yet.
 */
#import "SSPanes.h"
#import <CoreAudio/CoreAudio.h>
#import <dlfcn.h>
/* the property the volume keys use ('vmvc'; AudioHardwareService.h is not in every SDK) */
#define kAudioHardwareServiceDeviceProperty_VirtualMainVolume ((AudioObjectPropertySelector)'vmvc')

NSImage *SSTile(NSString *symbol, NSColor *color, CGFloat size)
{
	return [NSImage imageWithSize: NSMakeSize(size, size) flipped: NO drawingHandler: ^BOOL(NSRect rect) {
		[color setFill]; [[NSBezierPath bezierPathWithRoundedRect: NSInsetRect(rect, 0.5, 0.5) xRadius: size * 0.25 yRadius: size * 0.25] fill];
		NSImage *s = [NSImage imageWithSystemSymbolName: symbol accessibilityDescription: nil];
		if (s) {
			s = [s imageWithSymbolConfiguration: [NSImageSymbolConfiguration configurationWithPointSize: size * 0.55 weight: NSFontWeightMedium]];
			NSSize z = s.size; NSImage *w = [NSImage imageWithSize: z flipped: NO drawingHandler: ^BOOL(NSRect r2) { [s drawInRect: r2]; [NSColor.whiteColor set]; NSRectFillUsingOperation(r2, NSCompositingOperationSourceAtop); return YES; }];
			[w drawInRect: NSMakeRect((size - z.width) / 2, (size - z.height) / 2, z.width, z.height)];
		}
		return YES; }];
}

/* ---- little helpers ---- */
@interface SSBinder : NSObject                /* a control's action as a block */
@property (copy) void (^block)(id sender);
- (void)fire:(id)sender;
@end
@implementation SSBinder
- (void)fire:(id)s { if (_block) _block(s); }
@end
static NSMutableArray *gBinders;
static id Bind(NSControl *c, void (^b)(id))
{
	SSBinder *x = [SSBinder new]; x.block = b; if (!gBinders) gBinders = [NSMutableArray array]; [gBinders addObject: x]; c.target = x; c.action = @selector(fire:); return c;
}
static NSSwitch *PrefSwitch(NSString *domain, NSString *key, BOOL dflt, BOOL invert)
{
	NSSwitch *s = SSSwitch((SSPrefBool(domain, key, dflt) != invert), nil, NULL);
	Bind(s, ^(NSSwitch *x) { BOOL on = x.state == NSControlStateValueOn; SSPrefSet(domain, key, @(on != invert)); });
	return s;
}
static NSPopUpButton *Popup(NSArray<NSString *> *titles, NSInteger selected, CGFloat width, void (^change)(NSInteger))
{
	NSPopUpButton *p = [[NSPopUpButton alloc] initWithFrame: NSMakeRect(0, 0, width, 24) pullsDown: NO]; [p addItemsWithTitles: titles]; p.font = [NSFont systemFontOfSize: 13];
	if (selected >= 0 && selected < (NSInteger)titles.count) [p selectItemAtIndex: selected];
	Bind(p, ^(NSPopUpButton *x) { change(x.indexOfSelectedItem); }); return p;
}
static NSInteger IndexOf(NSArray *values, id v) { NSUInteger i = v ? [values indexOfObject: v] : NSNotFound; return i == NSNotFound ? -1 : (NSInteger)i; }
static SSRow *Row(NSString *t, NSString *sub, NSView *a) { return [SSRow rowWithTitle: t subtitle: sub accessory: a]; }

static NSScrollView *Scroller(SSPage *page)
{
	NSScrollView *s = [[NSScrollView alloc] initWithFrame: NSMakeRect(0, 0, 500, 573)]; s.hasVerticalScroller = YES; s.drawsBackground = NO; s.autohidesScrollers = YES;
	page.frame = NSMakeRect(0, 0, 500, 100); s.documentView = page; s.automaticallyAdjustsContentInsets = YES;
	return s;
}
static SSPage *NewPage(void) { SSPage *p = [[SSPage alloc] initWithFrame: NSMakeRect(0, 0, 500, 100)]; p.autoresizingMask = NSViewWidthSizable; return p; }

/* the header of a pane (icon, title, one line): 460 x 164 */
static NSView *Header(NSString *title, NSString *text, NSImage *icon)
{
	NSView *v = [[SSFlip alloc] initWithFrame: NSMakeRect(0, 0, 500, 164)];
	NSImageView *iv = [NSImageView imageViewWithImage: icon]; iv.frame = NSMakeRect(218, 24, 64, 64); iv.autoresizingMask = NSViewMinXMargin | NSViewMaxXMargin; [v addSubview: iv];
	NSTextField *t = SSLabel(title, 20, NSFontWeightBold, nil); t.alignment = NSTextAlignmentCenter; t.frame = NSMakeRect(20, 92, 460, 26); t.autoresizingMask = NSViewWidthSizable; [v addSubview: t];
	NSTextField *d = SSLabel(text, 12, NSFontWeightRegular, NSColor.secondaryLabelColor); d.alignment = NSTextAlignmentCenter; d.maximumNumberOfLines = 2; d.lineBreakMode = NSLineBreakByWordWrapping;
	d.frame = NSMakeRect(50, 120, 400, 34); d.autoresizingMask = NSViewWidthSizable; [v addSubview: d];
	v.wantsLayer = YES; v.layer.cornerRadius = 10; v.layer.backgroundColor = [[NSColor.labelColor colorWithAlphaComponent: 0.05] CGColor];
	return v;
}

/* ---- General ---- */
static NSView *GeneralPane(id<SSNavigator> nav)
{
	SSPage *page = NewPage();
	[page addView: Header(@"General", @"Manage your overall setup and preferences for this Mac: software updates, device language and more.", SSTile(@"gearshape", [NSColor colorWithWhite: 0.55 alpha: 1], 64))];
	struct { const char *title, *ident, *symbol; int group; } L[] = {
		{ "About", "com.apple.SystemProfiler.AboutExtension", "desktopcomputer", 0 }, { "Software Update", "com.apple.Software-Update-Settings.extension", "gearshape.2", 0 }, { "Storage", "com.apple.settings.Storage", "internaldrive", 0 },
		{ "AppleCare & Warranty", "com.apple.Coverage-Settings.extension", "checkmark.shield", 1 }, { "AirDrop & Continuity", "com.apple.AirDrop-Handoff-Settings.extension", "airplayaudio", 2 },
		{ "AutoFill & Passwords", "com.apple.Passwords-Settings.extension", "key.fill", 3 }, { "Date & Time", "com.apple.Date-Time-Settings.extension", "clock", 3 }, { "Language & Region", "com.apple.Localization-Settings.extension", "globe", 3 },
		{ "Login Items & Extensions", "com.apple.LoginItems-Settings.extension", "list.bullet", 3 }, { "Sharing", "com.apple.Sharing-Settings.extension", "square.and.arrow.up", 3 }, { "Startup Disk", "com.apple.Startup-Disk-Settings.extension", "internaldrive", 3 },
		{ "Time Machine", "com.apple.Time-Machine-Settings.extension", "clock.arrow.circlepath", 3 }, { "Device Management", "com.apple.Profiles-Settings.extension", "checkmark.seal", 4 }, { "Transfer or Reset", "com.apple.Transfer-Reset-Settings.extension", "arrow.counterclockwise", 5 } };
	NSMutableArray *rows = [NSMutableArray array]; int cur = 0;
	for (size_t i = 0; i < sizeof L / sizeof L[0]; i++) {
		if (L[i].group != cur) { [page addGroup: [SSGroup groupWithRows: rows]]; rows = [NSMutableArray array]; cur = L[i].group; }
		SSRow *r = Row(@(L[i].title), nil, nil); r.frame = NSMakeRect(0, 0, 460, 44); r.icon = SSTile(@(L[i].symbol), [NSColor colorWithWhite: 0.55 alpha: 1], 28); r.showsChevron = YES;
		NSString *ident = @(L[i].ident); r.onClick = ^{ [nav openPane: ident]; }; [rows addObject: r];
	}
	[page addGroup: [SSGroup groupWithRows: rows]];
	return Scroller(page);
}

/* ---- About: what this machine reports ---- */
static NSString *Sysctl(const char *n)
{
	char b[256]; size_t l = sizeof b; extern int sysctlbyname(const char *, void *, size_t *, void *, size_t);
	return sysctlbyname(n, b, &l, NULL, 0) == 0 ? @(b) : nil;
}
static NSView *AboutPane(id<SSNavigator> nav)
{
	SSPage *page = NewPage();
	NSView *top = [[SSFlip alloc] initWithFrame: NSMakeRect(0, 0, 500, 161)];
	NSImageView *iv = [NSImageView imageViewWithImage: [NSImage imageWithSystemSymbolName: @"desktopcomputer" accessibilityDescription: nil] ?: [NSImage new]]; iv.frame = NSMakeRect(186, 10, 128, 128);
	iv.symbolConfiguration = [NSImageSymbolConfiguration configurationWithPointSize: 90 weight: NSFontWeightLight]; iv.contentTintColor = NSColor.secondaryLabelColor; [top addSubview: iv];
	NSString *model = Sysctl("hw.model"); NSTextField *m = SSLabel(model ?: @"", 13, NSFontWeightSemibold, nil); m.alignment = NSTextAlignmentCenter; m.frame = NSMakeRect(20, 140, 460, 17); [top addSubview: m];
	[page addView: top];
	NSTextField *name = [NSTextField textFieldWithString: NSHost.currentHost.localizedName ?: @""]; name.bordered = NO; name.drawsBackground = NO; name.alignment = NSTextAlignmentRight; name.frame = NSMakeRect(0, 0, 330, 18);
	name.editable = NO;          /* renaming goes through the computer name service (SCDynamicStore / scutil): not wired */
	NSTextField *(^val)(NSString *) = ^NSTextField *(NSString *s) { NSTextField *f = SSLabel(s, 13, NSFontWeightRegular, NSColor.secondaryLabelColor); [f sizeToFit]; return f; };
	NSMutableArray *rows = [NSMutableArray arrayWithObject: Row(@"Name", nil, name)];
	NSString *cpu = Sysctl("machdep.cpu.brand_string"); if (cpu) [rows addObject: Row(@"Processor", nil, val(cpu))];
	unsigned long long mem = NSProcessInfo.processInfo.physicalMemory; [rows addObject: Row(@"Memory", nil, val([NSString stringWithFormat: @"%llu GB RAM", (mem + (1ULL << 29)) >> 30]))];
	[page addGroup: [SSGroup groupWithRows: rows]];
	[page addHeading: @"macOS"];
	NSOperatingSystemVersion v = NSProcessInfo.processInfo.operatingSystemVersion;
	[page addGroup: [SSGroup groupWithRows: @[ Row(@"Version", nil, val([NSString stringWithFormat: @"%ld.%ld.%ld", (long)v.majorVersion, (long)v.minorVersion, (long)v.patchVersion])) ]]];
	return Scroller(page);
}

/* ---- Appearance ---- */
static void *SkyLight(void) { static void *h; if (!h) h = dlopen("/System/Library/PrivateFrameworks/SkyLight.framework/SkyLight", RTLD_LAZY); return h; }
static void SetAppearance(int mode)       /* 0 auto, 1 light, 2 dark */
{
	/* the preferences Apple's pane writes: AppleInterfaceStyle (Dark, or removed) and AppleInterfaceStyleSwitchesAutomatically (observed with the Control Center pane code: apps/controlcenter-cocoa/CCDraw.m) */
	SSPrefSet(@"NSGlobalDomain", @"AppleInterfaceStyleSwitchesAutomatically", mode == 0 ? @YES : nil);
	if (mode != 0) SSPrefSet(@"NSGlobalDomain", @"AppleInterfaceStyle", mode == 2 ? @"Dark" : nil);
	static void (*set)(int); if (!set && SkyLight()) set = dlsym(SkyLight(), "SLSSetAppearanceThemeLegacy"); if (set && mode != 0) set(mode == 2 ? 1 : 0);
	[[NSDistributedNotificationCenter defaultCenter] postNotificationName: @"AppleInterfaceThemeChangedNotification" object: nil userInfo: nil deliverImmediately: YES];
}
static NSImage *ModeIcon(int mode)       /* our own small drawings of a window: light, dark, half and half */
{
	/* the owner's own thumbnails (assets/auto.png, light.png, dark.png: 134 x 88 px, shown at 67 x 44 pt) */
	NSImage *own = SSAsset(mode == 0 ? @"auto" : mode == 1 ? @"light" : @"dark");
	if (own) { own = [own copy]; own.size = NSMakeSize(67, 44); return own; }
	return [NSImage imageWithSize: NSMakeSize(58, 38) flipped: YES drawingHandler: ^BOOL(NSRect r) {
		NSColor *L = [NSColor colorWithWhite: 0.96 alpha: 1], *D = [NSColor colorWithWhite: 0.2 alpha: 1];
		NSBezierPath *clip = [NSBezierPath bezierPathWithRoundedRect: r xRadius: 6 yRadius: 6]; [clip addClip];
		[(mode == 2 ? D : L) setFill]; NSRectFill(r);
		if (mode == 0) { [D setFill]; NSRectFill(NSMakeRect(29, 0, 29, 38)); }
		[[NSColor colorWithWhite: 0.5 alpha: 0.5] setFill]; NSRectFill(NSMakeRect(8, 8, 20, 3)); NSRectFill(NSMakeRect(8, 15, 30, 3));
		return YES; }];
}
static NSButton *TileButton(NSImage *img, NSString *label, BOOL selected, void (^act)(void))
{
	NSButton *b = [[NSButton alloc] initWithFrame: NSMakeRect(0, 0, 74, 66)]; b.image = img; b.imagePosition = NSImageAbove; b.title = label; b.font = [NSFont systemFontOfSize: 11];
	b.bordered = NO; b.wantsLayer = YES; b.layer.cornerRadius = 8; b.layer.borderWidth = selected ? 2 : 0; b.layer.borderColor = NSColor.controlAccentColor.CGColor;
	b.accessibilityLabel = label; Bind(b, ^(id x) { act(); }); return b;
}
static NSView *AppearancePane(id<SSNavigator> nav)
{
	SSPage *page = NewPage();
	NSString *style = SSPrefGet(@"NSGlobalDomain", @"AppleInterfaceStyle"); BOOL autoMode = SSPrefBool(@"NSGlobalDomain", @"AppleInterfaceStyleSwitchesAutomatically", NO);
	int mode = autoMode ? 0 : ([style isEqual: @"Dark"] ? 2 : 1);
	__block SSPage *pg = page;
	NSView *modes = [[SSFlip alloc] initWithFrame: NSMakeRect(0, 0, 460, 90)];
	NSTextField *lbl = SSLabel(@"Appearance", 13, NSFontWeightRegular, nil); lbl.frame = NSMakeRect(10, 10, 100, 16); [modes addSubview: lbl];
	NSArray *names = @[ @"Auto", @"Light", @"Dark" ]; int order[3] = { 0, 1, 2 };
	for (int i = 0; i < 3; i++) {
		int m = order[i]; NSButton *b = TileButton(ModeIcon(m), names[i], mode == m, ^{ SetAppearance(m); });
		b.frame = NSMakeRect(202 + i * 82, 10, 74, 66); b.autoresizingMask = NSViewMinXMargin; [modes addSubview: b];
		[b setAction: @selector(fire:)];
	}
	SSGroup *g1 = [SSGroup groupWithRows: @[ modes ]]; [page addGroup: g1];
	/* the mode buttons repaint their selection ring after a click */
	for (NSView *b in modes.subviews) if ([b isKindOfClass: NSButton.class]) {
		NSButton *btn = (NSButton *)b; SSBinder *old = btn.target; void (^prev)(id) = old.block;
		old.block = ^(id x) { prev(x); for (NSView *o in modes.subviews) if ([o isKindOfClass: NSButton.class]) ((NSButton *)o).layer.borderWidth = o == btn ? 2 : 0; };
	}
	[page addHeading: @"Theme"];
	/* accent colour: AppleAccentColor (-1 graphite, 0 red, 1 orange, 2 yellow, 3 green, 4 blue, 5 purple, 6 pink; absent = multicolor) */
	NSArray *accNames = @[ @"Multicolor", @"Blue", @"Purple", @"Pink", @"Red", @"Orange", @"Yellow", @"Green", @"Graphite" ];
	int accKey[9] = { 99, 4, 5, 6, 0, 1, 2, 3, -1 };
	NSColor *accCol[9] = { NSColor.grayColor, [NSColor colorWithSRGBRed: 0.04 green: 0.52 blue: 1 alpha: 1], [NSColor colorWithSRGBRed: 0.69 green: 0.32 blue: 0.87 alpha: 1], [NSColor colorWithSRGBRed: 1 green: 0.22 blue: 0.54 alpha: 1],
		[NSColor colorWithSRGBRed: 1 green: 0.23 blue: 0.19 alpha: 1], [NSColor colorWithSRGBRed: 1 green: 0.58 blue: 0 alpha: 1], [NSColor colorWithSRGBRed: 1 green: 0.8 blue: 0 alpha: 1], [NSColor colorWithSRGBRed: 0.2 green: 0.78 blue: 0.35 alpha: 1], [NSColor colorWithWhite: 0.6 alpha: 1] };
	id curAcc = SSPrefGet(@"NSGlobalDomain", @"AppleAccentColor"); int curKey = curAcc ? [curAcc intValue] : 99;
	NSView *accRow = [[SSFlip alloc] initWithFrame: NSMakeRect(0, 0, 460, 62)];
	NSTextField *al = SSLabel(@"Color", 13, NSFontWeightRegular, nil); al.frame = NSMakeRect(10, 8, 100, 16); [accRow addSubview: al];
	NSTextField *cap = SSLabel(accNames[IndexOf(@[ @99, @4, @5, @6, @0, @1, @2, @3, @-1 ], @(curKey)) < 0 ? 0 : (NSUInteger)IndexOf(@[ @99, @4, @5, @6, @0, @1, @2, @3, @-1 ], @(curKey))], 10, NSFontWeightRegular, NSColor.secondaryLabelColor); cap.alignment = NSTextAlignmentCenter; cap.frame = NSMakeRect(124, 40, 80, 14); [accRow addSubview: cap];
	for (int i = 0; i < 9; i++) {
		int k = accKey[i]; NSButton *b = [[NSButton alloc] initWithFrame: NSMakeRect(126 + i * 36, 4, 32, 32)]; b.autoresizingMask = NSViewMinXMargin; b.bordered = NO; b.title = @""; b.wantsLayer = YES; b.layer.cornerRadius = 16; b.layer.backgroundColor = accCol[i].CGColor;
		b.layer.borderWidth = k == curKey ? 3 : 0; b.layer.borderColor = [NSColor.labelColor colorWithAlphaComponent: 0.35].CGColor; b.accessibilityLabel = accNames[i];
		NSString *nm = accNames[i]; Bind(b, ^(id x) {
			SSPrefSet(@"NSGlobalDomain", @"AppleAccentColor", k == 99 ? nil : @(k)); cap.stringValue = nm;
			for (NSView *o in accRow.subviews) if ([o isKindOfClass: NSButton.class]) ((NSButton *)o).layer.borderWidth = o == x ? 3 : 0;
			[[NSDistributedNotificationCenter defaultCenter] postNotificationName: @"AppleColorPreferencesChangedNotification" object: nil userInfo: nil deliverImmediately: YES]; });
		[accRow addSubview: b];
	}
	/* text highlight colour: AppleHighlightColor "r g b Name" (removed = Automatic) */
	NSArray *hlNames = @[ @"Automatic", @"Blue", @"Purple", @"Pink", @"Red", @"Orange", @"Yellow", @"Green", @"Graphite" ];
	NSArray *hlVals = @[ [NSNull null], @"0.698039 0.843137 1.000000 Blue", @"0.968627 0.831373 1.000000 Purple", @"1.000000 0.749020 0.823529 Pink", @"1.000000 0.733333 0.721569 Red", @"1.000000 0.874510 0.701961 Orange", @"1.000000 0.937255 0.690196 Yellow", @"0.752941 0.964706 0.678431 Green", @"0.847059 0.847059 0.862745 Graphite" ];
	NSString *hl = SSPrefGet(@"NSGlobalDomain", @"AppleHighlightColor"); NSInteger hi = hl ? IndexOf(hlVals, hl) : 0;
	NSPopUpButton *hp = Popup(hlNames, hi < 0 ? 0 : hi, 128, ^(NSInteger i) { SSPrefSet(@"NSGlobalDomain", @"AppleHighlightColor", i == 0 ? nil : hlVals[(NSUInteger)i]); });
	SSRow *hr = Row(@"Text highlight color", nil, hp);
	[page addGroup: [SSGroup groupWithRows: @[ accRow, hr ]]];
	[page addHeading: @"Windows"];
	NSInteger sz = SSPrefInt(@"NSGlobalDomain", @"NSTableViewDefaultSizeMode", 2);
	SSRow *tint = Row(@"Tint window background with wallpaper color", nil, PrefSwitch(@"NSGlobalDomain", @"AppleReduceDesktopTinting", NO, YES));
	[page addGroup: [SSGroup groupWithRows: @[ Row(@"Sidebar icon size", nil, Popup(@[ @"Small", @"Medium", @"Large" ], sz - 1, 97, ^(NSInteger i) { SSPrefSet(@"NSGlobalDomain", @"NSTableViewDefaultSizeMode", @(i + 1)); })), tint ]]];
	/* scroll bars */
	NSArray *sbVals = @[ @"Automatic", @"WhenScrolling", @"Always" ]; NSInteger sb = IndexOf(sbVals, SSPrefGet(@"NSGlobalDomain", @"AppleShowScrollBars")); if (sb < 0) sb = 0;
	NSPopUpButton *sbp = Popup(@[ @"Automatically based on mouse or trackpad", @"When scrolling", @"Always" ], sb, 260, ^(NSInteger i) { SSPrefSet(@"NSGlobalDomain", @"AppleShowScrollBars", sbVals[(NSUInteger)i]); });
	NSPopUpButton *pg2 = Popup(@[ @"Jump to the next page", @"Jump to the spot that’s clicked" ], SSPrefInt(@"NSGlobalDomain", @"AppleScrollerPagingBehavior", 0), 220, ^(NSInteger i) { SSPrefSet(@"NSGlobalDomain", @"AppleScrollerPagingBehavior", @(i)); });
	[page addGroup: [SSGroup groupWithRows: @[ Row(@"Show scroll bars", nil, sbp), Row(@"Click in the scroll bar to", nil, pg2) ]]];
	(void)pg;
	return Scroller(page);
}

/* ---- Sound ---- */
static AudioObjectID DefaultOutput(void)
{
	AudioObjectPropertyAddress a = { kAudioHardwarePropertyDefaultOutputDevice, kAudioObjectPropertyScopeGlobal, kAudioObjectPropertyElementMain }; AudioObjectID d = 0; UInt32 s = sizeof d;
	return AudioObjectGetPropertyData(kAudioObjectSystemObject, &a, 0, NULL, &s, &d) == 0 ? d : 0;
}
static NSArray<NSDictionary *> *AudioDevices(BOOL input)
{
	AudioObjectPropertyAddress a = { kAudioHardwarePropertyDevices, kAudioObjectPropertyScopeGlobal, kAudioObjectPropertyElementMain }; UInt32 n = 0;
	if (AudioObjectGetPropertyDataSize(kAudioObjectSystemObject, &a, 0, NULL, &n) != 0 || !n) return @[];
	AudioObjectID *ids = malloc(n); AudioObjectGetPropertyData(kAudioObjectSystemObject, &a, 0, NULL, &n, ids); NSMutableArray *out = [NSMutableArray array];
	for (UInt32 i = 0; i < n / sizeof *ids; i++) {
		AudioObjectPropertyAddress st = { 'stm#' /* kAudioDevicePropertyStreams (not in the open CoreAudio header) */, input ? kAudioObjectPropertyScopeInput : kAudioObjectPropertyScopeOutput, kAudioObjectPropertyElementMain }; UInt32 sn = 0;
		if (AudioObjectGetPropertyDataSize(ids[i], &st, 0, NULL, &sn) != 0 || !sn) continue;
		AudioObjectPropertyAddress nm = { kAudioObjectPropertyName, kAudioObjectPropertyScopeGlobal, kAudioObjectPropertyElementMain }; CFStringRef name = NULL; UInt32 ns = sizeof name;
		AudioObjectGetPropertyData(ids[i], &nm, 0, NULL, &ns, &name); [out addObject: @{ @"id": @(ids[i]), @"name": name ? CFBridgingRelease(name) : @"" }];
	}
	free(ids); return out;
}
static float OutVolume(AudioObjectID d, BOOL *ok)
{
	AudioObjectPropertyAddress a = { kAudioHardwareServiceDeviceProperty_VirtualMainVolume, kAudioObjectPropertyScopeOutput, kAudioObjectPropertyElementMain }; Float32 v = 0; UInt32 s = sizeof v;
	*ok = d && AudioObjectGetPropertyData(d, &a, 0, NULL, &s, &v) == 0; return v;
}
static BOOL OutMuted(AudioObjectID d)
{
	AudioObjectPropertyAddress a = { kAudioDevicePropertyMute, kAudioObjectPropertyScopeOutput, kAudioObjectPropertyElementMain }; UInt32 m = 0, s = sizeof m; return d && AudioObjectGetPropertyData(d, &a, 0, NULL, &s, &m) == 0 && m;
}
static NSSlider *VolumeSlider(CGFloat w, double v, void (^change)(double))
{
	NSSlider *s = [NSSlider sliderWithValue: v minValue: 0 maxValue: 1 target: nil action: NULL]; s.frame = NSMakeRect(0, 0, w, 16); s.continuous = YES; Bind(s, ^(NSSlider *x) { change(x.doubleValue); }); return s;
}
static NSView *SoundPane(id<SSNavigator> nav)
{
	SSPage *page = NewPage();
	[page addHeading: @"Sound Effects"];
	/* alert sounds: the files of /System/Library/Sounds; the choice is "com.apple.sound.beep.sound" (path) in the global domain */
	NSMutableArray *sounds = [NSMutableArray array], *paths = [NSMutableArray array];
	for (NSString *f in [[NSFileManager defaultManager] contentsOfDirectoryAtPath: @"/System/Library/Sounds" error: NULL] ?: @[]) if ([f.pathExtension isEqualToString: @"aiff"]) { [sounds addObject: f.stringByDeletingPathExtension]; [paths addObject: [@"/System/Library/Sounds" stringByAppendingPathComponent: f]]; }
	NSString *chosen = SSPrefGet(@"NSGlobalDomain", @"com.apple.sound.beep.sound"); NSInteger ci = chosen ? IndexOf(paths, chosen) : IndexOf(sounds, @"Boop");
	NSPopUpButton *alert = Popup(sounds, ci, 110, ^(NSInteger i) { SSPrefSet(@"NSGlobalDomain", @"com.apple.sound.beep.sound", paths[(NSUInteger)i]); NSSound *s = [[NSSound alloc] initWithContentsOfFile: paths[(NSUInteger)i] byReference: YES]; [s play]; });
	alert.enabled = sounds.count > 0;
	NSButton *play = [NSButton buttonWithImage: [NSImage imageWithSystemSymbolName: @"speaker.wave.2" accessibilityDescription: @"Play sound"] ?: [NSImage new] target: nil action: NULL]; play.bordered = NO; play.frame = NSMakeRect(0, 0, 20, 20);
	Bind(play, ^(id x) { NSInteger i = alert.indexOfSelectedItem; if (i >= 0) [[[NSSound alloc] initWithContentsOfFile: paths[(NSUInteger)i] byReference: YES] play]; }); play.enabled = sounds.count > 0;
	NSView *ar = [[SSFlip alloc] initWithFrame: NSMakeRect(0, 0, 100, 24)]; alert.frame = NSMakeRect(0, 0, 110, 24); play.frame = NSMakeRect(114, 2, 17, 20); ar.frame = NSMakeRect(0, 0, 134, 24); [ar addSubview: alert]; [ar addSubview: play];
	id bv = SSPrefGet(@"NSGlobalDomain", @"com.apple.sound.beep.volume"); double beepVol = bv ? [bv doubleValue] : 1.0;
	NSSlider *alertVol = VolumeSlider(200, beepVol, ^(double v) { SSPrefSet(@"NSGlobalDomain", @"com.apple.sound.beep.volume", @(v)); });
	NSSwitch *boot = SSSwitch(YES, nil, NULL); boot.enabled = NO;           /* the start-up chime is firmware (nvram): not wired */
	NSArray *rows = @[ Row(@"Alert sound", nil, ar), Row(@"Alert volume", nil, alertVol),
		Row(@"Play sound on startup", nil, boot),
		Row(@"Play user interface sound effects", nil, PrefSwitch(@"NSGlobalDomain", @"com.apple.sound.uiaudio.enabled", YES, NO)),
		Row(@"Play feedback when volume is changed", nil, PrefSwitch(@"NSGlobalDomain", @"com.apple.sound.beep.feedback", NO, NO)) ];
	[page addGroup: [SSGroup groupWithRows: rows]];
	[page addHeading: @"Output & Input"];
	NSSegmentedControl *tabs = [NSSegmentedControl segmentedControlWithLabels: @[ @"Output", @"Input" ] trackingMode: NSSegmentSwitchTrackingSelectOne target: nil action: NULL]; tabs.selectedSegment = 0; tabs.frame = NSMakeRect(0, 0, 440, 24);
	NSView *dev = [[SSFlip alloc] initWithFrame: NSMakeRect(0, 0, 460, 90)]; [dev addSubview: tabs]; tabs.frame = NSMakeRect(10, 10, 440, 24);
	NSView *list = [[SSFlip alloc] initWithFrame: NSMakeRect(0, 44, 460, 40)]; [dev addSubview: list];
	AudioObjectID out = DefaultOutput(); BOOL ok = NO; float vol = OutVolume(out, &ok);
	NSSlider *ov = VolumeSlider(200, ok ? vol : 1.0, ^(double v) {
		AudioObjectPropertyAddress a = { kAudioHardwareServiceDeviceProperty_VirtualMainVolume, kAudioObjectPropertyScopeOutput, kAudioObjectPropertyElementMain }; Float32 f = (Float32)v; AudioObjectSetPropertyData(DefaultOutput(), &a, 0, NULL, sizeof f, &f); });
	ov.enabled = ok;
	NSButton *mute = [NSButton checkboxWithTitle: @"Mute" target: nil action: NULL]; mute.state = OutMuted(out) ? NSControlStateValueOn : NSControlStateValueOff; mute.enabled = out != 0;
	Bind(mute, ^(NSButton *x) { AudioObjectPropertyAddress a = { kAudioDevicePropertyMute, kAudioObjectPropertyScopeOutput, kAudioObjectPropertyElementMain }; UInt32 m = x.state == NSControlStateValueOn; AudioObjectSetPropertyData(DefaultOutput(), &a, 0, NULL, sizeof m, &m); });
	[mute sizeToFit];
	__block NSArray *devs = AudioDevices(NO);
	void (^fillList)(void) = ^{
		for (NSView *s in list.subviews.copy) [s removeFromSuperview];
		if (!devs.count) { NSTextField *e = SSLabel(@"No audio output devices found", 13, NSFontWeightRegular, NSColor.secondaryLabelColor); e.alignment = NSTextAlignmentCenter; e.frame = NSMakeRect(0, 8, 460, 16); [list addSubview: e]; return; }
		CGFloat y = 0; for (NSDictionary *d in devs) {
			NSButton *b = [NSButton radioButtonWithTitle: d[@"name"] target: nil action: NULL]; b.state = [d[@"id"] unsignedIntValue] == DefaultOutput() ? NSControlStateValueOn : NSControlStateValueOff; b.frame = NSMakeRect(14, y, 430, 18); y += 20;
			AudioObjectID did = [d[@"id"] unsignedIntValue]; Bind(b, ^(id x) { AudioObjectPropertyAddress a = { kAudioHardwarePropertyDefaultOutputDevice, kAudioObjectPropertyScopeGlobal, kAudioObjectPropertyElementMain }; AudioObjectSetPropertyData(kAudioObjectSystemObject, &a, 0, NULL, sizeof did, &did); });
			[list addSubview: b]; }
	};
	fillList();
	CGFloat lh = MAX(40, devs.count * 20 + 8); dev.frame = NSMakeRect(0, 0, 460, 44 + lh + 6); list.frame = NSMakeRect(0, 44, 460, lh);
	NSView *vr = [[SSFlip alloc] initWithFrame: NSMakeRect(0, 0, 460, 61)];
	NSTextField *vl = SSLabel(@"Output volume", 13, NSFontWeightRegular, nil); vl.frame = NSMakeRect(10, 10, 130, 16); [vr addSubview: vl];
	ov.frame = NSMakeRect(240, 10, 200, 16); ov.autoresizingMask = NSViewMinXMargin; [vr addSubview: ov]; mute.frame = NSMakeRect(380, 34, 60, 18); mute.autoresizingMask = NSViewMinXMargin; [vr addSubview: mute];
	tabs.autoresizingMask = NSViewWidthSizable;
	[page addGroup: [SSGroup groupWithRows: @[ dev ]]]; [page addGroup: [SSGroup groupWithRows: @[ vr ]]];
	tabs.target = nil; Bind(tabs, ^(NSSegmentedControl *t) { BOOL input = t.selectedSegment == 1; devs = AudioDevices(input); fillList();
		for (NSView *s in vr.subviews) s.hidden = input; });
	return Scroller(page);
}

/* ---- Desktop & Dock: the preferences the Dock reads (com.apple.dock) and the window manager's (com.apple.WindowManager) ---- */
static void DockSet(NSString *key, id v) { SSPrefSet(@"com.apple.dock", key, v); }
static NSView *DesktopPane(id<SSNavigator> nav)
{
	SSPage *page = NewPage();
	[page addHeading: @"Dock"];
	id ts = SSPrefGet(@"com.apple.dock", @"tilesize"), ls = SSPrefGet(@"com.apple.dock", @"largesize");
	NSView *sl = [[SSFlip alloc] initWithFrame: NSMakeRect(0, 0, 460, 69)];
	NSSlider *size = [NSSlider sliderWithValue: ts ? [ts doubleValue] : 48 minValue: 16 maxValue: 128 target: nil action: NULL]; size.frame = NSMakeRect(10, 10, 205, 20); Bind(size, ^(NSSlider *x) { DockSet(@"tilesize", @(round(x.doubleValue))); });
	NSSlider *mag = [NSSlider sliderWithValue: ls ? [ls doubleValue] : 16 minValue: 16 maxValue: 128 target: nil action: NULL]; mag.frame = NSMakeRect(245, 10, 205, 20);
	Bind(mag, ^(NSSlider *x) { DockSet(@"largesize", @(round(x.doubleValue))); DockSet(@"magnification", @(x.doubleValue > 16)); });
	NSTextField *l1 = SSLabel(@"Size", 11, NSFontWeightRegular, NSColor.secondaryLabelColor), *l2 = SSLabel(@"Magnification", 11, NSFontWeightRegular, NSColor.secondaryLabelColor);
	size.autoresizingMask = NSViewWidthSizable | NSViewMaxXMargin; mag.autoresizingMask = NSViewWidthSizable | NSViewMinXMargin; l2.autoresizingMask = NSViewMinXMargin;
	l1.frame = NSMakeRect(10, 38, 100, 14); l2.frame = NSMakeRect(245, 38, 100, 14); [sl addSubview: size]; [sl addSubview: mag]; [sl addSubview: l1]; [sl addSubview: l2];
	[page addGroup: [SSGroup groupWithRows: @[ sl ]]];
	NSArray *pos = @[ @"left", @"bottom", @"right" ]; NSString *o = SSPrefGet(@"com.apple.dock", @"orientation");
	NSArray *eff = @[ @"genie", @"scale", @"suck" ]; NSString *me = SSPrefGet(@"com.apple.dock", @"mineffect");
	NSArray *dbl = @[ @"Maximize", @"Minimize", @"None" ]; NSString *dc = SSPrefGet(@"NSGlobalDomain", @"AppleActionOnDoubleClick");
	[page addGroup: [SSGroup groupWithRows: @[
		Row(@"Dock position on screen", nil, Popup(@[ @"Left", @"Bottom", @"Right" ], o ? IndexOf(pos, o) : 1, 93, ^(NSInteger i) { DockSet(@"orientation", pos[(NSUInteger)i]); })),
		Row(@"Minimized window animation", nil, Popup(@[ @"Genie Effect", @"Scale Effect", @"Suck Effect" ], me ? IndexOf(eff, me) : 0, 123, ^(NSInteger i) { DockSet(@"mineffect", eff[(NSUInteger)i]); })),
		Row(@"Window title bar double-click action", nil, Popup(@[ @"Zoom", @"Minimize", @"Do Nothing" ], dc ? IndexOf(dbl, dc) : 0, 83, ^(NSInteger i) { SSPrefSet(@"NSGlobalDomain", @"AppleActionOnDoubleClick", dbl[(NSUInteger)i]); })),
		Row(@"Minimize windows into application icon", nil, PrefSwitch(@"com.apple.dock", @"minimize-to-application", NO, NO)) ]]];
	[page addGroup: [SSGroup groupWithRows: @[
		Row(@"Automatically hide and show the Dock", nil, PrefSwitch(@"com.apple.dock", @"autohide", NO, NO)),
		Row(@"Animate opening applications", nil, PrefSwitch(@"com.apple.dock", @"launchanim", YES, NO)),
		Row(@"Show indicators for open applications", nil, PrefSwitch(@"com.apple.dock", @"show-process-indicators", YES, NO)),
		Row(@"Show suggested and recent apps in Dock", nil, PrefSwitch(@"com.apple.dock", @"show-recents", YES, NO)) ]]];
	[page addHeading: @"Windows"];
	NSArray *tabsV = @[ @"manual", @"fullscreen", @"always" ]; NSString *tb = SSPrefGet(@"NSGlobalDomain", @"AppleWindowTabbingMode");
	[page addGroup: [SSGroup groupWithRows: @[
		Row(@"Prefer tabs when opening documents", nil, Popup(@[ @"Never", @"In Full Screen", @"Always" ], tb ? IndexOf(tabsV, tb) : 1, 130, ^(NSInteger i) { SSPrefSet(@"NSGlobalDomain", @"AppleWindowTabbingMode", tabsV[(NSUInteger)i]); })),
		Row(@"Ask to keep changes when closing documents", nil, PrefSwitch(@"NSGlobalDomain", @"NSCloseAlwaysConfirmsChanges", NO, NO)),
		Row(@"Close windows when quitting an application", @"When enabled, open documents and windows will not be restored when you re-open an application.", PrefSwitch(@"NSGlobalDomain", @"NSQuitAlwaysKeepsWindows", YES, YES)) ]]];
	[page addGroup: [SSGroup groupWithRows: @[
		Row(@"Drag windows to left or right edge of screen to tile", nil, PrefSwitch(@"com.apple.WindowManager", @"EnableTilingByEdgeDrag", YES, NO)),
		Row(@"Drag windows to menu bar to fill screen", nil, PrefSwitch(@"com.apple.WindowManager", @"EnableTopTilingByEdgeDrag", YES, NO)),
		Row(@"Hold ⌥ key while dragging windows to tile", nil, PrefSwitch(@"com.apple.WindowManager", @"EnableTilingOptionAccelerator", YES, NO)),
		Row(@"Tiled windows have margins", nil, PrefSwitch(@"com.apple.WindowManager", @"EnableTiledWindowMargins", NO, NO)) ]]];
	[page addHeading: @"Mission Control"];
	[page addGroup: [SSGroup groupWithRows: @[
		Row(@"Automatically rearrange Spaces based on most recent use", nil, PrefSwitch(@"com.apple.dock", @"mru-spaces", YES, NO)),
		Row(@"When switching to an application, switch to a Space with open windows for the application", nil, PrefSwitch(@"NSGlobalDomain", @"AppleSpacesSwitchOnActivate", YES, NO)),
		Row(@"Group windows by application", nil, PrefSwitch(@"com.apple.dock", @"expose-group-apps", NO, NO)),
		Row(@"Displays have separate Spaces", nil, PrefSwitch(@"com.apple.spaces", @"spans-displays", NO, YES)) ]]];
	return Scroller(page);
}

/* ---- Displays: the modes CoreGraphics reports for the main display ---- */
static NSView *DisplaysPane(id<SSNavigator> nav)
{
	SSPage *page = NewPage();
	CGDirectDisplayID d = CGMainDisplayID(); CFArrayRef modes = CGDisplayCopyAllDisplayModes(d, NULL); CGDisplayModeRef cur = CGDisplayCopyDisplayMode(d);
	NSMutableArray *list = [NSMutableArray array]; NSMutableArray *titles = [NSMutableArray array]; NSInteger sel = 0;
	for (CFIndex i = 0; modes && i < CFArrayGetCount(modes); i++) {
		CGDisplayModeRef m = (CGDisplayModeRef)CFArrayGetValueAtIndex(modes, i); if (!(CGDisplayModeGetIOFlags(m) & 0x1 /* kDisplayModeSafeFlag (IOKit/graphics/IOGraphicsTypes.h; not in the open headers) */)) continue;
		NSString *t = [NSString stringWithFormat: @"%zu × %zu", CGDisplayModeGetWidth(m), CGDisplayModeGetHeight(m)]; if ([titles containsObject: t]) continue;
		if (cur && CGDisplayModeGetWidth(m) == CGDisplayModeGetWidth(cur) && CGDisplayModeGetHeight(m) == CGDisplayModeGetHeight(cur)) sel = (NSInteger)titles.count;
		[titles addObject: t]; [list addObject: (__bridge id)m];
	}
	NSPopUpButton *p = Popup(titles, sel, 200, ^(NSInteger i) { CGDisplayConfigRef c; if (CGBeginDisplayConfiguration(&c) == 0) { CGConfigureDisplayWithDisplayMode(c, d, (__bridge CGDisplayModeRef)list[(NSUInteger)i], NULL); CGCompleteDisplayConfiguration(c, kCGConfigurePermanently); } });
	p.enabled = titles.count > 1;
	[page addGroup: [SSGroup groupWithRows: @[ Row(@"Resolution", nil, p) ]]];
	return Scroller(page);
}

/* ---- Date & Time ---- */
static NSView *DateTimePane(id<SSNavigator> nav)
{
	SSPage *page = NewPage();
	NSSwitch *autoT = SSSwitch(YES, nil, NULL); autoT.enabled = NO;               /* the time service (ntpd / timed): not wired */
	NSTextField *now = SSLabel([NSDateFormatter localizedStringFromDate: NSDate.date dateStyle: NSDateFormatterMediumStyle timeStyle: NSDateFormatterMediumStyle], 13, NSFontWeightRegular, NSColor.secondaryLabelColor); [now sizeToFit];
	[page addGroup: [SSGroup groupWithRows: @[ Row(@"Set time and date automatically", nil, autoT) ]]];
	[page addGroup: [SSGroup groupWithRows: @[ Row(@"Date and time", nil, now), Row(@"24-hour time", nil, PrefSwitch(@"NSGlobalDomain", @"AppleICUForce24HourTime", NO, NO)) ]]];
	NSTextField *tz = SSLabel(NSTimeZone.localTimeZone.name, 13, NSFontWeightRegular, NSColor.secondaryLabelColor); [tz sizeToFit];
	[page addGroup: [SSGroup groupWithRows: @[ Row(@"Time zone", nil, tz) ]]];
	return Scroller(page);
}

/* ---- Pear Account (Apple's Apple Account pane, signed out): the owner's picture, a title and one line.  The account service is not available: no sign-in control. ---- */
static NSView *AccountPane(id<SSNavigator> nav)
{
	SSPage *page = NewPage();
	NSView *v = [[SSFlip alloc] initWithFrame: NSMakeRect(0, 0, 500, 230)];
	NSImage *pic = SSAsset(@"pearid");
	NSImageView *iv = [NSImageView imageViewWithImage: pic ?: [NSImage imageWithSystemSymbolName: @"person.crop.circle.fill" accessibilityDescription: nil] ?: [NSImage new]];
	iv.frame = NSMakeRect(190, 30, 120, 114); iv.imageScaling = NSImageScaleProportionallyUpOrDown; iv.autoresizingMask = NSViewMinXMargin | NSViewMaxXMargin; [v addSubview: iv];
	NSTextField *t = SSLabel(@"Sign in with your Pear Account", 20, NSFontWeightBold, nil); t.alignment = NSTextAlignmentCenter; t.frame = NSMakeRect(20, 156, 460, 26); t.autoresizingMask = NSViewWidthSizable; [v addSubview: t];
	NSTextField *d = SSLabel(@"The Pear Account service is not available yet.", 12, NSFontWeightRegular, NSColor.secondaryLabelColor); d.alignment = NSTextAlignmentCenter; d.frame = NSMakeRect(50, 188, 400, 18); d.autoresizingMask = NSViewWidthSizable; [v addSubview: d];
	[page addView: v];
	return Scroller(page);
}

NSString *SSPaneTitle(NSString *ident)
{
	static NSDictionary *t; if (!t) t = @{ @"com.apple.SystemProfiler.AboutExtension": @"About", @"com.apple.Software-Update-Settings.extension": @"Software Update", @"com.apple.settings.Storage": @"Storage",
		@"com.apple.Coverage-Settings.extension": @"AppleCare & Warranty", @"com.apple.AirDrop-Handoff-Settings.extension": @"AirDrop & Continuity", @"com.apple.Passwords-Settings.extension": @"AutoFill & Passwords",
		@"com.apple.Date-Time-Settings.extension": @"Date & Time", @"com.apple.Localization-Settings.extension": @"Language & Region", @"com.apple.LoginItems-Settings.extension": @"Login Items & Extensions",
		@"com.apple.Sharing-Settings.extension": @"Sharing", @"com.apple.Startup-Disk-Settings.extension": @"Startup Disk", @"com.apple.Time-Machine-Settings.extension": @"Time Machine",
		@"com.apple.systempreferences.AppleIDSettings": @"Pear Account", @"com.apple.Profiles-Settings.extension": @"Device Management", @"com.apple.Transfer-Reset-Settings.extension": @"Transfer or Reset" };
	return t[ident];
}

NSView *SSBuildPane(NSString *ident, id<SSNavigator> nav)
{
	static NSDictionary *m; if (!m) m = @{
		@"com.apple.systempreferences.GeneralSettings": [^NSView *(id n) { return GeneralPane(n); } copy], @"com.apple.SystemProfiler.AboutExtension": [^NSView *(id n) { return AboutPane(n); } copy],
		@"com.apple.Appearance-Settings.extension": [^NSView *(id n) { return AppearancePane(n); } copy], @"com.apple.Sound-Settings.extension": [^NSView *(id n) { return SoundPane(n); } copy],
		@"com.apple.Desktop-Settings.extension": [^NSView *(id n) { return DesktopPane(n); } copy], @"com.apple.Displays-Settings.extension": [^NSView *(id n) { return DisplaysPane(n); } copy],
		@"com.apple.Date-Time-Settings.extension": [^NSView *(id n) { return DateTimePane(n); } copy],
		@"com.apple.systempreferences.AppleIDSettings": [^NSView *(id n) { return AccountPane(n); } copy] };
	NSView *(^b)(id) = m[ident]; return b ? b(nav) : nil;
}
