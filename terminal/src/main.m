/* Terminal: a terminal emulator application for the wsbsd stack: the menus, tabs, profiles, find bar and commands of Terminal.app (structure taken from the real application), built against the public Cocoa API. */
#import <AppKit/AppKit.h>
#include <stdlib.h>
#include <unistd.h>
#import "TermView.h"
#import "TermWindow.h"
#import "TermProfile.h"
#import "TermSettings.h"
#import "TermInspector.h"

@interface TermApp : NSObject
- (TermWindowController *)wc;
@end

@implementation TermApp
- (TermWindowController *)wc { NSWindow *w = [NSApp keyWindow] ?: [NSApp mainWindow]; for (TermWindowController *c in [TermWindowController all]) if ([c window] == w) return c; return [[TermWindowController all] lastObject]; }
- (TermProfile *)profileOf:(id)sender { id r = [sender respondsToSelector:@selector(representedObject)] ? [sender representedObject] : nil; return [r isKindOfClass:[TermProfile class]] ? r : nil; }

- (NSString *)promptFor:(NSString *)title message:(NSString *)msg initial:(NSString *)init
{
	NSAlert *a = [[[NSAlert alloc] init] autorelease]; [a setMessageText:title]; [a setInformativeText:msg]; [a addButtonWithTitle:@"OK"]; [a addButtonWithTitle:@"Cancel"];
	NSTextField *f = [[[NSTextField alloc] initWithFrame:NSMakeRect(0, 0, 280, 24)] autorelease]; [f setStringValue:init ?: @""]; [a setAccessoryView:f];
	return [a runModal] == NSAlertFirstButtonReturn ? [f stringValue] : nil;
}
- (void)newCommand:(id)sender
{
	(void)sender; NSString *c = [self promptFor:@"New Command" message:@"Command (complete path):" initial:@"/bin/sh"]; if (![c length]) return;
	[[TermWindowController alloc] initWithProfile:nil command:c];
}
- (void)openDocument:(id)sender
{
	(void)sender; NSOpenPanel *op = [NSOpenPanel openPanel]; if ([op runModal] != NSOKButton) return;
	NSString *p = [[[op URLs] objectAtIndex:0] path]; if ([[NSFileManager defaultManager] isExecutableFileAtPath:p]) [[TermWindowController alloc] initWithProfile:nil command:p];
}
- (void)editTitle:(id)sender
{
	(void)sender; TermWindowController *c = [self wc]; if (!c) return; NSString *t = [self promptFor:@"Edit Title" message:@"Tab title:" initial:[[c term] titleString]]; if (t) [[c term] setCustomTitle:t];
}
- (void)editBackground:(id)sender { (void)sender; [[NSColorPanel sharedColorPanel] setTarget:self]; [[NSColorPanel sharedColorPanel] setAction:@selector(backgroundColorPicked:)]; [[NSColorPanel sharedColorPanel] orderFront:nil]; }
- (void)showColors:(id)sender { (void)sender; [[NSColorPanel sharedColorPanel] orderFront:nil]; }
- (void)backgroundColorPicked:(id)sender
{
	TermWindowController *c = [self wc]; if (!c) return; TermProfile *p = [[c term] profile]; NSColor *n = [[(NSColorPanel *)sender color] colorWithAlphaComponent:[p->background alphaComponent]];
	[p->background release]; p->background = [n retain]; [p changed];
}
- (void)showInspector:(id)sender { (void)sender; TermWindowController *c = [self wc]; if (c) [TermInspector showForTerm:[c term]]; }
- (void)showSettings:(id)sender { (void)sender; [TermSettings show]; }
- (void)newWindow:(id)sender { [[TermWindowController alloc] initWithProfile:[self profileOf:sender] command:nil]; }
- (void)newTab:(id)sender { TermWindowController *c = [self wc]; if (c) [c newTabWithProfile:[self profileOf:sender] command:nil]; else [self newWindow:sender]; }
- (void)splitPane:(id)sender { [[self wc] splitPane:sender]; }
- (void)closeSplitPane:(id)sender { [[self wc] closeSplitPane:sender]; }
- (void)closeTab:(id)sender { [[self wc] closeCurrentTab:sender]; }
- (void)closeWindow:(id)sender { (void)sender; [[[self wc] window] performClose:nil]; }
- (void)nextTab:(id)sender { [[self wc] nextTab:sender]; }
- (void)previousTab:(id)sender { [[self wc] previousTab:sender]; }
- (void)toggleTabBar:(id)sender { [[self wc] toggleTabBar:sender]; }
- (void)showFindBar:(id)sender { [[self wc] showFindBar:sender]; }
- (void)findNext:(id)sender { [[self wc] findNext:sender]; }
- (void)findPrevious:(id)sender { [[self wc] findPrevious:sender]; }
- (void)useSelectionForFind:(id)sender { [[self wc] useSelectionForFind:sender]; }
- (void)hideFindBar:(id)sender { [[self wc] hideFindBar:sender]; }
- (void)changeProfile:(id)sender { TermProfile *p = [self profileOf:sender]; if (p) [[self wc] applyProfileToCurrent:p]; }
- (void)useSettingsAsDefault:(id)sender { (void)sender; TermWindowController *c = [self wc]; if (c) [TermProfile setDefaultProfile:[[c term] profile]]; }
- (void)toggleAutoMark:(id)sender { (void)sender; [TermView setAutoMarkPrompts:![TermView autoMarkPrompts]]; }
- (void)toggleShowMarks:(id)sender { (void)sender; [TermView setShowMarks:![TermView showMarks]]; }
- (void)toggleOptionAsMeta:(id)sender { (void)sender; [TermView setOptionAsMeta:![TermView optionAsMeta]]; }
- (void)toggleMouseReporting:(id)sender { (void)sender; [TermView setAllowMouseReporting:![TermView allowMouseReporting]]; }
- (void)toggleSecureKeyboard:(id)sender { (void)sender; [[NSUserDefaults standardUserDefaults] setBool:![[NSUserDefaults standardUserDefaults] boolForKey:@"SecureKeyboardEntry"] forKey:@"SecureKeyboardEntry"]; }
- (void)exportText:(id)sender
{
	(void)sender; NSSavePanel *sp = [NSSavePanel savePanel]; [sp setNameFieldStringValue:@"Terminal Saved Output.txt"];
	if ([sp runModal] == NSOKButton) [[[[self wc] term] allText] writeToFile:[[sp URL] path] atomically:YES encoding:NSUTF8StringEncoding error:NULL];
}
- (void)exportSelectedText:(id)sender
{
	(void)sender; NSSavePanel *sp = [NSSavePanel savePanel]; [sp setNameFieldStringValue:@"Terminal Selection.txt"];
	if ([sp runModal] == NSOKButton) [[[[self wc] term] selectedText] writeToFile:[[sp URL] path] atomically:YES encoding:NSUTF8StringEncoding error:NULL];
}
- (void)pasteSelection:(id)sender { (void)sender; [[[self wc] term] writeString:[[[self wc] term] selectedText]]; }
- (void)pasteEscaped:(id)sender
{
	(void)sender; NSString *s = [[NSPasteboard generalPasteboard] stringForType:NSStringPboardType]; if (!s) return;
	NSMutableString *o = [NSMutableString string]; for (NSUInteger i = 0; i < [s length]; i++) { unichar c = [s characterAtIndex:i]; if (strchr(" \\\"'()&;|<>$`!*?[]{}#~", c) && c < 128) [o appendString:@"\\"]; [o appendFormat:@"%C", c]; }
	[[[self wc] term] writeString:o];
}
- (void)copyPlain:(id)sender { [[[self wc] term] copy:sender]; }
- (void)orderFrontAllWindows:(id)sender { (void)sender; for (TermWindowController *c in [TermWindowController all]) [[c window] orderFront:nil]; }
- (void)cycleWindows:(id)sender
{
	(void)sender; NSArray *a = [TermWindowController all]; if ([a count] < 2) return; NSUInteger i = 0; for (NSUInteger k = 0; k < [a count]; k++) if ([[a objectAtIndex:k] window] == [NSApp keyWindow]) i = k;
	[[[a objectAtIndex:(i + 1) % [a count]] window] makeKeyAndOrderFront:nil];
}
- (void)showHelp:(id)sender { (void)sender; [[NSWorkspace sharedWorkspace] openURL:[NSURL URLWithString:@"https://support.apple.com/guide/terminal/welcome/mac"]]; }

- (BOOL)validateMenuItem:(NSMenuItem *)mi
{
	SEL a = [mi action];
	if (a == @selector(toggleOptionAsMeta:)) { [mi setState:[TermView optionAsMeta] ? NSOnState : NSOffState]; return YES; }
	if (a == @selector(toggleAutoMark:)) { [mi setState:[TermView autoMarkPrompts] ? NSOnState : NSOffState]; return YES; }
	if (a == @selector(toggleShowMarks:)) { [mi setTitle:[TermView showMarks] ? @"Hide Marks" : @"Show Marks"]; return YES; }
	if (a == @selector(toggleMouseReporting:)) { [mi setState:[TermView allowMouseReporting] ? NSOnState : NSOffState]; return YES; }
	if (a == @selector(toggleSecureKeyboard:)) { [mi setState:[[NSUserDefaults standardUserDefaults] boolForKey:@"SecureKeyboardEntry"] ? NSOnState : NSOffState]; return YES; }
	if (a == @selector(toggleTabBar:)) { TermWindowController *c = [self wc]; [mi setTitle:[c tabBarShown] ? @"Hide Tab Bar" : @"Show Tab Bar"]; return c != nil; }
	if (a == @selector(changeProfile:)) { TermWindowController *c = [self wc]; [mi setState:c && [[[c term] profile] isEqual:[mi representedObject]] ? NSOnState : NSOffState]; return c != nil; }
	if (a == @selector(closeSplitPane:)) return [[self wc] hasSplitPanes];
	if (a == @selector(nextTab:) || a == @selector(previousTab:)) return [[[self wc] tabs] count] > 1;
	if ([mi target] == self && ![self respondsToSelector:a]) return NO;                         /* not implemented (yet): disabled */
	return [[TermWindowController all] count] > 0 || a == @selector(newWindow:) || a == @selector(newTab:);
}

/* ---- the services of Info.plist (NSServices, as Terminal.app's: New Terminal at Folder, New Terminal Tab at Folder, Open man Page in Terminal, Search man Page Index in Terminal); NSApp's servicesProvider is this object ---- */
- (NSArray *)pathsFrom:(NSPasteboard *)pb
{
	NSMutableArray *out = [NSMutableArray array]; id fl = [pb propertyListForType:NSFilenamesPboardType];
	if ([fl isKindOfClass:[NSArray class]]) [out addObjectsFromArray:fl];
	if (![out count]) for (NSString *l in [[pb stringForType:NSPasteboardTypeString] componentsSeparatedByString:@"\n"]) {
		NSString *p = [l stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]]; if ([p hasPrefix:@"file://"]) p = [[NSURL URLWithString:p] path];
		p = [p stringByExpandingTildeInPath]; if ([p length]) [out addObject:p];
	}
	return out;
}
- (void)newTerminalAtFolder:(NSPasteboard *)pb userData:(NSString *)ud error:(NSString **)err
{
	BOOL tab = [ud isEqualToString:@"New Tab"]; NSUInteger n = 0; TermWindowController *target = tab ? [self wc] : nil;
	for (NSString *p in [self pathsFrom:pb]) {
		BOOL dir = NO; if (![[NSFileManager defaultManager] fileExistsAtPath:p isDirectory:&dir]) continue;
		if (!dir) p = [p stringByDeletingLastPathComponent];                                /* a file: the folder that holds it */
		setenv("TERMINAL_CWD", [p fileSystemRepresentation], 1);                            /* pty_spawn: the new shell starts there */
		if (target) [target newTabWithProfile:nil command:nil];
		else { TermWindowController *c = [[TermWindowController alloc] initWithProfile:nil command:nil]; if (tab) target = c; }
		unsetenv("TERMINAL_CWD"); n++;
	}
	if (!n && err) *err = @"Terminal could not find a folder in the selection.";
}
- (void)runInNewWindow:(NSString *)line
{
	NSString *path = [NSTemporaryDirectory() stringByAppendingPathComponent:[NSString stringWithFormat:@"terminal-service-%d-%u.sh", (int)getpid(), (unsigned)arc4random()]];
	NSString *script = [NSString stringWithFormat:@"#!/bin/sh\n%@\nexec \"${SHELL:-/bin/sh}\" -l\n", line];
	if (![script writeToFile:path atomically:YES encoding:NSUTF8StringEncoding error:NULL]) return;
	[[NSFileManager defaultManager] setAttributes:[NSDictionary dictionaryWithObject:[NSNumber numberWithInt:0700] forKey:NSFilePosixPermissions] ofItemAtPath:path error:NULL];
	[[TermWindowController alloc] initWithProfile:nil command:path];                       /* the window runs the script: the man page, then the shell */
}
static NSString *ShellQuote(NSString *s) { return [NSString stringWithFormat:@"'%@'", [s stringByReplacingOccurrencesOfString:@"'" withString:@"'\\''"]]; }
- (void)openManPage:(NSPasteboard *)pb userData:(NSString *)ud error:(NSString **)err
{
	NSString *t = [[pb stringForType:NSPasteboardTypeString] stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
	if (![t length]) { if (err) *err = @"There is no text to look up."; return; }
	[self runInNewWindow:[NSString stringWithFormat:@"man %@", ShellQuote(t)]];
}
- (void)searchManPages:(NSPasteboard *)pb userData:(NSString *)ud error:(NSString **)err
{
	NSString *t = [[pb stringForType:NSPasteboardTypeString] stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
	if (![t length]) { if (err) *err = @"There is no text to search for."; return; }
	[self runInNewWindow:[NSString stringWithFormat:@"man -k %@", ShellQuote(t)]];
}
- (void)finish:(NSTimer *)t
{
	const char *dump = getenv("TERMINAL_DUMP");                                          /* automated runs: write the screen text, then quit */
	if (dump && *dump) { TermWindowController *c = [[TermWindowController all] firstObject]; if (c) [[c term] dumpScreenToFile:[NSString stringWithUTF8String:dump]]; }
	[NSApp terminate:nil];
}
- (void)typeInitial:(NSTimer *)t { [[(TermWindowController *)[t userInfo] term] writeString:[NSString stringWithUTF8String:getenv("TERMINAL_INITIAL_INPUT")]]; }
- (void)applicationDidFinishLaunching:(NSNotification *)n
{
	(void)n; TermProfile *p = getenv("TERMINAL_PROFILE") ? [TermProfile profileNamed:[NSString stringWithUTF8String:getenv("TERMINAL_PROFILE")]] : nil;
	TermWindowController *c = [[TermWindowController alloc] initWithProfile:p command:nil];
	const char *init = getenv("TERMINAL_INITIAL_INPUT"), *quitAfter = getenv("TERMINAL_EXIT_AFTER");
	if (getenv("TERMINAL_SETTINGS")) [TermSettings show];
	if (getenv("TERMINAL_INSPECTOR")) [TermInspector showForTerm:[c term]];
	if (quitAfter && atof(quitAfter) > 0) [NSTimer scheduledTimerWithTimeInterval:atof(quitAfter) target:self selector:@selector(finish:) userInfo:nil repeats:NO];
	if (init && *init) [NSTimer scheduledTimerWithTimeInterval:1.0 target:self selector:@selector(typeInitial:) userInfo:c repeats:NO];
}
- (BOOL)applicationShouldTerminateAfterLastWindowClosed:(NSApplication *)a { (void)a; return NO; }       /* as on the Mac: closing the last window leaves the application running until Command-Q */
@end

/* ---- the menus (titles, order and key equivalents of Terminal.app's MainMenu) ---- */
static NSMenuItem *M(NSMenu *m, NSString *title, SEL sel, NSString *key, NSUInteger mask, id target)
{
	NSMenuItem *i = [[NSMenuItem alloc] initWithTitle:title action:sel keyEquivalent:key ?: @""]; if (mask) [i setKeyEquivalentModifierMask:mask]; if (target) [i setTarget:target]; [m addItem:i]; return [i autorelease];
}
static NSMenu *SUB(NSMenu *m, NSString *title) { NSMenuItem *i = [[NSMenuItem alloc] initWithTitle:title action:NULL keyEquivalent:@""]; NSMenu *s = [[NSMenu alloc] initWithTitle:title]; [i setSubmenu:s]; [m addItem:i]; [i release]; return [s autorelease]; }
static void SEP(NSMenu *m) { [m addItem:[NSMenuItem separatorItem]]; }
static void profileItems(NSMenu *m, SEL sel, id target)
{
	for (TermProfile *p in [TermProfile allProfiles]) { NSMenuItem *i = M(m, p->name, sel, nil, 0, target); [i setRepresentedObject:p]; }
}

int main(int argc, char **argv)
{
	(void)argc; (void)argv;
	NSAutoreleasePool *pool = [[NSAutoreleasePool alloc] init];
	NSApplication *app = [NSApplication sharedApplication];
	TermApp *d = [[TermApp alloc] init]; [app setDelegate:(id)d]; [app setServicesProvider:d];
	const NSUInteger CMD = NSCommandKeyMask, SH = NSShiftKeyMask, OPT = NSAlternateKeyMask, CTL = NSControlKeyMask;
	NSMenu *bar = [[[NSMenu alloc] initWithTitle:@"MainMenu"] autorelease];
	/* the menus, titles, order, key equivalents and enabled states of Terminal.app on macOS 26.7.2, read from the running original on the Mac VM (docs/development/apps/terminal.md) */
	NSString *UP = [NSString stringWithFormat:@"%C", (unichar)NSUpArrowFunctionKey], *DN = [NSString stringWithFormat:@"%C", (unichar)NSDownArrowFunctionKey];
	NSString *HOME = [NSString stringWithFormat:@"%C", (unichar)NSHomeFunctionKey], *END = [NSString stringWithFormat:@"%C", (unichar)NSEndFunctionKey];
	NSString *PGUP = [NSString stringWithFormat:@"%C", (unichar)NSPageUpFunctionKey], *PGDN = [NSString stringWithFormat:@"%C", (unichar)NSPageDownFunctionKey], *RET = @"\r";
	NSMenu *m = SUB(bar, @"Terminal");
	M(m, @"About Terminal", @selector(orderFrontStandardAboutPanel:), nil, 0, nil); SEP(m);
	M(m, @"Settings…", @selector(showSettings:), @",", CMD, d);
	M(m, @"Secure Keyboard Entry", @selector(toggleSecureKeyboard:), nil, 0, d); SEP(m);
	NSMenu *sv = SUB(m, @"Services"); [app setServicesMenu:sv]; SEP(m);
	M(m, @"Hide Terminal", @selector(hide:), @"h", CMD, nil); M(m, @"Hide Others", @selector(hideOtherApplications:), @"h", CMD | OPT, nil); M(m, @"Show All", @selector(unhideAllApplications:), nil, 0, nil); SEP(m);
	M(m, @"Quit Terminal", @selector(terminate:), @"q", CMD, nil);

	m = SUB(bar, @"Shell");
	NSMenu *nws = SUB(m, @"New Window"); NSString *dn = [TermProfile defaultProfile]->name;
	NSMenuItem *i = M(nws, [@"New Window with Profile - " stringByAppendingString:dn], @selector(newWindow:), @"n", CMD, d); [i setRepresentedObject:[TermProfile defaultProfile]];
	M(nws, @"New Window with Same Command", @selector(newWindowSameCommand:), @"n", CMD | CTL, d); SEP(nws); profileItems(nws, @selector(newWindow:), d);
	NSMenu *nts = SUB(m, @"New Tab");
	i = M(nts, [@"New Tab with Profile – " stringByAppendingString:dn], @selector(newTab:), @"t", CMD, d); [i setRepresentedObject:[TermProfile defaultProfile]];
	M(nts, @"New Tab with Same Command", @selector(newTabSameCommand:), @"t", CMD | CTL, d); SEP(nts); profileItems(nts, @selector(newTab:), d);
	M(m, @"New Command…", @selector(newCommand:), @"n", CMD | SH, d); M(m, @"New Remote Connection…", @selector(newRemoteConnection:), @"k", CMD | SH, d);
	M(m, @"Open…", @selector(openDocument:), @"o", CMD, d); SEP(m);
	M(m, @"Close Window", @selector(closeWindow:), @"w", CMD, d); M(m, @"Close All", @selector(closeAllWindows:), @"w", CMD | OPT, d); SEP(m);
	M(m, @"Use Settings as Default", @selector(useSettingsAsDefault:), nil, 0, d); M(m, @"Export Settings…", @selector(exportSettings:), nil, 0, d); SEP(m);
	M(m, @"Export Text As…", @selector(exportText:), @"s", CMD, d); M(m, @"Export Selected Text As…", @selector(exportSelectedText:), @"s", CMD | SH, d); SEP(m);
	M(m, @"Show Inspector", @selector(showInspector:), @"i", CMD, d); M(m, @"Edit Title", @selector(editTitle:), @"i", CMD | SH, d); M(m, @"Edit Background Color", @selector(editBackground:), @"i", CMD | OPT, d); SEP(m);
	M(m, @"Reset", @selector(resetTerminal:), @"r", CMD | OPT, nil); M(m, @"Hard Reset", @selector(hardResetTerminal:), @"r", CMD | OPT | CTL, nil); SEP(m);
	M(m, @"Print Selection…", @selector(printSelection:), @"p", CMD | OPT, d); M(m, @"Print…", @selector(print:), @"p", CMD, nil);

	m = SUB(bar, @"Edit");
	M(m, @"Undo", @selector(undo:), @"z", CMD, nil); M(m, @"Redo", @selector(redo:), @"z", CMD | SH, nil); SEP(m);
	M(m, @"Cut", @selector(cut:), @"x", CMD, nil); M(m, @"Copy", @selector(copy:), @"c", CMD, nil);
	NSMenu *cs = SUB(m, @"Copy Special"); M(cs, @"Copy Without Background Color", @selector(copyPlain:), @"c", CMD | SH | CTL, d); M(cs, @"Copy Plain Text", @selector(copyPlain:), @"c", CMD | SH | OPT, d); SEP(cs);
	M(cs, @"Style for “Copy” Command", NULL, nil, 0, nil); M(cs, @"Terminal’s Settings (Default)", @selector(copyStyle:), nil, 0, d); M(cs, @"Plain Text", @selector(copyStyle:), nil, 0, d); profileItems(cs, @selector(copyStyle:), d);
	M(m, @"Paste", @selector(paste:), @"v", CMD, nil); M(m, @"Paste Escaped Text", @selector(pasteEscaped:), @"v", CMD | CTL, d); M(m, @"Paste Selection", @selector(pasteSelection:), @"v", CMD | SH, d); M(m, @"Paste Escaped Selection", @selector(pasteEscapedSelection:), @"v", CMD | SH | CTL, d);
	M(m, @"Select All", @selector(selectAll:), @"a", CMD, nil); M(m, @"Select Between Marks", @selector(selectBetweenMarks:), @"a", CMD | SH, d); SEP(m);
	NSMenu *mk = SUB(m, @"Marks"); M(mk, @"Automatically Mark Prompt Lines", @selector(toggleAutoMark:), nil, 0, d); SEP(mk);
	M(mk, @"Mark Line and Send Return", @selector(markLineAndReturn:), RET, CMD, d); M(mk, @"Send Return Without Marking", @selector(returnWithoutMark:), RET, CMD | SH, d); SEP(mk);
	M(mk, @"Mark", @selector(markLine:), @"u", CMD, nil); M(mk, @"Mark as Bookmark", @selector(markAsBookmark:), @"u", CMD | OPT, nil); M(mk, @"Unmark", @selector(unmarkLine:), @"u", CMD | SH, nil);
	NSMenu *bk = SUB(m, @"Bookmarks"); M(bk, @"Insert Bookmark", @selector(insertBookmark:), @"m", CMD | SH, nil); M(bk, @"Insert Bookmark with Name…", @selector(insertNamedBookmark:), @"m", CMD | SH | OPT, d); SEP(bk); M(bk, @"No Bookmarks", NULL, nil, 0, nil);
	NSMenu *nv = SUB(m, @"Navigate");
	M(nv, @"Jump to Previous Mark", @selector(jumpToPreviousMark:), UP, CMD, nil); M(nv, @"Select to Previous Mark", @selector(selectToPreviousMark:), UP, CMD | SH, d);
	M(nv, @"Jump to Next Mark", @selector(jumpToNextMark:), DN, CMD, nil); M(nv, @"Select to Next Mark", @selector(selectToNextMark:), DN, CMD | SH, d);
	M(nv, @"Jump to Previous Bookmark", @selector(jumpToPreviousBookmark:), UP, CMD | OPT, nil); M(nv, @"Select to Previous Bookmark", @selector(selectToPreviousBookmark:), UP, CMD | OPT | SH, d);
	M(nv, @"Jump to Next Bookmark", @selector(jumpToNextBookmark:), DN, CMD | OPT, nil); M(nv, @"Select to Next Bookmark", @selector(selectToNextBookmark:), DN, CMD | OPT | SH, d); SEP(m);
	M(m, @"Clear to Previous Mark", @selector(clearToPreviousMark:), @"l", CMD, nil); M(m, @"Clear to Previous Bookmark", @selector(clearToPreviousBookmark:), @"l", CMD | OPT, d); M(m, @"Clear to Start", @selector(clearToStart:), @"k", CMD, nil); SEP(m);
	M(m, @"Clear Scrollback", @selector(clearScrollback:), @"k", CMD | OPT, nil); M(m, @"Clear Screen", @selector(clearScreen:), @"l", CMD | CTL, nil); M(m, @"Fill Screen", @selector(fillScreen:), @"l", CMD | CTL | OPT, d); SEP(m);
	NSMenu *fm = SUB(m, @"Find");
	M(fm, @"Find…", @selector(showFindBar:), @"f", CMD, d); M(fm, @"Find Next", @selector(findNext:), @"g", CMD, d); M(fm, @"Find Previous", @selector(findPrevious:), @"g", CMD | SH, d); SEP(fm);
	M(fm, @"Select All", @selector(findSelectAll:), nil, 0, d); M(fm, @"Select All in Selection", @selector(findSelectAllInSelection:), nil, 0, d); SEP(fm);
	M(fm, @"Hide Find Bar", @selector(hideFindBar:), @"f", CMD | SH, d); SEP(fm);
	M(fm, @"Use Selection for Find", @selector(useSelectionForFind:), @"e", CMD, d); M(fm, @"Jump to Selection", @selector(jumpToSelection:), @"j", CMD, d);
	SEP(m); M(m, @"Show Colors", @selector(showColors:), @"c", CMD | SH, d); SEP(m);
	M(m, @"Use Option as Meta Key", @selector(toggleOptionAsMeta:), @"o", CMD | OPT, d); M(m, @"Num Lock", @selector(toggleNumLock:), nil, 0, d); SEP(m);
	NSMenu *af = SUB(m, @"AutoFill"); M(af, @"Contact…", NULL, nil, 0, nil); M(af, @"Passwords…", NULL, nil, 0, nil); M(af, @"Credit Card…", NULL, nil, 0, nil);
	M(m, @"Start Dictation…", @selector(startDictation:), nil, 0, nil); M(m, @"Emoji & Symbols", @selector(orderFrontCharacterPalette:), nil, 0, nil);

	m = SUB(bar, @"View");
	M(m, @"Show All Tabs", @selector(showAllTabs:), @"\\", CMD | SH, d); M(m, @"Show Tab Bar", @selector(toggleTabBar:), @"t", CMD | SH, d); M(m, @"Hide Marks", @selector(toggleShowMarks:), nil, 0, d); SEP(m);
	M(m, @"Show Alternate Screen", @selector(toggleAlternateScreen:), nil, 0, d); M(m, @"Hide Alternate Screen", NULL, nil, 0, nil); SEP(m);
	M(m, @"Allow Mouse Reporting", @selector(toggleMouseReporting:), @"r", CMD, d); SEP(m);
	M(m, @"Split Pane", @selector(splitPane:), @"d", CMD, d); M(m, @"Close Split Pane", @selector(closeSplitPane:), @"d", CMD | SH, d); SEP(m);
	M(m, @"Default Font Size", @selector(defaultFontSize:), @"0", CMD, nil); M(m, @"Bigger", @selector(biggerFont:), @"+", CMD, nil); M(m, @"Smaller", @selector(smallerFont:), @"-", CMD, nil); SEP(m);
	M(m, @"Scroll to Top", @selector(scrollToTop:), HOME, CMD, nil); M(m, @"Scroll to Bottom", @selector(scrollToBottom:), END, CMD, nil); SEP(m);
	M(m, @"Page Up", @selector(scrollPageUp:), PGUP, CMD, nil); M(m, @"Page Down", @selector(scrollPageDown:), PGDN, CMD, nil); SEP(m);
	M(m, @"Line Up", @selector(scrollLineUp:), PGUP, CMD | OPT, nil); M(m, @"Line Down", @selector(scrollLineDown:), PGDN, CMD | OPT, nil); SEP(m);
	M(m, @"Enter Full Screen", @selector(toggleFullScreen:), @"f", CMD | CTL, nil);

	m = SUB(bar, @"Window"); [app setWindowsMenu:m];
	M(m, @"Minimize", @selector(performMiniaturize:), @"m", CMD, nil); M(m, @"Minimize All", @selector(miniaturizeAll:), @"m", CMD | OPT, nil); M(m, @"Zoom", @selector(performZoom:), nil, 0, nil); M(m, @"Zoom All", @selector(zoomAllWindows:), nil, 0, d);
	M(m, @"Fill", @selector(fillWindow:), nil, 0, d); M(m, @"Center", @selector(centerWindow:), nil, 0, nil); SEP(m);
	M(m, @"Move & Resize", NULL, nil, 0, nil); M(m, @"Full Screen Tile", NULL, nil, 0, nil); SEP(m);
	M(m, @"Remove Window from Set", NULL, nil, 0, nil); M(m, @"Cycle Through Windows", @selector(cycleWindows:), @"`", CMD, d); SEP(m);
	NSMenu *ogr = SUB(m, @"Open Window Group"); M(ogr, @"No Window Groups", NULL, nil, 0, nil);
	M(m, @"Save Windows as Group…", @selector(saveWindowGroup:), nil, 0, d); SEP(m);
	M(m, @"Show Previous Tab", @selector(previousTab:), @"\t", CTL | SH, d); M(m, @"Show Next Tab", @selector(nextTab:), @"\t", CTL, d); M(m, @"Move Tab to New Window", @selector(moveTabToNewWindow:), nil, 0, d); M(m, @"Merge All Windows", @selector(mergeAllWindows:), nil, 0, d); SEP(m);
	M(m, @"Return to Default Size", @selector(returnToDefaultSize:), nil, 0, d); M(m, @"Return All to Default Size", @selector(returnAllToDefaultSize:), nil, 0, d); SEP(m);
	M(m, @"Bring All to Front", @selector(orderFrontAllWindows:), nil, 0, d); M(m, @"Arrange in Front", @selector(arrangeInFront:), nil, 0, nil);

	m = SUB(bar, @"Help"); if ([app respondsToSelector:@selector(setHelpMenu:)]) [app performSelector:@selector(setHelpMenu:) withObject:m];
	M(m, @"Terminal Help", @selector(showHelp:), @"?", CMD, d); SEP(m);
	M(m, @"Open man Page for Selection", @selector(openManPage:), @"?", CMD | CTL, d); M(m, @"Search man Page Index for Selection", @selector(searchManPage:), @"/", CMD | CTL | OPT, d);
	[app setMainMenu:bar];
	[app run];
	[pool release];
	return 0;
}
