/* Problem Reporter (com.apple.ProblemReporter): the crash dialog "<App> quit unexpectedly".
 * Measured on the Mac VM (macOS 26.7.2, 2026-12-18, a Cocoa app that dereferences NULL two seconds after launch; AX tree, screen dumps):
 *   ReportCrash (agent) starts /System/Library/CoreServices/Problem Reporter.app by path (openApplicationAtURL:configuration: with a custom Apple event,
 *   a registration of another app with the same bundle id is not consulted) about 4 s after the crash; the window is "Problem Report for <App>" with
 *   the proxy icon of the report file (<App>-<date>.ips), 520 x 195 at (380, 156): caution image 66 x 66 at (19, 51), the text at (98, 51) 403 x 66 (bold
 *   "<App> quit unexpectedly." then "Click Reopen to open the application again. This report will be sent automatically to Apple."), a "Comments"
 *   disclosure triangle at (98, 124), buttons Help (26 x 26 at (19, 150)), Show Details (105 x 26 at (99, 150)), OK (280, 150), Reopen (395, 150, default).
 *   Show Details grows the window to 1000 x 699 at (280, 30): label "Problem Details and System Configuration" and a scroll area with the report
 *   text; the button then reads Hide Details.  The texts are read at run time from the system app's Localizable.loctable.
 * The Apple event ReportCrash sends was NOT captured (ReportCrash refused DYLD injection and the fixed path bypasses Launch Services); this program takes
 * the report as a file argument or an open-document event (the most probable form: the proxy icon is the .ips file).  Reopen opens the .app that contains procPath.
 * Differences: nothing is sent to Apple (no cloud), so the sentence "This report will be sent automatically to Apple." is left out.
 * Written for pearOS, BSD-2-Clause. */
#import <Cocoa/Cocoa.h>
#import "SystemBundle.h"

static NSString *T(NSString *key) { return PearBundleString(@"/System/Library/CoreServices/Problem Reporter.app", @"Localizable", key, key); }

@interface PRView : NSView @end
@implementation PRView - (BOOL)isFlipped { return YES; } @end

@interface PR : NSObject <NSApplicationDelegate>
@property (strong) NSWindow *win; @property (strong) NSString *appName, *procPath, *reportText, *file;
@property (strong) NSButton *details, *disclosure; @property (strong) NSView *detailBox, *commentsBox; @property (strong) PRView *root;
@property (strong) NSTextField *label; @property (nonatomic) BOOL showing, comments;
@end

@implementation PR
- (void)load: (NSString *)path {
	self.file = path;
	NSString *t = [NSString stringWithContentsOfFile: path encoding: NSUTF8StringEncoding error: nil] ?: @"";
	self.reportText = t;
	NSString *first = [t componentsSeparatedByString: @"\n"].firstObject;
	NSDictionary *h = first.length ? [NSJSONSerialization JSONObjectWithData: [first dataUsingEncoding: NSUTF8StringEncoding] options: 0 error: nil] : nil;
	if ([h isKindOfClass: [NSDictionary class]]) self.appName = h[@"app_name"] ?: h[@"name"];
	NSRange r = [t rangeOfString: @"\"procPath\"\\s*:\\s*\"" options: NSRegularExpressionSearch];
	if (r.location != NSNotFound) { NSString *s = [t substringFromIndex: NSMaxRange(r)]; self.procPath = [s substringToIndex: [s rangeOfString: @"\""].location]; }
	else { r = [t rangeOfString: @"\nPath:"]; if (r.location != NSNotFound) { NSString *s = [[t substringFromIndex: NSMaxRange(r)] componentsSeparatedByString: @"\n"].firstObject; self.procPath = [s stringByTrimmingCharactersInSet: NSCharacterSet.whitespaceCharacterSet]; } }
	if (!self.appName.length) {
		NSString *n = [path.lastPathComponent stringByDeletingPathExtension]; NSRange d = [n rangeOfString: @"_" options: NSBackwardsSearch];
		if (d.location == NSNotFound) d = [n rangeOfString: @"-20"]; self.appName = d.location != NSNotFound ? [n substringToIndex: d.location] : n;
	}
}
- (BOOL)application: (NSApplication *)a openFile: (NSString *)f { [self load: f]; [self build]; return YES; }
- (void)applicationDidFinishLaunching: (NSNotification *)n {
	NSArray *args = NSProcessInfo.processInfo.arguments;
	if (!self.win) { NSString *f = args.count > 1 && ![args[1] hasPrefix: @"-"] ? args[1] : nil; if (f) [self load: f]; else self.appName = @"Application"; [self build]; }
}
static NSButton *Btn(NSString *title, NSRect f, id t, SEL a) { NSButton *b = [NSButton buttonWithTitle: title target: t action: a]; b.frame = NSInsetRect(f, 1, 1); b.bezelStyle = NSBezelStyleRounded; return b; }   /* AX frames come out 2 points larger than the view frame */
- (void)build {
	if (self.win) [self.win close];
	NSWindow *w = [[NSWindow alloc] initWithContentRect: NSMakeRect(380, 800 - 156 - 195, 520, 195) styleMask: NSWindowStyleMaskTitled | NSWindowStyleMaskFullSizeContentView backing: NSBackingStoreBuffered defer: NO];
	self.win = w; w.releasedWhenClosed = NO;
	for (NSWindowButton k = NSWindowCloseButton; k <= NSWindowZoomButton; k++) [w standardWindowButton: k].hidden = YES;   /* the Mac's window has no title bar buttons */
	w.title = [NSString stringWithFormat: T(@"Problem Report for %@"), self.appName];
	if (self.file) w.representedURL = [NSURL fileURLWithPath: self.file];
	PRView *v = [[PRView alloc] initWithFrame: NSMakeRect(0, 0, 520, 195)]; self.root = v; w.contentView = v;
	NSImageView *ic = [[NSImageView alloc] initWithFrame: NSMakeRect(20, 52, 64, 64)];
	NSString *core = @"/System/Library/CoreServices/CoreTypes.bundle/Contents/Resources/AlertCautionBadgeIcon.icns";
	ic.image = [[NSImage alloc] initWithContentsOfFile: core] ?: [NSImage imageNamed: NSImageNameCaution]; [v addSubview: ic];
	NSString *head = [NSString stringWithFormat: T(@"%@ quit unexpectedly."), self.appName];
	NSString *body = [PearBundleString(@"/System/Library/CoreServices/Problem Reporter.app", @"Localizable", @"Click Reopen to open the application again. This report will be sent automatically to Apple.", @"Click Reopen to open the application again.") componentsSeparatedByString: @". This report"].firstObject;
	if (![body hasSuffix: @"."]) body = [body stringByAppendingString: @"."];
	NSMutableAttributedString *as = [[NSMutableAttributedString alloc] initWithString: [head stringByAppendingFormat: @"\n\n%@", body]];
	[as addAttribute: NSFontAttributeName value: [NSFont boldSystemFontOfSize: 13] range: NSMakeRange(0, head.length)];
	[as addAttribute: NSFontAttributeName value: [NSFont systemFontOfSize: 11] range: NSMakeRange(head.length, as.length - head.length)];
	NSTextField *tf = [NSTextField labelWithAttributedString: as]; tf.frame = NSMakeRect(98, 51, 403, 66); tf.lineBreakMode = NSLineBreakByWordWrapping; tf.maximumNumberOfLines = 0; [v addSubview: tf];
	self.disclosure = [NSButton buttonWithTitle: @"" target: self action: @selector(toggleComments:)]; self.disclosure.bezelStyle = NSBezelStyleDisclosure; self.disclosure.frame = NSMakeRect(99, 125, 13, 13); [v addSubview: self.disclosure];
	NSString *cm = PearBundleString(@"/System/Library/CoreServices/Problem Reporter.app", @"ProblemReportWindow", @"Comments", @"Comments");
	NSTextField *cl = [NSTextField labelWithString: cm]; cl.frame = NSMakeRect(117, 124, 66, 16); [v addSubview: cl];
	NSButton *help = [NSButton buttonWithTitle: @"" target: self action: @selector(help:)]; help.bezelStyle = NSBezelStyleHelpButton; help.frame = NSMakeRect(20, 151, 24, 24); [v addSubview: help];
	self.details = Btn(T(@"Show Details"), NSMakeRect(99, 150, 105, 26), self, @selector(toggleDetails:)); [v addSubview: self.details];
	[v addSubview: Btn(T(@"OK"), NSMakeRect(280, 150, 105, 26), self, @selector(ok:))];
	NSButton *re = Btn(T(@"Reopen"), NSMakeRect(395, 150, 105, 26), self, @selector(reopen:)); re.keyEquivalent = @"\r"; re.enabled = self.procPath.length > 0; [v addSubview: re];
	[w makeKeyAndOrderFront: nil]; [NSApp activateIgnoringOtherApps: YES];
}
- (void)help: (id)s { [[NSWorkspace sharedWorkspace] openURL: [NSURL URLWithString: @"https://support.apple.com/guide/mac-help/mh35862"]]; }
- (void)ok: (id)s { [NSApp terminate: nil]; }
- (void)reopen: (id)s {
	NSString *p = self.procPath; NSRange r = [p rangeOfString: @".app/"];
	NSString *app = r.location != NSNotFound ? [p substringToIndex: r.location + 4] : p;
	[[NSWorkspace sharedWorkspace] openApplicationAtURL: [NSURL fileURLWithPath: app] configuration: [NSWorkspaceOpenConfiguration configuration] completionHandler: nil];
	[NSApp terminate: nil];
}
- (void)resize: (NSSize)sz origin: (NSPoint)o {   /* o = top-left of the window in screen coordinates measured from the top */
	CGFloat sh = NSScreen.mainScreen.frame.size.height;
	[self.win setFrame: NSMakeRect(o.x, sh - o.y - sz.height, sz.width, sz.height) display: YES animate: YES];
}
- (void)toggleDetails: (NSButton *)b {
	self.showing = !self.showing;
	if (self.showing) {
		[self resize: NSMakeSize(1000, 699) origin: NSMakePoint(280, 30)];
		self.root.frame = NSMakeRect(0, 0, 1000, 699);
		NSTextField *l = [NSTextField labelWithString: T(@"Problem Details and System Configuration")]; l.frame = NSMakeRect(100, 145, 400, 18);
		NSScrollView *sv = [[NSScrollView alloc] initWithFrame: NSMakeRect(99, 165, 881, 479)]; sv.hasVerticalScroller = YES; sv.borderType = NSBezelBorder;
		NSTextView *tv = [[NSTextView alloc] initWithFrame: NSMakeRect(0, 0, 862, 479)]; tv.editable = NO; tv.string = self.reportText ?: @""; tv.font = [NSFont userFixedPitchFontOfSize: 11]; tv.autoresizingMask = NSViewWidthSizable; sv.documentView = tv;
		NSView *box = [[PRView alloc] initWithFrame: NSMakeRect(0, 0, 1000, 699)]; box.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable; [box addSubview: l]; [box addSubview: sv]; self.detailBox = box; [self.root addSubview: box positioned: NSWindowBelow relativeTo: nil];
		[self layoutButtons: 1000 bottom: 654];
		self.details.title = T(@"Hide Details");
	} else {
		[self.detailBox removeFromSuperview]; self.detailBox = nil;
		[self layoutButtons: 520 bottom: 150];
		[self resize: NSMakeSize(520, 195) origin: NSMakePoint(380, 156)];
		self.root.frame = NSMakeRect(0, 0, 520, 195);
		self.details.title = T(@"Show Details");
	}
}
/* the three buttons and the help button sit on the bottom row: x of OK / Reopen is right-aligned to the window width (20 from the edge) */
- (void)layoutButtons: (CGFloat)width bottom: (CGFloat)y {
	for (NSView *s in self.root.subviews) {
		if (![s isKindOfClass: [NSButton class]]) continue; NSButton *b = (NSButton *)s; NSRect f = b.frame;
		if (b == self.disclosure) continue;
		f.origin.y = y + 1;
		if (b.bezelStyle != NSBezelStyleHelpButton && b != self.details) f.origin.x = [b.title isEqualToString: T(@"OK")] ? width - 239 : width - 124;
		b.frame = f;
	}
}
- (void)toggleComments: (NSButton *)b {   /* not measured on the Mac: a comments field below the triangle row; the text is not stored anywhere */
	self.comments = !self.comments;
	if (self.comments && !self.showing) {
		NSScrollView *sv = [[NSScrollView alloc] initWithFrame: NSMakeRect(98, 145, 403, 60)]; sv.borderType = NSBezelBorder; sv.hasVerticalScroller = YES;
		NSTextView *tv = [[NSTextView alloc] initWithFrame: NSMakeRect(0, 0, 400, 60)]; sv.documentView = tv; self.commentsBox = sv; [self.root addSubview: sv];
		[self resize: NSMakeSize(520, 265) origin: NSMakePoint(380, 156)]; self.root.frame = NSMakeRect(0, 0, 520, 265); [self layoutButtons: 520 bottom: 220];
	} else if (!self.comments && self.commentsBox) {
		[self.commentsBox removeFromSuperview]; self.commentsBox = nil; [self layoutButtons: 520 bottom: 150];
		[self resize: NSMakeSize(520, 195) origin: NSMakePoint(380, 156)]; self.root.frame = NSMakeRect(0, 0, 520, 195);
	}
}
- (BOOL)applicationShouldTerminateAfterLastWindowClosed: (NSApplication *)a { return YES; }
@end

int main(int argc, const char *argv[]) {
	@autoreleasepool {
		NSApplication *app = NSApplication.sharedApplication; app.activationPolicy = NSApplicationActivationPolicyAccessory;
		PR *d = [PR new]; app.delegate = d; [app run];
	}
	return 0;
}
