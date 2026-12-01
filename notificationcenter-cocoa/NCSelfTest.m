/* Round trip of the preference writer: NC_DOMAIN=<test domain> NotificationCenter --selftest DIR.  Builds a layout, saves it, reads it back with a fresh store and compares, and leaves the two blobs of the domain
 * in DIR (instances-N.bplist, placement.bplist) for python's plistlib to check against the structure of the Mac's own file (tests/check-widgets.py). */
#import "NCModel.h"

static int fails;
/* the Mac's own file: import its widgets, read them, change the size of the Weather widget (its intent must survive), write, and leave the blobs in DIR/sample-* for tests/check-widgets.py */
static int NCSelfTestSample(const char *dir, const char *sample);
#define CHECK(c, ...) do { BOOL ok_ = (c); if (!ok_) fails++; printf("%s: %s\n", ok_ ? "ok" : "FAIL", [[NSString stringWithFormat: __VA_ARGS__] UTF8String]); } while (0)

int NCSelfTest(const char *dir, const char *sample)
{
	if (sample) return NCSelfTestSample(dir, sample);
	CFPreferencesSetAppValue(CFSTR("widgets"), NULL, (__bridge CFStringRef)NCDomain()); CFPreferencesAppSynchronize((__bridge CFStringRef)NCDomain());       /* a clean test domain */
	NCStore *s = [[NCStore alloc] initWithVisibleSize: NSMakeSize(1280, 770)]; [s load];
	CHECK(s.columns == 7 && s.rows == 4, @"grid %ld x %ld", (long)s.columns, (long)s.rows);
	NSUInteger base = s.widgets.count; CHECK(base == 3, @"first layout has %lu widgets", (unsigned long)base);
	NCKind *month = nil, *clock = nil, *date = nil; for (NCKind *k in [NCKind all]) { if ([k.drawer isEqual: @"month"]) month = k; if ([k.drawer isEqual: @"clock"]) clock = k; if ([k.drawer isEqual: @"date"]) date = k; }
	NCWidget *c = [s addKind: clock size: NCSizeMedium]; CHECK(c && c.column == 2 && c.row == 0, @"medium clock at the first free cell (%ld,%ld)", (long)c.column, (long)c.row);
	NCWidget *d = [s addKind: date size: NCSizeSmall]; CHECK(d && d.column == 4 && d.row == 0, @"small date next (%ld,%ld)", (long)d.column, (long)d.row);
	CHECK([s move: d toPoint: NSMakePoint(8 + 180 * 2 + 30, 8 + 10)] && d.column == 2 && d.row == 1, @"a drop on the clock snaps to a free cell (%ld,%ld)", (long)d.column, (long)d.row);
	CHECK([s move: d toPoint: NSMakePoint(8 + 180 * 6, 8 + 180 * 3)] && d.column == 6 && d.row == 3, @"a drop at the far corner (%ld,%ld)", (long)d.column, (long)d.row);
	NCWidget *m = s.widgets[0]; CHECK([s resize: m to: NCSizeLarge], @"month small -> large"); CHECK(![s isFreeAtColumn: m.column row: m.row size: NCSizeLarge excluding: nil], @"large month occupies its cells");
	NCWidget *gone = s.widgets[1]; NSString *goneId = gone.uuid; [s remove: gone];
	[s save];
	NCStore *t = [[NCStore alloc] initWithVisibleSize: NSMakeSize(1280, 770)]; [t load];
	CHECK(t.widgets.count == s.widgets.count, @"read back %lu widgets, wrote %lu", (unsigned long)t.widgets.count, (unsigned long)s.widgets.count);
	for (NCWidget *w in s.widgets) {
		NCWidget *r = nil; for (NCWidget *x in t.widgets) if ([x.uuid isEqual: w.uuid]) r = x;
		CHECK(r && r.column == w.column && r.row == w.row && r.size == w.size && [r.kind isEqual: w.kind] && [r.extension isEqual: w.extension] && r.family == w.family, @"widget %@ %@ (%ld,%ld) %@", w.uuid, w.info.name ?: w.extension, (long)w.column, (long)w.row, NCSizeKey(w.size));
		if (r) CHECK(r.info == w.info, @"kind of %@ recognised after reading", w.uuid);
	}
	for (NCWidget *x in t.widgets) CHECK(![x.uuid isEqual: goneId], @"removed widget stays removed");
	NSDictionary *prefs = CFBridgingRelease(CFPreferencesCopyAppValue(CFSTR("widgets"), (__bridge CFStringRef)NCDomain())); NSArray *inst = prefs[@"instances"]; CHECK(inst.count == s.widgets.count, @"%lu instances in the domain", (unsigned long)inst.count);
	for (NSUInteger i = 0; i < inst.count; i++) [inst[i] writeToFile: [NSString stringWithFormat: @"%s/instances-%lu.bplist", dir, (unsigned long)i] atomically: NO];
	[prefs[@"DesktopWidgetPlacementStorage"] writeToFile: [NSString stringWithFormat: @"%s/placement.bplist", dir] atomically: NO];
	/* a foreign archive keeps everything but the family */
	NSData *a = NCArchiveForWidget(@"com.apple.weather", @"com.apple.weather.widget", @"com.apple.weather", 1); NSData *b = NCArchiveWithFamily(a, 2); NSDictionary *da = NCDescribeArchive(a), *db = NCDescribeArchive(b);
	CHECK(a && [da[@"extension"] isEqual: @"com.apple.weather.widget"] && [da[@"kind"] isEqual: @"com.apple.weather"] && [da[@"container"] isEqual: @"com.apple.weather"] && [da[@"family"] integerValue] == 1, @"archive built and read back");
	CHECK([db[@"family"] integerValue] == 2 && [db[@"extension"] isEqual: da[@"extension"]], @"family changed in place");
	printf("%s\n", fails ? "SELFTEST FAILED" : "SELFTEST OK"); return fails ? 1 : 0;
}

static int NCSelfTestSample(const char *dir, const char *sample)
{
	NSDictionary *mac = [NSDictionary dictionaryWithContentsOfFile: [NSString stringWithUTF8String: sample]]; NSDictionary *w = mac[@"widgets"]; CHECK(w != nil, @"the sample has a widgets dictionary");
	CFPreferencesSetAppValue(CFSTR("widgets"), (__bridge CFPropertyListRef)w, (__bridge CFStringRef)NCDomain()); CFPreferencesAppSynchronize((__bridge CFStringRef)NCDomain());
	NCStore *s = [[NCStore alloc] initWithVisibleSize: NSMakeSize(1280, 770)]; [s load];
	CHECK(s.widgets.count == 3, @"the Mac's three widgets are read (%lu)", (unsigned long)s.widgets.count);
	for (NCWidget *x in s.widgets) CHECK(YES, @"%@ kind %@ ext %@ %@ at (%ld,%ld) known=%d", x.uuid, x.kind, x.extension, NCSizeKey(x.size), (long)x.column, (long)x.row, x.info != nil);
	NCWidget *weather = nil; for (NCWidget *x in s.widgets) if ([x.info.drawer isEqual: @"weather"]) weather = x;
	CHECK(weather && [s resize: weather to: NCSizeMedium], @"the weather widget made medium"); [s save];
	NSDictionary *prefs = CFBridgingRelease(CFPreferencesCopyAppValue(CFSTR("widgets"), (__bridge CFStringRef)NCDomain())); NSArray *inst = prefs[@"instances"];
	for (NSUInteger i = 0; i < inst.count; i++) [inst[i] writeToFile: [NSString stringWithFormat: @"%s/sample-instances-%lu.bplist", dir, (unsigned long)i] atomically: NO];
	[prefs[@"DesktopWidgetPlacementStorage"] writeToFile: [NSString stringWithFormat: @"%s/sample-placement.bplist", dir] atomically: NO];
	printf("%s\n", fails ? "SELFTEST FAILED" : "SELFTEST OK"); return fails ? 1 : 0;
}
