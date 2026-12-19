#import <Carbon/Carbon.h>
#import <Foundation/Foundation.h>
typedef void *TSMDocID; extern OSStatus NewTSMDocument(SInt16 n, OSType *types, TSMDocID *doc, long refcon); extern OSStatus ActivateTSMDocument(TSMDocID d); extern OSStatus DeactivateTSMDocument(TSMDocID d);
/* tisls [all] [FILTER]: list the Text Input Sources (id, type, enabled, selectable, bundle id).  "all" = include the sources that are not enabled. */
int main(int argc, char **argv) { @autoreleasepool {
	if (argc > 2 && !strcmp(argv[1], "reg")) { NSURL *u = [NSURL fileURLWithPath:@(argv[2])]; OSStatus e = TISRegisterInputSource((__bridge CFURLRef)u); printf("TISRegisterInputSource %s -> %d\n", argv[2], (int)e); CFRunLoopRunInMode(kCFRunLoopDefaultMode, 1.0, false); argc = 2; argv[1] = (char *)"all"; }
	if (argc > 2 && !strcmp(argv[1], "info")) {	/* tisls info ID: every property of one source, the private TSM ones too */
		CFArrayRef l = TISCreateInputSourceList((__bridge CFDictionaryRef)@{ (id)kTISPropertyInputSourceID: @(argv[2]) }, true);
		if (!l || !CFArrayGetCount(l)) { printf("%s: not found\n", argv[2]); return 1; }
		TISInputSourceRef s = (TISInputSourceRef)CFArrayGetValueAtIndex(l, 0);
		for (NSString *k in @[ @"TSMInputSourcePropertyInputSourceID", @"TSMInputSourcePropertyInputSourceType", @"TSMInputSourcePropertyInputSourceCategory", @"TSMInputSourcePropertyBundleID", @"TSMInputSourcePropertyInputModeID", @"TSMInputSourcePropertyInputMethodArch", @"TSMInputSourcePropertyInputMethodURL", @"TSMInputSourcePropertyKind", @"TSMInputSourcePropertyIdentifier", @"TSMInputSourcePropertyInputMode", @"TSMInputSourcePropertyIsEnabled", @"TSMInputSourcePropertyIsSelected", @"TSMInputSourcePropertyIsSelectable", @"TSMInputSourcePropertyWouldBeSelectable", @"TSMInputSourcePropertyIsInvisible", @"TSMInputSourcePropertyISOLanguage", @"TSMInputSourcePropertyScriptCode", @"TSMInputSourcePropertyLocalizedName", @"TSMInputSourcePropertyIsSecure", @"TSMInputSourcePropertyBundleRef", @"TSMInputSourcePropertyDictionary" ]) {
			CFTypeRef v = TISGetInputSourceProperty(s, (__bridge CFStringRef)k); printf("%s = %s\n", k.UTF8String, v ? [[(__bridge id)v description] UTF8String] : "(null)"); }
		return 0; }
	if (argc > 1 && !strcmp(argv[1], "tsm")) {	/* tisls tsm: a TSM document the way Carbon / AppKit make one, activated */
		TSMDocID doc = 0; OSType itl[1] = { (OSType)0x75646f63 /* udoc: kUnicodeDocumentInterfaceType */ }; OSStatus e = NewTSMDocument(1, itl, &doc, 0); printf("NewTSMDocument -> %d doc %p\n", (int)e, (void *)doc);
		e = ActivateTSMDocument(doc); printf("ActivateTSMDocument -> %d\n", (int)e); CFRunLoopRunInMode(kCFRunLoopDefaultMode, 3.0, false);
		e = DeactivateTSMDocument(doc); printf("DeactivateTSMDocument -> %d\n", (int)e); return 0; }
	BOOL all = argc > 1 && !strcmp(argv[1], "all"); NSString *filter = argc > (all ? 2 : 1) ? @(argv[all ? 2 : 1]) : nil;
	CFArrayRef l = TISCreateInputSourceList(NULL, all); CFIndex n = l ? CFArrayGetCount(l) : 0; printf("%ld sources\n", (long)n);
	for (CFIndex i = 0; i < n; i++) {
		TISInputSourceRef s = (TISInputSourceRef)CFArrayGetValueAtIndex(l, i);
		NSString *id_ = (__bridge NSString *)TISGetInputSourceProperty(s, kTISPropertyInputSourceID);
		if (filter && ![id_ containsString:filter]) continue;
		NSString *ty = (__bridge NSString *)TISGetInputSourceProperty(s, kTISPropertyInputSourceType);
		NSString *bid = (__bridge NSString *)TISGetInputSourceProperty(s, kTISPropertyBundleID);
		CFBooleanRef en = TISGetInputSourceProperty(s, kTISPropertyInputSourceIsEnabled), sel = TISGetInputSourceProperty(s, kTISPropertyInputSourceIsSelectCapable);
		printf("%s | %s | enabled %d | selectable %d | bundle %s\n", id_.UTF8String, [[ty stringByReplacingOccurrencesOfString:@"TISType" withString:@""] UTF8String], en && CFBooleanGetValue(en), sel && CFBooleanGetValue(sel), bid.UTF8String);
	}
	TISInputSourceRef c = TISCopyCurrentKeyboardInputSource(); printf("current %s\n", [(__bridge NSString *)TISGetInputSourceProperty(c, kTISPropertyInputSourceID) UTF8String]);
	CFPropertyListRef p = CFPreferencesCopyAppValue(CFSTR("AppleEnabledInputSources"), CFSTR("com.apple.HIToolbox")); NSLog(@"AppleEnabledInputSources %@", p); } return 0; }
