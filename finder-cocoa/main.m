/* Finder (Cocoa).  One Objective-C source on the real AppKit, for pearOS (a Mach-O on the Mac's frameworks) and for macOS, to be put next to the real Finder and compared;
 * docs/development/FINDER-REPLACEMENT.md.  This file: the application, its delegate and the menu commands.  The desktop is FCDesktop.m, the menus FCMenu.m, file operations FCFileOps.m. */
#include <mach/mach_time.h>
#import "FCCommon.h"
#import "FCBrowser.h"
#import "FCViewOptions.h"
#import "FCVirtual.h"
#import <objc/message.h>
#include <dlfcn.h>
#include <sys/ucontext.h>
#include <signal.h>
#include <fcntl.h>
#include <unistd.h>
NSView *FCTagsRowView(void); void FCShowGetInfo(NSString *path); void FCShowQuickLook(NSString *path); void FCShowSettings(void);

static FCController *gShared;
@interface NSApplication (FCServices)
- (void)registerServicesMenuSendTypes:(NSArray *)sendTypes returnTypes:(NSArray *)returnTypes;       /* public AppKit API, missing from the open header tree */
@end

#ifdef FC_OPEN_HEADERS
/* the header tree of the FreeBSD build has no Apple events classes; Foundation has them at run time */
@interface NSAppleEventDescriptor : NSObject
- (NSAppleEventDescriptor *)paramDescriptorForKeyword:(unsigned int)keyword;
- (NSString *)stringValue;
@end
@interface NSAppleEventManager : NSObject
+ (NSAppleEventManager *)sharedAppleEventManager;
- (void)setEventHandler:(id)handler andSelector:(SEL)selector forEventClass:(unsigned int)eventClass andEventID:(unsigned int)eventID;
@end
#endif
@implementation FCController
{ NSMutableArray<NSWindow *> *browsers; }
+ (FCController *)shared { return gShared; }
- (id<FCContext>)activeContext
{
	NSWindow *k = NSApp.keyWindow; id c = k.delegate; if ([c conformsToProtocol: @protocol(FCContext)]) return c;
	if ([NSStringFromClass([k class]) hasPrefix: @"QL"]) { id q = FCQuickLookContext(); if (q) return q; }
	return FCTheDesktopView();
}
- (void)contextChanged { FCQuickLookUpdate(); }
/* Services (NSServicesMenuRequestor), as the real Finder (decompiled TBaseBrowserViewController validRequestorForSendType:returnType: / writeSelectionToPasteboard:types:, Finder 26.x): the Finder is the
 * requestor ONLY for the send types NSFilenamesPboardType and public.file-url (whatever the return type) and only while something is selected; a string type (Make Sticky, Open man Page in Terminal, Look Up in
 * Dictionary ...) is refused, so the menu offers just the services that take files (NSSendFileTypes services are matched by AppKit against the file URLs written here).  The write clears the pasteboard and
 * writes an NSURL for each selected item (writeObjects:), which also provides NSFilenamesPboardType.  (The Import-from-device case of the real one, no send type and an image / PDF return type, is not built.)
 * The list of services itself comes from pbs (XPC com.apple.pbs.fetch_services, d/darwin/pbs). */
- (id)validRequestorForSendType:(NSString *)sendType returnType:(NSString *)returnType
{
	BOOL file = [sendType isEqualToString: @"NSFilenamesPboardType"] || [sendType isEqualToString: @"public.file-url"]; id r = file && [self.activeContext selectedPaths].count ? self : nil;
	FCDebug(@"Services: validRequestor send %@ return %@ -> %@", sendType, returnType, r ? @"Finder" : @"nil"); return r;
}
- (BOOL)writeSelectionToPasteboard:(NSPasteboard *)pb types:(NSArray *)types
{
	if (![types containsObject: @"NSFilenamesPboardType"] && ![types containsObject: @"public.file-url"]) return NO;
	FCDebug(@"Services: writeSelection types %@ paths %@", types, [self.activeContext selectedPaths]); [pb clearContents]; NSMutableArray *urls = [NSMutableArray array];
	for (NSString *p in [self.activeContext selectedPaths]) [urls addObject: [NSURL fileURLWithPath: p]];
	return urls.count && [pb writeObjects: urls];
}
/* the responder chain's answer for QLPreviewPanel (the real Finder: FIFinderView; it hands begin and end to its one TQLPreviewWindowController) */
- (BOOL)acceptsPreviewPanelControl:(id)panel { return YES; }
- (void)beginPreviewPanelControl:(id)panel { FCQuickLookBegin(panel); }
- (void)endPreviewPanelControl:(id)panel { FCQuickLookEnd(panel); }
extern void FCRedrawWindow(NSWindow *w);
/* Finder.app/Contents/Applications/Open-*.app (com.apple.finder.Open-Computer, -AirDrop, -Network, -Recents, -iCloudDrive, -AllMyFiles; apps/launchers) send the Finder one Apple event: class 'fndr', id 'ovir' (open
 * virtual), the direct object the place's name.  The handler goes in before the launch finishes so the event that started the Finder is not lost. */
- (void)applicationWillFinishLaunching:(NSNotification *)n
{
	[[NSAppleEventManager sharedAppleEventManager] setEventHandler: self andSelector: @selector(handleOpenVirtual:withReply:) forEventClass: 'fndr' andEventID: 'ovir'];
}
- (void)handleOpenVirtual:(NSAppleEventDescriptor *)ev withReply:(NSAppleEventDescriptor *)reply
{
	NSString *name = [[ev paramDescriptorForKeyword: '----'] stringValue]; NSString *p = nil;
	if ([name isEqualToString: @"Recents"] || [name isEqualToString: @"All My Files"]) p = FCPathRecents;
	else if ([name isEqualToString: @"AirDrop"]) p = FCPathAirDrop;
	else if ([name isEqualToString: @"Network"]) p = FCPathNetwork;
	else if ([name isEqualToString: @"Computer"]) p = @"/Volumes";
	else if ([name isEqualToString: @"iCloud Drive"]) p = [NSHomeDirectory() stringByAppendingPathComponent: @"Library/Mobile Documents/com~apple~CloudDocs"];
	FCDebug(@"ovir: %@ -> %@", name, p); if (p) [self openFolder: p];
}
- (void)applicationDidFinishLaunching:(NSNotification *)n
{
	/* the Services menu asks the responder chain only for the send types an application registered (AppKit: _sRegisteredSendTypesToReturnTypeSets; a text view registers the string types by itself): the Finder registers the file types, as the
	 * real one does, and without them no service that takes files (NSSendFileTypes: New Terminal at Folder, Set Desktop Picture ...) is ever offered */
	/* the appearance changed (Control Center writes AppleInterfaceStyle and posts this, the name AppKit itself listens to): the Dark glyphs of the toolbars are baked, make them again for the new appearance once AppKit has switched */
	[[NSDistributedNotificationCenter defaultCenter] addObserverForName: @"AppleInterfaceThemeChangedNotification" object: nil queue: NSOperationQueue.mainQueue usingBlock: ^(NSNotification *note) {
		dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.7 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ [NSClassFromString(@"FCBrowser") performSelector: NSSelectorFromString(@"appearanceChanged")]; for (NSWindow *w in NSApp.windows) if (w.isVisible) FCRedrawWindow(w); });      /* and every window draws again: a layer that AppKit committed in the old appearance keeps its old ink on the window server until its contents are drawn again (the same stale ink as a first commit before the window is on screen, FINDER-PIXEL-DIFF.md) */ }];
	[NSApp registerServicesMenuSendTypes: @[ @"NSFilenamesPboardType", @"public.file-url" ] returnTypes: @[]];
	gShared = self; NSApp.mainMenu = FCBuildMainMenu(self); FCCreateDesktopWindows(); FCQuickLookInstallSpaceKey();
	/* what the Dock and the other programs of pearOS send to the Finder (the GNUstep Finder listened to the same names) */
	NSDistributedNotificationCenter *dc = [NSDistributedNotificationCenter defaultCenter];
	[dc addObserver: self selector: @selector(dockReopen:) name: @"com.wsbsd.dock.reopen" object: nil];
	[dc addObserver: self selector: @selector(finderOpen:) name: @"com.wsbsd.finder.open" object: nil];
	/* a test aid for the e2e harness (there is no defaults(1) on the image): "0" or "1" in /tmp/finder-wmpref sets com.apple.WindowManager EnableStandardClickToShowDesktop through cfprefsd (Click wallpaper to reveal desktop: 1 = Always) */
	[NSTimer scheduledTimerWithTimeInterval: 1 repeats: YES block: ^(NSTimer *t) { NSString *v = [NSString stringWithContentsOfFile: @"/tmp/finder-wmpref" encoding: NSUTF8StringEncoding error: NULL]; if (v.length) { [[NSFileManager defaultManager] removeItemAtPath: @"/tmp/finder-wmpref" error: NULL]; CFPreferencesSetAppValue(CFSTR("EnableStandardClickToShowDesktop"), [v integerValue] ? kCFBooleanTrue : kCFBooleanFalse, CFSTR("com.apple.WindowManager")); CFPreferencesAppSynchronize(CFSTR("com.apple.WindowManager")); FCDebug(@"WindowManager EnableStandardClickToShowDesktop = %ld", (long)[v integerValue]); } }];
	/* a test aid: a path written to /tmp/finder-open opens a window on it (the Finder's own commands over a VNC session are hard to drive) */
	[NSTimer scheduledTimerWithTimeInterval: 1 repeats: YES block: ^(NSTimer *t) { NSString *p = [NSString stringWithContentsOfFile: @"/tmp/finder-open" encoding: NSUTF8StringEncoding error: NULL]; if (p.length) { [[NSFileManager defaultManager] removeItemAtPath: @"/tmp/finder-open" error: NULL]; NSArray *parts = [[p stringByTrimmingCharactersInSet: NSCharacterSet.whitespaceAndNewlineCharacterSet] componentsSeparatedByString: @"\n"]; [self openFolder: parts[0]]; if (parts.count > 1) [[FCBrowser frontBrowser] setViewMode: [parts[1] integerValue]]; } }];       /* "PATH" or "PATH\nMODE" (0 icons, 1 list, 2 columns, 3 gallery) */
	{ extern void FCStartTestAid(void); FCStartTestAid(); }
	const char *open_ = getenv("FINDER_OPEN"); if (open_) [self openFolder: @(open_)];       /* a test: a window on this folder at launch */
}
- (BOOL)applicationShouldTerminateAfterLastWindowClosed:(NSApplication *)a { return NO; }
- (BOOL)applicationShouldHandleReopen:(NSApplication *)a hasVisibleWindows:(BOOL)flag { if (![self hasBrowser]) [self cmdNewWindow: nil]; return YES; }
- (void)dockReopen:(NSNotification *)n
{
	NSString *tp = [n.userInfo[@"path"] description]; NSBundle *mb = NSBundle.mainBundle;
	/* the Dock names the tile's application by path and pid: the pid is 0 when its running list does not have the Finder or a stale one of an earlier instance; on pearOS the bundle path of the main bundle is not always the
	 * path of the tile (the e2e log of the ISO 15 Dock click: "dockReopen: pid 0 path /System/Library/CoreServices/Finder.app mine 0" and no window), so the tile also counts when it is a Finder.app whose
	 * Info.plist names the Finder's bundle identifier, or simply is named Finder.app (the Dock's Finder tile) */
	NSString *tid = tp.length ? [NSBundle bundleWithPath: tp].bundleIdentifier : nil;
	BOOL mine = [n.userInfo[@"pid"] intValue] == (int)getpid() || (tp.length && [tp.stringByStandardizingPath isEqualToString: mb.bundlePath.stringByStandardizingPath])
		|| (tid.length && [tid isEqualToString: mb.bundleIdentifier ?: @"com.apple.finder"]) || [tp.lastPathComponent isEqualToString: @"Finder.app"];
	FCDebug(@"dockReopen: pid %@ path %@ mine %d (bundlePath %@ id %@ tile id %@)", n.userInfo[@"pid"], tp, mine, mb.bundlePath, mb.bundleIdentifier, tid); if (!mine) return;
	[NSApp activateIgnoringOtherApps: YES]; if (![self hasBrowser]) [self cmdNewWindow: nil];
}
- (void)finderOpen:(NSNotification *)n { NSString *p = n.userInfo[@"path"]; if (p.length) [self openFolder: p.stringByDeletingLastPathComponent.length && !FCPathIsFolderLike(p) ? p.stringByDeletingLastPathComponent : p]; }
- (BOOL)hasBrowser { return [FCBrowser hasBrowsers]; }

/* ---- opening ---- */
- (void)openFolder:(NSString *)path { [NSApp activateIgnoringOtherApps: YES]; [FCBrowser browserForFolder: path]; }
- (void)openPath:(NSString *)path
{
	if (FCPathIsFolderLike(path)) { [self openFolder: path]; return; }
	if ([path.pathExtension isEqualToString: @"savedSearch"]) { [self openFolder: FCSavedSearchPath(path)]; return; }       /* a smart folder: its window shows the search */
	if ([path.pathExtension.lowercaseString isEqualToString: @"zip"] && FCExpandArchive(path)) return;       /* Archive Utility's job: a zip opened in the Finder is expanded next to itself */
	BOOL ok = [[NSWorkspace sharedWorkspace] openURL: [NSURL fileURLWithPath: path]]; FCDebug(@"openPath %@: openURL %d", path, ok); if (ok) return;
	/* pearOS: Launch Services cannot open a document under /Users yet (-43: the Mac's coreservicesd is not in the image, STATE.md "apps open from Launch Services"), so openURL: says NO and nothing starts, although launching
	 * an application works.  The application that is the document's default (by its type) is launched through the API with the file as its argument (NSWorkspaceOpenConfiguration.arguments; AppKit hands the files of the
	 * argument list to application:openFile:).  On a Mac openURL: succeeds and this is never reached. */
	NSString *ext = path.pathExtension.lowercaseString, *app = nil; NSFileManager *fm = [NSFileManager defaultManager];
	NSArray *text = @[ @"txt", @"md", @"markdown", @"rtf", @"log", @"json", @"xml", @"csv", @"sh", @"c", @"h", @"m", @"py", @"js", @"css", @"html" ], *pic = @[ @"png", @"jpg", @"jpeg", @"gif", @"tif", @"tiff", @"bmp", @"heic", @"webp", @"pdf" ];
	for (NSString *cand in ([text containsObject: ext] ? @[ @"/Applications/TextEdit.app", @"/System/Applications/TextEdit.app" ] : [pic containsObject: ext] ? @[ @"/Applications/Preview.app", @"/System/Applications/Preview.app" ] : @[])) if ([fm fileExistsAtPath: cand]) { app = cand; break; }
	Class Cfg = NSClassFromString(@"NSWorkspaceOpenConfiguration"); if (!app || !Cfg) return;
	id cfg = [Cfg performSelector: NSSelectorFromString(@"configuration")]; [cfg setValue: @[ path ] forKey: @"arguments"]; NSURL *au = [NSURL fileURLWithPath: app];
	((void (*)(id, SEL, id, id, id))objc_msgSend)([NSWorkspace sharedWorkspace], NSSelectorFromString(@"openApplicationAtURL:configuration:completionHandler:"), au, cfg, ^(id running, NSError *err) {
		FCDebug(@"openPath %@: launched %@ with the file as argument: %@ %@", path, app, running, err); if (running) return;
		/* Launch Services answered -600 (procNotFound) and started nothing: the application's own executable is started with the file */
		NSBundle *b = [NSBundle bundleWithPath: app]; NSString *exe = b.executablePath; if (!exe.length) return;
		NSTask *t = [NSTask new]; t.launchPath = exe; t.arguments = @[ path ]; @try { [t launch]; } @catch (id e) { FCDebug(@"openPath: launching %@ failed: %@", exe, e); } FCDebug(@"openPath %@: started %@ directly", path, exe);
	});
}

/* while a text field is being edited (search field, rename field) the Edit menu's Select All / Cut / Copy / Paste belong to its field editor: the menu items have the controller as explicit target, so they have to be handed on */
static NSText *FCFieldEditor(void) { NSResponder *r = NSApp.keyWindow.firstResponder; return [r isKindOfClass: [NSText class]] ? (NSText *)r : nil; }
static BOOL FCHandOn(SEL text, id sender) { NSText *t = FCFieldEditor(); if (!t) return NO; [t tryToPerform: text with: sender]; return YES; }

/* ---- menu validation: a command that needs a selection is disabled without one ---- */
- (BOOL)validateMenuItem:(NSMenuItem *)item
{
	SEL a = item.action; id<FCContext> c = self.activeContext; NSUInteger n = [c selectedPaths].count;
	if (a == @selector(cmdQuickLook:)) FCDebug(@"validate Quick Look: context %@ selection %lu key window %@ app active %d", c, (unsigned long)n, NSApp.keyWindow, (int)NSApp.isActive);
	if (FCFieldEditor() && (a == @selector(cmdSelectAll:) || a == @selector(cmdCopy:) || a == @selector(cmdCut:) || a == @selector(cmdPaste:))) return YES;
	if (a == @selector(cmdOpen:) || a == @selector(cmdRename:) || a == @selector(cmdGetInfo:) || a == @selector(cmdDuplicate:) || a == @selector(cmdMakeAlias:) || a == @selector(cmdTrash:) || a == @selector(cmdCopy:) || a == @selector(cmdCopyPathname:) || a == @selector(cmdQuickLook:) || a == @selector(cmdSlideshow:) || a == @selector(cmdDeleteImmediately:) || a == @selector(cmdCut:)) return a == @selector(cmdGetInfo:) ? YES : n > 0;
	if (a == @selector(cmdRename:)) return n == 1;
	if (a == @selector(cmdPaste:) || a == @selector(cmdMoveHere:)) return [NSPasteboard.generalPasteboard canReadObjectForClasses: @[ [NSURL class] ] options: @{ NSPasteboardURLReadingFileURLsOnlyKey: @YES }];
	/* with no window the real Finder's menu reads "Hide Sidebar", "Hide Toolbar" (real-06-menus.txt, taken with only the desktop) and is disabled */
	if (a == @selector(cmdToggleSidebar:)) { FCBrowser *f = [FCBrowser frontBrowser]; item.title = !f || f.sidebarIsShown ? @"Hide Sidebar" : @"Show Sidebar"; return f != nil; }
	if (a == @selector(cmdToggleToolbar:)) { FCBrowser *f = [FCBrowser frontBrowser]; item.title = !f || f.window.toolbar.visible ? @"Hide Toolbar" : @"Show Toolbar"; return f != nil; }
	if (a == @selector(cmdToggleStatusBar:)) { FCBrowser *f = [FCBrowser frontBrowser]; item.title = f.statusBarShown ? @"Hide Status Bar" : @"Show Status Bar"; return f != nil; }
	if (a == @selector(cmdTogglePathBar:)) { FCBrowser *f = [FCBrowser frontBrowser]; item.title = f.pathBarShown ? @"Hide Path Bar" : @"Show Path Bar"; return f != nil; }
	if (a == @selector(cmdViewIcons:) || a == @selector(cmdViewList:) || a == @selector(cmdViewColumns:) || a == @selector(cmdViewGallery:) || a == @selector(cmdBack:) || a == @selector(cmdForward:)) return [FCBrowser frontBrowser] != nil;
	if (a == @selector(cmdEnclosing:) || a == @selector(cmdEnclosingInNewWindow:)) return YES;
	if (a == @selector(cmdEmptyTrash:) || a == @selector(cmdEmptyTrashNow:)) return [[[NSFileManager defaultManager] contentsOfDirectoryAtPath: [NSHomeDirectory() stringByAppendingPathComponent: @".Trash"] error: NULL] count] > 0;       /* disabled while the Trash is empty, as the real one */
	if (a == @selector(cmdPutBack:) || a == @selector(cmdTags:) || a == @selector(cmdShare:)) return n > 0;
	if (a == @selector(cmdFind:)) return [FCBrowser frontBrowser] != nil;
	if (a == @selector(cmdViewOptions:)) { item.title = FCViewOptionsShowing() ? @"Hide View Options" : @"Show View Options"; return YES; }
	if (a == @selector(cmdEject:)) { for (NSString *p in [c selectedPaths]) if ([p hasPrefix: @"/Volumes/"]) return YES; return NO; }
	if (a == @selector(cmdShowOriginal:)) { for (NSString *p in [c selectedPaths]) { NSNumber *al = nil, *sl = nil; NSURL *u = [NSURL fileURLWithPath: p]; [u getResourceValue: &al forKey: (__bridge NSString *)kCFURLIsAliasFileKey error: NULL]; [u getResourceValue: &sl forKey: (__bridge NSString *)kCFURLIsSymbolicLinkKey error: NULL]; if (al.boolValue || sl.boolValue) return YES; } return NO; }       /* only for an alias (real-03-menu-file.png: dim for a plain file) */
	if (a == @selector(cmdInert:)) return [item.title isEqualToString: @"New Smart Folder"] || n > 0;
	if (a == @selector(cmdUseStacks:)) { BOOL d = c == FCTheDesktopView() || ![FCBrowser frontBrowser]; item.state = (d ? FCTheDesktopView().useStacks : [[FCBrowser frontBrowser] viewSettings][@"groupBy"] != nil && ![[[FCBrowser frontBrowser] viewSettings][@"groupBy"] isEqual: @"none"]) ? NSControlStateValueOn : NSControlStateValueOff; return YES; }
	if (a == @selector(cmdStackNone:) || a == @selector(cmdStackKind:) || a == @selector(cmdStackOpened:) || a == @selector(cmdStackAdded:) || a == @selector(cmdStackModified:) || a == @selector(cmdStackCreated:) || a == @selector(cmdStackTags:)) {
		NSString *k = FCTheDesktopView().stackBy ?: @"none"; NSString *mine = a == @selector(cmdStackNone:) ? @"none" : a == @selector(cmdStackKind:) ? @"kind" : a == @selector(cmdStackOpened:) ? @"dateLastOpened" : a == @selector(cmdStackAdded:) ? @"dateAdded" : a == @selector(cmdStackModified:) ? @"dateModified" : a == @selector(cmdStackCreated:) ? @"dateCreated" : @"label";
		item.state = [k isEqualToString: mine] ? NSControlStateValueOn : NSControlStateValueOff; return YES; }
	if (a == @selector(cmdCleanUp:) || a == @selector(cmdCleanUpName:) || a == @selector(cmdCleanUpKind:) || a == @selector(cmdCleanUpModified:) || a == @selector(cmdCleanUpCreated:) || a == @selector(cmdCleanUpSize:) || a == @selector(cmdCleanUpTags:)) return !FCTheDesktopView().useStacks;       /* stacks arrange themselves: Clean Up is dimmed (Mac VM) */
	if (a == @selector(cmdSnapToGrid:)) { item.state = FCTheDesktopView().snapToGrid ? NSControlStateValueOn : NSControlStateValueOff; return c == FCTheDesktopView(); }
	if (a == @selector(cmdSortNone:) || a == @selector(cmdSortName:) || a == @selector(cmdSortKind:) || a == @selector(cmdSortModified:) || a == @selector(cmdSortCreated:) || a == @selector(cmdSortOpened:) || a == @selector(cmdSortAdded:) || a == @selector(cmdSortTags:) || a == @selector(cmdSortSize:) || a == @selector(cmdCleanUp:) || a == @selector(cmdCleanUpName:) || a == @selector(cmdCleanUpKind:) || a == @selector(cmdCleanUpModified:) || a == @selector(cmdCleanUpSize:)) return YES;
	return YES;
}

- (void)cmdViewOptions:(id)s { FCToggleViewOptions(); }
- (void)cmdToggleToolbar:(id)s { [[FCBrowser frontBrowser].window toggleToolbarShown: s]; }

/* ---- File ---- */
/* "New Finder windows show" (Finder Settings > General): com.apple.finder NewWindowTarget PfHm / PfDe / PfDo / PfCm / PfVo / PfLo (+ NewWindowTargetPath, a file URL) / PfAF (Recents); absent = Recents (the default of macOS 26) */
static NSString *NewWindowTarget(void)
{
	NSString *t = CFBridgingRelease(CFPreferencesCopyAppValue(CFSTR("NewWindowTarget"), CFSTR("com.apple.finder"))); NSString *h = NSHomeDirectory();
	if ([t isEqualToString: @"PfID"]) { NSString *ic = [h stringByAppendingPathComponent: @"Library/Mobile Documents/com~apple~CloudDocs"]; return [[NSFileManager defaultManager] fileExistsAtPath: ic] ? ic : FCPathRecents; }
	if ([t isEqualToString: @"PfHm"]) return h; if ([t isEqualToString: @"PfDe"]) return [h stringByAppendingPathComponent: @"Desktop"]; if ([t isEqualToString: @"PfDo"]) return [h stringByAppendingPathComponent: @"Documents"]; if ([t isEqualToString: @"PfCm"] || [t isEqualToString: @"PfVo"]) return @"/";
	if ([t isEqualToString: @"PfLo"]) { NSString *u = CFBridgingRelease(CFPreferencesCopyAppValue(CFSTR("NewWindowTargetPath"), CFSTR("com.apple.finder"))); NSURL *url = u.length ? [NSURL URLWithString: u] : nil; if (url.path.length) return url.path; }
	return FCPathRecents;
}
- (void)cmdNewWindow:(id)s { [self openFolder: NewWindowTarget()]; }
/* Cmd-double-click on a folder: a tab, or a window, as "Open folders in tabs instead of new windows" (FinderSpawnTab, on unless set to NO) says */
- (void)openFolderCommandDouble:(NSString *)p { id v = CFBridgingRelease(CFPreferencesCopyAppValue(CFSTR("FinderSpawnTab"), CFSTR("com.apple.finder"))); if (!v || [v boolValue]) [self openFolderInNewTab: p]; else [self openFolder: p]; }
- (void)cmdNewFolder:(id)s { id<FCContext> c = self.activeContext; NSString *p = FCNewFolderIn([c targetFolder]); if (!p) return; [c reloadContents]; [c selectPaths: @[ p ]]; [c beginRename]; }
- (void)cmdNewFolderWithSelection:(id)s
{
	id<FCContext> c = self.activeContext; NSArray *sel = [c selectedPaths]; if (!sel.count) return; NSString *dir = [c targetFolder], *f = FCNewFolderIn(dir); if (!f) return;
	FCCopyPaths(sel, f, YES); [c reloadContents]; [c selectPaths: @[ f ]]; [c beginRename];
}
- (void)cmdNewTab:(id)s { [self openFolderInNewTab: NewWindowTarget()]; }
- (void)cmdOpenInNewWindow:(id)s { for (NSString *p in [self.activeContext selectedPaths]) if (FCPathIsFolderLike(p)) [self openFolder: p]; }
- (void)openFolderInNewTab:(NSString *)p { [NSApp activateIgnoringOtherApps: YES]; [FCBrowser openTabForFolder: p inWindowOf: [FCBrowser frontBrowser]]; }
- (void)cmdOpenInNewTab:(id)s { for (NSString *p in [self.activeContext selectedPaths]) if (FCPathIsFolderLike(p)) [self openFolderInNewTab: p]; else [self openPath: p]; }
- (void)cmdOpenAndClose:(id)s { NSWindow *w = NSApp.keyWindow; [self cmdOpen: s]; if ([w.delegate isKindOfClass: [FCBrowser class]]) [w performSelector: @selector(close) withObject: nil afterDelay: 0.1]; }
- (void)cmdFind:(id)s { [[FCBrowser frontBrowser] focusSearch]; }
- (void)cmdEmptyTrashNow:(id)s { FCEmptyTrash(); }
- (void)cmdHelp:(id)s { [[NSWorkspace sharedWorkspace] openURL: [NSURL URLWithString: @"https://support.apple.com/guide/mac-help/"]]; }
- (void)cmdHelpSearch:(NSSearchField *)f { NSString *q = [f.stringValue stringByAddingPercentEncodingWithAllowedCharacters: NSCharacterSet.URLQueryAllowedCharacterSet]; if (q.length) [[NSWorkspace sharedWorkspace] openURL: [NSURL URLWithString: [@"https://support.apple.com/kb/index?page=search&type=organic&q=" stringByAppendingString: q]]]; [f.enclosingMenuItem.menu cancelTracking]; }
- (void)cmdTips:(id)s { [[NSWorkspace sharedWorkspace] openURL: [NSURL URLWithString: @"https://support.apple.com/guide/tips/"]]; }
- (void)cmdEnclosingInNewWindow:(id)s { id<FCContext> c = self.activeContext; NSString *f = [c targetFolder]; NSString *up = f.stringByDeletingLastPathComponent; if (up.length) [self openFolder: up]; }
- (void)cmdOpen:(id)s { for (NSString *p in [self.activeContext selectedPaths]) [self openPath: p]; }
- (void)cmdRename:(id)s { [self.activeContext beginRename]; }
- (void)cmdDuplicate:(id)s { id<FCContext> c = self.activeContext; NSArray *n = FCDuplicatePaths([c selectedPaths]); [c reloadContents]; [c selectPaths: n]; }
- (void)cmdMakeAlias:(id)s { id<FCContext> c = self.activeContext; NSMutableArray *n = [NSMutableArray array]; for (NSString *p in [c selectedPaths]) { NSString *a = FCMakeAliasOf(p); if (a) [n addObject: a]; } [c reloadContents]; [c selectPaths: n]; }
- (void)cmdPutBack:(id)s { id<FCContext> c = self.activeContext; NSArray *n = FCPutBackPaths([c selectedPaths]); [c reloadContents]; if (n.count) { NSString *d = [n[0] stringByDeletingLastPathComponent]; [self goTo: d]; dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.4 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ [[FCBrowser frontBrowser] selectPaths: n]; }); } }
- (void)cmdTags:(id)s { FCShowTags([self.activeContext selectedPaths]); }
/* Share…: Apple's own sharing menu (NSSharingServicePicker) for the selected files, under the toolbar's Share button */
- (void)cmdShare:(id)s
{
	static id picker; NSArray *sel = [self.activeContext selectedPaths]; if (!sel.count) return; NSMutableArray *urls = [NSMutableArray array]; for (NSString *p in sel) [urls addObject: [NSURL fileURLWithPath: p]];
	Class C = NSClassFromString(@"NSSharingServicePicker"); if (!C) return; picker = [[C alloc] performSelector: NSSelectorFromString(@"initWithItems:") withObject: urls]; NSView *v = NSApp.keyWindow.contentView; if (!v) return;
	((void (*)(id, SEL, NSRect, id, NSInteger))objc_msgSend)(picker, NSSelectorFromString(@"showRelativeToRect:ofView:preferredEdge:"), NSMakeRect(NSMaxX(v.bounds) - 230, NSMaxY(v.bounds) - 30, 24, 24), v, 1);
}
- (void)cmdTrash:(id)s { id<FCContext> c = self.activeContext; FCTrashPaths([c selectedPaths]); [c reloadContents]; }
- (void)cmdDeleteImmediately:(id)s
{
	id<FCContext> c = self.activeContext; NSArray *sel = [c selectedPaths]; if (!sel.count) return; NSAlert *al = [NSAlert new]; al.messageText = @"Are you sure you want to permanently erase the items?"; al.informativeText = @"You can’t undo this action.";
	[al addButtonWithTitle: @"Delete"]; [al addButtonWithTitle: @"Cancel"]; NSString *msg = al.messageText, *inf = al.informativeText; NSInteger r = [al runModal];
	void (^erase)(void) = ^{ for (NSString *p in sel) [[NSFileManager defaultManager] removeItemAtPath: p error: NULL]; [c reloadContents]; };
	if (r == NSAlertFirstButtonReturn) erase(); else if (r != NSAlertFirstButtonReturn + 1) FCConfirmPanel(msg, inf, @"Delete", erase);
}
- (void)cmdEmptyTrash:(id)s
{
	FCDebug(@"cmdEmptyTrash: asking");
	NSAlert *al = [NSAlert new]; al.messageText = @"Are you sure you want to permanently erase the items in the Trash?"; al.informativeText = @"You can’t undo this action."; [al addButtonWithTitle: @"Empty Trash"]; [al addButtonWithTitle: @"Cancel"];
	NSString *msg = al.messageText, *inf = al.informativeText; NSInteger r = [al runModal]; FCDebug(@"cmdEmptyTrash: alert answered %ld", (long)r);
	if (r == NSAlertFirstButtonReturn) FCEmptyTrash(); else if (r != NSAlertFirstButtonReturn + 1) FCConfirmPanel(msg, inf, @"Empty Trash", ^{ FCEmptyTrash(); });       /* no modal session: ask in a window of our own */
}
- (void)cmdGetInfo:(id)s { NSArray *sel = [self.activeContext selectedPaths]; if (!sel.count) sel = @[ [self.activeContext targetFolder] ]; for (NSString *p in sel) FCShowGetInfo(p); }
- (void)cmdQuickLook:(id)s { FCDebug(@"cmdQuickLook: key window %@, selection %lu", NSApp.keyWindow, (unsigned long)[self.activeContext selectedPaths].count); FCQuickLookToggle(NO); }
- (void)cmdSlideshow:(id)s { FCQuickLookToggle(YES); }
- (void)cmdSettings:(id)s { FCShowSettings(); }
/* menus are filled in as they open (the delegate of every menu of the bar): File > Open With (the applications Launch Services knows for the first selected item), the titles that name the selection
 * ("New Folder with “x”", "Copy “x”", "Paste Item"), the tag colours row */
static NSString *FCSelName(NSArray *sel) { return sel.count == 1 ? [NSString stringWithFormat: @"“%@”", [sel[0] lastPathComponent]] : [NSString stringWithFormat: @"%lu Items", (unsigned long)sel.count]; }
- (void)fillOpenWith:(NSMenuItem *)ow sel:(NSArray *)sel
{
	NSMenu *sub = ow.submenu ?: [NSMenu new]; ow.submenu = sub; [sub removeAllItems]; if (!sel.count) return;
	CFArrayRef (*copy)(CFURLRef, uint32_t) = dlsym(RTLD_DEFAULT, "LSCopyApplicationURLsForURL"); if (!copy) return; NSArray *apps = CFBridgingRelease(copy((__bridge CFURLRef)[NSURL fileURLWithPath: sel[0]], 0xFFFFFFFF));
	for (NSURL *u in apps) { NSString *n = [[NSFileManager defaultManager] displayNameAtPath: u.path]; NSMenuItem *it = [sub addItemWithTitle: n.stringByDeletingPathExtension action: @selector(cmdOpenWith:) keyEquivalent: @""]; it.target = self; it.representedObject = u.path; }
	if (apps.count) [sub addItem: NSMenuItem.separatorItem]; NSMenuItem *o = [sub addItemWithTitle: @"Other…" action: @selector(cmdOpenWithOther:) keyEquivalent: @""]; o.target = self;
}
extern void FCRefreshMenuIcons(NSMenu *m);
- (void)menuNeedsUpdate:(NSMenu *)menu
{
	FCRefreshMenuIcons(menu);
	id<FCContext> c = self.activeContext; NSArray *sel = [c selectedPaths]; BOOL desk = c == FCTheDesktopView();
	if ([menu.title isEqualToString: @"File"]) {
		NSMenuItem *nf = [menu itemWithTitle: @"New Folder with Selection"] ?: [menu itemWithTitle: @"New Folder with Selection"]; for (NSMenuItem *i in menu.itemArray) if (i.action == @selector(cmdNewFolderWithSelection:)) nf = i;
		nf.title = sel.count ? [@"New Folder with " stringByAppendingString: FCSelName(sel)] : @"New Folder with Selection";
		/* measured on the real Finder (QUICKLOOK.md): "Quick Look" / "Close Quick Look" while the panel shows, and "Slideshow “name”" (plain "Slideshow" while the panel shows) */
		BOOL inTrash = sel.count > 0; for (NSString *q in sel) if (!FCPathInTrash(q)) inTrash = NO;
		for (NSMenuItem *i in menu.itemArray) if (i.action == @selector(cmdTrash:) || i.action == @selector(cmdPutBack:)) { i.title = inTrash ? @"Put Back" : @"Move to Trash"; i.action = inTrash ? @selector(cmdPutBack:) : @selector(cmdTrash:); i.keyEquivalentModifierMask = NSEventModifierFlagCommand; }
		BOOL ql = FCQuickLookShowing();
		for (NSMenuItem *i in menu.itemArray) { if (i.action == @selector(cmdQuickLook:)) i.title = ql ? @"Close Quick Look" : @"Quick Look"; else if (i.action == @selector(cmdSlideshow:)) i.title = !ql && sel.count ? [@"Slideshow " stringByAppendingString: FCSelName(sel)] : @"Slideshow"; }
		/* the tag colours row sits where the placeholder item with the empty title is */
		for (NSMenuItem *i in menu.itemArray) if (!i.isSeparatorItem && !i.title.length && !i.view) i.view = FCTagsRowView();
	} else if ([menu.title isEqualToString: @"Edit"]) {
		BOOL files = [NSPasteboard.generalPasteboard canReadObjectForClasses: @[ [NSURL class] ] options: @{ NSPasteboardURLReadingFileURLsOnlyKey: @YES }];
		NSUInteger nf = files ? [[NSPasteboard.generalPasteboard readObjectsForClasses: @[ [NSURL class] ] options: @{ NSPasteboardURLReadingFileURLsOnlyKey: @YES }] count] : 0;
		for (NSMenuItem *i in menu.itemArray) {
			if (i.action == @selector(cmdCopy:)) i.title = sel.count ? [@"Copy " stringByAppendingString: FCSelName(sel)] : @"Copy";
			else if (i.action == @selector(cmdCopyPathname:)) i.title = [NSString stringWithFormat: @"Copy “%@” as Pathname", sel.count == 1 ? [sel[0] lastPathComponent] : sel.count ? @"Items" : [[c targetFolder] lastPathComponent]];
			else if (i.action == @selector(cmdPaste:) && !i.isAlternate) i.title = nf == 1 ? @"Paste Item" : nf ? [NSString stringWithFormat: @"Paste %lu Items", (unsigned long)nf] : @"Paste";
			else if (i.action == @selector(cmdMoveHere:)) i.title = nf > 1 ? @"Move Items Here" : @"Move Item Here";
		}
	} else if ([menu.title isEqualToString: @"Go"]) {
		BOOL opt = (NSEvent.modifierFlags & NSEventModifierFlagOption) != 0;       /* Library is shown while Option is held (the dump of the real menu lists it without a key equivalent) */
		for (NSMenuItem *i in menu.itemArray) if (i.action == @selector(cmdGoLibrary:)) { i.alternate = NO; i.hidden = !opt; } else if ([i.title isEqualToString: @"Recent Folders"]) FCFillRecentFoldersMenu(i.submenu, self, @selector(cmdGoRecentFolder:));
	} else if ([menu.title isEqualToString: @"View"]) {
		BOOL stk = desk && FCTheDesktopView().useStacks;
		for (NSMenuItem *i in menu.itemArray) { if (i.action == @selector(cmdUseStacks:)) i.title = desk ? @"Use Stacks" : @"Use Groups"; else if ([i.title isEqualToString: @"Sort By"]) i.hidden = stk; else if ([i.title isEqualToString: @"Group Stacks By"]) i.hidden = !stk; }
	}
}
/* the Open With list is built when the File menu opens (menuNeedsUpdate: also runs for every key equivalent AppKit looks up, and asking Launch Services each time is slow) */
- (void)menuWillOpen:(NSMenu *)menu
{
	if (![menu.title isEqualToString: @"File"]) return; NSMenuItem *ow = [menu itemWithTitle: @"Open With"]; if (ow) [self fillOpenWith: ow sel: [self.activeContext selectedPaths]];
}
- (void)cmdOpenWithOther:(id)s
{
	NSOpenPanel *op = [NSOpenPanel openPanel]; op.directoryURL = [NSURL fileURLWithPath: @"/Applications"]; op.allowedFileTypes = @[ @"app" ]; op.allowsMultipleSelection = NO; if ([op runModal] != NSModalResponseOK || !op.URL) return;
	for (NSString *p in [self.activeContext selectedPaths]) [[NSWorkspace sharedWorkspace] openFile: p withApplication: op.URL.path];
}
- (void)cmdOpenWith:(NSMenuItem *)it { for (NSString *p in [self.activeContext selectedPaths]) [[NSWorkspace sharedWorkspace] openFile: p withApplication: it.representedObject]; }
- (void)cmdEject:(id)s { for (NSString *p in [self.activeContext selectedPaths]) if ([p hasPrefix: @"/Volumes/"]) [[NSWorkspace sharedWorkspace] unmountAndEjectDeviceAtPath: p]; [self.activeContext reloadContents]; }
- (void)cmdShowOriginal:(id)s { for (NSString *p in [self.activeContext selectedPaths]) { NSURL *u = [NSURL URLByResolvingAliasFileAtURL: [NSURL fileURLWithPath: p] options: NSURLBookmarkResolutionWithoutUI error: NULL]; if (u) [self openFolder: u.path.stringByDeletingLastPathComponent]; } }
/* Expand an archive as Archive Utility does: one top-level item lands next to the archive, several items go into a folder named like the archive */
static BOOL FCExpandArchive(NSString *zip)
{
	NSString *dir = zip.stringByDeletingLastPathComponent, *tmp = [dir stringByAppendingPathComponent: [NSString stringWithFormat: @".expand-%d", getpid()]]; NSFileManager *fm = [NSFileManager defaultManager]; [fm createDirectoryAtPath: tmp withIntermediateDirectories: NO attributes: nil error: NULL];
	NSTask *t = [NSTask new]; t.launchPath = @"/usr/bin/tar"; t.arguments = @[ @"-xf", zip, @"-C", tmp ]; @try { [t launch]; [t waitUntilExit]; } @catch (id e) { [fm removeItemAtPath: tmp error: NULL]; return NO; }
	if (t.terminationStatus != 0) { [fm removeItemAtPath: tmp error: NULL]; return NO; }
	NSArray *items = [fm contentsOfDirectoryAtPath: tmp error: NULL]; NSString *final = nil;
	if (items.count == 1) { final = [dir stringByAppendingPathComponent: FCUniqueName(dir, items[0], nil)]; [fm moveItemAtPath: [tmp stringByAppendingPathComponent: items[0]] toPath: final error: NULL]; [fm removeItemAtPath: tmp error: NULL]; }
	else { final = [dir stringByAppendingPathComponent: FCUniqueName(dir, zip.lastPathComponent.stringByDeletingPathExtension, nil)]; [fm moveItemAtPath: tmp toPath: final error: NULL]; }
	id<FCContext> c = [FCController shared].activeContext; [c reloadContents]; if (final) [c selectPaths: @[ final ]]; return YES;
}
- (void)cmdCompress:(id)s
{
	id<FCContext> c = self.activeContext; NSArray *sel = [c selectedPaths]; if (!sel.count) return; NSString *dir = [sel[0] stringByDeletingLastPathComponent], *zip = FCUniqueName(dir, sel.count == 1 ? [[sel[0] lastPathComponent] stringByAppendingString: @".zip"] : @"Archive.zip", nil);
	NSMutableArray *args = [NSMutableArray arrayWithObjects: @"-a", @"-c", @"-f", [dir stringByAppendingPathComponent: zip], @"-C", dir, nil]; for (NSString *p in sel) [args addObject: p.lastPathComponent];
	NSTask *t = [NSTask new]; t.launchPath = @"/usr/bin/tar"; t.arguments = args; @try { [t launch]; [t waitUntilExit]; } @catch (id e) {} [c reloadContents]; [c selectPaths: @[ [dir stringByAppendingPathComponent: zip] ]];
}
- (void)cmdEditWidgets:(id)s { [[NSDistributedNotificationCenter defaultCenter] postNotificationName: @"com.wsbsd.widgets.edit" object: nil userInfo: nil deliverImmediately: YES]; }       /* the Notification Center (apps/notificationcenter-cocoa) shows the gallery and puts the widgets into edit mode */
- (void)cmdChangeBackground:(id)s
{
	NSOpenPanel *op = [NSOpenPanel openPanel]; op.allowedFileTypes = @[ @"png", @"jpg", @"jpeg", @"heic", @"tif", @"tiff", @"bmp", @"gif" ]; op.canChooseDirectories = NO; op.allowsMultipleSelection = NO; op.message = @"Choose a picture for the desktop"; op.directoryURL = [NSURL fileURLWithPath: @"/System/Library/Desktop Pictures"];
	if ([op runModal] != NSModalResponseOK || !op.URL) return;
	CFPreferencesSetAppValue(CFSTR("DesktopPicture"), (__bridge CFStringRef)op.URL.path, CFSTR("com.apple.finder")); CFPreferencesAppSynchronize(CFSTR("com.apple.finder"));
	[[NSDistributedNotificationCenter defaultCenter] postNotificationName: @"com.wsbsd.wallpaper.changed" object: nil userInfo: nil deliverImmediately: YES];       /* the Dock draws the wallpaper */
}

/* ---- Edit ---- */
- (void)copyPaths:(NSArray *)paths
{
	NSMutableArray *urls = [NSMutableArray array]; for (NSString *p in paths) [urls addObject: [NSURL fileURLWithPath: p]]; NSPasteboard *pb = NSPasteboard.generalPasteboard; [pb clearContents]; [pb writeObjects: urls];
}
- (void)cmdCopy:(id)s { if (FCHandOn(@selector(copy:), s)) return; [self copyPaths: [self.activeContext selectedPaths]]; }
- (void)cmdCut:(id)s { if (FCHandOn(@selector(cut:), s)) return; [self copyPaths: [self.activeContext selectedPaths]]; }
- (void)cmdCopyPathname:(id)s { NSPasteboard *pb = NSPasteboard.generalPasteboard; [pb clearContents]; [pb writeObjects: @[ [[self.activeContext selectedPaths] componentsJoinedByString: @"\n"] ]]; }
- (void)pasteMove:(BOOL)move
{
	id<FCContext> c = self.activeContext; NSArray *urls = [NSPasteboard.generalPasteboard readObjectsForClasses: @[ [NSURL class] ] options: @{ NSPasteboardURLReadingFileURLsOnlyKey: @YES }]; NSMutableArray *paths = [NSMutableArray array];
	for (NSURL *u in urls) [paths addObject: u.path]; NSArray *n = FCCopyPaths(paths, [c targetFolder], move); [c reloadContents]; [c selectPaths: n];
}
- (void)cmdPaste:(id)s { if (FCHandOn(@selector(paste:), s)) return; [self pasteMove: NO]; }
- (void)cmdMoveHere:(id)s { [self pasteMove: YES]; }
- (void)cmdSelectAll:(id)s { if (FCHandOn(@selector(selectAll:), s)) return; [self.activeContext selectAllItems]; }
- (void)cmdDeselectAll:(id)s { [self.activeContext deselectAllItems]; }

/* ---- View: the desktop's Sort By and Clean Up ---- */
- (void)cmdSortNone:(id)s { FCBrowser *b = [FCBrowser frontBrowser]; if (self.activeContext != FCTheDesktopView() && b) [b setSortKey: @"none"]; else [FCTheDesktopView() sortBy: @"none"]; }
- (void)cmdSnapToGrid:(id)s { [FCTheDesktopView() setSnapToGrid: !FCTheDesktopView().snapToGrid]; }
- (void)cmdSortName:(id)s { FCBrowser *b = [FCBrowser frontBrowser]; if (self.activeContext != FCTheDesktopView() && b) [b setSortKey: @"name"]; else [FCTheDesktopView() sortBy: @"name"]; }
- (void)cmdSortKind:(id)s { FCBrowser *b = [FCBrowser frontBrowser]; if (self.activeContext != FCTheDesktopView() && b) [b setSortKey: @"kind"]; else [FCTheDesktopView() sortBy: @"kind"]; }
- (void)cmdSortModified:(id)s { FCBrowser *b = [FCBrowser frontBrowser]; if (self.activeContext != FCTheDesktopView() && b) [b setSortKey: @"modified"]; else [FCTheDesktopView() sortBy: @"dateModified"]; }
- (void)cmdSortOpened:(id)s { FCBrowser *b = [FCBrowser frontBrowser]; if (self.activeContext != FCTheDesktopView() && b) [b setSortKey: @"dateLastOpened"]; else [FCTheDesktopView() sortBy: @"dateLastOpened"]; }
- (void)cmdSortAdded:(id)s { FCBrowser *b = [FCBrowser frontBrowser]; if (self.activeContext != FCTheDesktopView() && b) [b setSortKey: @"dateAdded"]; else [FCTheDesktopView() sortBy: @"dateAdded"]; }
- (void)cmdSortTags:(id)s { FCBrowser *b = [FCBrowser frontBrowser]; if (self.activeContext != FCTheDesktopView() && b) [b setSortKey: @"label"]; else [FCTheDesktopView() sortBy: @"label"]; }
- (void)cmdSortCreated:(id)s { FCBrowser *b = [FCBrowser frontBrowser]; if (self.activeContext != FCTheDesktopView() && b) [b setSortKey: @"created"]; else [FCTheDesktopView() sortBy: @"dateCreated"]; }
- (void)cmdSortSize:(id)s { FCBrowser *b = [FCBrowser frontBrowser]; if (self.activeContext != FCTheDesktopView() && b) [b setSortKey: @"size"]; else [FCTheDesktopView() sortBy: @"size"]; }
- (void)cmdCleanUp:(id)s { [FCTheDesktopView() cleanUp]; }
- (void)cmdCleanUpName:(id)s { [FCTheDesktopView() sortBy: @"name"]; [FCTheDesktopView() sortBy: @"grid"]; }
- (void)cmdCleanUpKind:(id)s { [FCTheDesktopView() sortBy: @"kind"]; [FCTheDesktopView() sortBy: @"grid"]; }
- (void)cmdCleanUpModified:(id)s { [FCTheDesktopView() sortBy: @"dateModified"]; [FCTheDesktopView() sortBy: @"grid"]; }
- (void)cmdCleanUpSize:(id)s { [FCTheDesktopView() sortBy: @"size"]; [FCTheDesktopView() sortBy: @"grid"]; }
- (void)cmdCleanUpCreated:(id)s { [FCTheDesktopView() sortBy: @"dateCreated"]; [FCTheDesktopView() sortBy: @"grid"]; }
- (void)cmdCleanUpTags:(id)s { [FCTheDesktopView() sortBy: @"label"]; [FCTheDesktopView() sortBy: @"grid"]; }
/* View > Use Stacks (Use Groups in a window): the desktop's stacks by Kind, a window's Group By Kind; Group Stacks By picks the grouping */
- (void)cmdUseStacks:(id)s { if (self.activeContext == FCTheDesktopView() || ![FCBrowser frontBrowser]) { FCDesktopView *d = FCTheDesktopView(); [d setStackBy: d.useStacks ? @"none" : @"kind"]; } else { FCBrowser *b = [FCBrowser frontBrowser]; [b changeViewSetting: [[b viewSettings][@"groupBy"] isEqual: @"kind"] ? @"none" : @"kind" forKey: @"groupBy"]; } }
- (void)cmdStackNone:(id)s { [FCTheDesktopView() setStackBy: @"none"]; }
- (void)cmdStackKind:(id)s { [FCTheDesktopView() setStackBy: @"kind"]; }
- (void)cmdStackOpened:(id)s { [FCTheDesktopView() setStackBy: @"dateLastOpened"]; }
- (void)cmdStackAdded:(id)s { [FCTheDesktopView() setStackBy: @"dateAdded"]; }
- (void)cmdStackModified:(id)s { [FCTheDesktopView() setStackBy: @"dateModified"]; }
- (void)cmdStackCreated:(id)s { [FCTheDesktopView() setStackBy: @"dateCreated"]; }
- (void)cmdStackTags:(id)s { [FCTheDesktopView() setStackBy: @"label"]; }

/* ---- Go ---- */
- (void)goTo:(NSString *)p { FCBrowser *b = [FCBrowser frontBrowser]; if (b) { [b navigateTo: p history: YES]; [b.window makeKeyAndOrderFront: nil]; } else [self openFolder: p]; }
- (void)cmdViewIcons:(id)s { [[FCBrowser frontBrowser] setViewMode: 0]; }
- (void)cmdViewList:(id)s { [[FCBrowser frontBrowser] setViewMode: 1]; }
- (void)cmdViewColumns:(id)s { [[FCBrowser frontBrowser] setViewMode: 2]; }
- (void)cmdViewGallery:(id)s { [[FCBrowser frontBrowser] setViewMode: 3]; }
- (void)cmdToggleSidebar:(id)s { [[FCBrowser frontBrowser] toggleSidebar]; }
- (void)cmdToggleStatusBar:(id)s { [[FCBrowser frontBrowser] toggleStatusBar]; }
- (void)cmdTogglePathBar:(id)s { [[FCBrowser frontBrowser] togglePathBar]; }
- (void)cmdBack:(id)s { [[FCBrowser frontBrowser] goBack]; }
- (void)cmdForward:(id)s { [[FCBrowser frontBrowser] goForward]; }
- (void)cmdEnclosing:(id)s { FCBrowser *b = [FCBrowser frontBrowser]; if (b && self.activeContext != FCTheDesktopView()) [b goEnclosing]; else [self openFolder: NSHomeDirectory()]; }
- (void)cmdCloseAll:(id)s { for (NSWindow *w in [NSApp.windows copy]) if (w.delegate && [w.delegate isKindOfClass: [FCBrowser class]]) [w close]; }
- (void)cmdMinimizeAll:(id)s { for (NSWindow *w in NSApp.windows) if (w.isVisible && [w.delegate isKindOfClass: [FCBrowser class]]) [w miniaturize: nil]; }
- (void)cmdCycleWindows:(id)s
{
	NSMutableArray *ws = [NSMutableArray array]; for (NSWindow *w in NSApp.windows) if (w.isVisible && w.level == 0 && w.title.length) [ws addObject: w];
	if (ws.count < 2) return; NSUInteger i = [ws indexOfObject: NSApp.keyWindow]; [ws[(i == NSNotFound ? 0 : i + 1) % ws.count] makeKeyAndOrderFront: nil];
}
- (void)cmdGoToFolder:(id)s { FCShowGoToFolder(); }
- (void)cmdConnectToServer:(id)s { FCShowConnectToServer(); }
- (void)goToPath:(NSString *)p selecting:(NSString *)sel { [self goTo: p]; if (sel) dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.4 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ [[FCBrowser frontBrowser] selectPaths: @[ sel ]]; }); }
- (void)cmdGoRecents:(id)s { [self goTo: FCPathRecents]; }
- (void)cmdGoAirDrop:(id)s { [self goTo: FCPathAirDrop]; }
- (void)cmdGoNetwork:(id)s { [self goTo: FCPathNetwork]; }
- (void)cmdGoShared:(id)s { [self goTo: FCPathShared]; }
- (void)cmdGoICloud:(id)s { NSString *p = [NSHomeDirectory() stringByAppendingPathComponent: @"Library/Mobile Documents/com~apple~CloudDocs"]; if ([[NSFileManager defaultManager] fileExistsAtPath: p]) [self goTo: p]; }
- (void)cmdGoRecentFolder:(NSMenuItem *)i { if ([i.representedObject length]) [self goTo: i.representedObject]; }
- (void)cmdClearRecentFolders:(id)s { CFPreferencesSetAppValue(CFSTR("FXRecentFolders"), (__bridge CFPropertyListRef)@[], CFSTR("com.apple.finder")); CFPreferencesAppSynchronize(CFSTR("com.apple.finder")); }
- (void)cmdGoHome:(id)s { [self goTo: NSHomeDirectory()]; }
- (void)cmdGoDesktop:(id)s { [self goTo: [NSHomeDirectory() stringByAppendingPathComponent: @"Desktop"]]; }
- (void)cmdGoDocuments:(id)s { [self goTo: [NSHomeDirectory() stringByAppendingPathComponent: @"Documents"]]; }
- (void)cmdGoDownloads:(id)s { [self goTo: [NSHomeDirectory() stringByAppendingPathComponent: @"Downloads"]]; }
- (void)cmdGoLibrary:(id)s { [self goTo: [NSHomeDirectory() stringByAppendingPathComponent: @"Library"]]; }
- (void)cmdGoComputer:(id)s { [self goTo: @"/"]; }
- (void)cmdGoApplications:(id)s { [self goTo: @"/Applications"]; }
- (void)cmdGoUtilities:(id)s { [self goTo: @"/Applications/Utilities"]; }
@end

/* AttributeGraph's node table (macOS 26.7.2 build, offsets from its disassembly): its size and how many old regions it keeps after growing (a bigger region is mapped and the old pages remapped into its start) */
int FCAGTableInfo(char *buf, size_t n)
{
	void *f = dlsym(RTLD_DEFAULT, "AGGraphCreate"); if (!f) return snprintf(buf, n, "ag: not loaded");
	char *base = (char *)f - 0x2b3c3, *t = base + 0x2b73d5c0;
	return snprintf(buf, n, "ag: table bytes %p region %p size %#x regions kept %u", *(void **)t, *(void **)(base + 0x2b73d5b8), *(unsigned *)(t + 0x14), *(unsigned *)(t + 0x40));
}
void FCAGState(void) { char b[200]; FCAGTableInfo(b, sizeof b); NSLog(@"%s", b); }

#ifdef __x86_64__
/* a test aid: a fatal signal writes the call stack (frame pointers from the interrupted context, symbols by dladdr) to /tmp/finder-crash.txt (the kernel log only has the faulting address) */
static void FCCrashHandler(int sig, siginfo_t *si, void *ctx)
{
	int fd = open("/tmp/finder-crash.txt", O_WRONLY | O_CREAT | O_TRUNC, 0644); if (fd < 0) _exit(1);
	char b[512]; ucontext_t *uc = ctx; void **fp = (void **)uc->uc_mcontext->__ss.__rbp; void *pc = (void *)uc->uc_mcontext->__ss.__rip;
	int l = snprintf(b, sizeof b, "signal %d pc %p fp %p fault address %p\n", sig, pc, (void *)fp, si ? si->si_addr : NULL); write(fd, b, l);
	l = snprintf(b, sizeof b, "rax %llx rbx %llx rcx %llx rdx %llx rsi %llx rdi %llx r8 %llx r9 %llx r10 %llx r11 %llx r12 %llx r13 %llx r14 %llx r15 %llx rsp %llx\n", uc->uc_mcontext->__ss.__rax, uc->uc_mcontext->__ss.__rbx, uc->uc_mcontext->__ss.__rcx, uc->uc_mcontext->__ss.__rdx, uc->uc_mcontext->__ss.__rsi, uc->uc_mcontext->__ss.__rdi, uc->uc_mcontext->__ss.__r8, uc->uc_mcontext->__ss.__r9, uc->uc_mcontext->__ss.__r10, uc->uc_mcontext->__ss.__r11, uc->uc_mcontext->__ss.__r12, uc->uc_mcontext->__ss.__r13, uc->uc_mcontext->__ss.__r14, uc->uc_mcontext->__ss.__r15, uc->uc_mcontext->__ss.__rsp); write(fd, b, l);
	for (int i = 0; i < 40; i++) {
		Dl_info di; memset(&di, 0, sizeof di); dladdr(pc, &di);
		l = snprintf(b, sizeof b, "%2d %p %s +%lx  %s +%lx\n", i, pc, di.dli_fname ?: "?", (unsigned long)((char *)pc - (char *)di.dli_fbase), di.dli_sname ?: "?", di.dli_saddr ? (unsigned long)((char *)pc - (char *)di.dli_saddr) : 0UL); write(fd, b, l);
		if (!fp || (unsigned long)fp < 0x1000 || ((unsigned long)fp & 7)) break; pc = fp[1]; fp = (void **)fp[0];
	}
	{	/* AttributeGraph state (macOS 26.7.2 build: offsets from its disassembly): the chain of update stacks of this thread, their flags (bit 1 = cancelled, bit 2 = deadline mode) and the graph's deadline against the clock */
		void *f = dlsym(RTLD_DEFAULT, "AGGraphCreate");
		if (f) {
			char *base = (char *)f - 0x2b3c3; unsigned long key = *(unsigned long *)(base + 0x2b73d580);
			l = snprintf(b, sizeof b, "ag: base %p key %lu now %llu\n", base, key, (unsigned long long)mach_absolute_time()); write(fd, b, l);
			{ char *t = base + 0x2b73d5c0; l = snprintf(b, sizeof b, "ag: table bytes %p region %p size %#x regions kept %u\n", *(void **)t, *(void **)(base + 0x2b73d5b8), *(unsigned *)(t + 0x14), *(unsigned *)(t + 0x40)); write(fd, b, l); }
			if (key < 600) {
				unsigned long cur = (unsigned long)pthread_getspecific((pthread_key_t)key);
				for (int i = 0; i < 8 && (cur & ~1UL) > 0x10000; i++) {
					char *us = (char *)(cur & ~1UL); char *g = *(char **)us;
					l = snprintf(b, sizeof b, "ag: stack[%d] %p tls %lx graph %p flags %x frames %lu deadline %llx\n", i, us, cur, g, *(unsigned *)(us + 0x78), *(unsigned long *)(us + 0x68), g ? *(unsigned long long *)(g + 0x180) : 0ULL); write(fd, b, l);
					cur = *(unsigned long *)(us + 0x10);
				}
			}
		}
	}
	{	/* strings the interrupted code still points at from its stack (an AttributeGraph precondition keeps its %s arguments in its register save area): words that point to 4+ printable bytes */
		int pf[2]; if (pipe(pf) == 0) {
			unsigned long *sp = (unsigned long *)uc->uc_mcontext->__ss.__rsp;
			for (int i = 0; i < 1024; i++) {
				unsigned long w = sp[i]; if (w < 0x10000 || w > 0x7fffffffffffUL) continue;
				char t[200]; ssize_t n = 0; if (write(pf[1], (void *)w, 1) != 1) continue; read(pf[0], t, 1);
				const char *c = (const char *)w; int k = 0; while (k < 190 && c[k] >= 32 && c[k] < 127) { if (write(pf[1], c + k + 1, 1) != 1 && k + 1 < 190) { k++; break; } read(pf[0], t, 1); k++; }
				(void)n; if (k >= 4) { l = snprintf(b, sizeof b, "stack[%d] -> %.*s\n", i, k, c); write(fd, b, l); }
			}
		}
	}
	close(fd); signal(sig, SIG_DFL); raise(sig);
}
#endif
int main(int argc, char **argv)
{
#ifdef __x86_64__
	static char altstack[65536]; stack_t ss = { .ss_sp = altstack, .ss_size = sizeof altstack, .ss_flags = 0 }; sigaltstack(&ss, NULL);
	struct sigaction sa; memset(&sa, 0, sizeof sa); sa.sa_sigaction = FCCrashHandler; sa.sa_flags = SA_ONSTACK | SA_SIGINFO; sigemptyset(&sa.sa_mask);
	sigaction(SIGILL, &sa, NULL); sigaction(SIGABRT, &sa, NULL); sigaction(SIGSEGV, &sa, NULL); sigaction(SIGBUS, &sa, NULL); sigaction(SIGTRAP, &sa, NULL);
#endif
	@autoreleasepool { NSApplication *a = [NSApplication sharedApplication]; a.activationPolicy = NSApplicationActivationPolicyRegular; FCController *d = [FCController new]; a.delegate = d; [a run]; }
	return 0;
}
