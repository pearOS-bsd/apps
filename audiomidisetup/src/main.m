/* Audio MIDI Setup (com.apple.audio.AudioMIDISetup): our own program on the public AppKit / Core Audio / Core MIDI API.
   Windows: Audio Devices (Cmd-1), MIDI Studio (Cmd-2), MIDI Network Setup (Cmd-3).  Menus, titles and key equivalents as the original's MainMenu. */
#import <Cocoa/Cocoa.h>
#import <CoreAudio/CoreAudio.h>
#import <CoreMIDI/CoreMIDI.h>

/* ------------------------------------------------------------------ Core Audio helpers */
static AudioObjectPropertyAddress PA(AudioObjectPropertySelector s, AudioObjectPropertyScope sc)
{
	AudioObjectPropertyAddress a = { s, sc, kAudioObjectPropertyElementMain }; return a;
}
static NSString *CFStr(AudioObjectID o, AudioObjectPropertySelector s, AudioObjectPropertyScope sc)
{
	AudioObjectPropertyAddress a = PA(s, sc); CFStringRef r = NULL; UInt32 n = sizeof r;
	if (AudioObjectGetPropertyData(o, &a, 0, NULL, &n, &r) != noErr || !r) return @"";
	return (__bridge_transfer NSString *)r;
}
static UInt32 ChannelCount(AudioObjectID d, AudioObjectPropertyScope sc)
{
	AudioObjectPropertyAddress a = PA(kAudioDevicePropertyStreamConfiguration, sc); UInt32 n = 0;
	if (AudioObjectGetPropertyDataSize(d, &a, 0, NULL, &n) != noErr || n == 0) return 0;
	AudioBufferList *l = malloc(n); UInt32 c = 0;
	if (AudioObjectGetPropertyData(d, &a, 0, NULL, &n, l) == noErr) for (UInt32 i = 0; i < l->mNumberBuffers; i++) c += l->mBuffers[i].mNumberChannels;
	free(l); return c;
}
static NSArray<NSNumber *> *AllDevices(void)
{
	AudioObjectPropertyAddress a = PA(kAudioHardwarePropertyDevices, kAudioObjectPropertyScopeGlobal); UInt32 n = 0;
	if (AudioObjectGetPropertyDataSize(kAudioObjectSystemObject, &a, 0, NULL, &n) != noErr || !n) return @[];
	AudioObjectID *ids = malloc(n); NSMutableArray *r = [NSMutableArray array];
	if (AudioObjectGetPropertyData(kAudioObjectSystemObject, &a, 0, NULL, &n, ids) == noErr) for (UInt32 i = 0; i < n / sizeof(AudioObjectID); i++) [r addObject:@(ids[i])];
	free(ids); return r;
}
static AudioObjectID DefaultDevice(AudioObjectPropertySelector s)
{
	AudioObjectPropertyAddress a = PA(s, kAudioObjectPropertyScopeGlobal); AudioObjectID d = kAudioObjectUnknown; UInt32 n = sizeof d;
	AudioObjectGetPropertyData(kAudioObjectSystemObject, &a, 0, NULL, &n, &d); return d;
}
static Float64 NominalRate(AudioObjectID d)
{
	AudioObjectPropertyAddress a = PA(kAudioDevicePropertyNominalSampleRate, kAudioObjectPropertyScopeGlobal); Float64 r = 0; UInt32 n = sizeof r;
	AudioObjectGetPropertyData(d, &a, 0, NULL, &n, &r); return r;
}
static NSArray<NSNumber *> *AvailableRates(AudioObjectID d)
{
	AudioObjectPropertyAddress a = PA(kAudioDevicePropertyAvailableNominalSampleRates, kAudioObjectPropertyScopeGlobal); UInt32 n = 0; NSMutableOrderedSet *s = [NSMutableOrderedSet orderedSet];
	if (AudioObjectGetPropertyDataSize(d, &a, 0, NULL, &n) == noErr && n) {
		AudioValueRange *r = malloc(n);
		if (AudioObjectGetPropertyData(d, &a, 0, NULL, &n, r) == noErr) for (UInt32 i = 0; i < n / sizeof *r; i++) [s addObject:@(r[i].mMinimum)];
		free(r);
	}
	return [[s array] sortedArrayUsingSelector:@selector(compare:)];
}
static BOOL VolumeScalar(AudioObjectID d, AudioObjectPropertyScope sc, UInt32 ch, Float32 *out)
{
	AudioObjectPropertyAddress a = { kAudioDevicePropertyVolumeScalar, sc, ch }; UInt32 n = sizeof *out;
	return AudioObjectHasProperty(d, &a) && AudioObjectGetPropertyData(d, &a, 0, NULL, &n, out) == noErr;
}
static void SetVolumeScalar(AudioObjectID d, AudioObjectPropertyScope sc, UInt32 ch, Float32 v)
{
	AudioObjectPropertyAddress a = { kAudioDevicePropertyVolumeScalar, sc, ch }; AudioObjectSetPropertyData(d, &a, 0, NULL, sizeof v, &v);
}
static BOOL MuteState(AudioObjectID d, AudioObjectPropertyScope sc, UInt32 ch, UInt32 *out)
{
	AudioObjectPropertyAddress a = { kAudioDevicePropertyMute, sc, ch }; UInt32 n = sizeof *out;
	return AudioObjectHasProperty(d, &a) && AudioObjectGetPropertyData(d, &a, 0, NULL, &n, out) == noErr;
}
static void SetMute(AudioObjectID d, AudioObjectPropertyScope sc, UInt32 ch, UInt32 v)
{
	AudioObjectPropertyAddress a = { kAudioDevicePropertyMute, sc, ch }; AudioObjectSetPropertyData(d, &a, 0, NULL, sizeof v, &v);
}
static NSString *RateText(Float64 r)
{
	if (r <= 0) return @"-";
	return [NSString stringWithFormat:@"%g Hz", r];
}

/* ------------------------------------------------------------------ Audio Devices window */
@interface AMSAudioWindow : NSWindowController <NSTableViewDataSource, NSTableViewDelegate, NSToolbarDelegate>
@end
@implementation AMSAudioWindow
{
	NSTableView *list, *chans; NSArray<NSNumber *> *devs; AudioObjectID cur; NSInteger scopeIsOutput;
	NSTextField *title, *subtitle; NSPopUpButton *formatPop; NSSegmentedControl *seg;
	NSMutableArray<NSDictionary *> *rows; NSView *detail;
}
- (instancetype)init
{
	NSWindow *w = [[NSWindow alloc] initWithContentRect:NSMakeRect(0, 0, 800, 699) styleMask:NSWindowStyleMaskTitled | NSWindowStyleMaskClosable | NSWindowStyleMaskMiniaturizable | NSWindowStyleMaskResizable | NSWindowStyleMaskFullSizeContentView backing:NSBackingStoreBuffered defer:NO];
	self = [super initWithWindow:w]; [w setTitle:@"Audio Devices"]; [w setReleasedWhenClosed:NO]; [w setMinSize:NSMakeSize(640, 420)];
	NSToolbar *tb = [[NSToolbar alloc] initWithIdentifier:@"AudioDevices"]; [tb setDelegate:self]; [tb setDisplayMode:NSToolbarDisplayModeIconOnly]; [w setToolbar:tb];
	[self build]; [self reload]; [w setFrameAutosaveName:@"AudioDevices"]; if (![w setFrameUsingName:@"AudioDevices"]) [w setFrameTopLeftPoint:NSMakePoint(240, [[NSScreen mainScreen] frame].size.height - 30)]; return self;
}
- (NSArray<NSToolbarItemIdentifier> *)toolbarDefaultItemIdentifiers:(NSToolbar *)t { return @[NSToolbarFlexibleSpaceItemIdentifier, @"Help"]; }
- (NSArray<NSToolbarItemIdentifier> *)toolbarAllowedItemIdentifiers:(NSToolbar *)t { return @[NSToolbarFlexibleSpaceItemIdentifier, @"Help"]; }
- (NSToolbarItem *)toolbar:(NSToolbar *)t itemForItemIdentifier:(NSToolbarItemIdentifier)i willBeInsertedIntoToolbar:(BOOL)f
{
	NSToolbarItem *it = [[NSToolbarItem alloc] initWithItemIdentifier:i]; NSButton *b = [NSButton buttonWithTitle:@"" target:NSApp action:@selector(showHelp:)]; [b setBezelStyle:NSBezelStyleHelpButton]; [it setView:b]; [it setLabel:@"Help"]; return it;
}
- (NSTextField *)label:(NSString *)s font:(NSFont *)f frame:(NSRect)r
{
	NSTextField *t = [NSTextField labelWithString:s]; [t setFont:f]; [t setFrame:r]; return t;
}
- (void)build
{
	NSSplitViewController *sp = [NSSplitViewController new]; NSViewController *sb = [NSViewController new], *ct = [NSViewController new];
	NSView *sv = [[NSView alloc] initWithFrame:NSMakeRect(0, 0, 257, 699)]; sb.view = sv; NSView *c = [[NSView alloc] initWithFrame:NSMakeRect(0, 0, 543, 699)]; ct.view = c; detail = c;
	NSScrollView *sc = [[NSScrollView alloc] initWithFrame:NSMakeRect(0, 30, 257, 669 - 0)]; [sc setAutoresizingMask:NSViewWidthSizable | NSViewHeightSizable]; [sc setDrawsBackground:NO];
	list = [[NSTableView alloc] initWithFrame:[sc bounds]]; [list setAccessibilityLabel:@"Audio Device List"]; NSTableColumn *col = [[NSTableColumn alloc] initWithIdentifier:@"dev"]; [col setWidth:237]; [list addTableColumn:col];
	[list setHeaderView:nil]; [list setRowHeight:40]; [list setStyle:NSTableViewStyleSourceList]; [list setDataSource:self]; [list setDelegate:self]; [sc setDocumentView:list]; [sc setHasVerticalScroller:YES]; [sc setAutohidesScrollers:YES]; [sv addSubview:sc];
	NSBox *sep = [[NSBox alloc] initWithFrame:NSMakeRect(0, 29, 257, 1)]; [sep setBoxType:NSBoxSeparator]; [sep setAutoresizingMask:NSViewWidthSizable]; [sv addSubview:sep];
	NSPopUpButton *gear = [[NSPopUpButton alloc] initWithFrame:NSMakeRect(64, 4, 40, 22) pullsDown:YES]; [gear setBordered:NO]; [gear addItemWithTitle:@""]; [[gear itemAtIndex:0] setImage:[NSImage imageWithSystemSymbolName:@"gearshape.fill" accessibilityDescription:@"Actions"]]; [gear setEnabled:NO]; [sv addSubview:gear];
	NSButton *plus = [NSButton buttonWithTitle:@"+" target:nil action:nil]; [plus setBordered:NO]; [plus setFrame:NSMakeRect(8, 4, 24, 22)]; [plus setEnabled:NO]; [sv addSubview:plus];
	NSButton *minus = [NSButton buttonWithTitle:@"\u2212" target:nil action:nil]; [minus setBordered:NO]; [minus setFrame:NSMakeRect(36, 4, 24, 22)]; [minus setEnabled:NO]; [sv addSubview:minus];
	NSSplitViewItem *i1 = [NSSplitViewItem sidebarWithViewController:sb], *i2 = [NSSplitViewItem contentListWithViewController:ct]; [i1 setMinimumThickness:200]; [i1 setMaximumThickness:340]; [sp addSplitViewItem:i1]; [sp addSplitViewItem:i2];
	[[self window] setContentViewController:sp]; [[self window] setContentSize:NSMakeSize(800, 699)];
	NSRect b = [c bounds]; CGFloat x = 20, top = b.size.height - 52;
	title = [self label:@"" font:[NSFont systemFontOfSize:17 weight:NSFontWeightSemibold] frame:NSMakeRect(x, top - 40, b.size.width - x - 20, 24)]; [title setAutoresizingMask:NSViewMinYMargin | NSViewWidthSizable]; [c addSubview:title];
	subtitle = [self label:@"" font:[NSFont systemFontOfSize:11] frame:NSMakeRect(x, top - 60, b.size.width - x - 20, 16)]; [subtitle setTextColor:[NSColor secondaryLabelColor]]; [subtitle setAutoresizingMask:NSViewMinYMargin | NSViewWidthSizable]; [c addSubview:subtitle];
	NSTextField *fl = [self label:@"Format:" font:[NSFont systemFontOfSize:13] frame:NSMakeRect(x, top - 100, 60, 18)]; [fl setAutoresizingMask:NSViewMinYMargin]; [c addSubview:fl];
	formatPop = [[NSPopUpButton alloc] initWithFrame:NSMakeRect(x + 66, top - 104, 220, 26) pullsDown:NO]; [formatPop setTarget:self]; [formatPop setAction:@selector(formatChanged:)]; [formatPop setAutoresizingMask:NSViewMinYMargin]; [c addSubview:formatPop];
	seg = [NSSegmentedControl segmentedControlWithLabels:@[@"Input", @"Output"] trackingMode:NSSegmentSwitchTrackingSelectOne target:self action:@selector(scopeChanged:)];
	[seg setFrame:NSMakeRect(x, top - 144, 150, 24)]; [seg setSelectedSegment:1]; [seg setAutoresizingMask:NSViewMinYMargin]; [c addSubview:seg]; scopeIsOutput = 1;
	NSScrollView *cs = [[NSScrollView alloc] initWithFrame:NSMakeRect(x, 44, b.size.width - x - 20, top - 44 - 160)]; [cs setAutoresizingMask:NSViewWidthSizable | NSViewHeightSizable]; [cs setBorderType:NSBezelBorder];
	chans = [[NSTableView alloc] initWithFrame:[cs bounds]];
	NSArray *cols = @[@[@"name", @"Channel Name", @150], @[@"vol", @"Value", @120], @[@"db", @"dB", @70], @[@"mute", @"Mute", @60]];
	for (NSArray *d in cols) { NSTableColumn *tc = [[NSTableColumn alloc] initWithIdentifier:d[0]]; [[tc headerCell] setStringValue:d[1]]; [tc setWidth:[d[2] doubleValue]]; [chans addTableColumn:tc]; }
	[chans setDataSource:self]; [chans setDelegate:self]; [cs setDocumentView:chans]; [cs setHasVerticalScroller:YES]; [c addSubview:cs];
}
- (void)reload
{
	devs = AllDevices(); [list reloadData]; AudioObjectID def = DefaultDevice(kAudioHardwarePropertyDefaultOutputDevice); NSInteger sel = 0;
	for (NSUInteger i = 0; i < [devs count]; i++) if ([devs[i] unsignedIntValue] == def) sel = (NSInteger)i;
	if ([devs count]) [list selectRowIndexes:[NSIndexSet indexSetWithIndex:sel] byExtendingSelection:NO]; else [self select:kAudioObjectUnknown];
}
- (void)select:(AudioObjectID)d
{
	cur = d; for (NSView *v in [detail subviews]) [v setHidden:!d];
	[title setStringValue:d ? CFStr(d, kAudioObjectPropertyName, kAudioObjectPropertyScopeGlobal) : @""];
	UInt32 ni = d ? ChannelCount(d, kAudioObjectPropertyScopeInput) : 0, no = d ? ChannelCount(d, kAudioObjectPropertyScopeOutput) : 0;
	[subtitle setStringValue:d ? [NSString stringWithFormat:@"%u in / %u out", ni, no] : @""];
	[seg setEnabled:ni > 0 forSegment:0]; [seg setEnabled:no > 0 forSegment:1]; if (!no && ni) { [seg setSelectedSegment:0]; scopeIsOutput = 0; } else if (no) { [seg setSelectedSegment:1]; scopeIsOutput = 1; }
	[formatPop removeAllItems]; Float64 cr = d ? NominalRate(d) : 0;
	for (NSNumber *r in d ? AvailableRates(d) : @[]) { [formatPop addItemWithTitle:RateText([r doubleValue])]; [[formatPop lastItem] setRepresentedObject:r]; if ([r doubleValue] == cr) [formatPop selectItem:[formatPop lastItem]]; }
	if (![formatPop numberOfItems] && d) [formatPop addItemWithTitle:RateText(cr)];
	[self rebuildRows];
}
- (AudioObjectPropertyScope)scope { return scopeIsOutput ? kAudioObjectPropertyScopeOutput : kAudioObjectPropertyScopeInput; }
- (void)rebuildRows
{
	rows = [NSMutableArray array]; if (!cur) { [chans reloadData]; return; }
	UInt32 n = ChannelCount(cur, [self scope]); Float32 v;
	if (VolumeScalar(cur, [self scope], 0, &v)) [rows addObject:@{@"name": @"Master", @"ch": @0}];
	for (UInt32 i = 1; i <= n; i++) [rows addObject:@{@"name": [NSString stringWithFormat:@"%u", i], @"ch": @(i)}];
	[chans reloadData];
}
- (void)formatChanged:(id)s
{
	NSNumber *r = [[formatPop selectedItem] representedObject]; if (!r || !cur) return;
	AudioObjectPropertyAddress a = PA(kAudioDevicePropertyNominalSampleRate, kAudioObjectPropertyScopeGlobal); Float64 v = [r doubleValue]; AudioObjectSetPropertyData(cur, &a, 0, NULL, sizeof v, &v);
}
- (void)scopeChanged:(id)s { scopeIsOutput = [seg selectedSegment]; [self rebuildRows]; }
- (NSInteger)numberOfRowsInTableView:(NSTableView *)t { return t == list ? (NSInteger)[devs count] : (NSInteger)[rows count]; }
- (NSView *)tableView:(NSTableView *)t viewForTableColumn:(NSTableColumn *)c row:(NSInteger)r
{
	if (t == list) {
		AudioObjectID d = [devs[r] unsignedIntValue]; NSTableCellView *v = [[NSTableCellView alloc] initWithFrame:NSMakeRect(0, 0, 218, 40)];
		NSTextField *n = [NSTextField labelWithString:CFStr(d, kAudioObjectPropertyName, kAudioObjectPropertyScopeGlobal)]; [n setFrame:NSMakeRect(8, 20, 200, 17)]; [n setLineBreakMode:NSLineBreakByTruncatingTail]; [v addSubview:n];
		BOOL di = d == DefaultDevice(kAudioHardwarePropertyDefaultInputDevice), dout = d == DefaultDevice(kAudioHardwarePropertyDefaultOutputDevice);
		NSString *s = [NSString stringWithFormat:@"%u ins / %u outs", ChannelCount(d, kAudioObjectPropertyScopeInput), ChannelCount(d, kAudioObjectPropertyScopeOutput)];
		if (di && dout) s = [s stringByAppendingString:@" (Default In/Out)"]; else if (di) s = [s stringByAppendingString:@" (Default Input)"]; else if (dout) s = [s stringByAppendingString:@" (Default Output)"];
		NSTextField *m = [NSTextField labelWithString:s]; [m setFont:[NSFont systemFontOfSize:10]]; [m setTextColor:[NSColor secondaryLabelColor]]; [m setFrame:NSMakeRect(8, 4, 200, 14)]; [v addSubview:m]; return v;
	}
	NSDictionary *row = rows[r]; UInt32 ch = [row[@"ch"] unsignedIntValue]; NSString *k = [c identifier];
	if ([k isEqualToString:@"name"]) return [NSTextField labelWithString:row[@"name"]];
	if ([k isEqualToString:@"vol"]) {
		Float32 v; if (!VolumeScalar(cur, [self scope], ch, &v)) return [NSTextField labelWithString:@""];
		NSSlider *s = [NSSlider sliderWithValue:v minValue:0 maxValue:1 target:self action:@selector(volumeChanged:)]; [s setTag:r]; return s;
	}
	if ([k isEqualToString:@"db"]) {
		AudioObjectPropertyAddress a = { kAudioDevicePropertyVolumeDecibels, [self scope], ch }; Float32 db; UInt32 n = sizeof db;
		if (AudioObjectHasProperty(cur, &a) && AudioObjectGetPropertyData(cur, &a, 0, NULL, &n, &db) == noErr) return [NSTextField labelWithString:[NSString stringWithFormat:@"%.1f", db]];
		return [NSTextField labelWithString:@""];
	}
	UInt32 m; if (!MuteState(cur, [self scope], ch, &m)) return [NSTextField labelWithString:@""];
	NSButton *b = [NSButton checkboxWithTitle:@"" target:self action:@selector(muteChanged:)]; [b setState:m ? NSControlStateValueOn : NSControlStateValueOff]; [b setTag:r]; return b;
}
- (void)volumeChanged:(NSSlider *)s { SetVolumeScalar(cur, [self scope], [rows[[s tag]][@"ch"] unsignedIntValue], [s floatValue]); }
- (void)muteChanged:(NSButton *)b { SetMute(cur, [self scope], [rows[[b tag]][@"ch"] unsignedIntValue], [b state] == NSControlStateValueOn); }
- (void)tableViewSelectionDidChange:(NSNotification *)n
{
	if ([n object] != list) return; NSInteger r = [list selectedRow]; [self select:r >= 0 && r < (NSInteger)[devs count] ? [devs[r] unsignedIntValue] : kAudioObjectUnknown];
}
@end

/* ------------------------------------------------------------------ MIDI Studio window: one tile per Core MIDI device */
@interface AMSStudioView : NSView
@property (nonatomic, copy) NSArray<NSDictionary *> *tiles;
@end
@implementation AMSStudioView
- (BOOL)isFlipped { return YES; }
- (void)drawRect:(NSRect)r
{
	[[NSColor controlBackgroundColor] setFill]; NSRectFill(r); NSUInteger n = 0;
	for (NSDictionary *t in _tiles) {
		NSRect tile = NSMakeRect(20 + (n % 5) * 120, 20 + (n / 5) * 130, 104, 110); n++;
		NSBezierPath *p = [NSBezierPath bezierPathWithRoundedRect:tile xRadius:6 yRadius:6]; [[NSColor colorWithWhite:0.93 alpha:1] setFill]; [p fill]; [[NSColor colorWithWhite:0.55 alpha:1] setStroke]; [p stroke];
		NSString *nm = t[@"name"]; CGFloat hue = (CGFloat)([nm hash] % 360) / 360.0; [[NSColor colorWithHue:hue saturation:0.45 brightness:0.95 alpha:1] setFill];
		NSRectFillUsingOperation(NSMakeRect(tile.origin.x + 1, tile.origin.y + 1, tile.size.width - 2, 20), NSCompositingOperationSourceOver);
		NSMutableParagraphStyle *ps = [NSMutableParagraphStyle new]; [ps setLineBreakMode:NSLineBreakByTruncatingTail];
		[nm drawInRect:NSMakeRect(tile.origin.x + 6, tile.origin.y + 3, tile.size.width - 12, 16) withAttributes:@{NSFontAttributeName: [NSFont boldSystemFontOfSize:11], NSForegroundColorAttributeName: [NSColor whiteColor], NSParagraphStyleAttributeName: ps}];
		[t[@"ports"] drawInRect:NSMakeRect(tile.origin.x + 6, tile.origin.y + 40, tile.size.width - 12, 40) withAttributes:@{NSFontAttributeName: [NSFont systemFontOfSize:11], NSForegroundColorAttributeName: [NSColor secondaryLabelColor]}];
	}
}
@end
@interface AMSMIDIWindow : NSWindowController
@end
@implementation AMSMIDIWindow
{ AMSStudioView *view; }
- (instancetype)init
{
	NSWindow *w = [[NSWindow alloc] initWithContentRect:NSMakeRect(0, 0, 760, 405) styleMask:NSWindowStyleMaskTitled | NSWindowStyleMaskClosable | NSWindowStyleMaskMiniaturizable | NSWindowStyleMaskResizable backing:NSBackingStoreBuffered defer:NO];
	self = [super initWithWindow:w]; [w setTitle:@"MIDI Studio"]; [w setReleasedWhenClosed:NO];
	view = [[AMSStudioView alloc] initWithFrame:[[w contentView] bounds]]; [view setAutoresizingMask:NSViewWidthSizable | NSViewHeightSizable];
	NSScrollView *sc = [[NSScrollView alloc] initWithFrame:[[w contentView] bounds]]; [sc setAutoresizingMask:NSViewWidthSizable | NSViewHeightSizable]; [sc setDocumentView:view]; [sc setHasVerticalScroller:YES]; [[w contentView] addSubview:sc];
	[self rescan]; [w setFrameAutosaveName:@"MIDIStudio"]; if (![w setFrameUsingName:@"MIDIStudio"]) [w setFrameTopLeftPoint:NSMakePoint(260, [[NSScreen mainScreen] frame].size.height - 247)]; return self;
}
- (void)rescan
{
	NSMutableArray *rows = [NSMutableArray array];
	for (ItemCount i = 0; i < MIDIGetNumberOfDevices(); i++) {
		MIDIDeviceRef d = MIDIGetDevice(i); CFStringRef n = NULL; MIDIObjectGetStringProperty(d, kMIDIPropertyName, &n);
		ItemCount ni = 0, no = 0; for (ItemCount e = 0; e < MIDIDeviceGetNumberOfEntities(d); e++) { MIDIEntityRef en = MIDIDeviceGetEntity(d, e); ni += MIDIEntityGetNumberOfSources(en); no += MIDIEntityGetNumberOfDestinations(en); }
		[rows addObject:@{@"name": n ? (__bridge_transfer NSString *)n : @"", @"ports": [NSString stringWithFormat:@"%lu in / %lu out", (unsigned long)ni, (unsigned long)no]}];
	}
	[view setTiles:rows]; [view setNeedsDisplay:YES];
}
@end

/* ------------------------------------------------------------------ Network Device Browser window (Cmd-3): AVB devices; none can be discovered here, the table shows the original's empty state */
@interface AMSNetworkWindow : NSWindowController <NSTableViewDataSource>
@end
@implementation AMSNetworkWindow
- (instancetype)init
{
	NSWindow *w = [[NSWindow alloc] initWithContentRect:NSMakeRect(0, 0, 580, 305) styleMask:NSWindowStyleMaskTitled | NSWindowStyleMaskClosable | NSWindowStyleMaskMiniaturizable | NSWindowStyleMaskResizable backing:NSBackingStoreBuffered defer:NO];
	self = [super initWithWindow:w]; [w setTitle:@"Network Device Browser"]; [w setReleasedWhenClosed:NO]; NSView *c = [w contentView]; NSRect b = [c bounds];
	NSScrollView *sc = [[NSScrollView alloc] initWithFrame:NSMakeRect(0, 40, b.size.width, b.size.height - 40)]; [sc setAutoresizingMask:NSViewWidthSizable | NSViewHeightSizable]; [sc setHasVerticalScroller:YES];
	NSTableView *tv = [[NSTableView alloc] initWithFrame:[sc bounds]];
	for (NSArray *d in @[@[@"d", @"Device", @180], @[@"c", @"Configuration", @165], @[@"m", @"Manufacturer", @100], @[@"o", @"Model", @100]]) { NSTableColumn *tc = [[NSTableColumn alloc] initWithIdentifier:d[0]]; [[tc headerCell] setStringValue:d[1]]; [tc setWidth:[d[2] doubleValue]]; [tv addTableColumn:tc]; }
	[tv setDataSource:self]; [sc setDocumentView:tv]; [c addSubview:sc];
	NSTextField *t = [NSTextField labelWithString:@"No AVB devices detected on your network"]; [t setTextColor:[NSColor secondaryLabelColor]]; [t setAlignment:NSTextAlignmentCenter]; [t setFrame:NSMakeRect(0, 12, b.size.width, 17)]; [t setAutoresizingMask:NSViewWidthSizable | NSViewMaxYMargin]; [c addSubview:t];
	[w setFrameAutosaveName:@"NetworkDeviceBrowser"]; if (![w setFrameUsingName:@"NetworkDeviceBrowser"]) [w center]; return self;
}
- (NSInteger)numberOfRowsInTableView:(NSTableView *)t { return 0; }
@end

/* ------------------------------------------------------------------ application */
@interface AMSApp : NSObject <NSApplicationDelegate>
@end
@implementation AMSApp
{ AMSAudioWindow *audio; AMSMIDIWindow *midi; AMSNetworkWindow *net; }
- (void)toggle:(NSWindowController *)w { if ([[w window] isVisible]) [[w window] orderOut:nil]; else [w showWindow:nil]; }
- (void)showAudio:(id)s { if (!audio) audio = [AMSAudioWindow new]; [self toggle:audio]; }
- (void)showMIDI:(id)s { if (!midi) midi = [AMSMIDIWindow new]; [self toggle:midi]; }
- (void)showNetwork:(id)s { if (!net) net = [AMSNetworkWindow new]; [self toggle:net]; }
- (void)showHelp:(id)s { [[NSWorkspace sharedWorkspace] openURL:[NSURL URLWithString:@"https://support.apple.com/guide/audio-midi-setup/welcome/mac"]]; }
- (void)applicationDidFinishLaunching:(NSNotification *)n { [self showAudio:nil]; if (getenv("AMS_MIDI")) [self showMIDI:nil]; [NSApp activateIgnoringOtherApps:YES]; }
- (BOOL)applicationShouldTerminateAfterLastWindowClosed:(NSApplication *)a { return YES; }
- (BOOL)applicationShouldHandleReopen:(NSApplication *)a hasVisibleWindows:(BOOL)f { if (!f) [self showAudio:nil]; return YES; }
- (BOOL)validateMenuItem:(NSMenuItem *)mi
{
	SEL a = [mi action];
	if (a == @selector(showAudio:)) { [mi setTitle:audio && [[audio window] isVisible] ? @"Hide Audio Devices" : @"Show Audio Devices"]; return YES; }
	if (a == @selector(showMIDI:)) { [mi setTitle:midi && [[midi window] isVisible] ? @"Hide MIDI Studio" : @"Show MIDI Studio"]; return YES; }
	if (a == @selector(showNetwork:)) { [mi setTitle:net && [[net window] isVisible] ? @"Hide Network Device Browser" : @"Show Network Device Browser"]; return YES; }
	if (a == @selector(showHelp:)) return YES;
	return [mi target] != self;
}
@end

static NSMenuItem *M(NSMenu *m, NSString *t, SEL s, NSString *k, NSEventModifierFlags mask, id target)
{
	NSMenuItem *i = [[NSMenuItem alloc] initWithTitle:t action:s keyEquivalent:k ?: @""]; if (mask) [i setKeyEquivalentModifierMask:mask]; [i setTarget:target]; [m addItem:i]; return i;
}
static NSMenu *SUB(NSMenu *m, NSString *t) { NSMenuItem *i = [[NSMenuItem alloc] initWithTitle:t action:nil keyEquivalent:@""]; NSMenu *s = [[NSMenu alloc] initWithTitle:t]; [i setSubmenu:s]; [m addItem:i]; return s; }
static void SEP(NSMenu *m) { [m addItem:[NSMenuItem separatorItem]]; }

int main(int argc, const char **argv)
{
	@autoreleasepool {
		[NSWindow setAllowsAutomaticWindowTabbing:NO]; NSApplication *app = [NSApplication sharedApplication]; AMSApp *d = [AMSApp new]; [app setDelegate:d];
		const NSEventModifierFlags CMD = NSEventModifierFlagCommand, SH = NSEventModifierFlagShift, OPT = NSEventModifierFlagOption;
		NSMenu *bar = [[NSMenu alloc] initWithTitle:@"AMainMenu"]; NSMenu *m = SUB(bar, @"Audio MIDI Setup");
		M(m, @"About Audio MIDI Setup", @selector(orderFrontStandardAboutPanel:), nil, 0, nil); SEP(m);
		M(m, @"Settings…", nil, @",", CMD, nil); SEP(m);
		NSMenu *sv = SUB(m, @"Services"); [app setServicesMenu:sv]; SEP(m);
		M(m, @"Hide Audio MIDI Setup", @selector(hide:), @"h", CMD, nil); M(m, @"Hide Others", @selector(hideOtherApplications:), @"h", CMD | OPT, nil); M(m, @"Show All", @selector(unhideAllApplications:), nil, 0, nil); SEP(m);
		M(m, @"Quit Audio MIDI Setup", @selector(terminate:), @"q", CMD, nil);
		m = SUB(bar, @"Edit");
		M(m, @"Undo", @selector(undo:), @"z", CMD, nil); M(m, @"Redo", @selector(redo:), @"Z", CMD | SH, nil); SEP(m);
		M(m, @"Cut", @selector(cut:), @"x", CMD, nil); M(m, @"Copy", @selector(copy:), @"c", CMD, nil); M(m, @"Paste", @selector(paste:), @"v", CMD, nil); M(m, @"Delete", @selector(delete:), nil, 0, nil); M(m, @"Select All", @selector(selectAll:), @"a", CMD, nil);
		m = SUB(bar, @"View");
		M(m, @"Show Toolbar", @selector(toggleToolbarShown:), @"t", CMD | OPT, nil); M(m, @"Customize Toolbar…", @selector(runToolbarCustomizationPalette:), nil, 0, nil);
		m = SUB(bar, @"Window"); [app setWindowsMenu:m];
		M(m, @"Show Audio Devices", @selector(showAudio:), @"1", CMD, d); M(m, @"Show MIDI Studio", @selector(showMIDI:), @"2", CMD, d); M(m, @"Show Network Device Browser", @selector(showNetwork:), @"3", CMD, d); SEP(m);
		M(m, @"Close", @selector(performClose:), @"w", CMD, nil); M(m, @"Minimize", @selector(performMiniaturize:), @"m", CMD, nil); M(m, @"Zoom", @selector(performZoom:), nil, 0, nil); SEP(m);
		M(m, @"Bring All to Front", @selector(arrangeInFront:), nil, 0, nil);
		m = SUB(bar, @"Help"); [app setHelpMenu:m]; M(m, @"Audio MIDI Setup Help", @selector(showHelp:), @"?", CMD, d);
		[app setMainMenu:bar]; [app run];
	}
	return 0;
}
