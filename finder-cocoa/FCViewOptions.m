/* View > Show View Options.  The panel is what the real Finder shows for each view (Mac VM 26.7.2, captured 2026-12-07: icon, list, column and gallery, docs/development/FINDER-PARITY.md): a floating
 * utility panel titled with the folder, "Always open in ... view", Group By / Sort By, the view's own controls and "Use as Defaults".  It follows the front Finder window (folder and view). */
#import "FCViewOptions.h"
#import "FCBrowser.h"
#import "FCDSStore.h"
#import "FCEntry.h"

static NSString *PrefKey(NSInteger m) { return @[ @"IconViewSettings", @"ListViewSettings", @"ColumnViewSettings", @"GalleryViewSettings" ][m]; }
static NSString *DSRecord(NSInteger m) { return @[ @"icvp", @"lsvp", @"clvp", @"glvp" ][m]; }

NSArray<NSDictionary *> *FCListColumnDefaults(void)
{
	static NSArray *a; if (!a) {
		#define C(i, t, w, asc, vis) @{ @"identifier": i, @"title": t, @"width": @(w), @"ascending": @(asc), @"visible": @(vis) }
		a = @[ C(@"name", @"Name", 300, 1, 1), C(@"dateModified", @"Date Modified", 181, 0, 1), C(@"dateCreated", @"Date Created", 181, 0, 0), C(@"size", @"Size", 97, 0, 1), C(@"kind", @"Kind", 115, 1, 1),
			C(@"label", @"Tags", 100, 1, 0), C(@"version", @"Version", 75, 1, 0), C(@"comments", @"Comments", 300, 1, 0), C(@"dateLastOpened", @"Date Last Opened", 200, 0, 0), C(@"dateAdded", @"Date Added", 200, 0, 0) ];
		#undef C
	}
	return a;
}

/* the values of a fresh macOS 26.7.2 (defaults read com.apple.finder, StandardViewSettings) */
static NSMutableDictionary *Builtin(NSInteger m)
{
	switch (m) {
	case FCModeIcon: return [@{ @"arrangeBy": @"none", @"backgroundColorBlue": @1, @"backgroundColorGreen": @1, @"backgroundColorRed": @1, @"backgroundType": @0, @"gridOffsetX": @0, @"gridOffsetY": @0, @"gridSpacing": @54, @"iconSize": @64,
		@"labelOnBottom": @YES, @"showIconPreview": @YES, @"showItemInfo": @NO, @"textSize": @12, @"viewOptionsVersion": @1 } mutableCopy];
	case FCModeList: { NSMutableDictionary *cols = [NSMutableDictionary dictionary]; NSUInteger i = 0;
		for (NSDictionary *c in FCListColumnDefaults()) cols[c[@"identifier"]] = @{ @"ascending": c[@"ascending"], @"index": @(i++), @"visible": c[@"visible"], @"width": c[@"width"] };
		return [@{ @"calculateAllSizes": @NO, @"columns": cols, @"iconSize": @16, @"showIconPreview": @YES, @"sortColumn": @"name", @"textSize": @13, @"useRelativeDates": @YES, @"viewOptionsVersion": @1 } mutableCopy]; }
	case FCModeColumn: return [@{ @"arrangeBy": @"name", @"ColumnShowIcons": @YES, @"ColumnShowPreview": @YES, @"ColumnShowPreviewColumn": @YES, @"ColumnTextSize": @13, @"ColumnResizeToFit": @NO, @"viewOptionsVersion": @1 } mutableCopy];
	default: return [@{ @"arrangeBy": @"name", @"iconSize": @48, @"showIconPreview": @YES, @"showPreviewColumn": @YES, @"showFilename": @NO, @"viewOptionsVersion": @1 } mutableCopy];
	}
}
static NSDictionary *StandardSettings(void) { id v = CFBridgingRelease(CFPreferencesCopyAppValue(CFSTR("StandardViewSettings"), CFSTR("com.apple.finder"))); return [v isKindOfClass: [NSDictionary class]] ? v : nil; }
NSMutableDictionary *FCDefaultViewSettings(NSInteger m)
{
	NSMutableDictionary *d = Builtin(m); id o = StandardSettings()[PrefKey(m)]; if ([o isKindOfClass: [NSDictionary class]]) [d addEntriesFromDictionary: o]; return d;
}
NSMutableDictionary *FCFolderViewSettings(NSString *folder, NSInteger m)
{
	NSMutableDictionary *d = FCDefaultViewSettings(m); if (!folder.length || [folder hasPrefix: @"fc:"]) return d;
	NSDictionary *own = [[FCDSStore storeForFolder: folder] plistForName: @"." sid: DSRecord(m)]; if ([own isKindOfClass: [NSDictionary class]]) [d addEntriesFromDictionary: own]; return d;
}
void FCSaveFolderViewSettings(NSString *folder, NSInteger m, NSDictionary *s)
{
	if (!folder.length || [folder isEqualToString: @"/"] || [folder hasPrefix: @"fc:"]) return; FCDSStore *ds = [FCDSStore storeForFolder: folder]; [ds setPlist: s forName: @"." sid: DSRecord(m)];
	if (m == FCModeList) {      /* lsvP: the same columns as an ordered array (ExtendedListViewSettingsV2) */
		NSMutableArray *arr = [NSMutableArray array]; NSDictionary *cols = s[@"columns"]; for (NSDictionary *c in FCListColumnDefaults()) { NSDictionary *x = cols[c[@"identifier"]]; if (x) [arr addObject: @{ @"ascending": x[@"ascending"] ?: @0, @"identifier": c[@"identifier"], @"visible": x[@"visible"] ?: @0, @"width": x[@"width"] ?: c[@"width"] }]; }
		[arr sortUsingComparator: ^NSComparisonResult(NSDictionary *a, NSDictionary *b) { return [cols[a[@"identifier"]][@"index"] compare: cols[b[@"identifier"]][@"index"]]; }];
		NSMutableDictionary *v2 = [s mutableCopy]; v2[@"columns"] = arr; [ds setPlist: v2 forName: @"." sid: @"lsvP"]; }
	[ds write];
}
void FCSaveDefaultViewSettings(NSInteger m, NSDictionary *s)
{
	NSMutableDictionary *all = [StandardSettings() mutableCopy] ?: [NSMutableDictionary dictionary]; all[PrefKey(m)] = s; all[@"SettingsType"] = @"FK_StandardViewSettings";
	if (m == FCModeList) { NSMutableArray *arr = [NSMutableArray array]; NSDictionary *cols = s[@"columns"]; for (NSDictionary *c in FCListColumnDefaults()) { NSDictionary *x = cols[c[@"identifier"]]; if (x) [arr addObject: @{ @"ascending": x[@"ascending"] ?: @0, @"identifier": c[@"identifier"], @"visible": x[@"visible"] ?: @0, @"width": x[@"width"] ?: c[@"width"] }]; }
		NSMutableDictionary *v2 = [s mutableCopy]; v2[@"columns"] = arr; all[@"ExtendedListViewSettingsV2"] = v2; }
	CFPreferencesSetAppValue(CFSTR("StandardViewSettings"), (__bridge CFPropertyListRef)all, CFSTR("com.apple.finder")); CFPreferencesSetAppValue(CFSTR("FK_StandardViewSettings"), (__bridge CFPropertyListRef)all, CFSTR("com.apple.finder")); CFPreferencesAppSynchronize(CFSTR("com.apple.finder"));
}

/* ---- the panel ---- */
@interface FCVOFlipped : NSView @end
@implementation FCVOFlipped - (BOOL)isFlipped { return YES; } @end

@interface FCViewOptionsController : NSObject
@property (strong) NSPanel *panel;
- (void)rebuild;
@end

static FCViewOptionsController *gVO;
static const CGFloat kW = 236;

@implementation FCViewOptionsController
{ NSView *root; CGFloat y; __weak FCBrowser *browser; NSInteger mode; NSMutableDictionary *s; @public BOOL deskMode; }
static NSArray *SortItems(BOOL icon, BOOL group)
{
	NSMutableArray *a = [NSMutableArray array]; if (icon && !group) { [a addObject: @[ @"None", @"none" ]]; [a addObject: @[ @"Snap to Grid", @"grid" ]]; } else if (group) [a addObject: @[ @"None", @"none" ]];
	[a addObjectsFromArray: @[ @[ @"Name", @"name" ], @[ @"Kind", @"kind" ] ]]; if (group) [a addObject: @[ @"Application", @"application" ]];
	[a addObjectsFromArray: @[ @[ @"Date Last Opened", @"dateLastOpened" ], @[ @"Date Added", @"dateAdded" ], @[ @"Date Modified", @"dateModified" ], @[ @"Date Created", @"dateCreated" ], @[ @"Size", @"size" ], @[ @"Tags", @"label" ] ]]; return a;
}
- (NSString *)modeName { return @[ @"icon", @"list", @"column", @"gallery" ][mode]; }
- (void)rebuild
{
	browser = [FCBrowser frontBrowser]; if (!browser) deskMode = YES;
	mode = deskMode ? FCModeIcon : [browser viewMode]; s = deskMode ? [FCTheDesktopView() viewSettings] : [browser viewSettings];
	NSRect old = self.panel ? self.panel.frame : NSZeroRect;
	root = [[FCVOFlipped alloc] initWithFrame: NSMakeRect(0, 0, kW, 600)]; y = 8;
	if (deskMode) { [self popupLabel: @"Stack By:" key: @"stackBy" items: @[ @[ @"None", @"none" ], @[ @"-" ], @[ @"Kind", @"kind" ], @[ @"Date Last Opened", @"dateLastOpened" ], @[ @"Date Added", @"dateAdded" ], @[ @"Date Modified", @"dateModified" ], @[ @"Date Created", @"dateCreated" ], @[ @"Tags", @"label" ] ] x: 20]; }
	else {
	[self check: [NSString stringWithFormat: @"Always open in %@ view", [self modeName]] key: @"alwaysOpen" enabled: YES x: 20];
	[self check: [NSString stringWithFormat: @"Browse in %@ view", [self modeName]] key: @"browseInView" enabled: [s[@"alwaysOpen"] boolValue] x: 36]; y += 4; [self rule];
	if (mode != FCModeGallery) [self popupLabel: @"Group By:" key: @"groupBy" items: SortItems(mode == FCModeIcon, YES) x: 20]; }
	if (mode == FCModeList) [self popupLabel: @"Sort By:" key: @"sortColumn" items: SortItems(NO, NO) x: 20]; else [self popupLabel: @"Sort By:" key: @"arrangeBy" items: SortItems(mode == FCModeIcon, NO) x: 20];
	[self rule];
	if (mode == FCModeIcon) {
		[self slider: [NSString stringWithFormat: @"Icon size:  %d×%d", [s[@"iconSize"] intValue], [s[@"iconSize"] intValue]] key: @"iconSize" min: 16 max: 128 ticks: 0];
		[self slider: @"Grid spacing:" key: @"gridSpacing" min: 30 max: 100 ticks: 0]; [self rule];
		[self popupLabel: @"Text size:" key: @"textSize" items: [self sizeItems] x: 20];
		[self label: @"Label position:" x: 20]; [self radios: @[ @"Bottom", @"Right" ] key: @"labelOnBottom" selected: [s[@"labelOnBottom"] boolValue] ? 0 : 1 values: @[ @YES, @NO ]];
		[self check: @"Show item info" key: @"showItemInfo" enabled: YES x: 20]; [self check: @"Show icon preview" key: @"showIconPreview" enabled: YES x: 20]; y += 6; [self rule];
		if (!deskMode) { [self label: @"Background:" x: 20]; [self radios: @[ @"Default", @"Color", @"Picture" ] key: @"backgroundType" selected: [s[@"backgroundType"] intValue] values: @[ @0, @1, @2 ] vertical: YES]; }
		if (!deskMode && [s[@"backgroundType"] intValue] == 1) { NSColorWell *w = [[NSColorWell alloc] initWithFrame: NSMakeRect(100, y - 38, 44, 22)]; w.color = [NSColor colorWithSRGBRed: [s[@"backgroundColorRed"] doubleValue] green: [s[@"backgroundColorGreen"] doubleValue] blue: [s[@"backgroundColorBlue"] doubleValue] alpha: 1]; w.target = self; w.action = @selector(colorChanged:); [root addSubview: w]; }
		y += 4;
	} else if (mode == FCModeList) {
		[self label: @"Icon size:" x: 20]; [self radios: @[ @"Small", @"Large" ] key: @"iconSize" selected: [s[@"iconSize"] intValue] >= 32 ? 1 : 0 values: @[ @16, @32 ]];
		[self popupLabel: @"Text size:" key: @"textSize" items: [self sizeItems] x: 20]; [self label: @"Show Columns:" x: 20];
		for (NSArray *c in @[ @[ @"iCloud Status", @"" ], @[ @"Last Modified By", @"" ], @[ @"Shared By", @"" ], @[ @"Date Modified", @"dateModified" ], @[ @"Date Created", @"dateCreated" ], @[ @"Date Last Opened", @"dateLastOpened" ], @[ @"Date Added", @"dateAdded" ],
			@[ @"Size", @"size" ], @[ @"Kind", @"kind" ], @[ @"Version", @"version" ], @[ @"Comments", @"comments" ], @[ @"Tags", @"label" ] ]) [self columnCheck: c[0] column: c[1]];
		y += 4; [self rule]; [self check: @"Use relative dates" key: @"useRelativeDates" enabled: YES x: 20]; [self check: @"Calculate all sizes" key: @"calculateAllSizes" enabled: YES x: 20]; [self check: @"Show icon preview" key: @"showIconPreview" enabled: YES x: 20]; y += 4;
	} else if (mode == FCModeColumn) {
		[self popupLabel: @"Text size:" key: @"ColumnTextSize" items: [self sizeItems] x: 20]; [self check: @"Show icons" key: @"ColumnShowIcons" enabled: YES x: 20]; [self check: @"Show icon preview" key: @"ColumnShowPreview" enabled: YES x: 20];
		[self check: @"Show preview column" key: @"ColumnShowPreviewColumn" enabled: YES x: 20]; [self check: @"Resize columns to fit filenames" key: @"ColumnResizeToFit" enabled: YES x: 20]; y += 4;
	} else {
		[self label: @"Thumbnail size:" x: 20]; [self thumbnailRadios]; [self rule];
		[self check: @"Show preview column" key: @"showPreviewColumn" enabled: YES x: 20]; [self check: @"Show icon preview" key: @"showIconPreview" enabled: YES x: 20]; [self check: @"Show filename" key: @"showFilename" enabled: YES x: 20]; y += 4;
	}
	if (deskMode) y += 8; else {
	[self rule]; BOOL differs = ![[self normalized: s] isEqual: [self normalized: FCDefaultViewSettings(mode)]];
	NSButton *b = [NSButton buttonWithTitle: @"Use as Defaults" target: self action: @selector(useDefaults:)]; b.controlSize = NSControlSizeSmall; b.font = [NSFont systemFontOfSize: 11]; b.frame = NSMakeRect(40, y + 2, kW - 80, 22); b.enabled = differs; [root addSubview: b]; y += 36; }
	/* a panel that changes its size is made anew: the window server kept the old picture of a resized panel on the screen (the rest of the old window stayed drawn under the new one) */
	if (self.panel && fabs(NSHeight([self.panel.contentView frame]) - y) > 0.5 && self.panel.isVisible) { [self.panel orderOut: nil]; self.panel = nil; }
	NSString *t = deskMode ? @"Desktop" : browser.folder.lastPathComponent; if (!self.panel) { self.panel = [[NSPanel alloc] initWithContentRect: NSMakeRect(0, 0, kW, y) styleMask: NSWindowStyleMaskTitled | NSWindowStyleMaskClosable | NSWindowStyleMaskUtilityWindow backing: NSBackingStoreBuffered defer: NO]; self.panel.floatingPanel = YES; self.panel.becomesKeyOnlyIfNeeded = YES; self.panel.hidesOnDeactivate = NO; self.panel.releasedWhenClosed = NO; }
	self.panel.title = t.length ? t : @"Macintosh HD"; root.frame = NSMakeRect(0, 0, kW, y); self.panel.contentView = root; [self.panel setContentSize: NSMakeSize(kW, y)];
	if (NSIsEmptyRect(old)) { NSRect w = deskMode ? NSScreen.mainScreen.frame : browser.window.frame, sf = NSScreen.mainScreen.frame; CGFloat x = NSMaxX(w) + 8; if (x + kW > NSMaxX(sf)) x = NSMaxX(sf) - kW - 8; [self.panel setFrameTopLeftPoint: NSMakePoint(x, NSMaxY(w) - 8)]; }
	else [self.panel setFrameTopLeftPoint: NSMakePoint(NSMinX(old), NSMaxY(old))];
	if (!self.panel.isVisible) [self.panel orderFront: nil];
}
- (NSDictionary *)normalized:(NSDictionary *)d { NSMutableDictionary *m = [d mutableCopy]; for (NSString *k in @[ @"alwaysOpen", @"browseInView", @"groupBy" ]) [m removeObjectForKey: k]; return m; }
- (NSArray *)sizeItems { NSMutableArray *a = [NSMutableArray array]; for (int i = 10; i <= 16; i++) [a addObject: @[ [NSString stringWithFormat: @"%d", i], @(i) ]]; return a; }
- (void)label:(NSString *)t x:(CGFloat)x
{
	NSTextField *l = [NSTextField labelWithString: t]; l.font = [NSFont systemFontOfSize: 11]; l.frame = NSMakeRect(x, y, kW - x - 8, 16); [root addSubview: l]; y += 20;
}
- (void)rule { NSBox *b = [[NSBox alloc] initWithFrame: NSMakeRect(0, y + 2, kW, 1)]; b.boxType = NSBoxSeparator; [root addSubview: b]; y += 10; }
- (void)check:(NSString *)t key:(NSString *)k enabled:(BOOL)en x:(CGFloat)x
{
	NSButton *b = [NSButton checkboxWithTitle: t target: self action: @selector(checkChanged:)]; b.font = [NSFont systemFontOfSize: 11]; b.controlSize = NSControlSizeSmall; b.identifier = k; b.state = [s[k] boolValue] ? NSControlStateValueOn : NSControlStateValueOff; b.enabled = en;
	b.frame = NSMakeRect(x, y, kW - x - 6, 18); [root addSubview: b]; y += 20;
}
- (void)columnCheck:(NSString *)t column:(NSString *)c
{
	NSButton *b = [NSButton checkboxWithTitle: t target: self action: @selector(columnChanged:)]; b.font = [NSFont systemFontOfSize: 11]; b.controlSize = NSControlSizeSmall; b.identifier = c.length ? c : @"-"; b.enabled = c.length > 0;
	b.state = c.length && [s[@"columns"][c][@"visible"] boolValue] ? NSControlStateValueOn : NSControlStateValueOff; b.frame = NSMakeRect(20, y, kW - 26, 18); [root addSubview: b]; y += 20;
}
- (void)popupLabel:(NSString *)t key:(NSString *)k items:(NSArray *)items x:(CGFloat)x
{
	NSTextField *l = [NSTextField labelWithString: t]; l.font = [NSFont systemFontOfSize: 11]; l.frame = NSMakeRect(x, y + 3, 64, 16); [root addSubview: l];
	NSPopUpButton *p = [[NSPopUpButton alloc] initWithFrame: NSMakeRect(x + 62, y, kW - x - 62 - 20, 22) pullsDown: NO]; p.controlSize = NSControlSizeSmall; p.font = [NSFont systemFontOfSize: 11]; p.identifier = k; p.target = self; p.action = @selector(popupChanged:);
	id cur = s[k]; BOOL gb = [k isEqualToString: @"groupBy"]; if (!cur && gb) cur = @"none"; NSInteger sel = 0, i = 0;
	for (NSArray *it in items) { if (it.count == 1) { [p.menu addItem: [NSMenuItem separatorItem]]; i++; continue; } [p addItemWithTitle: it[0]]; p.lastItem.representedObject = it[1]; if ([it[1] isEqual: cur] || [FCSortKeyName(it[1]) isEqual: FCSortKeyName(cur)]) sel = i; i++; }
	[p selectItemAtIndex: sel]; [root addSubview: p]; y += 28;
}
- (void)slider:(NSString *)t key:(NSString *)k min:(double)lo max:(double)hi ticks:(int)n
{
	NSTextField *l = [NSTextField labelWithString: t]; l.font = [NSFont systemFontOfSize: 11]; l.frame = NSMakeRect(20, y, kW - 28, 16); [root addSubview: l]; y += 20;
	NSSlider *sl = [NSSlider sliderWithValue: [s[k] doubleValue] minValue: lo maxValue: hi target: self action: @selector(sliderChanged:)]; sl.controlSize = NSControlSizeSmall; sl.identifier = k; sl.frame = NSMakeRect(40, y, kW - 40 - 40, 16); sl.continuous = NO; [root addSubview: sl]; y += 28;
}
- (void)radios:(NSArray *)titles key:(NSString *)k selected:(NSInteger)sel values:(NSArray *)vals { [self radios: titles key: k selected: sel values: vals vertical: NO]; }
- (void)radios:(NSArray *)titles key:(NSString *)k selected:(NSInteger)sel values:(NSArray *)vals vertical:(BOOL)v
{
	CGFloat x = 20; NSInteger i = 0; for (NSString *t in titles) {
		NSButton *b = [NSButton radioButtonWithTitle: t target: self action: @selector(radioChanged:)]; b.font = [NSFont systemFontOfSize: 11]; b.controlSize = NSControlSizeSmall; b.identifier = k; b.tag = i; b.state = i == sel ? NSControlStateValueOn : NSControlStateValueOff; b.accessibilityValueDescription = [NSString stringWithFormat: @"%@", vals[i]];
		[b sizeToFit]; NSSize z = b.frame.size; b.frame = NSMakeRect(x, y, MAX(z.width, 60), 18); [root addSubview: b]; if (v) y += 20; else x += MAX(z.width, 60) + 8; i++; }
	if (!v) y += 22; objc_setAssociatedObject(root, (__bridge const void *)k, vals, OBJC_ASSOCIATION_RETAIN);
}
- (void)thumbnailRadios
{
	CGFloat x = 20; NSArray *vals = @[ @32, @48, @64 ]; NSInteger cur = [s[@"iconSize"] intValue]; NSInteger sel = cur <= 40 ? 0 : cur <= 56 ? 1 : 2;
	for (NSInteger i = 0; i < 3; i++) { NSButton *b = [NSButton radioButtonWithTitle: @[ @"Small", @"Medium", @"Large" ][i] target: self action: @selector(radioChanged:)]; b.font = [NSFont systemFontOfSize: 11]; b.controlSize = NSControlSizeSmall; b.identifier = @"iconSize"; b.tag = i; b.state = i == sel ? NSControlStateValueOn : NSControlStateValueOff; b.frame = NSMakeRect(x, y, 66, 18); [root addSubview: b]; x += 68; }
	y += 24; objc_setAssociatedObject(root, (__bridge const void *)@"iconSize", vals, OBJC_ASSOCIATION_RETAIN);
}
/* ---- actions: every change goes through the browser: it keeps, applies and saves the view settings ---- */
- (void)setSetting:(id)v forKey:(NSString *)k { if (deskMode) [FCTheDesktopView() setViewSetting: v forKey: k]; else [browser changeViewSetting: v forKey: k]; }
- (void)checkChanged:(NSButton *)b { if (deskMode) { [self setSetting: @(b.state == NSControlStateValueOn) forKey: b.identifier]; [self rebuild]; return; } [browser changeViewSetting: @(b.state == NSControlStateValueOn) forKey: b.identifier]; if ([b.identifier isEqualToString: @"alwaysOpen"]) { if (b.state == NSControlStateValueOn) [browser saveViewStyle]; [self rebuild]; } else [self rebuild]; }
- (void)columnChanged:(NSButton *)b
{
	NSMutableDictionary *cols = [s[@"columns"] mutableCopy]; NSMutableDictionary *c = [cols[b.identifier] mutableCopy]; c[@"visible"] = @(b.state == NSControlStateValueOn); cols[b.identifier] = c; [browser changeViewSetting: cols forKey: @"columns"]; [self rebuild];
}
- (void)popupChanged:(NSPopUpButton *)p { [self setSetting: p.selectedItem.representedObject forKey: p.identifier]; [self rebuild]; }
- (void)sliderChanged:(NSSlider *)sl { id v = @((int)round(sl.doubleValue)); [self setSetting: v forKey: sl.identifier]; [self rebuild]; }
- (void)radioChanged:(NSButton *)b { NSArray *vals = objc_getAssociatedObject(root, (__bridge const void *)b.identifier); [self setSetting: vals[b.tag] forKey: b.identifier]; [self rebuild]; }
- (void)colorChanged:(NSColorWell *)w { NSColor *c = [w.color colorUsingColorSpace: NSColorSpace.sRGBColorSpace]; [browser changeViewSettings: @{ @"backgroundColorRed": @(c.redComponent), @"backgroundColorGreen": @(c.greenComponent), @"backgroundColorBlue": @(c.blueComponent) }]; }
- (void)useDefaults:(id)b { FCSaveDefaultViewSettings(mode, [self normalized: s]); [self rebuild]; }
@end

void FCToggleViewOptions(void)
{
	if (!gVO) gVO = [FCViewOptionsController new];
	if (gVO.panel.isVisible) { [gVO.panel orderOut: nil]; return; }
	gVO->deskMode = [FCController shared].activeContext == FCTheDesktopView() || ![FCBrowser frontBrowser]; [gVO rebuild];
}
void FCViewOptionsFollowDesktop(void) { if (gVO.panel.isVisible && !gVO->deskMode) { gVO->deskMode = YES; [gVO rebuild]; } }
BOOL FCViewOptionsShowing(void) { return gVO.panel.isVisible; }
void FCViewOptionsRefresh(void) { if (gVO.panel.isVisible) { if ([FCBrowser frontBrowser]) gVO->deskMode = NO; [gVO rebuild]; } }
