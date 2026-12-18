/* layouttool: the dev tool that produces and checks the layout files of apps (apps/NAME/layout; macOS only; run on the Mac VM).
 *   layouttool walk BUNDLE OUTDIR [NIB...]   loads each nib of BUNDLE (every .nib in its Resources when none given) with a dummy File's Owner and writes OUTDIR/<nib>.json:
 *                                            the live view tree (class, frame, texts, fonts, target/action, key equivalents, bindings, constraints, tool tips, accessibility)
 *   layouttool build LAYOUT.json OUT.json    builds every window of an OUR layout file with common/PearLayout.h and writes the same kind of tree (for the frame comparison)
 *   layouttool strings BUNDLE TABLE OUT.json KEY...   the English texts of those keys (a key ending in * is a prefix) of TABLE (.loctable or .strings) of BUNDLE
 * Facts about a layout only: no nib, image or file of Apple is copied.  Written for pearOS, BSD-2-Clause. */
#import <Cocoa/Cocoa.h>
#import "../../common/PearLayout.h"

@interface PearNibOwner : NSObject @end
@implementation PearNibOwner
- (void)setValue: (id)v forUndefinedKey: (NSString *)k {}
- (id)valueForUndefinedKey: (NSString *)k { return nil; }
- (NSMethodSignature *)methodSignatureForSelector: (SEL)s { return [NSMethodSignature signatureWithObjCTypes: "v@:@"]; }
- (void)forwardInvocation: (NSInvocation *)i {}
@end

static NSArray *R(NSRect r) { return @[@(r.origin.x), @(r.origin.y), @(r.size.width), @(r.size.height)]; }
static void Put(NSMutableDictionary *d, NSString *k, id v) { if (v) d[k] = v; }
static NSDictionary *DColor(NSColor *c) {
	if (!c) return nil;
	if (c.type == NSColorTypeCatalog) return @{ @"catalog": c.catalogNameComponent ?: @"", @"name": c.colorNameComponent ?: @"" };
	NSColor *s = [c colorUsingColorSpace: NSColorSpace.sRGBColorSpace]; if (!s) return @{ @"description": c.description };
	return @{ @"rgba": @[@(s.redComponent), @(s.greenComponent), @(s.blueComponent), @(s.alphaComponent)] };
}
static NSDictionary *DFont(NSFont *f) {
	if (!f) return nil; NSDictionary *tr = [f.fontDescriptor objectForKey: NSFontTraitsAttribute];
	return @{ @"name": f.fontName, @"size": @(f.pointSize), @"system": @([f.fontName hasPrefix: @"."]), @"weight": tr[NSFontWeightTrait] ?: @0, @"italic": @((f.fontDescriptor.symbolicTraits & NSFontDescriptorTraitItalic) != 0) };
}
static NSDictionary *DImage(NSImage *i) {
	if (!i) return nil; NSMutableDictionary *d = [NSMutableDictionary dictionary]; Put(d, @"name", i.name); d[@"size"] = @[@(i.size.width), @(i.size.height)]; d[@"template"] = @(i.isTemplate);
	NSRange r = [i.description rangeOfString: @"url:file://"];   /* only the picture's file name is kept, as a hint for which symbol replaces it */
	if (r.location != NSNotFound) { NSString *rest = [i.description substringFromIndex: NSMaxRange(r)]; NSRange e = [rest rangeOfCharacterFromSet: [NSCharacterSet characterSetWithCharactersInString: @" >\n"]]; if (e.location != NSNotFound) rest = [rest substringToIndex: e.location]; d[@"source"] = rest.lastPathComponent.stringByRemovingPercentEncoding; }
	else { NSRange s = [i.description rangeOfString: @"symbol"]; if (s.location != NSNotFound) d[@"description"] = i.description; }
	return d;
}
static id ByKey(id o, NSString *k) { @try { return [o valueForKey: k]; } @catch (id e) { return nil; } }

static NSMapTable *gPath;
/* the frames as the nib stored them (before any layout pass): with auto layout the designer's positions; views that Apple's code shows or hides depending on the state sit at unresolved places after a layout pass */
static NSMapTable *gDesigned;
static void Snap(NSView *v) { if (!gDesigned) gDesigned = [NSMapTable strongToStrongObjectsMapTable]; [gDesigned setObject: [NSValue valueWithRect: v.frame] forKey: v]; for (NSView *s in v.subviews) Snap(s); }
static void Assign(NSView *v, NSString *p) { [gPath setObject: p forKey: v]; NSUInteger i = 0; for (NSView *s in v.subviews) Assign(s, [p stringByAppendingFormat: @".%lu", (unsigned long)i++]); }
static NSString *Ref(id o) { if (!o) return nil; NSString *p = [gPath objectForKey: o]; return p ?: [NSString stringWithFormat: @"%@", NSStringFromClass([o class])]; }

static NSDictionary *DView(NSView *v) {
	NSMutableDictionary *d = [NSMutableDictionary dictionary]; d[@"class"] = NSStringFromClass([v class]); d[@"path"] = Ref(v); d[@"frame"] = R(v.frame);
	{ NSValue *ds = [gDesigned objectForKey: v]; if (ds && !NSEqualRects(ds.rectValue, v.frame)) d[@"designedFrame"] = R(ds.rectValue); }
	if (v.hidden) d[@"hidden"] = @YES; Put(d, @"tooltip", v.toolTip); Put(d, @"identifier", v.identifier);
	if (v.autoresizingMask) d[@"autoresizingMask"] = @(v.autoresizingMask);
	if (!v.translatesAutoresizingMaskIntoConstraints) d[@"autolayout"] = @YES;
	Put(d, @"axLabel", v.accessibilityLabel); Put(d, @"axIdentifier", v.accessibilityIdentifier); Put(d, @"axHelp", v.accessibilityHelp); Put(d, @"axRole", v.accessibilityRole); Put(d, @"axSubrole", v.accessibilitySubrole);
	if ([v isKindOfClass: [NSControl class]]) {
		NSControl *c = (NSControl *)v; if ([c isKindOfClass: [NSTextField class]]) d[@"text"] = c.stringValue ?: @""; Put(d, @"font", DFont(c.font)); d[@"alignment"] = @(c.alignment); d[@"enabled"] = @(c.enabled); if (c.tag) d[@"tag"] = @(c.tag);
		d[@"controlSize"] = @(c.controlSize);
		if (c.action) d[@"action"] = NSStringFromSelector(c.action); if (c.target) d[@"targetClass"] = NSStringFromClass([c.target class]);
		if (c.cell.isBezeled || [c isKindOfClass: [NSTextField class]]) {}
	}
	if ([v isKindOfClass: [NSButton class]]) {
		NSButton *b = (NSButton *)v; d[@"title"] = b.title ?: @""; Put(d, @"altTitle", b.alternateTitle.length ? b.alternateTitle : nil); d[@"state"] = @(b.state); d[@"bezelStyle"] = @(b.bezelStyle); d[@"bordered"] = @(b.isBordered);
		d[@"keyEquivalent"] = b.keyEquivalent ?: @""; d[@"imagePosition"] = @(b.imagePosition); Put(d, @"image", DImage(b.image)); Put(d, @"alternateImage", DImage(b.alternateImage));
		NSButtonCell *cell = b.cell; d[@"showsStateBy"] = @(cell.showsStateBy); d[@"highlightsBy"] = @(cell.highlightsBy); d[@"allowsMixedState"] = @(b.allowsMixedState);
		id bt = ByKey(cell, @"buttonType"); if (!bt) bt = ByKey(cell, @"_buttonType"); if (!bt) bt = ByKey(b, @"buttonType"); if (bt) d[@"buttonTypeRaw"] = bt;
		/* NSButtonType: 0 momentary light, 1 push on/off, 2 toggle, 3 switch (check box), 4 radio, 5 momentary change, 6 on/off, 7 momentary push in, 8 accelerator, 9 multi level accelerator */
		NSInteger t = bt ? [bt integerValue] : -1; d[@"buttonType"] = t == 3 ? @"checkbox" : t == 4 ? @"radio" : @"push";
		if (b.keyEquivalentModifierMask) d[@"keyEquivalentModifiers"] = @(b.keyEquivalentModifierMask);
		if (b.isHighlighted) d[@"highlighted"] = @YES;
	}
	if ([v isKindOfClass: [NSTextField class]]) {
		NSTextField *t = (NSTextField *)v; d[@"editable"] = @(t.isEditable); d[@"selectable"] = @(t.isSelectable); d[@"bezeled"] = @(t.isBezeled); d[@"bordered"] = @(t.isBordered); d[@"bezelStyle"] = @(t.bezelStyle);
		d[@"drawsBackground"] = @(t.drawsBackground); Put(d, @"backgroundColor", DColor(t.backgroundColor)); Put(d, @"textColor", DColor(t.textColor)); d[@"lineBreak"] = @(t.lineBreakMode);
		d[@"maxLines"] = @(t.maximumNumberOfLines); d[@"preferredMaxWidth"] = @(t.preferredMaxLayoutWidth); Put(d, @"placeholder", t.placeholderString); d[@"usesSingleLineMode"] = @(t.usesSingleLineMode);
		if (t.attributedStringValue.length) { NSRange r; NSUInteger runs = 0, loc = 0; while (loc < t.attributedStringValue.length) { [t.attributedStringValue attributesAtIndex: loc effectiveRange: &r]; runs++; loc = NSMaxRange(r); } if (runs > 1) d[@"attributedRuns"] = @(runs); }
	}
	if ([v isKindOfClass: [NSImageView class]]) { NSImageView *i = (NSImageView *)v; Put(d, @"image", DImage(i.image)); d[@"imageScaling"] = @(i.imageScaling); d[@"imageAlignment"] = @(i.imageAlignment); d[@"editable"] = @(i.isEditable); }
	if ([v isKindOfClass: [NSProgressIndicator class]]) {
		NSProgressIndicator *p = (NSProgressIndicator *)v; d[@"style"] = @(p.style); d[@"indeterminate"] = @(p.isIndeterminate); d[@"min"] = @(p.minValue); d[@"max"] = @(p.maxValue); d[@"displayedWhenStopped"] = @(p.isDisplayedWhenStopped);
	}
	if ([v isKindOfClass: [NSPopUpButton class]]) { NSPopUpButton *p = (NSPopUpButton *)v; d[@"pullsDown"] = @(p.pullsDown); d[@"items"] = p.itemTitles; d[@"selectedIndex"] = @(p.indexOfSelectedItem); }
	if ([v isKindOfClass: [NSSegmentedControl class]]) {
		NSSegmentedControl *s = (NSSegmentedControl *)v; NSMutableArray *g = [NSMutableArray array]; d[@"segmentStyle"] = @(s.segmentStyle); d[@"trackingMode"] = @(s.trackingMode);
		for (NSInteger i = 0; i < s.segmentCount; i++) { NSMutableDictionary *e = [NSMutableDictionary dictionary]; e[@"label"] = [s labelForSegment: i] ?: @""; e[@"width"] = @([s widthForSegment: i]); e[@"enabled"] = @([s isEnabledForSegment: i]); e[@"selected"] = @([s isSelectedForSegment: i]); Put(e, @"image", DImage([s imageForSegment: i])); Put(e, @"tooltip", [s toolTipForSegment: i]); [g addObject: e]; }
		d[@"segments"] = g;
	}
	if ([v isKindOfClass: [NSMatrix class]]) {
		NSMatrix *m = (NSMatrix *)v; NSMutableArray *cs = [NSMutableArray array]; d[@"rows"] = @(m.numberOfRows); d[@"cols"] = @(m.numberOfColumns); d[@"matrixMode"] = @(m.mode); d[@"cellSize"] = @[@(m.cellSize.width), @(m.cellSize.height)];
		for (NSInteger r = 0; r < m.numberOfRows; r++) for (NSInteger c = 0; c < m.numberOfColumns; c++) { NSCell *x = [m cellAtRow: r column: c]; if (!x) continue; [cs addObject: @{ @"title": x.title ?: @"", @"state": @(x.state), @"tag": @(x.tag), @"frame": R([m cellFrameAtRow: r column: c]), @"class": NSStringFromClass([x class]) }]; }
		d[@"cells"] = cs; d[@"text"] = @"";
	}
	if ([v isKindOfClass: [NSBox class]]) { NSBox *b = (NSBox *)v; d[@"title"] = b.title ?: @""; d[@"boxType"] = @(b.boxType); d[@"titlePosition"] = @(b.titlePosition); d[@"transparent"] = @(b.isTransparent); Put(d, @"fillColor", DColor(b.fillColor));
		d[@"borderWidth"] = @(b.borderWidth); d[@"cornerRadius"] = @(b.cornerRadius); d[@"borderType"] = @(b.borderType); Put(d, @"borderColor", DColor(b.borderColor)); d[@"contentViewMarginsRaw"] = @[@(b.contentViewMargins.width), @(b.contentViewMargins.height)]; }
	if ([v isKindOfClass: [NSStackView class]]) { NSStackView *s = (NSStackView *)v; d[@"orientation"] = @(s.orientation); d[@"spacing"] = @(s.spacing); d[@"stackAlignment"] = @(s.alignment); d[@"distribution"] = @(s.distribution); d[@"edgeInsets"] = @[@(s.edgeInsets.top), @(s.edgeInsets.left), @(s.edgeInsets.bottom), @(s.edgeInsets.right)]; }
	if ([v isKindOfClass: [NSTableView class]]) {
		NSTableView *t = (NSTableView *)v; NSMutableArray *cs = [NSMutableArray array]; for (NSTableColumn *c in t.tableColumns) [cs addObject: @{ @"identifier": c.identifier ?: @"", @"title": c.title ?: @"", @"width": @(c.width) }];
		d[@"columns"] = cs; d[@"rowHeight"] = @(t.rowHeight); d[@"hasHeader"] = @(t.headerView != nil);
	}
	if ([v isKindOfClass: [NSTextView class]]) { d[@"text"] = ((NSTextView *)v).string ?: @""; d[@"editable"] = @(((NSTextView *)v).isEditable); Put(d, @"font", DFont(((NSTextView *)v).font)); }
	/* bindings */
	NSMutableDictionary *bs = [NSMutableDictionary dictionary];
	for (NSString *n in [v exposedBindings]) { NSDictionary *i = [v infoForBinding: n]; if (!i) continue; bs[n] = @{ @"object": NSStringFromClass([i[NSObservedObjectKey] class]), @"keyPath": i[NSObservedKeyPathKey] ?: @"", @"options": [[i[NSOptionsKey] allKeys] sortedArrayUsingSelector: @selector(compare:)] ?: @[] }; }
	if (bs.count) d[@"bindings"] = bs;
	/* constraints held by this view */
	NSMutableArray *cs = [NSMutableArray array];
	for (NSLayoutConstraint *c in v.constraints) {
		NSMutableDictionary *e = [NSMutableDictionary dictionary]; Put(e, @"first", Ref(c.firstItem)); e[@"firstAttr"] = @(c.firstAttribute); e[@"relation"] = @(c.relation); Put(e, @"second", Ref(c.secondItem)); e[@"secondAttr"] = @(c.secondAttribute);
		e[@"constant"] = @(c.constant); e[@"multiplier"] = @(c.multiplier); e[@"priority"] = @(c.priority); Put(e, @"id", c.identifier); [cs addObject: e];
	}
	if (cs.count) d[@"constraints"] = cs;
	NSMutableArray *kids = [NSMutableArray array];
	/* the insides of a control (the hosting views AppKit puts into buttons and labels) are not part of the layout */
	if ([v isKindOfClass: [NSControl class]] && ![v isKindOfClass: [NSTableView class]]) {} else for (NSView *s in v.subviews) { if ([s isKindOfClass: [NSScroller class]] || [NSStringFromClass([s class]) hasPrefix: @"_"]) continue; [kids addObject: DView(s)]; }
	if (kids.count) d[@"children"] = kids;
	return d;
}

static NSDictionary *DWindow(NSWindow *w, NSString *nib, NSUInteger idx) {
	NSMutableDictionary *d = [NSMutableDictionary dictionary];
	/* a window that was never on screen has not run its auto layout: show it invisibly (alpha 0), let the run loop turn, lay out */
	CGFloat al = w.alphaValue; w.alphaValue = 0; [w orderFront: nil]; [[NSRunLoop currentRunLoop] runUntilDate: [NSDate dateWithTimeIntervalSinceNow: 0.4]]; [w layoutIfNeeded]; [w.contentView layoutSubtreeIfNeeded]; w.alphaValue = al;
	gPath = [NSMapTable strongToStrongObjectsMapTable]; Assign(w.contentView, @"0");
	d[@"id"] = [NSString stringWithFormat: @"%@#%lu", nib, (unsigned long)idx]; d[@"class"] = NSStringFromClass([w class]); d[@"title"] = w.title ?: @"";
	d[@"styleMask"] = @(w.styleMask); d[@"frameSize"] = @[@(w.frame.size.width), @(w.frame.size.height)]; NSRect c = [w contentRectForFrameRect: w.frame]; d[@"contentSize"] = @[@(c.size.width), @(c.size.height)];
	d[@"minSize"] = @[@(w.minSize.width), @(w.minSize.height)]; d[@"maxSize"] = @[@(MIN(w.maxSize.width, 1e6)), @(MIN(w.maxSize.height, 1e6))]; d[@"level"] = @(w.level);
	d[@"hasShadow"] = @(w.hasShadow); d[@"movableByBackground"] = @(w.isMovableByWindowBackground); d[@"titlebarTransparent"] = @(w.titlebarAppearsTransparent); d[@"titleVisibility"] = @(w.titleVisibility);
	d[@"collectionBehavior"] = @(w.collectionBehavior); d[@"hidesOnDeactivate"] = @(w.hidesOnDeactivate); d[@"releasedWhenClosed"] = @(w.releasedWhenClosed); d[@"hasToolbar"] = @(w.toolbar != nil);
	Put(d, @"axSubrole", w.accessibilitySubrole); Put(d, @"frameAutosaveName", w.frameAutosaveName.length ? w.frameAutosaveName : nil);
	NSButtonCell *db = w.defaultButtonCell; if (db) d[@"defaultButton"] = db.title ?: @"";
	if (w.initialFirstResponder) d[@"initialFirstResponder"] = Ref(w.initialFirstResponder);
	d[@"contentView"] = DView(w.contentView); [w orderOut: nil]; return d;
}

static BOOL Write(id obj, NSString *path) {
	NSError *e = nil; NSData *j = [NSJSONSerialization dataWithJSONObject: obj options: NSJSONWritingPrettyPrinted | NSJSONWritingSortedKeys error: &e];
	if (!j) { fprintf(stderr, "json: %s\n", e.description.UTF8String); return NO; } return [j writeToFile: path atomically: YES];
}

static int Walk(NSString *bundlePath, NSString *out, NSArray *only) {
	NSBundle *b = [NSBundle bundleWithPath: bundlePath]; if (!b) { fprintf(stderr, "no bundle %s\n", bundlePath.UTF8String); return 1; }
	NSMutableOrderedSet *names = [NSMutableOrderedSet orderedSet];
	if (only.count) [names addObjectsFromArray: only];
	else { NSDirectoryEnumerator *en = [NSFileManager.defaultManager enumeratorAtPath: b.bundlePath]; for (NSString *p in en) if ([p.pathExtension isEqual: @"nib"] && ![p containsString: @"/Frameworks/"]) [names addObject: p.lastPathComponent.stringByDeletingPathExtension]; }
	[NSFileManager.defaultManager createDirectoryAtPath: out withIntermediateDirectories: YES attributes: nil error: nil];
	for (NSString *name in names) {
		NSNib *nib = [[NSNib alloc] initWithNibNamed: name bundle: b]; if (!nib) { printf("%s: cannot load\n", name.UTF8String); continue; }
		NSArray *objs = nil; PearNibOwner *o = [PearNibOwner new]; if (![nib instantiateWithOwner: o topLevelObjects: &objs]) { printf("%s: instantiate failed\n", name.UTF8String); continue; }
		NSMutableArray *wins = [NSMutableArray array], *objects = [NSMutableArray array]; NSUInteger wi = 0, oi = 0;
		gDesigned = nil; for (id x in objs) { if ([x isKindOfClass: [NSWindow class]]) Snap([x contentView]); else if ([x isKindOfClass: [NSView class]]) Snap(x); }
		for (id x in objs) {
			if ([x isKindOfClass: [NSWindow class]]) [wins addObject: DWindow(x, name, wi++)];
			else if ([x isKindOfClass: [NSView class]]) { gPath = [NSMapTable strongToStrongObjectsMapTable]; Assign(x, @"0"); [objects addObject: @{ @"id": [NSString stringWithFormat: @"%@/%lu", name, (unsigned long)oi++], @"view": DView(x) }]; }
			else if ([x isKindOfClass: [NSViewController class]]) { NSView *v = [(NSViewController *)x view]; gPath = [NSMapTable strongToStrongObjectsMapTable]; Assign(v, @"0"); [objects addObject: @{ @"id": [NSString stringWithFormat: @"%@/%lu", name, (unsigned long)oi++], @"viewController": NSStringFromClass([x class]), @"view": DView(v) }]; }
		}
		NSMutableArray *others = [NSMutableArray array]; for (id x in objs) if (![x isKindOfClass: [NSWindow class]] && ![x isKindOfClass: [NSView class]]) [others addObject: NSStringFromClass([x class])];
		NSDictionary *f = @{ @"provenance": @"Measured on macOS 26.7.2 by walking the live view tree of the nib loaded on a Mac VM (facts about a layout; not Apple's nib).", @"source": [name stringByAppendingString: @".nib"], @"bundle": bundlePath.lastPathComponent, @"windows": wins, @"objects": objects, @"otherTopLevel": others };
		Write(f, [out stringByAppendingPathComponent: [name stringByAppendingString: @".json"]]); printf("%s: %lu windows, %lu views\n", name.UTF8String, (unsigned long)wins.count, (unsigned long)objects.count);
	}
	return 0;
}

static int Build(NSString *layout, NSString *out) {
	NSData *dt = [NSData dataWithContentsOfFile: layout]; NSDictionary *f = dt ? [NSJSONSerialization JSONObjectWithData: dt options: 0 error: nil] : nil; if (!f) { fprintf(stderr, "bad layout %s\n", layout.UTF8String); return 1; }
	NSMutableArray *wins = [NSMutableArray array], *objects = [NSMutableArray array]; NSUInteger i = 0;
	for (NSDictionary *wd in f[@"windows"]) { NSWindow *w = PearLayoutWindow(f, wd[@"id"], nil); if (w) [wins addObject: DWindow(w, f[@"source"] ?: @"layout", i)]; i++; }
	for (NSDictionary *od in f[@"objects"]) { NSView *v = PearLayoutObject(f, od[@"id"], nil); if (v) { gPath = [NSMapTable strongToStrongObjectsMapTable]; Assign(v, @"0"); [objects addObject: @{ @"id": od[@"id"], @"view": DView(v) }]; } }
	return Write(@{ @"windows": wins, @"objects": objects }, out) ? 0 : 1;
}

static NSDictionary *StringsOf(NSString *bundlePath, NSString *table, NSArray *keys);
/* strings-from KEYS.txt OUT.json: each line "BUNDLE|TABLE|key<US>key..." (US = 0x1f) */
static int StringsFrom(NSString *keysFile, NSString *out) {
	NSString *t = [NSString stringWithContentsOfFile: keysFile encoding: NSUTF8StringEncoding error: nil]; NSMutableArray *r = [NSMutableArray array];
	for (NSString *l in [t componentsSeparatedByString: @"\n"]) {
		NSArray *p = [l componentsSeparatedByString: @"|"]; if (p.count < 3) continue;
		NSString *keys = [[p subarrayWithRange: NSMakeRange(2, p.count - 2)] componentsJoinedByString: @"|"];
		[r addObject: StringsOf(p[0], p[1], [keys componentsSeparatedByString: @"\x1f"])];
	}
	return Write(@{ @"tables": r }, out) ? 0 : 1;
}
static NSDictionary *StringsOf(NSString *bundlePath, NSString *table, NSArray *keys) {
	NSBundle *b = [NSBundle bundleWithPath: bundlePath]; if (!b) { printf("%s: no bundle\n", bundlePath.UTF8String); return @{ @"bundle": bundlePath.lastPathComponent, @"table": table, @"strings": @{}, @"missingBundle": @YES }; }
	NSDictionary *all = nil; NSString *lp = [b pathForResource: table ofType: @"loctable"];
	if (lp) { NSDictionary *lt = [NSDictionary dictionaryWithContentsOfFile: lp]; all = lt[@"en"] ?: lt[@"en_US"] ?: lt[@"Base"]; }
	if (!all) { for (NSString *lang in @[@"en", @"Base"]) { NSString *sp = [b pathForResource: table ofType: @"strings" inDirectory: nil forLocalization: lang]; if (sp) { all = [NSDictionary dictionaryWithContentsOfFile: sp]; if (all) break; } } }
	NSMutableDictionary *r = [NSMutableDictionary dictionary];
	for (NSString *k in keys) {
		if ([k hasSuffix: @"*"]) { NSString *pre = [k substringToIndex: k.length - 1]; for (NSString *x in all) if ([x hasPrefix: pre]) r[x] = all[x]; }
		else { NSString *s = all[k] ?: [b localizedStringForKey: k value: @"\x01m" table: table]; if (s && ![s isEqual: @"\x01m"]) r[k] = s; }
	}
	printf("%s %s: table %s, %lu of %lu keys found\n", bundlePath.lastPathComponent.UTF8String, table.UTF8String, all ? "read" : "MISSING", (unsigned long)r.count, (unsigned long)keys.count);
	return @{ @"bundle": bundlePath.lastPathComponent, @"table": table, @"strings": r, @"tableRead": @(all != nil), @"tableKeys": @(all.count) };
}
static int Strings(NSString *bundlePath, NSString *table, NSString *out, NSArray *keys) { return Write(StringsOf(bundlePath, table, keys), out) ? 0 : 1; }

int main(int argc, const char *argv[]) {
	@autoreleasepool {
		[NSApplication sharedApplication]; [NSApp setActivationPolicy: NSApplicationActivationPolicyAccessory];
		NSMutableArray *a = [NSMutableArray array]; for (int i = 1; i < argc; i++) [a addObject: @(argv[i])];
		if (a.count >= 3 && [a[0] isEqual: @"walk"]) return Walk(a[1], a[2], [a subarrayWithRange: NSMakeRange(3, a.count - 3)]);
		if (a.count == 3 && [a[0] isEqual: @"build"]) return Build(a[1], a[2]);
		if (a.count == 3 && [a[0] isEqual: @"strings-from"]) return StringsFrom(a[1], a[2]);
		if (a.count >= 5 && [a[0] isEqual: @"strings"]) return Strings(a[1], a[2], a[3], [a subarrayWithRange: NSMakeRange(4, a.count - 4)]);
		fprintf(stderr, "usage: layouttool walk BUNDLE OUTDIR [NIB...] | build LAYOUT.json OUT.json | strings BUNDLE TABLE OUT.json KEY...\n"); return 2;
	}
}
