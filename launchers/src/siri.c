/* Siri's launcher (com.apple.siri.launcher): opens the agent in CoreServices. */
#include <CoreFoundation/CoreFoundation.h>
extern OSStatus LSOpenCFURLRef(CFURLRef url, CFURLRef *launched);       /* Launch Services (declared here: the open header tree of pearOS has no ApplicationServices umbrella) */
int main(void) {
	CFURLRef url = CFURLCreateWithFileSystemPath(NULL, CFSTR("/System/Library/CoreServices/Siri.app"), kCFURLPOSIXPathStyle, false);
	if (url) { LSOpenCFURLRef(url, NULL); CFRelease(url); }
	return 0;
}
