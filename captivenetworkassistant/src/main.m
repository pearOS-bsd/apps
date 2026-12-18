/* Captive Network Assistant (com.apple.CaptiveNetworkAssistant): the sign-in window of a captive Wi-Fi portal.
 * LAYOUT MEASURED FROM THE BUNDLE (Mac VM, macOS 26.7.2, 2026-12-18): the window is the nib CNAWindowController of the Mac's own bundle, loaded at run time
 * (common/SystemNib.h): window 515 x 302 (titled, closable), content 515 x 270 with a bar 37 high at the bottom: Cancel (82 x 32 at the right), a segmented
 * control 49 x 24 (previous / next page), a progress indicator, the lock button 11 x 11 and the address field 304 x 17; the page fills the area above the bar
 * (not in the nib: the Mac's code adds a web view; here a WKWebView).  Texts from Localizable.loctable: JOIN_SSID "Join “%@”", JOIN_GENERIC "Join
 * Network", MSG_INVALID_CAPTIVE_NETWORK, INFO_INVALID_LINK, INFO_LOAD_FAILURE, PREV_TOOLTIP, NEXT_TOOLTIP, LOCK_TOOLTIP.
 * NOT measured: the window title the Mac sets (the nib has none; JOIN_SSID / JOIN_GENERIC is a guess), when the lock is shown, certificate alerts, the
 * configd request that starts the program (started by `open` it raised no window).  Where the bundle is missing a plain window is drawn (layout NOT the original's).
 * The portal address is the first argument (http or https); --ssid NAME titles the window "Join “NAME”".
 * UPDATE 2026-12-19: the window is built from OUR layout/CNAWindowController.json (common/PearLayout.h), the texts come from OUR Resources/en.lproj; the Mac's nib and loctable
 * are read only with PEAR_APPLE_RESOURCES=1 (dev comparison).  See README.md.
 * Written for pearOS, BSD-2-Clause. */
#import <Cocoa/Cocoa.h>
#import <WebKit/WebKit.h>
#import "SystemBundle.h"
#import "SystemNib.h"
#import "PearLayout.h"

static NSString *const kApp = @"/System/Library/CoreServices/Captive Network Assistant.app";
static NSString *T(NSString *k, NSString *fb) { return PearBundleString(kApp, @"Localizable", k, fb); }

@interface CNA : NSObject <NSApplicationDelegate, WKNavigationDelegate>
@property (strong) NSWindow *win; @property (strong) WKWebView *web; @property (strong) NSSegmentedControl *seg; @property (strong) NSProgressIndicator *spin; @property (strong) NSTextField *addr; @property (strong) NSButton *lock; @property (nonatomic) BOOL ownLayout;
@end
@implementation CNA
/* the address is centred in the bar, as wide as its text, with the lock 11 points to its left (the nib's constraints: address centerX = bar centerX, address leading = lock trailing + 2) */
- (void)setAddress: (NSString *)s {
	self.addr.stringValue = s ?: @""; if (!self.ownLayout) return;
	NSRect f = self.addr.frame; CGFloat bw = NSWidth(self.addr.superview.bounds), w = ceil([self.addr.cell cellSizeForBounds: NSMakeRect(0, 0, 10000, f.size.height)].width);
	f.size.width = w; f.size.height = 16; f.origin.x = round((bw - w) / 2); self.addr.frame = f;
	NSRect l = self.lock.frame; l.origin.x = f.origin.x - l.size.width; self.lock.frame = l;
}
- (void)applicationDidFinishLaunching: (NSNotification *)n {
	NSArray *a = NSProcessInfo.processInfo.arguments; NSString *url = nil, *ssid = nil;
	for (NSUInteger i = 1; i < a.count; i++) { if ([a[i] isEqual: @"--ssid"] && i + 1 < a.count) ssid = a[++i]; else if (![a[i] hasPrefix: @"-"]) url = a[i]; }
	NSURL *u = url ? [NSURL URLWithString: url] : nil;
	if (!u || !([u.scheme isEqual: @"http"] || [u.scheme isEqual: @"https"])) {
		NSAlert *al = [NSAlert new]; al.messageText = T(@"MSG_INVALID_CAPTIVE_NETWORK", @"Unable to open the website of the captive network."); al.informativeText = T(@"INFO_INVALID_LINK", @"An HTTP or HTTPS URL is required.");
		[al addButtonWithTitle: T(@"OK", @"OK")]; [NSApp activateIgnoringOtherApps: YES]; [al runModal]; exit(1);
	}
	NSWindow *w = PearAppleResources() ? PearNibWindow(PearSystemNib(kApp, @"CNAWindowController"), 0) : nil; NSView *bar = nil; CGFloat barH = 40; BOOL own = NO;
	if (!w) {   /* OUR window from layout/CNAWindowController.json: the bar 40 high at the bottom of a 515 x 270 content */
		w = PearLayoutWindow(PearLayoutLoad(@"CNAWindowController"), @"main", nil); own = YES;
		if (!w) { fprintf(stderr, "Captive Network Assistant: layout/CNAWindowController.json not found\n"); exit(3); }
	}
	{
		PearWalk(w.contentView, ^(NSView *v) { if (!bar && v != w.contentView && NSMinY(v.frame) == 0 && NSWidth(v.frame) == NSWidth(w.contentView.frame) && NSHeight(v.frame) < 60) { } });
		for (NSView *s in w.contentView.subviews) if (NSMinY(s.frame) == 0 && NSHeight(s.frame) < 60) bar = s;
		NSButton *cancel = PearFind(w.contentView, [NSButton class], @"Cancel"); cancel.target = self; cancel.action = @selector(quit:);
		self.seg = PearFind(w.contentView, [NSSegmentedControl class], nil); self.seg.target = self; self.seg.action = @selector(nav:);
		self.spin = PearFind(w.contentView, [NSProgressIndicator class], nil); self.addr = PearFind(w.contentView, [NSTextField class], nil);
		self.addr.editable = NO; self.ownLayout = own; self.lock = PearFind(w.contentView, [NSButton class], @""); [self setAddress: u.host];
		barH = bar ? NSHeight(bar.frame) : 40;
	}
	if (own) fprintf(stderr, "Captive Network Assistant: layout=own\n");
	self.win = w; w.releasedWhenClosed = NO; [w center];
	w.title = ssid ? [NSString stringWithFormat: T(@"JOIN_SSID", @"Join “%@”"), ssid] : T(@"JOIN_GENERIC", @"Join Network");
	NSView *c = w.contentView;
	WKWebViewConfiguration *cfg = [WKWebViewConfiguration new]; cfg.websiteDataStore = [WKWebsiteDataStore nonPersistentDataStore];
	self.web = [[WKWebView alloc] initWithFrame: NSMakeRect(0, barH, NSWidth(c.frame), NSHeight(c.frame) - barH) configuration: cfg]; self.web.navigationDelegate = self; self.web.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable;
	[c addSubview: self.web positioned: NSWindowBelow relativeTo: nil];
	[self.spin startAnimation: nil];
	[self.web loadRequest: [NSURLRequest requestWithURL: u]];
	[w makeKeyAndOrderFront: nil]; [NSApp activateIgnoringOtherApps: YES]; PearDumpTree(w);
}
- (void)nav: (NSSegmentedControl *)s { if (s.selectedSegment == 0) [self.web goBack]; else [self.web goForward]; }
- (void)webView: (WKWebView *)v didFinishNavigation: (WKNavigation *)n { [self.spin stopAnimation: nil]; [self.seg setEnabled: v.canGoBack forSegment: 0]; [self.seg setEnabled: v.canGoForward forSegment: 1]; [self setAddress: v.URL.host]; }
- (void)webView: (WKWebView *)v didStartProvisionalNavigation: (WKNavigation *)n { [self.spin startAnimation: nil]; }
- (void)webView: (WKWebView *)v didFailProvisionalNavigation: (WKNavigation *)n withError: (NSError *)e {
	[self.spin stopAnimation: nil];
	NSAlert *al = [NSAlert new]; al.messageText = T(@"INFO_LOAD_FAILURE", @"The webpage couldn’t be loaded."); al.informativeText = e.localizedDescription; [al addButtonWithTitle: T(@"OK", @"OK")]; [al beginSheetModalForWindow: self.win completionHandler: nil];
}
- (void)quit: (id)s { [NSApp terminate: nil]; }
- (BOOL)applicationShouldTerminateAfterLastWindowClosed: (NSApplication *)a { return YES; }
@end

int main(int argc, const char *argv[]) {
	@autoreleasepool { NSApplication *app = NSApplication.sharedApplication; app.activationPolicy = NSApplicationActivationPolicyAccessory; CNA *d = [CNA new]; app.delegate = d; [app run]; }
	return 0;
}
