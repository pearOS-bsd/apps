#import "NCModel.h"
#import <dlfcn.h>

const CGFloat NCCell = 180, NCOrigin = 8, NCMenuBar = 30, NCCardInset = 8, NCCardRadius = 22;
NSString *NCDomain(void) { const char *e = getenv("NC_DOMAIN"); return e && *e ? [NSString stringWithUTF8String: e] : @"com.apple.notificationcenterui"; }
NSString *NCSizeKey(NCSize s) { return @[ @"Small", @"Medium", @"Large", @"ExtraLarge" ][MAX(0, MIN(3, (int)s))]; }
NSString *NCSizeTitle(NCSize s) { return @[ @"Small", @"Medium", @"Large", @"Extra Large" ][MAX(0, MIN(3, (int)s))]; }
NCSize NCSizeFromKey(NSString *k) { NSUInteger i = [@[ @"Small", @"Medium", @"Large", @"ExtraLarge" ] indexOfObject: k]; return i == NSNotFound ? NCSizeSmall : (NCSize)i; }
NSInteger NCSizeCols(NCSize s) { return (NSInteger[]){ 1, 2, 2, 4 }[s]; }      /* small 180 x 180, medium 360 x 180, large 360 x 360, extra large 720 x 360 (the last two from the Mac's grid, not measured) */
NSInteger NCSizeRows(NCSize s) { return (NSInteger[]){ 1, 1, 2, 2 }[s]; }
NSInteger NCFamilyOfSize(NCSize s) { return s + 1; }
NCSize NCSizeOfFamily(NSInteger f) { return f >= 1 && f <= 4 ? (NCSize)(f - 1) : NCSizeSmall; }

/* ---------------------------------------------------------------- the kinds we know */
@implementation NCKind
- (BOOL)supports:(NCSize)s { return (self.sizeMask & (1u << s)) != 0; }
+ (NSArray<NCKind *> *)all
{
	static NSArray *all;
	if (all) return all;
	NSMutableArray *a = [NSMutableArray array];
	void (^add)(NSString *, NSString *, NSString *, NSString *, NSString *, NSString *, NSUInteger, BOOL) = ^(NSString *drawer, NSString *kind, NSString *ext, NSString *container, NSString *name, NSString *app, NSUInteger mask, BOOL gallery) {
		NCKind *k = [NCKind new]; k.drawer = drawer; k.kind = kind; k.extension = ext; k.container = container; k.name = name; k.app = app; k.sizeMask = mask; k.inGallery = gallery; [a addObject: k]; };
	/* identities: the Calendar month, Weather and Photos ones are those of the Mac's own file (sample 2026-12-01); the other kind of the Calendar extension (Date) and the World Clock are the strings that the
	   dyld cache of macOS 26 carries (com.apple.CalendarWidget.CalendarDateWidget, com.apple.clock.WorldClockWidget; the clock's extension is taken as its own kind like Photos' is) */
	add(@"month", @"com.apple.CalendarWidget.CalendarMonthWidget", @"com.apple.iCal.CalendarWidgetExtension", @"com.apple.iCal", @"Month", @"Calendar", 1 << NCSizeSmall | 1 << NCSizeMedium | 1 << NCSizeLarge, YES);
	add(@"date", @"com.apple.CalendarWidget.CalendarDateWidget", @"com.apple.iCal.CalendarWidgetExtension", @"com.apple.iCal", @"Date", @"Calendar", 1 << NCSizeSmall | 1 << NCSizeMedium, YES);
	add(@"clock", @"com.apple.clock.WorldClockWidget", @"com.apple.clock.WorldClockWidget", @"com.apple.clock", @"World Clock", @"Clock", 1 << NCSizeSmall | 1 << NCSizeMedium, YES);
	add(@"weather", @"com.apple.weather", @"com.apple.weather.widget", @"com.apple.weather", @"Weather", @"Weather", 0xF, NO);
	add(@"photos", @"com.apple.Photos.PhotosReliveWidget", @"com.apple.Photos.PhotosReliveWidget", @"com.apple.Photos", @"Featured", @"Photos", 0xF, NO);
	return all = a;
}
+ (NCKind *)kindForKind:(NSString *)kind extension:(NSString *)ext
{
	for (NCKind *k in [self all]) if (k.kind.length && [k.kind isEqual: kind] && (!ext.length || [k.extension isEqual: ext])) return k;
	for (NCKind *k in [self all]) if (ext.length && [k.extension isEqual: ext] && [k.drawer isEqual: @"weather"]) return k;       /* Weather's kind is the weather widget's own configuration name */
	for (NCKind *k in [self all]) if ([k.drawer isEqual: @"photos"] && [ext hasPrefix: @"com.apple.Photos"]) return k;
	return nil;
}
@end

/* ---------------------------------------------------------------- the archive of a CHSWidget */
static id NCUID(NSInteger i) { return @{ @"CF$UID": @(i) }; }       /* the XML form of a keyed archive's UID: the property list parser turns it into the binary UID */
static NSData *NCBinary(id plist) { return [NSPropertyListSerialization dataWithPropertyList: plist format: (NSPropertyListFormat)200 /* NSPropertyListBinaryFormat_v1_0: the open Foundation headers number it differently */ options: 0 error: NULL]; }
static id NCParse(NSData *d, NSPropertyListMutabilityOptions o) { return d ? [NSPropertyListSerialization propertyListWithData: d options: o format: NULL error: NULL] : nil; }

NSData *NCArchiveForWidget(NSString *kind, NSString *extension, NSString *container, NSInteger family)
{
	/* the object table in the order the Mac's own archives have: $null, the widget, its extension identity, the extension's bundle id, the container's, the identity's class, the kind (the same string
	   object when equal to one before), the widget's class */
	NSMutableArray *objs = [NSMutableArray arrayWithObjects: @"$null", @"", @"", nil];
	NSInteger (^idx)(NSString *) = ^NSInteger(NSString *s) { NSUInteger i = [objs indexOfObject: s]; if (i != NSNotFound && i > 2) return (NSInteger)i; [objs addObject: s]; return (NSInteger)objs.count - 1; };
	NSInteger iExt = idx(extension), iCont = idx(container ?: @"");
	[objs addObject: @{ @"$classname": @"CHSExtensionIdentity", @"$classes": @[ @"CHSExtensionIdentity", @"NSObject" ] }]; NSInteger iExtClass = (NSInteger)objs.count - 1;
	NSInteger iKind = idx(kind ?: @"");
	[objs addObject: @{ @"$classname": @"CHSWidget", @"$classes": @[ @"CHSWidget", @"NSObject" ] }]; NSInteger iWidgetClass = (NSInteger)objs.count - 1;
	objs[1] = @{ @"$class": NCUID(iWidgetClass), @"family": @(family), @"personaIdentifier": NCUID(0), @"activityIdentifier": NCUID(0), @"intent2": NCUID(0), @"kind": NCUID(iKind), @"extensionIdentity": NCUID(2) };
	objs[2] = @{ @"deviceIdentifier": NCUID(0), @"containerBundleIdentifier": NCUID(iCont), @"extensionBundleIdentifier": NCUID(iExt), @"$class": NCUID(iExtClass) };
	NSDictionary *archive = @{ @"$version": @100000, @"$archiver": @"NSKeyedArchiver", @"$top": @{ @"root": NCUID(1) }, @"$objects": objs };
	NSData *xml = [NSPropertyListSerialization dataWithPropertyList: archive format: (NSPropertyListFormat)100 options: 0 error: NULL];
	id parsed = NCParse(xml, 0);
	return parsed ? NCBinary(parsed) : nil;
}

/* a UID of a keyed archive is a CFKeyedArchiverUID (a CF type without an Objective-C class of its own: __NSCFType); its value comes from CF's own accessor, else from its description */
static NSInteger NCUIDValue(id v)
{
	static uint32_t (*get)(CFTypeRef); static BOOL looked; if (!looked) { looked = YES; get = dlsym(RTLD_DEFAULT, "_CFKeyedArchiverUIDGetValue"); }
	if (get) return (NSInteger)get((__bridge CFTypeRef)v);
	NSString *d = [v description]; NSRange r = [d rangeOfString: @"value = "]; return r.length ? [[d substringFromIndex: NSMaxRange(r)] integerValue] : -1;
}
static id NCResolve(NSArray *objects, id v)
{
	NSInteger i = -1;       /* a UID, or in the XML form a one key dictionary */
	if ([v isKindOfClass: [NSDictionary class]]) { if ([v count] == 1 && v[@"CF$UID"]) i = [v[@"CF$UID"] integerValue]; else return v; }
	else if ([[v description] hasPrefix: @"<CFKeyedArchiverUID"]) i = NCUIDValue(v);
	else return v;
	return i >= 0 && i < (NSInteger)objects.count ? objects[i] : nil;
}

NSDictionary *NCDescribeArchive(NSData *archive)
{
	NSDictionary *pl = NCParse(archive, 0); NSArray *objs = [pl isKindOfClass: [NSDictionary class]] ? pl[@"$objects"] : nil; if (!objs) return nil;
	NSDictionary *root = NCResolve(objs, pl[@"$top"][@"root"]); if (![root isKindOfClass: [NSDictionary class]]) return nil;
	NSDictionary *ext = NCResolve(objs, root[@"extensionIdentity"]); NSString *kind = NCResolve(objs, root[@"kind"]);
	NSString *bundle = [ext isKindOfClass: [NSDictionary class]] ? NCResolve(objs, ext[@"extensionBundleIdentifier"]) : nil, *container = [ext isKindOfClass: [NSDictionary class]] ? NCResolve(objs, ext[@"containerBundleIdentifier"]) : nil;
	return @{ @"family": root[@"family"] ?: @1, @"kind": [kind isKindOfClass: [NSString class]] ? kind : @"", @"extension": [bundle isKindOfClass: [NSString class]] ? bundle : @"", @"container": [container isKindOfClass: [NSString class]] ? container : @"" };
}

NSData *NCArchiveWithFamily(NSData *archive, NSInteger family)
{
	NSMutableDictionary *pl = NCParse(archive, NSPropertyListMutableContainers); NSMutableArray *objs = [pl isKindOfClass: [NSDictionary class]] ? pl[@"$objects"] : nil; if (!objs) return archive;
	NSMutableDictionary *root = NCResolve(objs, pl[@"$top"][@"root"]); if (![root isKindOfClass: [NSMutableDictionary class]]) return archive;
	root[@"family"] = @(family); NSData *out = NCBinary(pl); return out ?: archive;
}

/* ---------------------------------------------------------------- a widget */
@implementation NCWidget
{ NSData *_instance; }
- (NSRect)frame { return NSMakeRect(self.origin.x + self.column * NCCell, self.origin.y + self.row * NCCell, NCSizeCols(self.size) * NCCell, NCSizeRows(self.size) * NCCell); }
- (void)setInstanceBase:(NSData *)d { _instance = d; }
- (NSData *)instanceData
{
	NSMutableDictionary *d = [NCParse(_instance, NSPropertyListMutableContainers) isKindOfClass: [NSMutableDictionary class]] ? NCParse(_instance, NSPropertyListMutableContainers) : [NSMutableDictionary dictionary];
	d[@"uuid"] = self.uuid; d[@"widget"] = self.archive; return NCBinary(d);
}
@end

/* ---------------------------------------------------------------- the store */
@interface NCWidget (Private) - (void)setInstanceBase:(NSData *)d; @end

@implementation NCStore
{ NSMutableDictionary *_prefs; NSMutableDictionary *_placement; NSMutableSet *_removed; BOOL _fresh; }
@synthesize widgets = _widgets, visibleSize = _visibleSize;
- (instancetype)initWithVisibleSize:(NSSize)s { if ((self = [super init])) { _visibleSize = s; _widgets = [NSMutableArray array]; _removed = [NSMutableSet set]; } return self; }
- (NSInteger)columns { return MAX(1, (NSInteger)floor((_visibleSize.width - NCOrigin) / NCCell)); }
- (NSInteger)rows { return MAX(1, (NSInteger)floor((_visibleSize.height - NCOrigin) / NCCell)); }

- (NSMutableDictionary *)resolutionCreating:(BOOL)create
{
	NSMutableDictionary *pl = _placement; if (!pl) { if (!create) return nil; _placement = pl = [NSMutableDictionary dictionaryWithObjectsAndKeys: @1, @"CompatibilityVersion", [NSMutableArray array], @"NumberedDisplays", nil]; }
	if (![pl[@"NumberedDisplays"] isKindOfClass: [NSMutableArray class]]) { if (!create) return nil; pl[@"NumberedDisplays"] = [NSMutableArray array]; }
	NSMutableDictionary *disp = nil; for (NSMutableDictionary *d in pl[@"NumberedDisplays"]) if ([d[@"Number"] integerValue] == 0) { disp = d; break; }
	if (!disp) { if (!create) return nil; disp = [NSMutableDictionary dictionaryWithObjectsAndKeys: @0, @"Number", [NSMutableArray array], @"Resolutions", nil]; [pl[@"NumberedDisplays"] addObject: disp]; }
	NSMutableArray *res = disp[@"Resolutions"]; if (![res isKindOfClass: [NSMutableArray class]]) { disp[@"Resolutions"] = res = [NSMutableArray array]; }
	for (NSMutableDictionary *r in res) { NSArray *sz = r[@"Size"]; if (sz.count == 2 && fabs([sz[0] doubleValue] - _visibleSize.width) < 1 && fabs([sz[1] doubleValue] - _visibleSize.height) < 1) return r; }
	if (!create) return nil;
	NSMutableDictionary *r = [NSMutableDictionary dictionaryWithObjectsAndKeys: @[ @(_visibleSize.width), @(_visibleSize.height) ], @"Size", [NSMutableArray array], @"Groups", nil]; [res addObject: r]; return r;
}

- (void)addWidgetFromDescription:(NSDictionary *)desc uuid:(NSString *)uuid archive:(NSData *)archive instance:(NSData *)inst
{
	NCWidget *w = [NCWidget new]; w.uuid = uuid; w.kind = desc[@"kind"]; w.extension = desc[@"extension"]; w.container = desc[@"container"]; w.family = [desc[@"family"] integerValue]; w.size = NCSizeOfFamily(w.family); w.archive = archive; [w setInstanceBase: inst];
	w.info = [NCKind kindForKind: w.kind extension: w.extension]; [_widgets addObject: w];
}

- (void)load
{
	NSDictionary *w = CFBridgingRelease(CFPreferencesCopyAppValue(CFSTR("widgets"), (__bridge CFStringRef)NCDomain()));
	_prefs = [w isKindOfClass: [NSDictionary class]] ? [w mutableCopy] : [NSMutableDictionary dictionary]; [_widgets removeAllObjects]; [_removed removeAllObjects]; _placement = nil; _fresh = NO;
	NSMutableDictionary *byId = [NSMutableDictionary dictionary];
	for (NSData *d in [_prefs[@"instances"] isKindOfClass: [NSArray class]] ? _prefs[@"instances"] : @[]) {
		NSDictionary *inst = NCParse(d, 0); NSData *arch = [inst isKindOfClass: [NSDictionary class]] ? inst[@"widget"] : nil; NSString *uuid = inst[@"uuid"]; NSDictionary *desc = arch ? NCDescribeArchive(arch) : nil;
		if (desc && uuid) { [self addWidgetFromDescription: desc uuid: uuid archive: arch instance: d]; byId[uuid] = _widgets.lastObject; }
	}
	NSData *pd = [_prefs[@"DesktopWidgetPlacementStorage"] isKindOfClass: [NSData class]] ? _prefs[@"DesktopWidgetPlacementStorage"] : nil; id pl = NCParse(pd, NSPropertyListMutableContainers);
	if ([pl isKindOfClass: [NSMutableDictionary class]]) _placement = pl;
	NSMutableDictionary *res = [self resolutionCreating: NO]; NSMutableSet *placed = [NSMutableSet set];
	if (!res && _placement) {        /* another screen size than the file knows: start from the first one's layout, packed into our grid (written back as a resolution of its own on the next save) */
		NSArray *all = [[[_placement[@"NumberedDisplays"] firstObject] objectForKey: @"Resolutions"] firstObject] ? [_placement[@"NumberedDisplays"] firstObject][@"Resolutions"] : nil; res = [all firstObject]; if (res) _fresh = YES;
	}
	for (NSMutableDictionary *grp in res[@"Groups"]) {
		NSArray *o = grp[@"Origin"]; NSPoint origin = o.count == 2 ? NSMakePoint([o[0] doubleValue], [o[1] doubleValue]) : NSMakePoint(NCOrigin, NCOrigin);
		for (NSMutableDictionary *it in grp[@"Items"]) {
			NCWidget *wd = byId[it[@"Identifier"]]; if (!wd) continue;
			wd.column = [it[@"Column"] integerValue]; wd.row = [it[@"Row"] integerValue]; wd.zorder = [it[@"ZOrder"] integerValue]; wd.origin = origin; wd.item = _fresh ? nil : it;
			NSString *sz = [[it[@"Size"] allKeys] firstObject]; if (sz) { wd.size = NCSizeFromKey(sz); wd.family = NCFamilyOfSize(wd.size); }
			[placed addObject: wd];
		}
	}
	for (NCWidget *wd in [_widgets copy]) if (![placed containsObject: wd]) [_widgets removeObject: wd];       /* an instance without a place is not shown (the Mac keeps instances of widgets that were removed from this display's layout) */
	if (_fresh) { NSArray *wanted = [_widgets copy]; [_widgets removeAllObjects]; for (NCWidget *wd in wanted) { wd.origin = NSMakePoint(NCOrigin, NCOrigin); NSPoint p = wd.frame.origin; if ([self placeNearest: wd point: p]) [_widgets addObject: wd]; } }
	[_widgets sortUsingComparator: ^NSComparisonResult(NCWidget *a, NCWidget *b) { return a.zorder < b.zorder ? NSOrderedAscending : a.zorder > b.zorder ? NSOrderedDescending : NSOrderedSame; }];
	if (_widgets.count == 0 && !_placement && ![_prefs[@"instances"] count]) [self defaultLayout];
}

- (void)defaultLayout
{
	/* what the Mac the measurements come from showed after its first login: a small Calendar month, a small Weather beside it, a medium Photos below (nothing is written until the first change) */
	_fresh = YES; _placement = nil;
	NSArray *spec = @[ @[ @"month", @0, @0, @0 ], @[ @"weather", @0, @1, @0 ], @[ @"photos", @1, @0, @1 ] ];       /* drawer, size, column, row */
	for (NSArray *s in spec) {
		NCKind *k = nil; for (NCKind *c in [NCKind all]) if ([c.drawer isEqual: s[0]]) k = c;
		NCWidget *w = [NCWidget new]; w.uuid = [self newUUID]; w.kind = k.kind; w.extension = k.extension; w.container = k.container; w.size = (NCSize)[s[1] integerValue]; w.family = NCFamilyOfSize(w.size); w.info = k; w.column = [s[2] integerValue]; w.row = [s[3] integerValue]; w.origin = NSMakePoint(NCOrigin, NCOrigin); w.zorder = (NSInteger)_widgets.count + 1;
		w.archive = NCArchiveForWidget(w.kind, w.extension, w.container, w.family); [_widgets addObject: w];
	}
}

- (NSString *)newUUID { CFUUIDRef u = CFUUIDCreate(NULL); NSString *s = CFBridgingRelease(CFUUIDCreateString(NULL, u)); CFRelease(u); return s.uppercaseString; }

/* ---- the grid */
- (BOOL)isFreeAtColumn:(NSInteger)c row:(NSInteger)r size:(NCSize)s excluding:(NCWidget *)ex
{
	if (c < 0 || r < 0 || c + NCSizeCols(s) > [self columns] || r + NCSizeRows(s) > [self rows]) return NO;
	NSRect want = NSMakeRect(NCOrigin + c * NCCell + 1, NCOrigin + r * NCCell + 1, NCSizeCols(s) * NCCell - 2, NCSizeRows(s) * NCCell - 2);
	for (NCWidget *w in _widgets) if (w != ex && NSIntersectsRect(want, w.frame)) return NO;
	return YES;
}
- (BOOL)findNearestForSize:(NCSize)s point:(NSPoint)p excluding:(NCWidget *)ex column:(NSInteger *)oc row:(NSInteger *)or_
{
	double best = 1e18; BOOL found = NO;
	for (NSInteger r = 0; r + NCSizeRows(s) <= [self rows]; r++) for (NSInteger c = 0; c + NCSizeCols(s) <= [self columns]; c++) {
		if (![self isFreeAtColumn: c row: r size: s excluding: ex]) continue;
		double dx = NCOrigin + c * NCCell - p.x, dy = NCOrigin + r * NCCell - p.y, d = dx * dx + dy * dy; if (d < best - 1e-9) { best = d; *oc = c; *or_ = r; found = YES; }
	}
	return found;
}
- (BOOL)placeNearest:(NCWidget *)w point:(NSPoint)p { NSInteger c, r; if (![self findNearestForSize: w.size point: p excluding: w column: &c row: &r]) return NO; w.column = c; w.row = r; return YES; }

- (NCWidget *)addKind:(NCKind *)k size:(NCSize)s
{
	NSInteger c = 0, r = 0; BOOL found = NO;       /* the first free cell, row by row */
	for (r = 0; r + NCSizeRows(s) <= [self rows] && !found; r++) for (c = 0; c + NCSizeCols(s) <= [self columns]; c++) if ([self isFreeAtColumn: c row: r size: s excluding: nil]) { found = YES; break; }
	if (!found) return nil; r--;
	NCWidget *w = [NCWidget new]; w.uuid = [self newUUID]; w.kind = k.kind; w.extension = k.extension; w.container = k.container; w.size = s; w.family = NCFamilyOfSize(s); w.info = k; w.column = c; w.row = r; w.origin = NSMakePoint(NCOrigin, NCOrigin);
	NSInteger top = 0; for (NCWidget *o in _widgets) top = MAX(top, o.zorder); w.zorder = top + 1; w.archive = NCArchiveForWidget(w.kind, w.extension, w.container, w.family); [_widgets addObject: w]; return w;
}
- (void)remove:(NCWidget *)w { [_widgets removeObject: w]; [_removed addObject: w.uuid]; }
- (BOOL)resize:(NCWidget *)w to:(NCSize)s
{
	if (s == w.size) return YES; NCSize old = w.size; NSInteger oc = w.column, orow = w.row; w.size = s; NSInteger c, r;
	if ([self findNearestForSize: s point: w.frame.origin excluding: w column: &c row: &r]) { w.column = c; w.row = r; w.family = NCFamilyOfSize(s); w.archive = w.archive ? NCArchiveWithFamily(w.archive, w.family) : w.archive; return YES; }
	w.size = old; w.column = oc; w.row = orow; return NO;
}
- (BOOL)move:(NCWidget *)w toPoint:(NSPoint)p { NSInteger c, r; if (![self findNearestForSize: w.size point: p excluding: w column: &c row: &r]) return NO; BOOL moved = c != w.column || r != w.row; w.column = c; w.row = r; return moved || YES; }

/* ---- the preferences */
- (void)save
{
	NSMutableDictionary *res = [self resolutionCreating: YES]; NSMutableArray *groups = res[@"Groups"];
	if (![groups isKindOfClass: [NSMutableArray class]]) res[@"Groups"] = groups = [NSMutableArray array];
	if (!groups.count) [groups addObject: [NSMutableDictionary dictionaryWithObjectsAndKeys: @[ @(NCOrigin), @(NCOrigin) ], @"Origin", [NSMutableArray array], @"Items", nil]];
	NSMutableDictionary *home = groups[0]; if (![home[@"Items"] isKindOfClass: [NSMutableArray class]]) home[@"Items"] = [NSMutableArray array];
	for (NSMutableDictionary *r in [[[_placement[@"NumberedDisplays"] firstObject] objectForKey: @"Resolutions"] ?: @[] copy]) for (NSMutableDictionary *g in r[@"Groups"]) for (NSMutableDictionary *it in [g[@"Items"] copy]) if ([_removed containsObject: it[@"Identifier"]]) [g[@"Items"] removeObject: it];
	for (NCWidget *w in _widgets) {
		NSMutableDictionary *it = w.item; BOOL isNew = !it || ![self item: it isIn: res];
		if (isNew) { it = [NSMutableDictionary dictionary]; it[@"Identifier"] = w.uuid; [home[@"Items"] addObject: it]; w.item = it; w.origin = NSMakePoint([home[@"Origin"][0] doubleValue], [home[@"Origin"][1] doubleValue]); }
		it[@"Column"] = @(w.column); it[@"Row"] = @(w.row); it[@"Size"] = @{ NCSizeKey(w.size): @{} }; it[@"ZOrder"] = @(w.zorder ?: (NSInteger)[_widgets indexOfObject: w] + 1);
	}
	NSMutableDictionary *out = _prefs ?: [NSMutableDictionary dictionary]; NSMutableArray *inst = [NSMutableArray array]; for (NCWidget *w in _widgets) [inst addObject: [w instanceData]];
	out[@"instances"] = inst; out[@"DesktopWidgetPlacementStorage"] = NCBinary(_placement); if (!out[@"vers"]) out[@"vers"] = @1; _prefs = out; _fresh = NO; [_removed removeAllObjects];
	CFPreferencesSetAppValue(CFSTR("widgets"), (__bridge CFPropertyListRef)out, (__bridge CFStringRef)NCDomain()); CFPreferencesAppSynchronize((__bridge CFStringRef)NCDomain());
}
- (BOOL)item:(NSMutableDictionary *)it isIn:(NSMutableDictionary *)res { for (NSDictionary *g in res[@"Groups"]) if ([g[@"Items"] containsObject: it]) return YES; return NO; }
@end
