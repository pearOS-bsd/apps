/* NCStoredDelivered reads what usernoted's WSUNStore (Apple's db2 schema) wrote.  Build: see tests/store-test.sh */
#import <Foundation/Foundation.h>
#import "../NCStore.h"
#import "WSUNStore.h"
static int fails; static void ck(BOOL ok, NSString *m) { printf("%s %s\n", ok ? "ok  " : "FAIL", [m UTF8String]); if (!ok) fails++; }
int main(void) { @autoreleasepool {
	NSString *dir = [NSTemporaryDirectory() stringByAppendingPathComponent: [NSString stringWithFormat: @"ncstore-%d", getpid()]];
	ck([NCStoredDelivered(dir) count] == 0, @"no store: empty list");
	WSUNStore *w = [[WSUNStore alloc] initWithDirectory: dir];
	[w add: @{ @"bundle": @"com.example.mail", @"id": @"a", @"title": @"Hello", @"subtitle": @"sub", @"body": @"Body one", @"date": [NSDate dateWithTimeIntervalSinceNow: -10] }];
	[w add: @{ @"bundle": @"com.example.chat", @"id": @"b", @"title": @"Later", @"body": @"Body two", @"date": [NSDate date] }];
	NSArray *l = NCStoredDelivered(dir);
	ck(l.count == 2, @"two delivered");
	ck([l[0][@"uid"] isEqual: @"com.example.chat|b"] && [l[1][@"uid"] isEqual: @"com.example.mail|a"], @"newest first, uid = bundle|id");
	ck([l[0][@"appName"] isEqual: @"Chat"] && [l[1][@"title"] isEqual: @"Hello"] && [l[1][@"subtitle"] isEqual: @"sub"] && [l[1][@"body"] isEqual: @"Body one"], @"fields");
	ck(l[0][@"subtitle"] == nil, @"missing subtitle stays missing");
	[w removeUID: @"com.example.chat|b"]; l = NCStoredDelivered(dir); ck(l.count == 1 && [l[0][@"id"] isEqual: @"a"], @"removal seen");
	[[NSFileManager defaultManager] removeItemAtPath: dir error: NULL];
	printf("%d failures\n", fails); return fails != 0; } }
