/* On a Mac: the selectors and type encodings CCBanner.h was written from are still those of OSD.framework's OSDUIHelperProtocol (NSXPC refuses a message that differs).  clang -fobjc-arc -framework Foundation banner_test.m */
#import <Foundation/Foundation.h>
#import <objc/runtime.h>
#include <dlfcn.h>
#include <stdio.h>
#include <string.h>

int
main(void)
{
	if (!dlopen("/System/Library/PrivateFrameworks/OSD.framework/OSD", RTLD_NOW))
		return 2;
	unsigned n = 0, bad = 0;
	Protocol *apple = objc_getProtocol("OSDUIHelperProtocol");
	static const char *want[] = {
		"showImage:onDisplayID:priority:msecUntilFade:", "v36@0:8q16I24I28I32",
		"showImage:onDisplayID:priority:msecUntilFade:withText:", "v44@0:8q16I24I28I32@36",
		"showImage:onDisplayID:priority:msecUntilFade:filledChiclets:totalChiclets:locked:", "v48@0:8q16I24I28I32I36I40c44",
		"showImageAtPath:onDisplayID:priority:msecUntilFade:withText:", "v44@0:8@16I24I28I32@36",
		"fadeClassicImageOnDisplay:", "v20@0:8I16",
		"showFullScreenImage:onDisplayID:priority:msecToAnimate:", "v36@0:8q16I24I28I32",
	};
	struct objc_method_description *d = protocol_copyMethodDescriptionList(apple, YES, YES, &n);
	for (unsigned i = 0; i < sizeof want / sizeof *want; i += 2) {
		struct objc_method_description m = protocol_getMethodDescription(apple, sel_registerName(want[i]), YES, YES);
		char types[128];
		snprintf(types, sizeof types, "%s", m.types ?: "");
		for (char *p = types; *p; p++)		/* BOOL is B on an arm64 runner, c on x86_64 (the image) */
			if (*p == 'B') *p = 'c';
		if (!m.types || strcmp(types, want[i + 1])) { printf("FAIL %s: OSD.framework has %s, ControlCenter expects %s\n", want[i], m.types ?: "(none)", want[i + 1]); bad++; }
	}
	if (n != sizeof want / sizeof *want / 2) { printf("FAIL OSD.framework's protocol has %u methods\n", n); bad++; }
	free(d);
	printf("banner protocol: %u failures\n", bad);
	return bad != 0;
}
