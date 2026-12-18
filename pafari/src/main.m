/* Pafari: our own browser, the window, menus and settings of Safari 26 (com.apple.Safari 26.6.2), page view WKWebView.
 * main.m: the application object, the menu bar (from Menus.h, the text read from the original with the accessibility API, Safari renamed Pafari),
 * preferences domain, session restore, URL and file opening.  Written for pearOS, BSD-2-Clause; see README.md for what was measured and what is not done. */
#import "Pafari.h"
#import "../../common/SafeSymbol.h"
#import "../../common/MenuSpec.h"
#import "Menus.h"

NSImage *PSym(NSString *name, NSString *desc) { return [NSImage pearSymbol: name accessibilityDescription: desc]; }

/* Safari's own domain: com.apple.Safari.  A build with another bundle id (APP_ID, needed on a Mac, where LaunchServices refuses Apple's ids) reads and writes the same domain. */
NSUserDefaults *PPrefs(void) {
	static NSUserDefaults *d; static dispatch_once_t o;
	dispatch_once(&o, ^{ d = [NSBundle.mainBundle.bundleIdentifier isEqual: @"com.apple.Safari"] ? NSUserDefaults.standardUserDefaults : [[NSUserDefaults alloc] initWithSuiteName: @"com.apple.Safari"]; });
	return d;
}

@interface PApp : NSObject <NSApplicationDelegate, NSMenuItemValidation>
@end

@implementation PApp
- (PBrowser *)front { return PBrowser.active; }
- (PBrowser *)ensureWindow { PBrowser *b = [self front]; if (!b) { b = [self openWindowPrivate: NO url: nil]; } return b; }
- (PBrowser *)openWindowPrivate: (BOOL)priv url: (NSURL *)url {
	PBrowser *b = [[PBrowser alloc] initPrivate: priv]; [b newTab: url select: YES]; [b.window makeKeyAndOrderFront: nil]; return b;
}
- (NSURL *)homeURL { NSString *h = [PPrefs() stringForKey: PKeyHomePage]; return h.length ? [NSURL URLWithString: h] : [NSURL URLWithString: @"https://www.apple.com/startpage/"]; }
/* what a new window / new tab shows: 0 Start Page (also Safari 26's default when the preference is absent) */
- (NSURL *)urlForBehavior: (NSString *)key {
	NSInteger v = [PPrefs() objectForKey: key] ? [PPrefs() integerForKey: key] : 4;
	if (v == 0) return [self homeURL];
	if (v == 1) return [NSURL URLWithString: @"about:blank"];
	return nil;     /* the Start Page (and the cases that need a page already open) */
}
- (void)applicationDidFinishLaunching: (NSNotification *)n {
	NSApp.mainMenu = MSBuild(kMenuSpec, @"Pafari", [self actions], self, nil);
	NSMenu *m = NSApp.mainMenu; for (NSMenuItem *i in m.itemArray) { if ([i.title isEqual: @"Window"]) NSApp.windowsMenu = i.submenu; if ([i.title isEqual: @"Help"]) NSApp.helpMenu = i.submenu; }
	for (NSMenuItem *i in m.itemArray.firstObject.submenu.itemArray) if ([i.title isEqual: @"Services"]) { i.submenu = [[NSMenu alloc] initWithTitle: @"Services"]; NSApp.servicesMenu = i.submenu; }
	[NSAppleEventManager.sharedAppleEventManager setEventHandler: self andSelector: @selector(handleGetURL:withReply:) forEventClass: kInternetEventClass andEventID: kAEGetURL];
	[PHistory.shared expire];
	if (PBrowser.all.count == 0) [self restoreOrOpen];
	[NSApp activateIgnoringOtherApps: YES];
}
- (void)restoreOrOpen {
	NSString *p = [PLibraryDir() stringByAppendingPathComponent: @"LastSession.plist"]; BOOL restore = [PPrefs() boolForKey: PKeyAlwaysRestoreSession];
	NSDictionary *s = restore ? [NSDictionary dictionaryWithContentsOfFile: p] : nil;
	if ([s[@"SessionWindows"] count]) {
		for (NSDictionary *w in s[@"SessionWindows"]) {
			PBrowser *b = [[PBrowser alloc] initPrivate: NO]; BOOL any = NO;
			for (NSDictionary *t in w[@"TabStates"]) { NSString *u = t[@"TabURL"]; [b newTab: u.length ? [NSURL URLWithString: u] : nil select: NO]; any = YES; }
			if (!any) [b newTab: nil select: YES]; [b selectTab: b.tabs[[w[@"SelectedTabIndex"] unsignedIntegerValue] < b.tabs.count ? [w[@"SelectedTabIndex"] unsignedIntegerValue] : 0]]; [b.window makeKeyAndOrderFront: nil];
		}
		return;
	}
	BOOL priv = [PPrefs() boolForKey: PKeyOpenPrivateWhenNotRestoring];
	[self openWindowPrivate: priv url: [self urlForBehavior: PKeyNewWindowBehavior]];
}
- (void)applicationWillTerminate: (NSNotification *)n {
	NSMutableArray *ws = [NSMutableArray array];
	for (PBrowser *b in PBrowser.all) { if (b.priv) continue; NSMutableArray *ts = [NSMutableArray array]; for (PTab *t in b.tabs) [ts addObject: @{@"TabURL": t.URL.absoluteString ?: @"", @"TabTitle": t.title ?: @""}]; [ws addObject: @{@"TabStates": ts, @"SelectedTabIndex": @([b.tabs indexOfObject: b.current] == NSNotFound ? 0 : [b.tabs indexOfObject: b.current])}]; }
	[@{@"SessionVersion": @"1.0", @"SessionWindows": ws} writeToFile: [PLibraryDir() stringByAppendingPathComponent: @"LastSession.plist"] atomically: YES];
}
- (BOOL)applicationShouldTerminateAfterLastWindowClosed: (NSApplication *)a { return NO; }
- (BOOL)applicationShouldHandleReopen: (NSApplication *)a hasVisibleWindows: (BOOL)f { if (!f) [self openWindowPrivate: NO url: [self urlForBehavior: PKeyNewWindowBehavior]]; return YES; }
- (void)application: (NSApplication *)a openURLs: (NSArray<NSURL *> *)urls {
	for (NSURL *u in urls) { PBrowser *b = [self front]; if (b) [b newTab: u select: YES], [b.window makeKeyAndOrderFront: nil]; else [self openWindowPrivate: NO url: u]; }
}
- (BOOL)application: (NSApplication *)a openFile: (NSString *)f { [self application: a openURLs: @[[NSURL fileURLWithPath: f]]]; return YES; }
- (void)handleGetURL: (NSAppleEventDescriptor *)e withReply: (NSAppleEventDescriptor *)r {
	NSString *s = [[e paramDescriptorForKeyword: keyDirectObject] stringValue]; NSURL *u = s ? [NSURL URLWithString: s] : nil; if (u) [self application: NSApp openURLs: @[u]];
}

#pragma mark Menu actions (title -> selector; the target is this object)
- (NSDictionary<NSString *, NSString *> *)actions {
	return @{
		@"New Window": @"newWindow:", @"New Private Window": @"newPrivateWindow:", @"New Tab": @"newTab:", @"Open File…": @"openFile:", @"Open Location…": @"openLocation:",
		@"Close Window": @"closeWindow:", @"Close Tab": @"closeTab:", @"Close All Windows": @"closeAll:", @"Settings…": @"showSettings:",
		@"Reload Page": @"reload:", @"Stop": @"stop:", @"Back": @"goBack:", @"Forward": @"goForward:", @"Home": @"goHome:", @"Show Sidebar": @"toggleSidebar:", @"Hide Sidebar": @"toggleSidebar:",
		@"Show Tab Overview": @"toggleOverview:", @"Show All Tabs": @"toggleOverview:", @"Hide Tab Overview": @"toggleOverview:",
		@"Add Bookmark…": @"addBookmark:", @"Add to Reading List": @"addToReadingList:", @"Show Bookmarks": @"showBookmarks:", @"Show Reading List": @"showReadingList:",
		@"Zoom In": @"zoomIn:", @"Zoom Out": @"zoomOut:", @"Actual Size": @"zoomReset:", @"Clear History…": @"clearHistory:", @"Select Next Tab": @"nextTab:", @"Select Previous Tab": @"previousTab:",
		@"Start Page": @"goStartPage:", @"Show Start Page": @"goStartPage:", @"Reload Page From Origin": @"reloadFromOrigin:",
		@"Make Text Bigger": @"zoomIn:", @"Make Text Smaller": @"zoomOut:", @"Show Previous Tab": @"previousTab:", @"Show Next Tab": @"nextTab:", @"Duplicate Tab": @"duplicateTab:",
		@"Close Other Tabs": @"closeOtherTabs:", @"Move Tab to New Window": @"moveTabToNewWindow:", @"Merge All Windows": @"mergeAllWindows:",
		@"Always Show Tab Bar": @"toggleTabBar:", @"Show Bookmarks Sidebar": @"showBookmarks:", @"Show Reading List Sidebar": @"showReadingList:",
		@"Show All History": @"showHistory:", @"Minimize All": @"miniaturizeAll:", @"Zoom All": @"zoomAll:", @"Add Bookmark Folder": @"addBookmarkFolder:",
		@"Reopen Last Closed Window": @"reopenClosedWindow:", @"Reopen All Windows from Last Session": @"reopenLastSession:",
	};
}
- (BOOL)validateMenuItem: (NSMenuItem *)i {
	SEL a = i.action; PBrowser *b = [self front];
	if (a == @selector(goBack:)) return b.current.webView.canGoBack; if (a == @selector(goForward:)) return b.current.webView.canGoForward;
	if (a == @selector(reload:) || a == @selector(stop:) || a == @selector(reloadFromOrigin:)) return b.current.webView != nil;
	if (a == @selector(addBookmark:) || a == @selector(addToReadingList:)) return b.current.URL != nil;
	if (a == @selector(toggleSidebar:)) { NSSplitViewController *sv = (NSSplitViewController *)b.window.contentViewController; BOOL hidden = sv.splitViewItems.firstObject.collapsed; i.title = hidden ? @"Show Sidebar" : @"Hide Sidebar"; return b != nil; }
	if (a == @selector(toggleOverview:)) return b != nil;
	return YES;
}
- (void)newWindow: (id)s { [self openWindowPrivate: NO url: [self urlForBehavior: PKeyNewWindowBehavior]]; }
- (void)newPrivateWindow: (id)s { [self openWindowPrivate: YES url: nil]; }
- (void)newTab: (id)s { PBrowser *b = [self ensureWindow]; PTab *t = [b newTab: [self urlForBehavior: PKeyNewTabBehavior] select: YES]; if (t.isStart) [b focusAddress]; }
- (void)closeTab: (id)s { PBrowser *b = [self front]; if (b.current) [b closeTab: b.current]; }
- (void)closeWindow: (id)s { [NSApp.keyWindow performClose: nil]; }
- (void)closeAll: (id)s { for (PBrowser *b in [PBrowser.all copy]) [b.window close]; }
- (void)openFile: (id)s { NSOpenPanel *o = [NSOpenPanel openPanel]; if ([o runModal] == NSModalResponseOK) [self application: NSApp openURLs: o.URLs]; }
- (void)openLocation: (id)s { [[self ensureWindow] focusAddress]; }
- (void)showSettings: (id)s { [PSettings show]; }
- (void)reload: (id)s { [[self front].current.webView reload]; }
- (void)reloadFromOrigin: (id)s { [[self front].current.webView reloadFromOrigin]; }
- (void)stop: (id)s { [[self front].current.webView stopLoading]; }
- (void)goBack: (id)s { [[self front].current.webView goBack]; }
- (void)goForward: (id)s { [[self front].current.webView goForward]; }
- (void)goHome: (id)s { PBrowser *b = [self ensureWindow]; [b loadInCurrent: [self homeURL]]; }
- (void)goStartPage: (id)s { [[self front] goStartPage]; }
- (void)toggleSidebar: (id)s { PBrowser *b = [self front]; [(NSSplitViewController *)b.window.contentViewController toggleSidebar: s]; }
- (void)toggleOverview: (id)s { [[self front] toggleOverview: s]; }
- (void)addBookmark: (id)s { PBrowser *b = [self front]; if (b.current.URL) [PBookmarks.shared addBookmark: b.current.title ?: b.current.URL.host url: b.current.URL.absoluteString toFolder: @"BookmarksBar"]; }
- (void)addToReadingList: (id)s { PBrowser *b = [self front]; if (b.current.URL) [PBookmarks.shared addToReadingList: b.current.title ?: b.current.URL.host url: b.current.URL.absoluteString]; }
- (void)showBookmarks: (id)s { [[self ensureWindow] showSidebarMode: 1]; }
- (void)showReadingList: (id)s { [[self ensureWindow] showSidebarMode: 2]; }
- (void)zoomIn: (id)s { WKWebView *w = [self front].current.webView; w.pageZoom = MIN(w.pageZoom + 0.1, 3); }
- (void)zoomOut: (id)s { WKWebView *w = [self front].current.webView; w.pageZoom = MAX(w.pageZoom - 0.1, 0.3); }
- (void)zoomReset: (id)s { [self front].current.webView.pageZoom = 1; }
- (void)clearHistory: (id)s {
	NSAlert *a = [NSAlert new]; a.messageText = @"Are you sure you want to clear history?"; a.informativeText = @"Clearing history removes the websites you visited from this Mac."; [a addButtonWithTitle: @"Clear History"]; [a addButtonWithTitle: @"Cancel"];
	if ([a runModal] == NSAlertFirstButtonReturn) [PHistory.shared clearAll];
}
- (void)duplicateTab: (id)s { PBrowser *b = [self front]; if (b.current.URL) [b newTab: b.current.URL select: YES]; }
- (void)closeOtherTabs: (id)s { PBrowser *b = [self front]; for (PTab *t in [b.tabs copy]) if (t != b.current) [b closeTab: t]; }
- (void)moveTabToNewWindow: (id)s { PBrowser *b = [self front]; if (b.tabs.count < 2 || !b.current) return; NSURL *u = b.current.URL; [b closeTab: b.current]; [self openWindowPrivate: b.priv url: u]; }
- (void)mergeAllWindows: (id)s { PBrowser *b = [self front]; for (PBrowser *o in [PBrowser.all copy]) { if (o == b || o.priv != b.priv) continue; for (PTab *t in [o.tabs copy]) [b newTab: t.URL select: NO]; [o.window close]; } }
- (void)toggleTabBar: (id)s { [PPrefs() setBool: ![PPrefs() boolForKey: @"AlwaysShowTabBar"] forKey: @"AlwaysShowTabBar"]; for (PBrowser *b in PBrowser.all) [b relayout]; }
- (void)miniaturizeAll: (id)s { for (PBrowser *b in PBrowser.all) [b.window miniaturize: nil]; }
- (void)zoomAll: (id)s { for (PBrowser *b in PBrowser.all) [b.window zoom: nil]; }
- (void)addBookmarkFolder: (id)s { }
- (void)reopenClosedWindow: (id)s { }
- (void)reopenLastSession: (id)s { [self restoreOrOpen]; }
- (void)showHistory: (id)s { [PHistoryWindow show]; }
- (void)nextTab: (id)s { PBrowser *b = [self front]; NSUInteger i = [b.tabs indexOfObject: b.current]; if (b.tabs.count) [b selectTab: b.tabs[(i + 1) % b.tabs.count]]; }
- (void)previousTab: (id)s { PBrowser *b = [self front]; NSUInteger i = [b.tabs indexOfObject: b.current]; if (b.tabs.count) [b selectTab: b.tabs[(i + b.tabs.count - 1) % b.tabs.count]]; }
@end

int main(int argc, char **argv) {
	@autoreleasepool {
		if (argc > 1 && !strcmp(argv[1], "--selftest")) {
			NSMenu *m = MSBuild(kMenuSpec, @"Pafari", @{}, nil, nil);
			printf("menus %lu, favorites %lu, library %s\n", (unsigned long)m.itemArray.count, (unsigned long)PBookmarks.shared.favorites.count, PLibraryDir().UTF8String); return 0;
		}
		NSApplication *a = NSApplication.sharedApplication; a.activationPolicy = NSApplicationActivationPolicyRegular; PApp *d = [PApp new]; a.delegate = d; [a run];
	}
	return 0;
}
