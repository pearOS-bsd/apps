/* Captive Network Assistant (com.apple.CaptiveNetworkAssistant): the sign-in window of a captive Wi-Fi portal.
 * What was measured (Mac VM, macOS 26.7.2, 2026-12-18): LSUIElement; resources only CNAWindowController.loctable and Localizable.loctable; the texts JOIN_SSID
 * "Join “%@”", JOIN_GENERIC "Join Network", CANCEL, DONE, PREV_TOOLTIP / NEXT_TOOLTIP ("Show the previous / next page"), LOCK_TOOLTIP ("Show the
 * certificate"), MSG_INVALID_CAPTIVE_NETWORK ("Unable to open the website of the captive network."), INFO_INVALID_LINK ("An HTTP or HTTPS URL is required."),
 * INFO_LOAD_FAILURE ("The webpage couldn't be loaded."), MSG_CERT_ERROR / INFO_CERT_* (certificate alerts), and a default address http://apple.com.
 * Started by `open`, it raised no window: it needs the portal address from configd, which a Mac VM without a captive network cannot give, so the WINDOW'S LAYOUT
 * WAS NOT MEASURED; the layout here is a guess (a window with the page, back / forward buttons, the lock and Cancel / Done).
 * The portal address is the first argument (http or https, else INFO_INVALID_LINK); --ssid NAME makes the title "Join “NAME”".  Cancel and Done quit.
 * Not done: certificate alerts for the page, the form-submission warning, Wi-Fi auto-fill, the configd side that starts this program.
 * Written for pearOS, BSD-2-Clause. */
#import <Cocoa/Cocoa.h>
#import <WebKit/WebKit.h>
#import "SystemBundle.h"

static NSString *T(NSString *k, NSString *fb) { return PearBundleString(@"/System/Library/CoreServices/Captive Network Assistant.app", @"Localizable", k, fb); }

@interface CNA : NSObject <NSApplicationDelegate, WKNavigationDelegate>
@property (strong) NSWindow *win; @property (strong) WKWebView *web; @property (strong) NSButton *back, *fwd;
@end
@implementation CNA
- (void)applicationDidFinishLaunching: (NSNotification *)n {
	NSArray *a = NSProcessInfo.processInfo.arguments; NSString *url = nil, *ssid = nil;
	for (NSUInteger i = 1; i < a.count; i++) { if ([a[i] isEqual: @"--ssid"] && i + 1 < a.count) ssid = a[++i]; else if (![a[i] hasPrefix: @"-"]) url = a[i]; }
	NSURL *u = url ? [NSURL URLWithString: url] : nil;
	if (!u || !([u.scheme isEqual: @"http"] || [u.scheme isEqual: @"https"])) {
		NSAlert *al = [NSAlert new]; al.messageText = T(@"MSG_INVALID_CAPTIVE_NETWORK", @"Unable to open the website of the captive network."); al.informativeText = T(@"INFO_INVALID_LINK", @"An HTTP or HTTPS URL is required.");
		[al addButtonWithTitle: T(@"OK", @"OK")]; [NSApp activateIgnoringOtherApps: YES]; [al runModal]; exit(1);
	}
	NSWindow *w = [[NSWindow alloc] initWithContentRect: NSMakeRect(0, 0, 520, 480) styleMask: NSWindowStyleMaskTitled | NSWindowStyleMaskClosable backing: NSBackingStoreBuffered defer: NO];
	self.win = w; w.releasedWhenClosed = NO; [w center];
	w.title = ssid ? [NSString stringWithFormat: T(@"JOIN_SSID", @"Join “%@”"), ssid] : T(@"JOIN_GENERIC", @"Join Network");
	NSView *c = w.contentView;
	WKWebViewConfiguration *cfg = [WKWebViewConfiguration new]; cfg.websiteDataStore = [WKWebsiteDataStore nonPersistentDataStore];
	self.web = [[WKWebView alloc] initWithFrame: NSMakeRect(0, 44, 520, 436) configuration: cfg]; self.web.navigationDelegate = self; self.web.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable; [c addSubview: self.web];
	self.back = [NSButton buttonWithImage: [NSImage imageWithSystemSymbolName: @"chevron.left" accessibilityDescription: T(@"PREV_TOOLTIP", @"Show the previous page")] target: self.web action: @selector(goBack)]; self.back.frame = NSMakeRect(12, 8, 32, 28); self.back.toolTip = T(@"PREV_TOOLTIP", @"Show the previous page");
	self.fwd = [NSButton buttonWithImage: [NSImage imageWithSystemSymbolName: @"chevron.right" accessibilityDescription: T(@"NEXT_TOOLTIP", @"Show the next page")] target: self.web action: @selector(goForward)]; self.fwd.frame = NSMakeRect(48, 8, 32, 28); self.fwd.toolTip = T(@"NEXT_TOOLTIP", @"Show the next page");
	NSButton *cancel = [NSButton buttonWithTitle: T(@"CANCEL", @"Cancel") target: self action: @selector(quit:)]; cancel.frame = NSMakeRect(300, 8, 100, 28); cancel.autoresizingMask = NSViewMinXMargin;
	NSButton *done = [NSButton buttonWithTitle: T(@"DONE", @"Done") target: self action: @selector(quit:)]; done.frame = NSMakeRect(408, 8, 100, 28); done.keyEquivalent = @"\r"; done.autoresizingMask = NSViewMinXMargin;
	for (NSView *v in @[self.back, self.fwd, cancel, done]) { v.autoresizingMask |= NSViewMaxYMargin; [c addSubview: v]; }
	self.back.enabled = NO; self.fwd.enabled = NO;
	[self.web loadRequest: [NSURLRequest requestWithURL: u]];
	[w makeKeyAndOrderFront: nil]; [NSApp activateIgnoringOtherApps: YES];
}
- (void)webView: (WKWebView *)v didFinishNavigation: (WKNavigation *)n { self.back.enabled = v.canGoBack; self.fwd.enabled = v.canGoForward; }
- (void)webView: (WKWebView *)v didFailProvisionalNavigation: (WKNavigation *)n withError: (NSError *)e {
	NSAlert *al = [NSAlert new]; al.messageText = T(@"INFO_LOAD_FAILURE", @"The webpage couldn’t be loaded."); al.informativeText = e.localizedDescription; [al addButtonWithTitle: T(@"OK", @"OK")]; [al beginSheetModalForWindow: self.win completionHandler: nil];
}
- (void)quit: (id)s { [NSApp terminate: nil]; }
- (BOOL)applicationShouldTerminateAfterLastWindowClosed: (NSApplication *)a { return YES; }
@end

int main(int argc, const char *argv[]) {
	@autoreleasepool { NSApplication *app = NSApplication.sharedApplication; app.activationPolicy = NSApplicationActivationPolicyAccessory; CNA *d = [CNA new]; app.delegate = d; [app run]; }
	return 0;
}
