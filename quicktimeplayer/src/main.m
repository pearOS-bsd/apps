/* PickTime Player (our QuickTime Player, bundle id com.apple.QuickTimePlayerX, executable "QuickTime Player" so Mac programs find it): a document window
 * per movie or sound with AVKit's floating controller, File menu with Open File, Open Location, Open Recent, Trim, Export As; the recordings are stubs
 * (no camera, microphone or screen-capture daemon).  See docs/development/apps/quicktimeplayer.md. */
#import <Cocoa/Cocoa.h>
#import <AVFoundation/AVFoundation.h>
#import <AVKit/AVKit.h>
#import "../../common/MenuSpec.h"
#import "MenuSpecData.h"

@interface MovieWindowController : NSWindowController <NSWindowDelegate>
@property (strong) AVPlayerView *view; @property (strong) AVPlayer *player; @property (strong) NSURL *url; @property (strong) id endObserver;
- (instancetype)initWithURL: (NSURL *)u;
@end
@implementation MovieWindowController
- (instancetype)initWithURL: (NSURL *)u {
	NSWindow *w = [[NSWindow alloc] initWithContentRect: NSMakeRect(0, 0, 640, 360) styleMask: NSWindowStyleMaskTitled | NSWindowStyleMaskClosable | NSWindowStyleMaskMiniaturizable | NSWindowStyleMaskResizable backing: NSBackingStoreBuffered defer: NO];
	if ((self = [super initWithWindow: w])) {
		self.url = u; w.movableByWindowBackground = YES; w.releasedWhenClosed = NO; w.delegate = self; w.restorable = NO;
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
	if (v.count) { CGSize n = [v[0] naturalSize]; CGAffineTransform t = [v[0] preferredTransform]; n = CGSizeApplyAffineTransform(n, t); s = NSMakeSize(fabs(n.width), fabs(n.height)); NSSize max = NSScreen.mainScreen.visibleFrame.size; s = NSMakeSize(MIN(s.width, max.width - 160), MIN(s.height, max.height - 32)); }      /* the original on a 1280 x 800 screen: a 1280 x 800 movie opens in a window of 1120 x 699 at 50,30 (measured on the Mac VM); the player letterboxes the picture */
	NSRect f = [self.window frameRectForContentRect: NSMakeRect(0, 0, s.width, s.height)]; NSRect cur = self.window.frame; NSRect vf = NSScreen.mainScreen.visibleFrame; (void)cur; f.origin = NSMakePoint(vf.origin.x + 50, NSMaxY(vf) - f.size.height); [self.window setFrame: f display: YES];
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
	NSLog(@"open %@", u);
	if (!self.wins) self.wins = [NSMutableArray array]; MovieWindowController *c = [[MovieWindowController alloc] initWithURL: u]; [self.wins addObject: c]; [c showWindow: nil]; [NSDocumentController.sharedDocumentController noteNewRecentDocumentURL: u];
}
- (void)applicationDidFinishLaunching: (NSNotification *)n {
	[self buildMenus]; for (NSURL *u in self.pending) [self openURL: u]; self.pending = nil;
	[NSApp activateIgnoringOtherApps: YES];
	dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.7 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ if (!self.wins.count) [self openFile: nil]; });      /* the document the system hands over arrives just after launch: the Open panel only when none came */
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
	MovieWindowController *c = [self front]; if (!c) return; NSSavePanel *p = [NSSavePanel savePanel]; /* the original's Export As items: 4K…, 1080p…, 720p…, 480p…, Audio Only… (measured on the Mac VM); the sender's title chooses the preset */
	NSString *t = [s isKindOfClass: NSMenuItem.class] ? [(NSMenuItem *)s title] : @""; BOOL audio = [t hasPrefix: @"Audio"];
	NSString *preset = [t hasPrefix: @"4K"] ? AVAssetExportPreset3840x2160 : [t hasPrefix: @"1080p"] ? AVAssetExportPreset1920x1080 : [t hasPrefix: @"720p"] ? AVAssetExportPreset1280x720 : [t hasPrefix: @"480p"] ? AVAssetExportPreset640x480 : audio ? AVAssetExportPresetAppleM4A : AVAssetExportPresetPassthrough;
	p.allowedContentTypes = @[audio ? UTTypeMPEG4Audio : UTTypeQuickTimeMovie]; p.nameFieldStringValue = [[c.url.lastPathComponent stringByDeletingPathExtension] stringByAppendingString: audio ? @".m4a" : @".mov"];
	if ([p runModal] != NSModalResponseOK) return; AVAssetExportSession *e = [AVAssetExportSession exportSessionWithAsset: c.player.currentItem.asset presetName: preset]; e.outputURL = p.URL; e.outputFileType = audio ? AVFileTypeAppleM4A : AVFileTypeQuickTimeMovie;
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
	if (i.action == @selector(exportAs:) && c) { AVAsset *as = c.player.currentItem.asset; NSArray *v = [as tracksWithMediaType: AVMediaTypeVideo];      /* as the original: Audio Only needs a sound track, 4K a picture of 2160 lines */
		if ([i.title hasPrefix: @"Audio"]) return [as tracksWithMediaType: AVMediaTypeAudio].count > 0; if ([i.title hasPrefix: @"4K"]) return v.count && [v[0] naturalSize].height >= 2160; }
	if (i.action == @selector(rotateStub:)) return NO; if (i.action == @selector(trim:)) return c.view.canBeginTrimming; if (i.action == @selector(exportAs:) || i.action == @selector(actualSize:)) return c != nil; if (i.action == @selector(floatOnTop:)) { i.state = c.window.level == NSFloatingWindowLevel; return c != nil; }
	return YES;
}
- (void)buildMenus {
	/* the menu tree of the original with a movie open (read on the Mac VM, MenuSpecData.h); what this program does is bound to its actions, the rest stays greyed */
	NSMenu *bar = MSBuild(kMenuSpec, @"QuickTime Player", @{ @"Open File…": @"openFile:", @"Open Location…": @"openLocation:", @"New Movie Recording": @"recordingStub:", @"New Audio Recording": @"recordingStub:", @"New Screen Recording": @"recordingStub:", @"Open Image Sequence…": @"recordingStub:", @"Close All": @"closeAll:", @"Trim…": @"trim:", @"Float on Top": @"floatOnTop:", @"Actual Size": @"actualSize:", @"Natural Size": @"actualSize:",
		@"4K…": @"exportAs:", @"1080p…": @"exportAs:", @"720p…": @"exportAs:", @"480p…": @"exportAs:", @"Audio Only…": @"exportAs:" }, self, @{});
	NSApp.mainMenu = bar;
	for (NSMenuItem *mi in bar.itemArray) {
		if (mi == bar.itemArray.firstObject) for (NSMenuItem *x in mi.submenu.itemArray) if ([x.title isEqual: @"Services"]) { NSMenu *sv = [[NSMenu alloc] initWithTitle: @"Services"]; x.submenu = sv; NSApp.servicesMenu = sv; }
		if ([mi.title isEqual: @"File"]) for (NSMenuItem *x in mi.submenu.itemArray) if ([x.title isEqual: @"Open Recent"]) { NSMenu *rc = [[NSMenu alloc] initWithTitle: @"Open Recent"]; rc.delegate = (id)self; x.submenu = rc; }
		if ([mi.title isEqual: @"Window"]) NSApp.windowsMenu = mi.submenu; if ([mi.title isEqual: @"Help"]) NSApp.helpMenu = mi.submenu;
	}
}
@end
int main(int argc, const char **argv) { @autoreleasepool { NSApplication *a = NSApplication.sharedApplication; a.activationPolicy = NSApplicationActivationPolicyRegular; PTApp *d = [PTApp new]; a.delegate = d; [a run]; } return 0; }
