/* Time Machine's launcher (com.apple.backup.launcher): argv[1] 0 enter Time Machine (default), 1 open its settings, 2 back up now, 3 stop the running backup, 4 browse other disks. */
#include <CoreFoundation/CoreFoundation.h>
#include <stdlib.h>
extern Boolean _CSBackupServerIsActive(void);
extern CFTypeRef _CSBackupGetSharedServerProxy(void);
extern void _CSBackupServerProxyCancelBackup(CFTypeRef proxy);
extern OSStatus LSOpenCFURLRef(CFURLRef url, CFURLRef *launched);       /* Launch Services (declared here: the open header tree of pearOS has no ApplicationServices umbrella) */
#if !__has_include(<CoreFoundation/CFNotificationCenter.h>)   /* the open header tree of pearOS */
typedef struct __CFNotificationCenter *CFNotificationCenterRef;
extern CFNotificationCenterRef CFNotificationCenterGetDistributedCenter(void);
extern void CFNotificationCenterPostNotification(CFNotificationCenterRef center, CFStringRef name, const void *object, CFDictionaryRef info, Boolean now);
#endif
int main(int argc, char **argv) {
	CFStringRef name = CFSTR("com.apple.peabody.show");
	int what = argc > 1 ? atoi(argv[1]) : 0;
	if (what == 1) {
		CFURLRef url = CFURLCreateWithString(NULL, CFSTR("x-apple.systempreferences:com.apple.Time-Machine-Settings.extension"), NULL);
		if (url) { LSOpenCFURLRef(url, NULL); CFRelease(url); }
		return 0;
	}
	if (what == 3) {
		if (_CSBackupServerIsActive()) { CFTypeRef proxy = _CSBackupGetSharedServerProxy(); if (proxy) _CSBackupServerProxyCancelBackup(proxy); }
		return 0;
	}
	if (what == 2) name = CFSTR("com.apple.peabody.backupnow");
	if (what == 4) name = CFSTR("com.apple.peabody.browseOtherDisks");
	CFNotificationCenterPostNotification(CFNotificationCenterGetDistributedCenter(), name, NULL, NULL, true);
	return 0;
}
