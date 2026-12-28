/* What loginwindow of macOS 26.7.2 does for the events of the Apple menu (-[LoginApp _handleAppleEvent...], docs/development/APPLE-MENU.md):
 * 'abtm' opens About This Mac, 'apwn' the Force Quit panel, 'slep' sleeps, 'sclk' locks, 'logo'/'rrst'/'rsdn' ask first (60 s countdown),
 * 'rlgo'/'rest'/'shut' act at once.  Before the session ends every application is asked to quit; one that does not stops it.
 * The texts are the ones of loginwindow.loctable.  Built with -DLW_DRYRUN the power actions and the end of the session are only logged. */
#import "SessionEvents.h"
#import "SystemEvent.h"
#import <Carbon/Carbon.h>
#include <IOKit/pwr_mgt/IOPMLib.h>
#include <dlfcn.h>
#include <unistd.h>

void LWLog(NSString *format, ...)
{
	va_list ap; va_start(ap, format); NSString *s = [[NSString alloc] initWithFormat: format arguments: ap]; va_end(ap);
	NSLog(@"loginwindow: %@", s);
	FILE *f = fopen("/var/tmp/pearos-loginwindow.log", "a");
	if (f) { fprintf(f, "%ld %s\n", (long)time(NULL), [s UTF8String]); fclose(f); }
}

static void Run(NSString *path, NSArray *args)
{
	NSTask *t = [[NSTask alloc] init]; [t setLaunchPath: path]; [t setArguments: args];
	@try { [t launch]; } @catch (NSException *e) { LWLog(@"%@: %@", path, e); NSBeep(); }
}

typedef enum { LWEndLogOut, LWEndRestart, LWEndShutDown } LWEnd;
static NSString *const kVerb[] = { @"log out", @"restart", @"shut down" };

/* ---- the end of the session ---- */
static NSArray<NSRunningApplication *> *QuittableApps(void)
{
	NSMutableArray *r = [NSMutableArray array];
	for (NSRunningApplication *a in [[NSWorkspace sharedWorkspace] runningApplications])
		if (a.activationPolicy == NSApplicationActivationPolicyRegular && a.processIdentifier != getpid() && ![a.bundleIdentifier isEqual: @"com.apple.finder"]) [r addObject: a];
	return r;
}
static void PowerAction(LWEnd end)
{
#ifdef LW_DRYRUN
	LWLog(@"dry run: would %@ now", kVerb[end]);
#else
	if (end == LWEndLogOut) {	/* launchd of the session stops its jobs; the session script then brings the login window back */
		Run(@"/usr/libexec/pearos/bsd/pkill", @[ @"-TERM", @"-u", [NSString stringWithFormat: @"%u", getuid()], @"-f", @"libexec/launchd" ]);
		return;
	}
	/* FreeBSD: -p powers off (-h only halts); macOS: -h powers off.  The account is in group operator (pearOS) */
	BOOL bsd = access("/usr/libexec/pearos/bsd/poweroff", X_OK) == 0;
	Run(@"/usr/libexec/pearos/bsd/shutdown", @[ end == LWEndRestart ? @"-r" : bsd ? @"-p" : @"-h", @"now" ]);
#endif
}
static void QuitAppsThen(LWEnd end, NSDate *deadline)
{
	NSArray<NSRunningApplication *> *apps = QuittableApps();
	if (!apps.count) { LWLog(@"all applications quit: %@", kVerb[end]); PowerAction(end); return; }
	if ([deadline timeIntervalSinceNow] < 0) {
		NSString *name = apps.firstObject.localizedName;
		LWLog(@"%@ interrupted %@", name, kVerb[end]);
		NSAlert *a = [[NSAlert alloc] init];
		a.messageText = [NSString stringWithFormat: @"“%@” interrupted %@.", name, end == LWEndLogOut ? @"logout" : kVerb[end]];
		a.informativeText = [NSString stringWithFormat: @"To continue the %@, quit “%@”", end == LWEndLogOut ? @"log out" : kVerb[end], name];
		[NSApp activateIgnoringOtherApps: YES]; [a.window setLevel: NSModalPanelWindowLevel]; [a runModal];
		return;
	}
	dispatch_after(dispatch_time(DISPATCH_TIME_NOW, NSEC_PER_SEC / 2), dispatch_get_main_queue(), ^{ QuitAppsThen(end, deadline); });
}
static void EndSession(LWEnd end)
{
	LWLog(@"ending the session: %@", kVerb[end]);
#ifndef LW_DRYRUN
	for (NSRunningApplication *a in QuittableApps()) [a terminate];
	QuitAppsThen(end, [NSDate dateWithTimeIntervalSinceNow: 30]);
#else
	PowerAction(end);
#endif
}

/* ---- the confirmation dialogs ---- */
static BOOL sAsking;
static void Ask(LWEnd end)
{
	if (sAsking) return;
	sAsking = YES;
	NSString *const message[] = { @"Are you sure you want to quit all applications and log out now?", @"Are you sure you want to restart your computer now?", @"Are you sure you want to shut down your computer now?" };
	NSString *const info[] = { @"If you do nothing, you will be logged out automatically in %d seconds.", @"If you do nothing, the computer will restart automatically in %d seconds.", @"If you do nothing, the computer will shut down automatically in %d seconds." };
	NSString *const button[] = { @"Log Out", @"Restart", @"Shut Down" };
	__block int left = 60;
	NSString *const countdown = info[end];
	NSAlert *a = [[NSAlert alloc] init];
	a.messageText = message[end];
	a.informativeText = [NSString stringWithFormat: countdown, left];
	[a addButtonWithTitle: button[end]];
	[a addButtonWithTitle: @"Cancel"];
	a.showsSuppressionButton = YES;
	a.suppressionButton.title = @"Reopen windows when logging in";
	a.suppressionButton.state = NSControlStateValueOn;
	NSTimer *t = [NSTimer timerWithTimeInterval: 1 repeats: YES block: ^(NSTimer *timer) {
		if (--left <= 0) { [timer invalidate]; [NSApp stopModalWithCode: NSAlertFirstButtonReturn]; return; }
		a.informativeText = [NSString stringWithFormat: countdown, left];
	}];
	[[NSRunLoop currentRunLoop] addTimer: t forMode: NSRunLoopCommonModes];
	LWLog(@"asking: %@", message[end]);
	[NSApp activateIgnoringOtherApps: YES];
	[a.window setLevel: NSModalPanelWindowLevel];
	NSModalResponse r = [a runModal];
	[t invalidate];
	[a.window orderOut: nil];
	sAsking = NO;
	LWLog(@"dialog answered: %@", r == NSAlertFirstButtonReturn ? button[end] : @"Cancel");
	if (r == NSAlertFirstButtonReturn) EndSession(end);
}

/* ---- sleep, lock, About This Mac ---- */
static void Sleep_(void)
{
#ifdef LW_DRYRUN
	LWLog(@"dry run: would call IOPMSleepSystem");
#else
	io_connect_t pm = IOPMFindPowerManagement(MACH_PORT_NULL);
	IOReturn err = pm ? IOPMSleepSystem(pm) : kIOReturnNoDevice;
	if (pm) IOServiceClose(pm);
	if (err == kIOReturnSuccess) return;
	LWLog(@"IOPMSleepSystem returned error: %d", err);
	if (access("/usr/libexec/pearos/bsd/acpiconf", X_OK) == 0) Run(@"/usr/libexec/pearos/bsd/acpiconf", @[ @"-s", @"3" ]);
#endif
}
static void Lock(void)
{
	if (access("/var/run/wsbsd/console", F_OK) == 0) {	/* pearOS: the session script (root) shows the login window over this session */
		[[NSData data] writeToFile: [NSString stringWithFormat: @"/var/run/wsbsd/lock.%u", getuid()] atomically: NO];
		return;
	}
	void (*immediate)(void) = dlsym(dlopen("/System/Library/PrivateFrameworks/login.framework/Versions/A/login", RTLD_LAZY), "SACLockScreenImmediate");
	if (immediate) immediate(); else NSBeep();
}
static void AboutThisMac(void)
{
	NSURL *u = [[NSWorkspace sharedWorkspace] URLForApplicationWithBundleIdentifier: @"com.apple.AboutThisMacLauncher"];
	if (!u) { LWLog(@"About This Mac: no application com.apple.AboutThisMacLauncher"); NSBeep(); return; }
	[[NSWorkspace sharedWorkspace] openApplicationAtURL: u configuration: [NSWorkspaceOpenConfiguration configuration] completionHandler: ^(NSRunningApplication *a, NSError *e) { LWLog(@"About This Mac opened: %@ %@", a.localizedName, e); }];
}

/* ---- the events ---- */
static OSErr HandleSystemEvent(const AppleEvent *event, AppleEvent *reply, SRefCon refcon)
{
	uint32_t code = (uint32_t)(uintptr_t)refcon;
	LWLog(@"received aevt '%c%c%c%c'", code >> 24, code >> 16 & 255, code >> 8 & 255, code & 255);
	dispatch_async(dispatch_get_main_queue(), ^{
		switch (code) {
		case kLWAboutThisMac: AboutThisMac(); break;
		case kLWForceQuitPanel: LWShowForceQuitPanel(); break;
		case kLWSleep: Sleep_(); break;
		case kLWLockScreen: Lock(); break;
		case kLWLogOut: Ask(LWEndLogOut); break;
		case kLWShowRestartDialog: Ask(LWEndRestart); break;
		case kLWShowShutDownDialog: Ask(LWEndShutDown); break;
		case kLWReallyLogOut: EndSession(LWEndLogOut); break;
		case kLWRestart: EndSession(LWEndRestart); break;
		case kLWShutDown: EndSession(LWEndShutDown); break;
		}
	});
	return noErr;
}
void LWInstallSessionHandlers(void)
{
	static const uint32_t codes[] = { kLWAboutThisMac, kLWForceQuitPanel, kLWSleep, kLWLockScreen, kLWLogOut, kLWShowRestartDialog, kLWShowShutDownDialog, kLWReallyLogOut, kLWRestart, kLWShutDown };
	for (unsigned i = 0; i < sizeof codes / sizeof codes[0]; i++) {
		OSErr err = AEInstallEventHandler(kCoreEventClass, codes[i], HandleSystemEvent, (SRefCon)(uintptr_t)codes[i], false);
		if (err) LWLog(@"AEInstallEventHandler %u: %d", codes[i], err);
	}
	LWLog(@"session handlers installed (pid %d)", getpid());
}
