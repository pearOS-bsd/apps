/* The reader of CoreDock's "alea" data (DockAlea.m): the items of a minimize request.  The data is built the way the messages seen on the Mac are (docs/development/DOCK-SERVER.md). */
#import <Foundation/Foundation.h>
#import "../DockAlea.h"
static void u32(NSMutableData *d, uint32_t v) { [d appendBytes: &v length: 4]; }
static void key(NSMutableData *d, NSString *k) { u32(d, (uint32_t)k.length); u32(d, 0); [d appendData: [k dataUsingEncoding: NSUTF16LittleEndianStringEncoding]]; }
static void dict(NSMutableData *d, NSString *title, uint32_t wid)
{
	u32(d, 4); u32(d, 2); u32(d, 0); u32(d, 0);
	key(d, @"title"); u32(d, 1); u32(d, (uint32_t)title.length); u32(d, 0); [d appendData: [title dataUsingEncoding: NSUTF16LittleEndianStringEncoding]];
	key(d, @"item"); u32(d, 1); u32(d, 3); u32(d, 4); u32(d, 0); u32(d, wid);
}
int main(void)
{
	@autoreleasepool {
		NSMutableData *d = [NSMutableData dataWithBytes: "alea" length: 4]; u32(d, 3); u32(d, 1); u32(d, 0);
		dict(d, @"Applications", 548); dict(d, @"tmp", 551);
		NSArray *a = DockParseMinimizeAll(d); int bad = 0;
		if (a.count != 2) { printf("FAIL: %lu items, expected 2\n", (unsigned long)a.count); return 1; }
		if ([a[0][@"window"] unsignedIntValue] != 548 || ![a[0][@"title"] isEqualToString: @"Applications"]) { printf("FAIL item 0: %s\n", [a[0] description].UTF8String); bad = 1; }
		if ([a[1][@"window"] unsignedIntValue] != 551 || ![a[1][@"title"] isEqualToString: @"tmp"]) { printf("FAIL item 1: %s\n", [a[1] description].UTF8String); bad = 1; }
		NSString *t = nil; DockMinimizeRequest r = DockParseMinimize(d, &t);
		if (!r.ok || r.windowID != 548) { printf("FAIL the single reader: %u\n", r.windowID); bad = 1; }
		if (!bad) printf("alea: ok\n");
		return bad;
	}
}
