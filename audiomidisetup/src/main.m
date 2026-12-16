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
@interface AMSAudioWindow : NSWindowController <NSTableViewDataSource, NSTableViewDelegate>
@end
@implementation AMSAudioWindow
{
	NSTableView *list, *chans; NSArray<NSNumber *> *devs; AudioObjectID cur; NSInteger scopeIsOutput;
	NSTextField *title, *subtitle; NSPopUpButton *formatPop; NSSegmentedControl *seg;
	NSMutableArray<NSDictionary *> *rows;
}
- (instancetype)init
{
	NSWindow *w = [[NSWindow alloc] initWithContentRect:NSMakeRect(0, 0, 820, 520) styleMask:NSWindowStyleMaskTitled | NSWindowStyleMaskClosable | NSWindowStyleMaskMiniaturizable | NSWindowStyleMaskResizable backing:NSBackingStoreBuffered defer:NO];
	self = [super initWithWindow:w]; [w setTitle:@"Audio Devices"]; [w setReleasedWhenClosed:NO]; [w setMinSize:NSMakeSize(700, 420)];
	[w setFrameAutosaveName:@"AudioDevices"]; [self build]; [self reload]; [w center]; return self;
}
- (NSTextField *)label:(NSString *)s font:(NSFont *)f frame:(NSRect)r
{
	NSTextField *t = [NSTextField labelWithString:s]; [t setFont:f]; [t setFrame:r]; return t;
}
- (void)build
{
	NSView *c = [[self window] contentView]; NSRect b = [c bounds];
	NSScrollView *sc = [[NSScrollView alloc] initWithFrame:NSMakeRect(0, 28, 220, b.size.height - 28)]; [sc setAutoresizingMask:NSViewHeightSizable];
	list = [[NSTableView alloc] initWithFrame:[sc bounds]]; NSTableColumn *col = [[NSTableColumn alloc] initWithIdentifier:@"dev"]; [col setWidth:218]; [list addTableColumn:col];
	[list setHeaderView:nil]; [list setRowHeight:40]; [list setStyle:NSTableViewStyleSourceList]; [list setDataSource:self]; [list setDelegate:self]; [sc setDocumentView:list]; [sc setHasVerticalScroller:YES]; [c addSubview:sc];
	NSBox *div = [[NSBox alloc] initWithFrame:NSMakeRect(220, 0, 1, b.size.height)]; [div setBoxType:NSBoxSeparator]; [div setAutoresizingMask:NSViewHeightSizable]; [c addSubview:div];
	NSButton *plus = [NSButton buttonWithTitle:@"+" target:nil action:nil]; [plus setBezelStyle:NSBezelStyleSmallSquare]; [plus setFrame:NSMakeRect(4, 2, 28, 24)]; [plus setEnabled:NO]; [c addSubview:plus];
	NSButton *gear = [NSButton buttonWithTitle:@"⚙" target:nil action:nil]; [gear setBezelStyle:NSBezelStyleSmallSquare]; [gear setFrame:NSMakeRect(34, 2, 36, 24)]; [gear setEnabled:NO]; [c addSubview:gear];
	CGFloat x = 240, top = b.size.height;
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
	NSButton *cfg = [NSButton buttonWithTitle:@"Configure Speakers..." target:nil action:nil]; [cfg setFrame:NSMakeRect(x, 10, 170, 28)]; [cfg setEnabled:NO]; [c addSubview:cfg];
}
- (void)reload
{
	devs = AllDevices(); [list reloadData]; AudioObjectID def = DefaultDevice(kAudioHardwarePropertyDefaultOutputDevice); NSInteger sel = 0;
	for (NSUInteger i = 0; i < [devs count]; i++) if ([devs[i] unsignedIntValue] == def) sel = (NSInteger)i;
	if ([devs count]) [list selectRowIndexes:[NSIndexSet indexSetWithIndex:sel] byExtendingSelection:NO]; else [self select:kAudioObjectUnknown];
}
- (void)select:(AudioObjectID)d
{
	cur = d; [title setStringValue:d ? CFStr(d, kAudioObjectPropertyName, kAudioObjectPropertyScopeGlobal) : @"No audio devices"];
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

/* ------------------------------------------------------------------ MIDI Studio window */
@interface AMSMIDIWindow : NSWindowController <NSTableViewDataSource>
@end
@implementation AMSMIDIWindow
{ NSTableView *tv; NSMutableArray<NSDictionary *> *rows; }
- (instancetype)init
{
	NSWindow *w = [[NSWindow alloc] initWithContentRect:NSMakeRect(0, 0, 760, 460) styleMask:NSWindowStyleMaskTitled | NSWindowStyleMaskClosable | NSWindowStyleMaskMiniaturizable | NSWindowStyleMaskResizable backing:NSBackingStoreBuffered defer:NO];
	self = [super initWithWindow:w]; [w setTitle:@"MIDI Studio"]; [w setReleasedWhenClosed:NO]; [w setFrameAutosaveName:@"MIDIStudio"];
	NSToolbar *tb = [[NSToolbar alloc] initWithIdentifier:@"MIDIStudio"]; [w setToolbar:tb];
	NSScrollView *sc = [[NSScrollView alloc] initWithFrame:[[w contentView] bounds]]; [sc setAutoresizingMask:NSViewWidthSizable | NSViewHeightSizable]; [sc setHasVerticalScroller:YES];
	tv = [[NSTableView alloc] initWithFrame:[sc bounds]];
	for (NSArray *d in @[@[@"name", @"Device", @220], @[@"maker", @"Manufacturer", @160], @[@"model", @"Model", @160], @[@"ports", @"Ports (in / out)", @140]]) { NSTableColumn *c = [[NSTableColumn alloc] initWithIdentifier:d[0]]; [[c headerCell] setStringValue:d[1]]; [c setWidth:[d[2] doubleValue]]; [tv addTableColumn:c]; }
	[tv setDataSource:self]; [sc setDocumentView:tv]; [[w contentView] addSubview:sc]; [self rescan]; [w center]; return self;
}
- (void)rescan
{
	rows = [NSMutableArray array];
	for (ItemCount i = 0; i < MIDIGetNumberOfDevices(); i++) {
		MIDIDeviceRef d = MIDIGetDevice(i); CFStringRef n = NULL, mk = NULL, md = NULL;
		MIDIObjectGetStringProperty(d, kMIDIPropertyName, &n); MIDIObjectGetStringProperty(d, kMIDIPropertyManufacturer, &mk); MIDIObjectGetStringProperty(d, kMIDIPropertyModel, &md);
		ItemCount ni = 0, no = 0; for (ItemCount e = 0; e < MIDIDeviceGetNumberOfEntities(d); e++) { MIDIEntityRef en = MIDIDeviceGetEntity(d, e); ni += MIDIEntityGetNumberOfSources(en); no += MIDIEntityGetNumberOfDestinations(en); }
		[rows addObject:@{@"name": n ? (__bridge_transfer NSString *)n : @"", @"maker": mk ? (__bridge_transfer NSString *)mk : @"", @"model": md ? (__bridge_transfer NSString *)md : @"", @"ports": [NSString stringWithFormat:@"%lu / %lu", (unsigned long)ni, (unsigned long)no]}];
	}
	[tv reloadData];
}
- (NSInteger)numberOfRowsInTableView:(NSTableView *)t { return (NSInteger)[rows count]; }
- (id)tableView:(NSTableView *)t objectValueForTableColumn:(NSTableColumn *)c row:(NSInteger)r { return rows[r][[c identifier]]; }
@end

/* ------------------------------------------------------------------ MIDI Network Setup window */
@interface AMSNetworkWindow : NSWindowController
@end
@implementation AMSNetworkWindow
- (instancetype)init
{
	NSWindow *w = [[NSWindow alloc] initWithContentRect:NSMakeRect(0, 0, 640, 420) styleMask:NSWindowStyleMaskTitled | NSWindowStyleMaskClosable | NSWindowStyleMaskMiniaturizable | NSWindowStyleMaskResizable backing:NSBackingStoreBuffered defer:NO];
	self = [super initWithWindow:w]; [w setTitle:@"MIDI Network Setup"]; [w setReleasedWhenClosed:NO]; [w center];
	NSTextField *t = [NSTextField labelWithString:@"Network MIDI sessions are not available in this version."]; [t setTextColor:[NSColor secondaryLabelColor]]; [t sizeToFit];
	NSRect b = [[w contentView] bounds]; [t setFrameOrigin:NSMakePoint((b.size.width - t.frame.size.width) / 2, b.size.height / 2)]; [t setAutoresizingMask:NSViewMinXMargin | NSViewMaxXMargin | NSViewMinYMargin | NSViewMaxYMargin]; [[w contentView] addSubview:t];
	return self;
}
@end

/* ------------------------------------------------------------------ application */
@interface AMSApp : NSObject <NSApplicationDelegate>
@end
@implementation AMSApp
{ AMSAudioWindow *audio; AMSMIDIWindow *midi; AMSNetworkWindow *net; }
- (void)showAudio:(id)s { if (!audio) audio = [AMSAudioWindow new]; [audio showWindow:nil]; }
- (void)showMIDI:(id)s { if (!midi) midi = [AMSMIDIWindow new]; [midi showWindow:nil]; }
- (void)showNetwork:(id)s { if (!net) net = [AMSNetworkWindow new]; [net showWindow:nil]; }
- (void)showHelp:(id)s { [[NSWorkspace sharedWorkspace] openURL:[NSURL URLWithString:@"https://support.apple.com/guide/audio-midi-setup/welcome/mac"]]; }
- (void)applicationDidFinishLaunching:(NSNotification *)n { [self showAudio:nil]; if (getenv("AMS_MIDI")) [self showMIDI:nil]; [NSApp activateIgnoringOtherApps:YES]; }
- (BOOL)applicationShouldTerminateAfterLastWindowClosed:(NSApplication *)a { return YES; }
- (BOOL)applicationShouldHandleReopen:(NSApplication *)a hasVisibleWindows:(BOOL)f { if (!f) [self showAudio:nil]; return YES; }
- (BOOL)validateMenuItem:(NSMenuItem *)mi
{
	SEL a = [mi action]; if (a == @selector(showAudio:) || a == @selector(showMIDI:) || a == @selector(showNetwork:) || a == @selector(showHelp:)) return YES;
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
		NSApplication *app = [NSApplication sharedApplication]; AMSApp *d = [AMSApp new]; [app setDelegate:d];
		const NSEventModifierFlags CMD = NSEventModifierFlagCommand, SH = NSEventModifierFlagShift, OPT = NSEventModifierFlagOption;
		NSMenu *bar = [[NSMenu alloc] initWithTitle:@"AMainMenu"]; NSMenu *m = SUB(bar, @"Audio MIDI Setup");
		M(m, @"About Audio MIDI Setup", @selector(orderFrontStandardAboutPanel:), nil, 0, nil); SEP(m);
		M(m, @"Preferences…", nil, @",", CMD, nil); SEP(m);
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
