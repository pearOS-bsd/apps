/* PickTime Player (our QuickTime Player, bundle id com.apple.QuickTimePlayerX, executable "QuickTime Player" so Mac programs find it): a document window
 * per movie or sound with AVKit's floating controller, File menu with Open File, Open Location, Open Recent, Trim, Export As; the recordings are stubs
 * (no camera, microphone or screen-capture daemon).  See docs/development/apps/quicktimeplayer.md. */
#import <Cocoa/Cocoa.h>
#import <AVFoundation/AVFoundation.h>
#import <AVKit/AVKit.h>

@interface MovieWindowController : NSWindowController <NSWindowDelegate>
@property (strong) AVPlayerView *view; @property (strong) AVPlayer *player; @property (strong) NSURL *url; @property (strong) id endObserver;
- (instancetype)initWithURL: (NSURL *)u;
@end
@implementation MovieWindowController
- (instancetype)initWithURL: (NSURL *)u {
	NSWindow *w = [[NSWindow alloc] initWithContentRect: NSMakeRect(0, 0, 640, 360) styleMask: NSWindowStyleMaskTitled | NSWindowStyleMaskClosable | NSWindowStyleMaskMiniaturizable | NSWindowStyleMaskResizable | NSWindowStyleMaskFullSizeContentView backing: NSBackingStoreBuffered defer: NO];
	if ((self = [super initWithWindow: w])) {
		self.url = u; w.titleVisibility = NSWindowTitleHidden; w.titlebarAppearsTransparent = YES; w.movableByWindowBackground = YES; w.releasedWhenClosed = NO; w.delegate = self; w.restorable = NO;
		w.title = u.lastPathComponent; w.representedURL = u; w.backgroundColor = NSColor.blackColor; w.minSize = NSMakeSize(320, 120);
		AVURLAsset *a = [AVURLAsset URLAssetWithURL: u options: nil]; AVPlayerItem *item = [AVPlayerItem playerItemWithAsset: a]; self.player = [AVPlayer playerWithPlayerItem: item];
		self.view = [[AVPlayerView alloc] initWithFrame: [w.contentView bounds]]; self.view.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable; self.view.player = self.player;
		self.view.controlsStyle = AVPlayerViewControlsStyleFloating; self.view.showsFullScreenToggleButton = YES; self.view.allowsPictureInPicturePlayback = NO; [w.contentView addSubview: self.view];
		[a loadValuesAsynchronouslyForKeys: @[@"tracks", @"duration"] completionHandler: ^{ dispatch_async(dispatch_get_main_queue(), ^{ [self fitToVideo: a]; [self.player play]; }); }];
	}
	return self;
}
- (void)fitToVideo: (AVAsset *)a {
	NSArray *v = [a tracksWithMediaType: AVMediaTypeVideo]; NSSize s = NSMakeSize(480, 120);                    /* sound: a short bar, as the original */
	if (v.count) { CGSize n = [v[0] naturalSize]; CGAffineTransform t = [v[0] preferredTransform]; n = CGSizeApplyAffineTransform(n, t); s = NSMakeSize(fabs(n.width), fabs(n.height)); NSSize max = NSScreen.mainScreen.visibleFrame.size; CGFloat k = MIN(1, MIN((max.width * .8) / s.width, (max.height * .8) / s.height)); s = NSMakeSize(round(s.width * k), round(s.height * k)); }
	NSRect f = [self.window frameRectForContentRect: NSMakeRect(0, 0, s.width, s.height)]; NSRect cur = self.window.frame; f.origin = NSMakePoint(cur.origin.x, cur.origin.y + cur.size.height - f.size.height); [self.window setFrame: f display: YES]; [self.window center];
}
- (void)windowWillClose: (NSNotification *)n { [self.player pause]; self.player = nil; self.view.player = nil; [NSApp.delegate performSelector: @selector(forget:) withObject: self]; }
@end

@interface PTApp : NSObject <NSApplicationDelegate, NSMenuItemValidation>
@property (strong) NSMutableArray<MovieWindowController *> *wins; @property (strong) NSMutableArray<NSURL *> *pending;
@end
@implementation PTApp
- (void)forget: (id)w { [self.wins removeObject: w]; }
- (MovieWindowController *)front { for (NSWindow *w in NSApp.orderedWindows) for (MovieWindowController *c in self.wins) if (c.window == w) return c; return nil; }
- (void)openURL: (NSURL *)u {
	if (!self.wins) self.wins = [NSMutableArray array]; MovieWindowController *c = [[MovieWindowController alloc] initWithURL: u]; [self.wins addObject: c]; [c showWindow: nil]; [NSDocumentController.sharedDocumentController noteNewRecentDocumentURL: u];
}
- (void)applicationDidFinishLaunching: (NSNotification *)n {
	[self buildMenus]; for (NSURL *u in self.pending) [self openURL: u]; self.pending = nil;
	if (!self.wins.count) [self openFile: nil]; [NSApp activateIgnoringOtherApps: YES];
}
- (void)application: (NSApplication *)a openURLs: (NSArray<NSURL *> *)us { if (!self.wins && !NSApp.running) { self.pending = [us mutableCopy]; return; } for (NSURL *u in us) [self openURL: u]; }
- (BOOL)application: (NSApplication *)a openFile: (NSString *)f { NSURL *u = [NSURL fileURLWithPath: f]; if (NSApp.running) [self openURL: u]; else { if (!self.pending) self.pending = [NSMutableArray array]; [self.pending addObject: u]; } return YES; }
- (BOOL)applicationOpenUntitledFile: (NSApplication *)a { return NO; }
- (BOOL)applicationShouldHandleReopen: (NSApplication *)a hasVisibleWindows: (BOOL)f { if (!f) [self openFile: nil]; return YES; }
- (void)openFile: (id)s {
	NSOpenPanel *o = [NSOpenPanel openPanel]; o.allowedContentTypes = @[UTTypeMovie, UTTypeAudio, UTTypeAudiovisualContent]; o.allowsMultipleSelection = YES;
	if ([o runModal] == NSModalResponseOK) for (NSURL *u in o.URLs) [self openURL: u];
}
- (void)openLocation: (id)s {
	NSAlert *a = [NSAlert new]; a.messageText = @"Open Location"; a.informativeText = @"Enter the URL of a movie or sound."; NSTextField *t = [[NSTextField alloc] initWithFrame: NSMakeRect(0, 0, 320, 24)]; a.accessoryView = t; [a addButtonWithTitle: @"Open"]; [a addButtonWithTitle: @"Cancel"];
	if ([a runModal] == NSAlertFirstButtonReturn) { NSURL *u = [NSURL URLWithString: t.stringValue]; if (u.scheme) [self openURL: u]; else NSBeep(); }
}
- (void)recent: (NSMenuItem *)i { [self openURL: i.representedObject]; }
- (void)clearRecent: (id)s { [NSDocumentController.sharedDocumentController clearRecentDocuments: nil]; }
- (void)menuNeedsUpdate: (NSMenu *)m {
	[m removeAllItems]; for (NSURL *u in NSDocumentController.sharedDocumentController.recentDocumentURLs) { NSMenuItem *i = [m addItemWithTitle: u.lastPathComponent action: @selector(recent:) keyEquivalent: @""]; i.target = self; i.representedObject = u; }
	if (m.numberOfItems) [m addItem: NSMenuItem.separatorItem]; [m addItemWithTitle: @"Clear Menu" action: @selector(clearRecent:) keyEquivalent: @""].target = self;
}
- (void)trim: (id)s { MovieWindowController *c = [self front]; if (c.view.canBeginTrimming) [c.view beginTrimmingWithCompletionHandler: nil]; }
- (void)exportAs: (id)s {
	MovieWindowController *c = [self front]; if (!c) return; NSSavePanel *p = [NSSavePanel savePanel]; p.allowedContentTypes = @[UTTypeQuickTimeMovie]; p.nameFieldStringValue = [[c.url.lastPathComponent stringByDeletingPathExtension] stringByAppendingString: @".mov"];
	if ([p runModal] != NSModalResponseOK) return; AVAssetExportSession *e = [AVAssetExportSession exportSessionWithAsset: c.player.currentItem.asset presetName: AVAssetExportPresetPassthrough]; e.outputURL = p.URL; e.outputFileType = AVFileTypeQuickTimeMovie;
	if (CMTIME_IS_VALID(c.player.currentItem.reversePlaybackEndTime) && CMTimeGetSeconds(c.player.currentItem.forwardPlaybackEndTime) > 0) e.timeRange = CMTimeRangeFromTimeToTime(c.player.currentItem.reversePlaybackEndTime, c.player.currentItem.forwardPlaybackEndTime);
	[e exportAsynchronouslyWithCompletionHandler: ^{ if (e.status != AVAssetExportSessionStatusCompleted) NSLog(@"export failed: %@", e.error); }];
}
- (void)floatOnTop: (NSMenuItem *)i { MovieWindowController *c = [self front]; c.window.level = c.window.level == NSFloatingWindowLevel ? NSNormalWindowLevel : NSFloatingWindowLevel; }
- (void)actualSize: (id)s { MovieWindowController *c = [self front]; NSArray *v = [c.player.currentItem.asset tracksWithMediaType: AVMediaTypeVideo]; if (!v.count) return; CGSize n = [v[0] naturalSize]; [c.window setContentSize: NSMakeSize(n.width, n.height)]; }
- (void)closeAll: (id)s { for (MovieWindowController *c in [self.wins copy]) [c.window close]; }
- (void)rotateStub: (id)s { NSBeep(); }
- (void)recordingStub: (id)s { NSAlert *a = [NSAlert new]; a.messageText = @"Recording is not available"; a.informativeText = @"pearOS has no camera, microphone or screen-recording service for this program yet."; [a runModal]; }
- (BOOL)validateMenuItem: (NSMenuItem *)i {
	MovieWindowController *c = [self front];
	if (i.action == @selector(rotateStub:)) return NO; if (i.action == @selector(trim:)) return c.view.canBeginTrimming; if (i.action == @selector(exportAs:) || i.action == @selector(actualSize:)) return c != nil; if (i.action == @selector(floatOnTop:)) { i.state = c.window.level == NSFloatingWindowLevel; return c != nil; }
	return YES;
}
- (void)buildMenus {
	NSMenu *bar = [NSMenu new]; NSApp.mainMenu = bar;
	#define ITEM(menu, title, sel, key, tgt) ({ NSMenuItem *_i = [menu addItemWithTitle: title action: sel keyEquivalent: key]; _i.target = tgt; _i; })
	NSMenu *app = [self sub: @"QuickTime Player" of: bar]; ITEM(app, @"About QuickTime Player", @selector(orderFrontStandardAboutPanel:), @"", NSApp); [app addItem: NSMenuItem.separatorItem];
	NSMenu *sv = [NSMenu new]; ITEM(app, @"Services", nil, @"", nil).submenu = sv; NSApp.servicesMenu = sv; [app addItem: NSMenuItem.separatorItem];
	ITEM(app, @"Hide QuickTime Player", @selector(hide:), @"h", NSApp); ITEM(app, @"Hide Others", @selector(hideOtherApplications:), @"h", NSApp).keyEquivalentModifierMask = NSEventModifierFlagCommand | NSEventModifierFlagOption; ITEM(app, @"Show All", @selector(unhideAllApplications:), @"", NSApp);
	[app addItem: NSMenuItem.separatorItem]; ITEM(app, @"Quit QuickTime Player", @selector(terminate:), @"q", NSApp);
	NSMenu *f = [self sub: @"File" of: bar];
	ITEM(f, @"New Movie Recording", @selector(recordingStub:), @"n", self).keyEquivalentModifierMask = NSEventModifierFlagCommand | NSEventModifierFlagOption; ITEM(f, @"New Audio Recording", @selector(recordingStub:), @"n", self).keyEquivalentModifierMask = NSEventModifierFlagCommand | NSEventModifierFlagOption | NSEventModifierFlagControl; ITEM(f, @"New Screen Recording", @selector(recordingStub:), @"n", self).keyEquivalentModifierMask = NSEventModifierFlagCommand | NSEventModifierFlagControl; [f addItem: NSMenuItem.separatorItem];
	ITEM(f, @"Open File…", @selector(openFile:), @"o", self); ITEM(f, @"Open Location…", @selector(openLocation:), @"l", self); ITEM(f, @"Open Image Sequence…", @selector(recordingStub:), @"", self); NSMenu *rc = [NSMenu new]; rc.delegate = (id)self; ITEM(f, @"Open Recent", nil, @"", nil).submenu = rc; [f addItem: NSMenuItem.separatorItem];
	ITEM(f, @"Close", @selector(performClose:), @"w", nil); ITEM(f, @"Close All", @selector(closeAll:), @"w", self).keyEquivalentModifierMask = NSEventModifierFlagCommand | NSEventModifierFlagOption; ITEM(f, @"Export As…", @selector(exportAs:), @"s", self).keyEquivalentModifierMask = NSEventModifierFlagCommand | NSEventModifierFlagShift;
	NSMenu *e = [self sub: @"Edit" of: bar]; ITEM(e, @"Rotate Left", @selector(rotateStub:), @"l", self); ITEM(e, @"Rotate Right", @selector(rotateStub:), @"r", self); [e addItem: NSMenuItem.separatorItem]; ITEM(e, @"Trim…", @selector(trim:), @"t", self); [e addItem: NSMenuItem.separatorItem]; ITEM(e, @"Copy", @selector(copy:), @"c", nil); ITEM(e, @"Select All", @selector(selectAll:), @"a", nil);
	NSMenu *v = [self sub: @"View" of: bar]; ITEM(v, @"Float on Top", @selector(floatOnTop:), @"f", self); ITEM(v, @"Actual Size", @selector(actualSize:), @"1", self); ITEM(v, @"Enter Full Screen", @selector(toggleFullScreen:), @"f", nil).keyEquivalentModifierMask = NSEventModifierFlagCommand | NSEventModifierFlagControl;
	NSMenu *w = [self sub: @"Window" of: bar]; ITEM(w, @"Minimize", @selector(performMiniaturize:), @"m", nil); ITEM(w, @"Zoom", @selector(performZoom:), @"", nil); NSApp.windowsMenu = w;
	NSMenu *h = [self sub: @"Help" of: bar]; NSApp.helpMenu = h; ITEM(h, @"QuickTime Player Help", @selector(showHelp:), @"?", NSApp);
}
- (NSMenu *)sub: (NSString *)t of: (NSMenu *)bar { NSMenuItem *i = [bar addItemWithTitle: t action: nil keyEquivalent: @""]; NSMenu *m = [[NSMenu alloc] initWithTitle: t]; i.submenu = m; return m; }
@end
int main(int argc, const char **argv) { @autoreleasepool { NSApplication *a = NSApplication.sharedApplication; a.activationPolicy = NSApplicationActivationPolicyRegular; PTApp *d = [PTApp new]; a.delegate = d; [a run]; } return 0; }
