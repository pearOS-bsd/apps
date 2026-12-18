/* TextInputMenuAgent (com.apple.TextInputMenuAgent): the input menu in the menu bar.
 * MEASURED on the Mac VM (macOS 26.7.2, 2026-12-18; a second layout enabled with TISEnableInputSource, the item clicked): with more than one enabled input source the
 * menu bar shows an item with the current source's badge ("US" in a rounded outline, a 44 x 30 status window); its menu (212 x 187 at (948, 31), level 101) lists
 * the enabled sources with their badges ("GB British", "US U.S." with a check mark on the current one), a separator, "Show Emoji & Symbols", "Show Keyboard Viewer",
 * a separator, "Show Input Source Name", a separator and "Open Keyboard Settings…".  Picture textinputmenuagent-window.png.
 * Done here: the item and menu with exactly those entries; the sources come from the Text Input Sources API (TISCreateInputSourceList, TISSelectInputSource); the
 * item is hidden while only one source is enabled (as on the Mac); Show Emoji & Symbols opens the Character Palette program; Open Keyboard Settings opens the
 * Settings pane; Show Input Source Name switches the item's text to the full name (a preference of ours; the Mac's key was not read).
 * NOT done / NOT measured: Show Keyboard Viewer (left disabled), the badge artwork (a rounded text badge is drawn), the Mach service com.apple.tsm.uiserver, the switcher
 * HUD of Control-Space (it did not appear on the Mac VM for a synthesised key press: not measured; that is TextInputSwitcher).
 * Written for pearOS, BSD-2-Clause. */
#import <Cocoa/Cocoa.h>
#import <Carbon/Carbon.h>

static NSArray<NSDictionary *> *Sources(void) {   /* enabled, selectable keyboard layouts and input methods: id, name, badge, selected */
	CFArrayRef l = TISCreateInputSourceList((__bridge CFDictionaryRef)@{ (id)kTISPropertyInputSourceIsEnabled: @YES, (id)kTISPropertyInputSourceIsSelectCapable: @YES }, false);
	NSMutableArray *out = [NSMutableArray array];
	for (CFIndex i = 0; l && i < CFArrayGetCount(l); i++) {
		TISInputSourceRef s = (TISInputSourceRef)CFArrayGetValueAtIndex(l, i);
		NSString *cat = (__bridge NSString *)TISGetInputSourceProperty(s, kTISPropertyInputSourceCategory);
		if (![cat isEqual: (__bridge NSString *)kTISCategoryKeyboardInputSource]) continue;
		NSString *id_ = (__bridge NSString *)TISGetInputSourceProperty(s, kTISPropertyInputSourceID), *name = (__bridge NSString *)TISGetInputSourceProperty(s, kTISPropertyLocalizedName);
		NSArray *langs = (__bridge NSArray *)TISGetInputSourceProperty(s, kTISPropertyInputSourceLanguages);
		NSString *badge = [[id_ componentsSeparatedByString: @"."].lastObject uppercaseString]; if ([langs.firstObject length] >= 2) badge = [[langs.firstObject substringToIndex: 2] uppercaseString];
		NSString *cc = [id_ hasPrefix: @"com.apple.keylayout.US"] ? @"US" : [id_ hasPrefix: @"com.apple.keylayout.British"] ? @"GB" : badge;
		[out addObject: @{ @"id": id_ ?: @"", @"name": name ?: id_ ?: @"", @"badge": cc ?: @"", @"selected": @(CFBooleanGetValue(TISGetInputSourceProperty(s, kTISPropertyInputSourceIsSelected))), @"ref": (__bridge id)s }];
	}
	return out;
}
static NSImage *Badge(NSString *t, BOOL dark) {
	NSImage *i = [NSImage imageWithSize: NSMakeSize(26, 14) flipped: NO drawingHandler: ^BOOL(NSRect r) {
		NSBezierPath *p = [NSBezierPath bezierPathWithRoundedRect: NSInsetRect(r, 1, 1) xRadius: 4 yRadius: 4];
		if (dark) { [NSColor.blackColor setFill]; [p fill]; } else { [NSColor.blackColor setStroke]; p.lineWidth = 1.2; [p stroke]; }
		NSDictionary *a = @{ NSFontAttributeName: [NSFont systemFontOfSize: 9 weight: NSFontWeightBold], NSForegroundColorAttributeName: dark ? NSColor.whiteColor : NSColor.blackColor };
		NSSize s = [t sizeWithAttributes: a]; [t drawAtPoint: NSMakePoint(NSMidX(r) - s.width / 2, NSMidY(r) - s.height / 2) withAttributes: a]; return YES; }];
	i.template = !dark; return i;
}

@interface TM : NSObject <NSApplicationDelegate, NSMenuDelegate> @property (strong) NSStatusItem *item; @property (strong) NSMenu *menu; @end
@implementation TM
- (void)applicationDidFinishLaunching: (NSNotification *)n {
	self.menu = [NSMenu new]; self.menu.delegate = self; self.menu.autoenablesItems = NO;
	[NSDistributedNotificationCenter.defaultCenter addObserver: self selector: @selector(refresh) name: (__bridge NSString *)kTISNotifySelectedKeyboardInputSourceChanged object: nil suspensionBehavior: NSNotificationSuspensionBehaviorDeliverImmediately];
	[NSDistributedNotificationCenter.defaultCenter addObserver: self selector: @selector(refresh) name: (__bridge NSString *)kTISNotifyEnabledKeyboardInputSourcesChanged object: nil suspensionBehavior: NSNotificationSuspensionBehaviorDeliverImmediately];
	[self refresh];
}
- (BOOL)showName { return [NSUserDefaults.standardUserDefaults boolForKey: @"ShowInputSourceName"]; }
- (void)refresh {
	NSArray *s = Sources();
	if (s.count < 2) { if (self.item) { [NSStatusBar.systemStatusBar removeStatusItem: self.item]; self.item = nil; } return; }   /* one source: no menu */
	if (!self.item) { self.item = [NSStatusBar.systemStatusBar statusItemWithLength: NSVariableStatusItemLength]; self.item.menu = self.menu; }
	NSDictionary *cur = nil; for (NSDictionary *d in s) if ([d[@"selected"] boolValue]) cur = d;
	self.item.button.image = [self showName] ? nil : Badge(cur[@"badge"] ?: @"?", NO); self.item.button.title = [self showName] ? (cur[@"name"] ?: @"") : @"";
}
- (void)menuNeedsUpdate: (NSMenu *)m {
	[m removeAllItems];
	for (NSDictionary *d in Sources()) {
		NSMenuItem *it = [m addItemWithTitle: d[@"name"] action: @selector(pick:) keyEquivalent: @""]; it.target = self; it.representedObject = d; it.image = Badge(d[@"badge"], YES); it.state = [d[@"selected"] boolValue] ? NSControlStateValueOn : NSControlStateValueOff;
	}
	[m addItem: NSMenuItem.separatorItem];
	NSMenuItem *e = [m addItemWithTitle: @"Show Emoji & Symbols" action: @selector(emoji:) keyEquivalent: @""]; e.target = self; e.image = [NSImage imageWithSystemSymbolName: @"face.smiling" accessibilityDescription: nil];
	NSMenuItem *k = [m addItemWithTitle: @"Show Keyboard Viewer" action: nil keyEquivalent: @""]; k.enabled = NO; k.image = [NSImage imageWithSystemSymbolName: @"keyboard" accessibilityDescription: nil];   /* not written */
	[m addItem: NSMenuItem.separatorItem];
	NSMenuItem *n = [m addItemWithTitle: @"Show Input Source Name" action: @selector(toggleName:) keyEquivalent: @""]; n.target = self; n.state = [self showName] ? NSControlStateValueOn : NSControlStateValueOff;
	[m addItem: NSMenuItem.separatorItem];
	NSMenuItem *s = [m addItemWithTitle: @"Open Keyboard Settings…" action: @selector(settings:) keyEquivalent: @""]; s.target = self;
}
- (void)pick: (NSMenuItem *)it { TISSelectInputSource((__bridge TISInputSourceRef)it.representedObject[@"ref"]); [self refresh]; }
- (void)emoji: (id)s { [[NSWorkspace sharedWorkspace] openApplicationAtURL: [[NSWorkspace sharedWorkspace] URLForApplicationWithBundleIdentifier: @"com.apple.CharacterPaletteIM"] ?: [NSURL fileURLWithPath: @"/System/Library/Input Methods/CharacterPalette.app"] configuration: [NSWorkspaceOpenConfiguration configuration] completionHandler: nil]; }
- (void)toggleName: (id)s { [NSUserDefaults.standardUserDefaults setBool: ![self showName] forKey: @"ShowInputSourceName"]; [self refresh]; }
- (void)settings: (id)s { [[NSWorkspace sharedWorkspace] openURL: [NSURL URLWithString: @"x-apple.systempreferences:com.apple.Keyboard-Settings.extension"]]; }
@end

int main(int argc, const char *argv[]) {
	@autoreleasepool { NSApplication *app = NSApplication.sharedApplication; app.activationPolicy = NSApplicationActivationPolicyAccessory; TM *d = [TM new]; app.delegate = d; [app run]; }
	return 0;
}
