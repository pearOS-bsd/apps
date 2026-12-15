/* AirDrop, Computer, Network, Recents, iCloud Drive, All My Files (com.apple.finder.Open-*, inside Finder.app): one Apple event to the Finder, class 'fndr' id 'ovir' with the place's name. TARGET is set by the build. */
#import <Foundation/Foundation.h>
#ifdef OPEN_HEADERS
#import "../compat/LAppKit.h"
#endif
int main(void) {
	@autoreleasepool {
		NSAppleScript *s = [[NSAppleScript alloc] initWithSource: @"tell app \"Finder\" to «event fndrovir» \"" TARGET "\""];
		[s executeAndReturnError: NULL];
	}
	return 0;
}
