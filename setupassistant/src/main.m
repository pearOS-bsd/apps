/* Setup Assistant (com.apple.SetupAssistant) as a program on the Mac's AppKit.  Measured on the Mac VM (macOS 26.7.2, 2026-12-18):
 * a blurred full-screen backdrop (layer -1) and an 800x600 rounded white panel at (240,100) with the page icon at (175,70), the bold title at
 * (175,185), the explanation under it, a secondary button bottom left and the primary button bottom right.  Every text below is the original's
 * own English string, read from Setup Assistant.app/Contents/Resources/Localizable.loctable and SiriSetup.framework (key names in the comments);
 * "Apple Account" / "Apple ID" is shown as "Pear Account" (owner rule), formats and preference keys stay Apple's.
 * Pages (first-run order): Country, Written and Spoken Languages (Customize Settings: Preferred Languages, Input Sources, Dictation),
 * Accessibility, Data & Privacy, Transfer Your Data, Sign In to Your Pear Account, Terms and Conditions, Create a Mac Account, Express Set Up
 * (Customize Settings: Location Services, Analytics, Screen Time, Siri), Choose Your Look, Update Mac Automatically.
 * What is measured and what is not: the panel frame and the layout of the Update page, all texts; NOT seen on the original (first-run mode could not
 * be started on the VM: Setup Assistant opens only its update page when a user is logged in): the layout of the other pages, their transitions.
 * Results written (current user, domain com.apple.SetupAssistant, key names read from the original's defaults on the VM): DidSeeAccessibility,
 * DidSeePrivacy + LastPrivacyBundleVersion, DidSeeCloudSetup + LastSeenCloudProductVersion, LastSeenDiagnosticsProductVersion, DidSeeScreenTime,
 * DidSeeSiriSetup + LastSeenSiriProductVersion, DidSeeAppearanceSetup, and AppleInterfaceStyle in the global domain; AppleLanguages / AppleLocale
 * in the global domain from the first two pages; com.apple.SoftwareUpdate AutomaticDownload / AutomaticallyInstallMacOSUpdates from the last page.
 * No sign-in service exists here: Continue on the sign-in page shows Apple's own server-error text (ICLOUD_LOGIN_ERROR_GENERIC); the account is
 * created only when the program runs as root (sysadminctl), otherwise Apple's "Computer account creation failed" alert shows.
 * Written for pearOS (docs/development/DEFAULT-APPS.md), BSD-2-Clause. */
#import <Cocoa/Cocoa.h>

@interface Panel : NSView @end
@implementation Panel
- (BOOL)isFlipped { return YES; }
@end

typedef NS_ENUM(NSInteger, PageID) { PCountry, PLanguages, PPrefLang, PInput, PDictation, PAccess, PPrivacy, PTransfer, PSignIn, PTerms, PAccount, PExpress, PLocation, PAnalytics, PScreenTime, PSiri, PAppearance, PUpdate, PEnd };

static NSString *PearText(NSString *s) {
	s = [s stringByReplacingOccurrencesOfString: @"Apple Account" withString: @"Pear Account"];
	return [s stringByReplacingOccurrencesOfString: @"Apple ID" withString: @"Pear Account"];
}
static void SetPref(NSString *key, id val, NSString *domain) {
	CFPreferencesSetAppValue((__bridge CFStringRef)key, (__bridge CFPropertyListRef)val, (__bridge CFStringRef)domain); CFPreferencesAppSynchronize((__bridge CFStringRef)domain);
}
static NSString *const kSA = @"com.apple.SetupAssistant";
static NSString *Version(void) { NSOperatingSystemVersion v = NSProcessInfo.processInfo.operatingSystemVersion; return [NSString stringWithFormat: @"%ld.%ld.%ld", (long)v.majorVersion, (long)v.minorVersion, (long)v.patchVersion]; }

@interface AppDel : NSObject <NSApplicationDelegate, NSTableViewDataSource, NSTableViewDelegate>
@property (strong) NSWindow *backdrop, *window; @property (strong) Panel *panel; @property PageID page; @property BOOL customize;
@property (strong) NSMutableArray *rows; @property (strong) NSTableView *table; @property (strong) NSArray *codes;
@property (copy) NSString *country, *language; @property (strong) NSButton *primary, *secondary; @property (strong) NSMutableDictionary *vals;
@property (strong) NSTextField *fName, *fAcct, *fPass, *fVerify, *fHint, *fEmail, *fApplePass; @property (strong) NSTextField *status;
@property (strong) NSMutableArray *radios;
@end

@implementation AppDel
static NSTextField *L(NSString *t, NSFont *f, NSColor *c, NSRect r) { NSTextField *x = [NSTextField wrappingLabelWithString: PearText(t)]; x.font = f; x.textColor = c; x.frame = r; return x; }
static NSColor *Grey(void) { return [NSColor colorWithWhite: 0.45 alpha: 1]; }

- (NSButton *)button: (NSString *)t sel: (SEL)s frame: (NSRect)f key: (BOOL)k {
	NSButton *b = [NSButton buttonWithTitle: t target: self action: s]; b.bezelStyle = NSBezelStyleRounded; b.frame = f; b.keyEquivalent = k ? @"\r" : @""; return b;
}
- (void)show: (PageID)p {
	_page = p; [_panel.subviews makeObjectsPerformSelector: @selector(removeFromSuperview)]; _rows = nil; _table = nil; _status = nil; _radios = nil;
	NSString *sym = @"gearshape", *title = @"", *text = @"", *sec = nil, *prim = @"Continue"; CGFloat y = 205;
	switch (p) {
	case PCountry: sym = @"globe"; title = @"Select Your Country or Region"; text = @""; sec = nil; break;                       /* COUNTRY_TITLE */
	case PLanguages: sym = @"character.bubble"; title = @"Written and Spoken Languages"; text = @"The following languages are commonly used in your region. You can set up your Mac to use these settings, or customize them individually."; sec = @"Customize Settings"; break; /* MULTILINGUAL_SETUP_* */
	case PPrefLang: sym = @"character.bubble"; title = @"Preferred Languages"; text = @"You can add languages and arrange them in the order you prefer apps and websites to use them."; sec = @"Back"; break;
	case PInput: sym = @"keyboard"; title = @"Input Sources"; text = @"Add input sources you want to use with this Mac."; sec = @"Back"; break;
	case PDictation: sym = @"mic"; title = @"Dictation"; text = @"Add languages you want to use with dictation."; sec = @"Back"; break;
	case PAccess: sym = @"accessibility"; title = @"Accessibility"; text = @"Press Command-Option-F5 to view accessibility options."; sec = @"Not Now"; break; /* ACCESSIBILITY, COUNTRY_ACCESSIBILITY_OPTIONS_GREET, NOT_NOW_BUTTON */
	case PPrivacy: sym = @"hand.raised"; title = @"Data & Privacy"; text = @"Your privacy is important to Apple. So we’ve developed a Privacy Policy that covers how we collect, use, disclose, transfer and store your information."; sec = @"Learn More…"; break; /* PRIVACY_TITLE, PRIVACYPOLICY_SUMMARY */
	case PTransfer: sym = @"arrow.down.circle"; title = @"Transfer Your Data to This Mac"; text = @"You can transfer your data from another Mac or Windows PC. If you don’t want to transfer from a computer, you can use a backup or startup disk, or set up this Mac without transferring any data."; sec = @"Back"; break;
	case PSignIn: sym = @"person.crop.circle"; title = @"Sign In to Your Apple Account"; text = @"Sign in to use iCloud, the App Store, and other Apple services."; sec = @"Set Up Later"; break;
	case PTerms: sym = @"doc.text"; title = @"Terms and Conditions"; text = @"Important: Use of your Mac computer, the macOS software and related services is subject to these Terms and Conditions. Please read them carefully."; sec = @"Disagree"; prim = @"Agree"; break;
	case PAccount: sym = @"person.crop.circle.badge.plus"; title = @"Create a Mac Account"; text = @"The password you create here will be used to log in to this Mac."; sec = @"Go Back"; break;
	case PExpress: sym = @"bolt"; title = @"Express Set Up"; text = @"The features and settings below will be set up for you, or you can customize the settings yourself."; sec = @"Customize Settings"; break;
	case PLocation: sym = @"location"; title = @"Enable Location Services"; text = @"Location Services allows apps like Maps and services like Spotlight Suggestions to gather and use data including your approximate location."; sec = @"Back"; break;
	case PAnalytics: sym = @"chart.bar"; title = @"Analytics"; text = @"Help Apple and app developers improve their products and services automatically."; sec = @"Back"; break;
	case PScreenTime: sym = @"hourglass"; title = @"Screen Time"; text = @"Get a weekly report with insights about your screen time, and set time limits for apps and websites you want to manage. Adults can also set parental controls for a child’s device."; sec = @"Set Up Later"; break;
	case PSiri: sym = @"waveform"; title = @"Siri"; text = @"Siri helps you find information and get things done, just by asking."; sec = @"Set Up Later"; break;
	case PAppearance: sym = @"circle.lefthalf.filled"; title = @"Choose Your Look"; text = @"Select an appearance and see how the Dock, menus, buttons, and windows adjust depending on which one you choose.\n\nYou can change this later in System Settings."; sec = nil; break;
	default: sym = @"gearshape"; title = @"Update Mac Automatically"; text = @"Future software updates will be automatically downloaded and installed for you as they’re released. You can manage this in Software Update settings."; sec = @"Only Download Automatically"; break;
	}
	NSImageView *im = [NSImageView imageViewWithImage: [NSImage imageWithSystemSymbolName: sym accessibilityDescription: nil] ?: [NSImage imageWithSystemSymbolName: @"gearshape" accessibilityDescription: nil]];
	im.contentTintColor = NSColor.systemBlueColor; im.symbolConfiguration = [NSImageSymbolConfiguration configurationWithPointSize: 74 weight: NSFontWeightRegular]; im.frame = NSMakeRect(172, 68, 90, 90); [_panel addSubview: im];
	[_panel addSubview: L(title, [NSFont boldSystemFontOfSize: 15], [NSColor colorWithWhite: 0.1 alpha: 1], NSMakeRect(175, 185, 460, 20))];
	CGFloat th = text.length ? ceil([PearText(text) boundingRectWithSize: NSMakeSize(450, 400) options: NSStringDrawingUsesLineFragmentOrigin attributes: @{ NSFontAttributeName: [NSFont systemFontOfSize: 15] }].size.height) + 4 : 0;
	if (text.length) [_panel addSubview: L(text, [NSFont systemFontOfSize: 15], Grey(), NSMakeRect(175, y, 450, th))];
	y += th + 12;
	_secondary = nil;
	if (sec) { _secondary = [self button: sec sel: @selector(secondary:) frame: NSMakeRect(20, 544, [sec isEqual: @"Only Download Automatically"] ? 205 : 160, 36) key: NO]; [_panel addSubview: _secondary]; }
	_primary = [self button: prim sel: @selector(primary:) frame: NSMakeRect(652, 544, 128, 36) key: YES]; [_panel addSubview: _primary];
	[self content: p y: y];
}
- (NSArray *)languageCodes { return @[@"ar", @"bg", @"ca", @"cs", @"da", @"de", @"el", @"en", @"en_AU", @"en_GB", @"es", @"es_419", @"fi", @"fr", @"fr_CA", @"he", @"hi", @"hr", @"hu", @"id", @"it", @"ja", @"kk", @"ko", @"lt", @"ms", @"nl", @"no", @"pl", @"pt_BR", @"pt_PT", @"ro", @"ru", @"sk", @"sl", @"sv", @"th", @"tr", @"uk", @"vi", @"zh_CN", @"zh_HK", @"zh_TW"]; }
- (void)listWith: (NSArray *)rows y: (CGFloat)y {
	_rows = [rows mutableCopy];
	NSScrollView *sv = [[NSScrollView alloc] initWithFrame: NSMakeRect(175, y, 450, 544 - 16 - y)]; sv.hasVerticalScroller = YES; sv.borderType = NSBezelBorder;
	NSTableView *t = [[NSTableView alloc] initWithFrame: sv.bounds]; NSTableColumn *c = [[NSTableColumn alloc] initWithIdentifier: @"c"]; c.width = 430; [t addTableColumn: c]; t.headerView = nil; t.dataSource = self; t.delegate = self; t.rowHeight = 24;
	sv.documentView = t; _table = t; [_panel addSubview: sv]; [t reloadData];
}
- (NSInteger)numberOfRowsInTableView: (NSTableView *)t { return _rows.count; }
- (id)tableView: (NSTableView *)t objectValueForTableColumn: (NSTableColumn *)c row: (NSInteger)r { return _rows[r]; }
- (void)tableViewSelectionDidChange: (NSNotification *)n { if (_primary && _page == PCountry) _primary.enabled = _table.selectedRow >= 0; }
- (NSTextField *)field: (NSString *)ph y: (CGFloat)y secure: (BOOL)sec {
	NSTextField *f = sec ? [[NSSecureTextField alloc] initWithFrame: NSMakeRect(175, y, 320, 24)] : [[NSTextField alloc] initWithFrame: NSMakeRect(175, y, 320, 24)];
	f.placeholderString = ph; [_panel addSubview: f]; return f;
}
- (NSButton *)check: (NSString *)t y: (CGFloat)y on: (BOOL)on {
	NSButton *b = [NSButton checkboxWithTitle: PearText(t) target: nil action: nil]; b.state = on ? NSControlStateValueOn : NSControlStateValueOff; b.frame = NSMakeRect(175, y, 450, 20); [_panel addSubview: b]; return b;
}
- (void)content: (PageID)p y: (CGFloat)y {
	if (!_vals) _vals = [NSMutableDictionary new];
	switch (p) {
	case PCountry: {
		NSMutableArray *names = [NSMutableArray new]; NSMutableArray *codes = [NSMutableArray new]; NSLocale *loc = NSLocale.currentLocale;
		for (NSString *cc in NSLocale.ISOCountryCodes) { NSString *n = [loc displayNameForKey: NSLocaleCountryCode value: cc]; if (n) { [names addObject: n]; [codes addObject: cc]; } }
		NSArray *order = [names sortedArrayUsingSelector: @selector(localizedStandardCompare:)]; NSMutableArray *sc = [NSMutableArray new];
		for (NSString *n in order) [sc addObject: codes[[names indexOfObject: n]]]; _codes = sc;
		[self listWith: order y: 215];
		NSString *cur = [loc objectForKey: NSLocaleCountryCode]; NSInteger i = cur ? [sc indexOfObject: cur] : NSNotFound;
		if (i != NSNotFound) { [_table selectRowIndexes: [NSIndexSet indexSetWithIndex: i] byExtendingSelection: NO]; [_table scrollRowToVisible: i]; }
		_primary.enabled = _table.selectedRow >= 0; break; }
	case PLanguages: case PPrefLang: case PDictation: {
		NSMutableArray *names = [NSMutableArray new]; NSLocale *en = [NSLocale localeWithLocaleIdentifier: @"en"];
		for (NSString *c in [self languageCodes]) { NSString *native = [[NSLocale localeWithLocaleIdentifier: c] displayNameForKey: NSLocaleIdentifier value: c]; NSString *eng = [en displayNameForKey: NSLocaleIdentifier value: c]; [names addObject: [NSString stringWithFormat: @"%@ — %@", native ?: c, eng ?: c]]; }
		[self listWith: names y: y]; NSString *cur = NSLocale.preferredLanguages.firstObject; NSInteger i = [[self languageCodes] indexOfObject: [[cur componentsSeparatedByString: @"-"].firstObject stringByReplacingOccurrencesOfString: @"-" withString: @"_"]];
		if (i != NSNotFound) { [_table selectRowIndexes: [NSIndexSet indexSetWithIndex: i] byExtendingSelection: NO]; [_table scrollRowToVisible: i]; } break; }
	case PInput: {
		NSMutableArray *r = [NSMutableArray new]; NSArray *src = (__bridge_transfer NSArray *)CFPreferencesCopyAppValue(CFSTR("AppleEnabledInputSources"), CFSTR("com.apple.HIToolbox"));
		for (NSDictionary *d in src) { NSString *n = d[@"KeyboardLayout Name"] ?: d[@"Bundle ID"] ?: d[@"Input Mode"]; if (n) [r addObject: n]; }
		[self listWith: r y: y]; break; }
	case PTransfer: {
		NSArray *t = @[@"From a Mac, Time Machine, or startup disk", @"From a Windows PC", @"Set up as new"]; _radios = [NSMutableArray new];
		for (int i = 0; i < 3; i++) { NSButton *b = [NSButton radioButtonWithTitle: t[i] target: self action: @selector(radio:)]; b.frame = NSMakeRect(175, y + 8 + i * 30, 450, 22); b.tag = i; b.state = i == 2; b.enabled = i == 2; [_panel addSubview: b]; [_radios addObject: b]; } /* sources need a Mac, a backup or a PC: none reachable, dimmed */
		break; }
	case PSignIn: {
		_fEmail = [self field: @"Email or Phone Number" y: y + 10 secure: NO]; _fApplePass = [self field: @"Password" y: y + 44 secure: YES];
		NSButton *forgot = [NSButton buttonWithTitle: @"Forgot password?" target: nil action: nil]; forgot.bordered = NO; forgot.frame = NSMakeRect(175, y + 76, 160, 20); forgot.enabled = NO; [_panel addSubview: forgot];
		NSButton *cr = [NSButton buttonWithTitle: PearText(@"Create new Apple Account…") target: nil action: nil]; cr.bordered = NO; cr.frame = NSMakeRect(175, y + 98, 260, 20); cr.enabled = NO; [_panel addSubview: cr];
		_status = L(@"", [NSFont systemFontOfSize: 13], [NSColor systemRedColor], NSMakeRect(175, y + 124, 450, 40)); [_panel addSubview: _status]; break; }
	case PTerms: {
		_vals[@"agree"] = @NO;
		[_panel addSubview: L(@"By clicking “Agree,” you are agreeing to be bound by these Apple and third party terms.", [NSFont systemFontOfSize: 15], Grey(), NSMakeRect(175, y + 8, 450, 40))]; break; }
	case PAccount: {
		_fName = [self field: @"Full Name" y: y + 6 secure: NO]; _fAcct = [self field: @"Account Name" y: y + 38 secure: NO]; _fPass = [self field: @"Password" y: y + 70 secure: YES];
		_fVerify = [self field: @"Verify" y: y + 102 secure: YES]; _fHint = [self field: @"Hint (Recommended)" y: y + 134 secure: NO]; break; }
	case PExpress: {
		NSArray *e = @[@[@"Location Services", @"Allow Maps and other apps and services like Find My to gather and use data indicating your approximate location.", @"On"], @[@"Siri", @"Allow Siri to use your voice input, contacts, and location to process your requests.", @"On"], @[@"Screen Time", @"Get a weekly report with insights about your screen time and set time limits for apps you want to manage.", @"On"], @[@"App Analytics", @"Help developers improve their apps by choosing to share app activity and crash data with them through Apple.", @"On"], @[@"Device Analytics", @"Help Apple improve its products and services by allowing analytics of usage and data from this Mac.", @"On"], @[@"Appearance", @"Change the appearance of the Dock, menus, buttons, and windows.", @"Auto"]];
		for (NSUInteger i = 0; i < e.count; i++) { CGFloat yy = y + 4 + i * 52;
			[_panel addSubview: L(e[i][0], [NSFont boldSystemFontOfSize: 13], [NSColor colorWithWhite: 0.1 alpha: 1], NSMakeRect(175, yy, 380, 16))];
			[_panel addSubview: L(e[i][1], [NSFont systemFontOfSize: 11], Grey(), NSMakeRect(175, yy + 16, 380, 32))];
			NSTextField *s = L(e[i][2], [NSFont systemFontOfSize: 13], Grey(), NSMakeRect(580, yy, 45, 16)); s.alignment = NSTextAlignmentRight; [_panel addSubview: s]; } break; }
	case PLocation: _vals[@"loc"] = [self check: @"Enable Location Services on this Mac" y: y + 10 on: YES]; break;
	case PAnalytics: _vals[@"diag"] = [self check: @"Share Mac Analytics with Apple" y: y + 10 on: YES]; _vals[@"third"] = [self check: @"Share crash and usage data with app developers" y: y + 36 on: YES]; break;
	case PAppearance: {
		NSArray *a = @[@"Light", @"Dark", @"Auto"]; _radios = [NSMutableArray new];
		for (int i = 0; i < 3; i++) { NSButton *b = [NSButton radioButtonWithTitle: a[i] target: self action: @selector(radio:)]; b.frame = NSMakeRect(175, y + 8 + i * 30, 200, 22); b.tag = i; b.state = i == 2; [_panel addSubview: b]; [_radios addObject: b]; } break; }
	default: break;
	}
}
- (void)radio: (NSButton *)b { for (NSButton *o in _radios) o.state = o == b; }
- (void)alert: (NSString *)m info: (NSString *)i buttons: (NSArray *)bt done: (void (^)(NSInteger))d {
	NSAlert *a = [NSAlert new]; a.messageText = PearText(m); a.informativeText = PearText(i); for (NSString *b in bt) [a addButtonWithTitle: b];
	[a beginSheetModalForWindow: _window completionHandler: ^(NSModalResponse r) { if (d) d(r == NSAlertFirstButtonReturn ? 0 : 1); }];
}
- (void)seen: (NSString *)k { SetPref(k, @YES, kSA); }
- (void)primary: (id)s {
	switch (_page) {
	case PCountry: { NSInteger r = _table.selectedRow; if (r >= 0) { _country = _codes[r]; SetPref(@"AppleLocale", [NSString stringWithFormat: @"%@_%@", [NSLocale.currentLocale objectForKey: NSLocaleLanguageCode] ?: @"en", _country], @"kCFPreferencesAnyApplication"); } [self show: PLanguages]; break; }
	case PLanguages: { NSInteger r = _table.selectedRow; if (r >= 0) { NSString *c = [[self languageCodes][r] stringByReplacingOccurrencesOfString: @"_" withString: @"-"]; SetPref(@"AppleLanguages", @[c], @"kCFPreferencesAnyApplication"); } [self show: PAccess]; break; }
	case PPrefLang: [self show: PInput]; break;
	case PInput: [self show: PDictation]; break;
	case PDictation: [self show: PAccess]; break;
	case PAccess: [self seen: @"DidSeeAccessibility"]; [self show: PPrivacy]; break;
	case PPrivacy: [self seen: @"DidSeePrivacy"]; SetPref(@"LastPrivacyBundleVersion", @2, kSA); [self show: PTransfer]; break;
	case PTransfer: [self show: PSignIn]; break;
	case PSignIn: _status.stringValue = PearText(@"Couldn’t sign in because of a server error. Try signing in again."); break; /* ICLOUD_LOGIN_ERROR_GENERIC: no sign-in service here */
	case PTerms: { [self alert: @"I have read and agree to the macOS Software License Agreement." info: @"" buttons: @[@"Agree", @"Disagree"] done: ^(NSInteger r) { if (r == 0) [self show: PAccount]; }]; break; }
	case PAccount: [self createAccount]; break;
	case PExpress: [self seen: @"DidSeeCloudSetup"]; SetPref(@"LastSeenCloudProductVersion", Version(), kSA); [self show: PAppearance]; break;
	case PLocation: [self show: PAnalytics]; break;
	case PAnalytics: SetPref(@"LastSeenDiagnosticsProductVersion", Version(), kSA); [self show: PScreenTime]; break;
	case PScreenTime: [self seen: @"DidSeeScreenTime"]; [self show: PSiri]; break;
	case PSiri: [self seen: @"DidSeeSiriSetup"]; SetPref(@"LastSeenSiriProductVersion", Version(), kSA); [self show: PAppearance]; break;
	case PAppearance: { NSInteger i = 2; for (NSButton *b in _radios) if (b.state) i = b.tag; if (i == 1) SetPref(@"AppleInterfaceStyle", @"Dark", @"kCFPreferencesAnyApplication"); else if (i == 0) SetPref(@"AppleInterfaceStyle", nil, @"kCFPreferencesAnyApplication"); [self seen: @"DidSeeAppearanceSetup"]; [self show: PUpdate]; break; }
	default: SetPref(@"AutomaticDownload", @YES, @"com.apple.SoftwareUpdate"); SetPref(@"AutomaticallyInstallMacOSUpdates", @YES, @"com.apple.SoftwareUpdate"); [NSApp terminate: nil]; break;
	}
}
- (void)secondary: (id)s {
	switch (_page) {
	case PLanguages: [self show: PPrefLang]; break;
	case PPrefLang: [self show: PLanguages]; break;
	case PInput: [self show: PPrefLang]; break;
	case PDictation: [self show: PInput]; break;
	case PAccess: [self seen: @"DidSeeAccessibility"]; [self show: PPrivacy]; break;
	case PPrivacy: [NSWorkspace.sharedWorkspace openURL: [NSURL URLWithString: @"https://www.apple.com/legal/privacy/"]]; break;
	case PTransfer: [self show: PAccess]; break;
	case PSignIn: { [self alert: @"Are you sure you want to skip signing in with an Apple Account?" info: @"An Apple Account is used to automatically set up the App Store, iCloud, and other Apple services." buttons: @[@"Don’t Skip", @"Skip"] done: ^(NSInteger r) { if (r == 1) [self show: PTerms]; }]; break; }
	case PTerms: { [self alert: @"You haven’t finished setting up macOS." info: @"Exiting now will interrupt setup of your Mac. It is recommended that you finish setting up first, otherwise you might need to configure some settings later." buttons: @[@"Go Back", @"Quit"] done: ^(NSInteger r) { if (r == 1) [NSApp terminate: nil]; }]; break; }
	case PAccount: [self show: PTerms]; break;
	case PExpress: [self show: PLocation]; break;
	case PLocation: [self show: PExpress]; break;
	case PAnalytics: [self show: PLocation]; break;
	case PScreenTime: [self seen: @"DidSeeScreenTime"]; [self show: PSiri]; break;
	case PSiri: [self seen: @"DidSeeSiriSetup"]; [self show: PAppearance]; break;
	default: SetPref(@"AutomaticDownload", @YES, @"com.apple.SoftwareUpdate"); SetPref(@"AutomaticallyInstallMacOSUpdates", @NO, @"com.apple.SoftwareUpdate"); [NSApp terminate: nil]; break;
	}
}
- (void)createAccount {
	NSString *n = _fName.stringValue, *a = _fAcct.stringValue, *p = _fPass.stringValue;
	if (!n.length || !a.length || !p.length) { [self alert: @"You haven’t provided all of the requested information." info: @"To enter the information, click Go Back and check the fields marked with arrows." buttons: @[@"OK"] done: nil]; return; }
	if (![p isEqualToString: _fVerify.stringValue]) { [self alert: @"The passwords don’t match." info: @"Check the fields marked with an arrow and enter the same passwords in both fields." buttons: @[@"OK"] done: nil]; return; }
	BOOL ok = NO;
	if (geteuid() == 0) { NSTask *t = [NSTask new]; t.launchPath = @"/usr/sbin/sysadminctl"; t.arguments = @[@"-addUser", a, @"-fullName", n, @"-password", p, @"-hint", _fHint.stringValue ?: @"", @"-admin"]; @try { [t launch]; [t waitUntilExit]; ok = t.terminationStatus == 0; } @catch (id e) {} }
	if (!ok) { [self alert: @"Computer account creation failed" info: @"Your computer account could not be created with the name and password specified. Please try again." buttons: @[@"OK"] done: nil]; return; }
	[self show: PExpress];
}
- (void)applicationDidFinishLaunching: (NSNotification *)n {
	NSScreen *sc = NSScreen.screens.firstObject; NSRect sf = sc.frame;
	NSWindow *b = [[NSWindow alloc] initWithContentRect: sf styleMask: NSWindowStyleMaskBorderless backing: NSBackingStoreBuffered defer: NO]; b.releasedWhenClosed = NO; b.level = NSNormalWindowLevel - 1; b.opaque = NO; b.backgroundColor = NSColor.clearColor;
	NSVisualEffectView *ve = [[NSVisualEffectView alloc] initWithFrame: sf]; ve.blendingMode = NSVisualEffectBlendingModeBehindWindow; ve.material = NSVisualEffectMaterialUnderWindowBackground; ve.state = NSVisualEffectStateActive; b.contentView = ve; self.backdrop = b; [b orderFront: nil];
	NSWindow *w = [[NSWindow alloc] initWithContentRect: NSMakeRect(0, 0, 800, 600) styleMask: NSWindowStyleMaskBorderless backing: NSBackingStoreBuffered defer: NO]; w.releasedWhenClosed = NO; w.restorable = NO; w.opaque = NO; w.backgroundColor = NSColor.clearColor; w.hasShadow = YES;
	[w setFrame: NSMakeRect(240, sf.size.height - 100 - 600, 800, 600) display: NO]; self.window = w;
	Panel *v = [[Panel alloc] initWithFrame: NSMakeRect(0, 0, 800, 600)]; v.wantsLayer = YES; v.layer.backgroundColor = NSColor.whiteColor.CGColor; v.layer.cornerRadius = 26; v.layer.masksToBounds = YES; w.contentView = v; _panel = v;
	NSString *start = NSProcessInfo.processInfo.environment[@"SETUPASSISTANT_PAGE"]; PageID p = PCountry;
	NSArray *names = @[@"country", @"languages", @"preflang", @"input", @"dictation", @"access", @"privacy", @"transfer", @"signin", @"terms", @"account", @"express", @"location", @"analytics", @"screentime", @"siri", @"appearance", @"update"];
	if (start && [names indexOfObject: start] != NSNotFound) p = (PageID)[names indexOfObject: start];
	[self show: p]; [w makeKeyAndOrderFront: nil];
}
- (BOOL)applicationShouldTerminateAfterLastWindowClosed: (NSApplication *)a { return YES; }
@end

int main(void) {
	@autoreleasepool {
		NSApplication *app = [NSApplication sharedApplication]; AppDel *d = [AppDel new]; app.delegate = d; app.activationPolicy = NSApplicationActivationPolicyRegular;
		NSMenu *bar = [NSMenu new]; app.mainMenu = bar; NSMenu *a = [[NSMenu alloc] initWithTitle: @"Setup Assistant"]; [bar addItemWithTitle: @"Setup Assistant" action: nil keyEquivalent: @""].submenu = a;
		[a addItemWithTitle: @"Quit Setup Assistant" action: @selector(terminate:) keyEquivalent: @"q"];
		[app run];
	}
	return 0;
}
