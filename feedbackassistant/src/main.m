/* Feedback Assistant (com.apple.appleseed.FeedbackAssistant 5.1): at launch one 646 x 546 window "Welcome to Feedback Assistant"
 * (icon, "Feedback Assistant", "Sign in with your Apple Account.", a text field, Next, "Forgot Apple Account or password?") with a sheet
 * on it: the licence text, "You must accept the license agreement before using Feedback Assistant.", Open in New Window, Decline, Accept.
 * Measured on the Mac VM (macOS 26.7.2, 2026-12-18).  User-visible "Apple Account" reads "Pear Account" here (owner rule).
 * The licence text is Apple's: it is not in this repository.  It is read at run time from the Feedback Assistant bundle of the system
 * (a Resources file whose name holds "license", rtf/rtfd/html/txt) and the text view is empty when none is found.
 * Not done: signing in (it needs an Apple/Pear Account server), feedback drafts, the Seed Program pages, the other windows.
 * Written for pearOS, BSD-2-Clause. */
#import <Cocoa/Cocoa.h>
#import <objc/runtime.h>
#import "MenuSpec.h"
#import "SafeSymbol.h"

static const char *kMenu =
"MENU \"Feedback Assistant\"\n"
"  \"About Feedback Assistant\"\n"
"  null\n"
"  \"Settings…\" key=\",\" mods=0\n"
"  \"Unenroll…\"\n"
"  \"Sign Out\"\n"
"  null\n"
"  \"Hide Feedback Assistant\" key=\"H\" mods=0\n"
"  \"Hide Others\" key=\"H\" mods=2\n"
"  \"Show All\"\n"
"  null\n"
"  \"Quit Feedback Assistant\" key=\"Q\" mods=0\n"
"MENU \"File\"\n"
"  \"New Feedback\" key=\"N\" mods=0\n"
"  \"Open\" key=\"O\" mods=0\n"
"  null\n"
"  \"Add More Information\"\n"
"  \"Move to Team\"\n"
"  \"Remove from Team\"\n"
"  \"Close Feedback\"\n"
"  \"Export Feedback\"\n"
"  null\n"
"  \"Close Window\" key=\"W\" mods=0\n"
"  \"Close All\" key=\"W\" mods=2\n"
"  null\n"
"  \"Save\" key=\"S\" mods=0\n"
"MENU \"Edit\"\n"
"  \"Undo\" key=\"Z\" mods=0\n"
"  \"Redo\" key=\"Z\" mods=1\n"
"  null\n"
"  \"Cut\" key=\"X\" mods=0\n"
"  \"Copy\" key=\"C\" mods=0\n"
"  \"Copy Feedback ID\"\n"
"  \"Copy Feedback ID and Title\"\n"
"  \"Paste\" key=\"V\" mods=0\n"
"  \"Paste and Match Style\" key=\"V\" mods=3\n"
"  \"Delete\"\n"
"  \"Select All\" key=\"A\" mods=0\n"
"MENU \"Window\"\n"
"  \"Minimize\" key=\"M\" mods=0\n"
"  \"Zoom\"\n"
"  null\n"
"  \"Show Sidebar\"\n"
"  null\n"
"  \"Refresh All\"\n"
"  \"Refresh Feedback\"\n"
"  null\n"
"  \"Bring All to Front\"\n"
"MENU \"Help\"\n"
"  \"Welcome to Feedback Assistant\"\n"
"  \"Feedback Assistant Help\"\n"
"  null\n"
"  \"Seed Program FAQ\"\n"
"  \"License Agreement\"\n";

/* the application icon of the system's Feedback Assistant when it is installed, else a symbol (NSApp.applicationIconImage blocks in IconServices for a bundle with no icon) */
static NSImage *AppIconImage(void) {
	NSImage *i = [[NSImage alloc] initWithContentsOfFile: @"/System/Library/CoreServices/Applications/Feedback Assistant.app/Contents/Resources/AppIcon.icns"];
	return i ?: [NSImage pearSymbol: @"exclamationmark.bubble.fill" accessibilityDescription: @"Feedback Assistant"];
}

static NSAttributedString *LicenseText(void) {
	NSString *res = @"/System/Library/CoreServices/Applications/Feedback Assistant.app/Contents/Resources"; NSFileManager *fm = NSFileManager.defaultManager;
	NSMutableArray *dirs = [NSMutableArray arrayWithObject: res];
	for (NSString *l in @[@"en.lproj", @"Base.lproj"]) [dirs addObject: [res stringByAppendingPathComponent: l]];
	for (NSString *d in dirs) for (NSString *f in [fm contentsOfDirectoryAtPath: d error: NULL]) {
		NSString *ext = f.pathExtension.lowercaseString;
		if ([f rangeOfString: @"license" options: NSCaseInsensitiveSearch].location == NSNotFound || ![@[@"rtf", @"rtfd", @"html", @"txt"] containsObject: ext]) continue;
		NSURL *u = [NSURL fileURLWithPath: [d stringByAppendingPathComponent: f]];
		NSAttributedString *a = [[NSAttributedString alloc] initWithURL: u options: @{} documentAttributes: NULL error: NULL]; if (a.length) return a;
	}
	return [[NSAttributedString alloc] initWithString: @""];
}

@interface AppDelegate : NSObject <NSApplicationDelegate> @property NSWindow *win; @property NSWindow *sheet; @end
@implementation AppDelegate
- (void)accept: (id)s { [_win endSheet: _sheet returnCode: NSModalResponseOK]; }
- (void)decline: (id)s { [NSApp terminate: nil]; }
- (void)newWindow: (id)s {
	NSWindow *w = [[NSWindow alloc] initWithContentRect: NSMakeRect(100, 100, 600, 480) styleMask: NSWindowStyleMaskTitled | NSWindowStyleMaskClosable | NSWindowStyleMaskResizable backing: NSBackingStoreBuffered defer: NO];
	w.releasedWhenClosed = NO; w.title = @"License Agreement";
	NSScrollView *sc = [NSTextView scrollableTextView]; NSTextView *tv = sc.documentView; tv.editable = NO; [tv.textStorage setAttributedString: LicenseText()]; w.contentView = sc; [w center]; [w makeKeyAndOrderFront: nil];
	objc_setAssociatedObject(self, "lic", w, OBJC_ASSOCIATION_RETAIN);
}
- (NSWindow *)makeSheet {
	NSWindow *s = [[NSWindow alloc] initWithContentRect: NSMakeRect(0, 0, 734, 497) styleMask: NSWindowStyleMaskTitled backing: NSBackingStoreBuffered defer: NO];
	NSScrollView *sc = [NSTextView scrollableTextView]; sc.borderType = NSBezelBorder; sc.translatesAutoresizingMaskIntoConstraints = NO; NSTextView *tv = sc.documentView; tv.editable = NO; [tv.textStorage setAttributedString: LicenseText()];
	NSTextField *msg = [NSTextField labelWithString: @"You must accept the license agreement before using Feedback Assistant."]; msg.translatesAutoresizingMaskIntoConstraints = NO;
	NSButton *nw = [NSButton buttonWithTitle: @"Open in New Window" target: self action: @selector(newWindow:)]; NSButton *dec = [NSButton buttonWithTitle: @"Decline" target: self action: @selector(decline:)];
	NSButton *acc = [NSButton buttonWithTitle: @"Accept" target: self action: @selector(accept:)]; acc.keyEquivalent = @"\r"; acc.bezelColor = NSColor.controlAccentColor;
	for (NSView *v in @[nw, dec, acc]) v.translatesAutoresizingMaskIntoConstraints = NO;
	NSView *c = s.contentView; for (NSView *v in @[sc, msg, nw, dec, acc]) [c addSubview: v];
	[NSLayoutConstraint activateConstraints: @[[sc.topAnchor constraintEqualToAnchor: c.topAnchor constant: 20], [sc.leadingAnchor constraintEqualToAnchor: c.leadingAnchor constant: 20], [sc.trailingAnchor constraintEqualToAnchor: c.trailingAnchor constant: -20], [sc.bottomAnchor constraintEqualToAnchor: msg.topAnchor constant: -10],
		[msg.leadingAnchor constraintEqualToAnchor: c.leadingAnchor constant: 20], [msg.bottomAnchor constraintEqualToAnchor: nw.topAnchor constant: -10],
		[nw.leadingAnchor constraintEqualToAnchor: c.leadingAnchor constant: 20], [nw.bottomAnchor constraintEqualToAnchor: c.bottomAnchor constant: -20],
		[acc.trailingAnchor constraintEqualToAnchor: c.trailingAnchor constant: -20], [acc.bottomAnchor constraintEqualToAnchor: c.bottomAnchor constant: -20], [dec.trailingAnchor constraintEqualToAnchor: acc.leadingAnchor constant: -12], [dec.bottomAnchor constraintEqualToAnchor: c.bottomAnchor constant: -20]]];
	return s;
}
- (void)applicationDidFinishLaunching: (NSNotification *)n { @try { [self launch]; } @catch (NSException *e) { NSLog(@"launch failed: %@ %@", e, e.callStackSymbols); } }
- (void)launch {
	NSLog(@"stage 1");
	NSWindow *w = [[NSWindow alloc] initWithContentRect: NSMakeRect(317, 122, 646, 546) styleMask: NSWindowStyleMaskTitled | NSWindowStyleMaskClosable | NSWindowStyleMaskMiniaturizable backing: NSBackingStoreBuffered defer: NO];
	[w standardWindowButton: NSWindowZoomButton].enabled = NO;
	w.title = @"Welcome to Feedback Assistant"; w.releasedWhenClosed = NO; _win = w; NSView *c = w.contentView;
	NSImageView *ic = [NSImageView imageViewWithImage: AppIconImage()]; NSTextField *t = [NSTextField labelWithString: @"Feedback Assistant"]; t.font = [NSFont systemFontOfSize: 26 weight: NSFontWeightBold];
	NSTextField *sub = [NSTextField labelWithString: @"Sign in with your Pear Account."]; sub.font = [NSFont systemFontOfSize: 15];
	NSTextField *f = [NSTextField textFieldWithString: @""]; f.placeholderString = @"Email or Phone Number";
	NSButton *next = [NSButton buttonWithTitle: @"Next" target: nil action: nil]; next.enabled = NO; NSButton *forgot = [NSButton buttonWithTitle: @"Forgot Pear Account or password?" target: nil action: nil]; forgot.bordered = NO; forgot.contentTintColor = NSColor.linkColor;
	NSStackView *st = [NSStackView stackViewWithViews: @[ic, t, sub, f, next, forgot]]; st.orientation = NSUserInterfaceLayoutOrientationVertical; st.spacing = 14; st.translatesAutoresizingMaskIntoConstraints = NO;
	[ic.widthAnchor constraintEqualToConstant: 96].active = YES; [ic.heightAnchor constraintEqualToConstant: 96].active = YES; [f.widthAnchor constraintEqualToConstant: 280].active = YES;
	NSButton *hb = [NSButton buttonWithTitle: @"" target: nil action: nil]; hb.bezelStyle = NSBezelStyleHelpButton; hb.translatesAutoresizingMaskIntoConstraints = NO; [c addSubview: hb]; [NSLayoutConstraint activateConstraints: @[[hb.leadingAnchor constraintEqualToAnchor: c.leadingAnchor constant: 20], [hb.bottomAnchor constraintEqualToAnchor: c.bottomAnchor constant: -20]]];
	[c addSubview: st]; [NSLayoutConstraint activateConstraints: @[[st.centerXAnchor constraintEqualToAnchor: c.centerXAnchor], [st.centerYAnchor constraintEqualToAnchor: c.centerYAnchor]]];
	NSLog(@"stage 2"); [w makeKeyAndOrderFront: nil]; [NSApp activateIgnoringOtherApps: YES]; NSLog(@"stage 3");
	_sheet = [self makeSheet]; [w beginSheet: _sheet completionHandler: nil];
}
- (BOOL)applicationShouldTerminateAfterLastWindowClosed: (NSApplication *)a { return YES; }
@end

int main(int argc, const char *argv[]) {
	@autoreleasepool {
		NSApplication *app = NSApplication.sharedApplication; app.activationPolicy = NSApplicationActivationPolicyRegular;
		app.mainMenu = MSBuild(kMenu, @"Feedback Assistant", @{}, nil, nil);
		AppDelegate *d = [AppDelegate new]; app.delegate = d; [app run];
	}
	return 0;
}
