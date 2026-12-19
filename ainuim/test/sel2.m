#import <Carbon/Carbon.h>
#import <Foundation/Foundation.h>
#include <dlfcn.h>
/* sel2 ID...: for each id: find, enable with TISEnableInputSourceWithOptions(source, 2) (HIToolbox: TISEnableInputSource only enables a source that is "from the system" and
 * otherwise sends the user to System Settings > Keyboard; option bit 2 enables at once), find AGAIN (the list is rebuilt), select */
static TISInputSourceRef Find(NSString *id_) { CFArrayRef l = TISCreateInputSourceList((__bridge CFDictionaryRef)@{ (id)kTISPropertyInputSourceID: id_ }, true); return l && CFArrayGetCount(l) ? (TISInputSourceRef)CFArrayGetValueAtIndex(l, 0) : NULL; }
int main(int argc, char **argv) { @autoreleasepool {
	OSStatus (*withOpts)(TISInputSourceRef, uint32_t) = dlsym(RTLD_DEFAULT, "TISEnableInputSourceWithOptions"); printf("TISEnableInputSourceWithOptions %p\n", withOpts);
	for (int a = 1; a < argc; a++) {
		NSString *id_ = @(argv[a]); TISInputSourceRef s = Find(id_); if (!s) { printf("%s: not found\n", argv[a]); continue; }
		int e = withOpts ? (int)withOpts(s, 2) : (int)TISEnableInputSource(s); CFRunLoopRunInMode(kCFRunLoopDefaultMode, 1.0, false);
		s = Find(id_); int sel = s ? (int)TISSelectInputSource(s) : -1; CFRunLoopRunInMode(kCFRunLoopDefaultMode, 1.0, false);
		printf("%s: enable %d select %d\n", argv[a], e, sel);
	}
	TISInputSourceRef c = TISCopyCurrentKeyboardInputSource(); printf("current %s\n", [(__bridge NSString *)TISGetInputSourceProperty(c, kTISPropertyInputSourceID) UTF8String]); } return 0; }
