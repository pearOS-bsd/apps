/* PowerChime (com.apple.PowerChime 1.0, LSUIElement): the sound that plays when the charger is connected.
 * From the Mac's binary (strings, macOS 26.7.2, 2026-12-18; a notify post on a Mac VM without battery did not start it, so the HUD and the timing were
 * NOT observed): the job is started by notifyd's com.apple.system.powersources.source; PowerChimeController handles AC attach ("AC POWER PLUGGED IN"),
 * plays connect_power.aif from its own Resources through NSSound, asks for display wake while it plays, and shows a battery HUD (BatteryWindow, BatteryUIKit).
 * The chime is enabled when the Mac has an InternalBattery, or when the preference com.apple.PowerChime ChimeOnAllHardware is true; the log says
 * "disabled - ChimeOnNoHardware default" for the opposite switch (its exact meaning was not observed: here an explicit false disables the chime).
 * Done here: the notify key, the power source through IOKit (IOPSGetProvidingPowerSourceType, powerd on pearOS), attach detection, the two preferences,
 * the sound from the system app's bundle (never copied into a repository), the display wake request.  NOT done: the battery HUD, the debounce
 * (the Mac has _powerAttachDebouncedUntilDate, its length is unknown), the dark wake rules, detach handling beyond remembering the state.
 * --simulate "Battery Power,AC Power" feeds those states to the same handler instead of IOKit and the notify key (a test aid; nothing is faked in normal runs);
 * PC_LOG=1 logs every notify delivery (a real `notifyutil -p com.apple.system.powersources.source` tests the key).
 * Written for pearOS, BSD-2-Clause. */
#import <Cocoa/Cocoa.h>
#import <IOKit/ps/IOPowerSources.h>
#import <IOKit/pwr_mgt/IOPMLib.h>
#include <notify.h>

static NSString *const kSourceKey = @"com.apple.system.powersources.source";
static NSString *gPrevious; static NSArray<NSString *> *gSim; static NSUInteger gSimIndex; static NSSound *gSound; static BOOL gLog;

static NSString *Provider(void) {
	if (gSim) { NSString *s = gSim[MIN(gSimIndex, gSim.count - 1)]; gSimIndex++; return s; }
	CFTypeRef info = IOPSCopyPowerSourcesInfo(); if (!info) return @"";
	NSString *p = (__bridge NSString *)IOPSGetProvidingPowerSourceType(info); p = [p copy]; CFRelease(info); return p ?: @"";
}
static BOOL HasInternalBattery(void) {
	if (gSim) return NO;
	CFTypeRef info = IOPSCopyPowerSourcesInfo(); if (!info) return NO;
	CFArrayRef list = IOPSCopyPowerSourcesList(info); BOOL has = NO;
	for (CFIndex i = 0; list && i < CFArrayGetCount(list); i++) {
		NSDictionary *d = (__bridge NSDictionary *)IOPSGetPowerSourceDescription(info, CFArrayGetValueAtIndex(list, i));
		if ([d[@"Type"] isEqual: @"InternalBattery"]) has = YES;   /* kIOPSTypeKey, kIOPSInternalBatteryType */
	}
	if (list) CFRelease(list); CFRelease(info); return has;
}
static BOOL ChimeEnabled(void) {
	NSUserDefaults *d = NSUserDefaults.standardUserDefaults;   /* this bundle's own domain: com.apple.PowerChime */
	if ([d objectForKey: @"ChimeOnNoHardware"] && ![d boolForKey: @"ChimeOnNoHardware"]) return NO;
	return HasInternalBattery() || [d boolForKey: @"ChimeOnAllHardware"];
}
static void Chime(void) {
	NSString *p = @"/System/Library/CoreServices/PowerChime.app/Contents/Resources/connect_power.aif";
	IOPMAssertionID aid = 0; IOPMAssertionDeclareUserActivity(CFSTR("PowerChime"), kIOPMUserActiveLocal, &aid);
	gSound = [[NSSound alloc] initWithContentsOfFile: p byReference: YES];
	BOOL ok = gSound ? [gSound play] : NO;
	if (gLog) fprintf(stderr, "PowerChime: chime %s (sound %s)\n", ok ? "played" : "NOT played", gSound ? "loaded" : "missing");
}
static void Changed(void) {
	NSString *now = Provider(), *was = gPrevious; gPrevious = now;
	BOOL attach = [now isEqualToString: @"AC Power"] && ![was isEqualToString: @"AC Power"];
	if (gLog) fprintf(stderr, "PowerChime: source %s -> %s%s\n", was.UTF8String, now.UTF8String, attach ? " (AC POWER PLUGGED IN)" : "");
	if (attach && ChimeEnabled()) Chime();
}

int main(int argc, const char *argv[]) {
	@autoreleasepool {
		gLog = getenv("PC_LOG") != NULL;
		for (int i = 1; i + 1 < argc; i++) if (!strcmp(argv[i], "--simulate")) { gSim = [[NSString stringWithUTF8String: argv[i + 1]] componentsSeparatedByString: @","]; gLog = YES; }
		NSApplication *app = NSApplication.sharedApplication; app.activationPolicy = NSApplicationActivationPolicyAccessory;
		gPrevious = Provider();
		static int tok; uint32_t st = notify_register_dispatch(kSourceKey.UTF8String, &tok, dispatch_get_main_queue(), ^(int t) { if (gLog) fprintf(stderr, "PowerChime: notify %d\n", t); Changed(); });
		if (gLog) fprintf(stderr, "PowerChime: notify_register_dispatch %s status %u, initial source %s\n", kSourceKey.UTF8String, st, gPrevious.UTF8String);
		if (gSim) {   /* post the key once for each further simulated state; the process exits after the last */
			dispatch_async(dispatch_get_main_queue(), ^{
				for (NSUInteger i = 1; i < gSim.count; i++) {
					dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(i * 2 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ Changed(); });
				}
				dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)((gSim.count + 3) * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ exit(0); });
			});
		}
		[app run];
	}
	return 0;
}
