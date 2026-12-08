// BSD-2-Clause. Test aid "tbprobe": the toolbar of every visible window (items with their properties and ivars, the item views, pop-up cells, symbol images) to /tmp/tbprobe-PID.txt.
// The same code runs as a signal driven dylib on the Mac (Solarium/tools/layer-dump/tbprobe.m) so that the real Finder's toolbar and ours can be compared line by line (Solarium/docs/FINDER-GLASS.md section 5b).
#import "FCCommon.h"
#import <objc/runtime.h>
#import <objc/message.h>
#import <dlfcn.h>

static id G(id o, NSString *k) { @try { return [o valueForKey: k]; } @catch (id e) { return nil; } }       /* KVC: the AppKit headers of this build are stubs */
static NSInteger GI(id o, const char *sel) { SEL s = NSSelectorFromString(@(sel)); if (![o respondsToSelector: s]) return -999; return ((NSInteger (*)(id, SEL))objc_msgSend)(o, s); }
static NSString *Short(id v) {
    NSString *s = v ? [[v description] stringByReplacingOccurrencesOfString:@"\n" withString:@" "] : @"nil";
    return s.length > 240 ? [[s substringToIndex:240] stringByAppendingString:@"..."] : s;
}
static void Dump(NSMutableString *s, NSString *ind, id obj) {
    for (Class c = [obj class]; c && c != [NSObject class] && c != [NSResponder class]; c = class_getSuperclass(c)) {
        static NSSet *ok; static dispatch_once_t once; dispatch_once(&once, ^{ ok = [NSSet setWithArray:@[@"itemIdentifier",@"label",@"paletteLabel",@"visibilityPriority",@"minSize",@"maxSize",@"bordered",@"navigational",@"enabled",@"showsIndicator",@"controlRepresentation",@"selectionMode",@"selectedIndex",@"preferredWidthForSearchFieldRepresentation",@"resignsFirstResponderWithCancelButton",@"searchField",@"tag",@"toolTip",@"menuFormRepresentation",@"displayMode",@"sizeMode",@"showsBaselineSeparator",@"allowsUserCustomization",@"centeredItemIdentifiers",@"itemIdentifiers",@"arrowPosition",@"pullsDown",@"bezelStyle",@"controlSize",@"imagePosition",@"showsDisclosureChevron",@"preferredEdge",@"autoenablesItems",@"cellSize",@"isBordered",@"title",@"alignment",@"isTransparent",@"showsBorderOnlyWhileMouseInside",@"bezelColor",@"contentTintColor",@"hasDestructiveAction",@"imageScaling",@"symbolConfiguration",@"style",@"isNavigational",@"isEnabled",@"isBordered",@"isHidden",@"allowsExpansionToolTips",@"alwaysShowsToolbarItemButtonFrame",@"segmentCount",@"segmentStyle",@"trackingMode",@"selectedSegment",@"segmentDistribution",@"placeholderString",@"sendsSearchStringImmediately",@"sendsWholeSearchString",@"centersPlaceholder",@"maximumRecents",@"cancelButtonCell",@"searchButtonCell",@"preferredMaxLayoutWidth",@"intrinsicContentSize",@"fittingSize",@"widthAdjustLimit",@"usesSingleLineMode"]]; });
        unsigned n = 0; objc_property_t *pl = class_copyPropertyList(c, &n);
        for (unsigned i = 0; i < n; i++) {
            NSString *k = @(property_getName(pl[i])); id v = nil;
            if (![ok containsObject:k]) continue;
            @try { v = [obj valueForKey:k]; } @catch (id e) { v = @"<unreadable>"; }
            [s appendFormat:@"%@.%@ = %@\n", ind, k, Short(v)];
        }
        free(pl);
        unsigned m = 0; Ivar *il = class_copyIvarList(c, &m);
        for (unsigned i = 0; i < m; i++) {
            const char *t = ivar_getTypeEncoding(il[i]); NSString *nm = @(ivar_getName(il[i])); NSString *val = nil;
            @try {
                if (t[0] == '@') val = Short(object_getIvar(obj, il[i]));
                else { char *p = (char *)(__bridge void *)obj + ivar_getOffset(il[i]);
                    if (t[0] == 'B' || t[0] == 'c' || t[0] == 'C') val = [NSString stringWithFormat:@"%d", *(unsigned char *)p];
                    else if (t[0] == 'q' || t[0] == 'Q' || t[0] == 'l') val = [NSString stringWithFormat:@"%lld", *(long long *)p];
                    else if (t[0] == 'i' || t[0] == 'I') val = [NSString stringWithFormat:@"%d", *(int *)p];
                    else if (t[0] == 'd') val = [NSString stringWithFormat:@"%g", *(double *)p];
                    else if (t[0] == '{' && strstr(t, "CGSize")) val = [NSString stringWithFormat:@"%g x %g", *(double *)p, *(double *)(p + 8)];
                    else if (t[0] == '{' && strstr(t, "CGRect")) val = [NSString stringWithFormat:@"%g %g %g %g", *(double *)p, *(double *)(p + 8), *(double *)(p + 16), *(double *)(p + 24)]; }
            } @catch (id e) {}
            if (val) [s appendFormat:@"%@  ivar %@ = %@\n", ind, nm, val];
        }
        free(il);
    }
}
static void DumpImage(NSMutableString *s, NSString *ind, id im) {
    if (!im) return;
    [s appendFormat:@"%@image %@ size %@ template %ld\n", ind, Short(im), Short(G(im, @"size")), (long)GI(im, "isTemplate")];
    [s appendFormat:@"%@  symbolConfiguration %@\n", ind, Short(G(im, @"symbolConfiguration"))];
    for (id r in G(im, @"representations") ?: @[]) { [s appendFormat:@"%@  rep %@\n", ind, NSStringFromClass([r class])]; Dump(s, [ind stringByAppendingString:@"    "], r); }
}
static BOOL IsA(id o, const char *cls) { Class c = NSClassFromString(@(cls)); return c && [o isKindOfClass: c]; }
static void Walk(NSMutableString *s, id v, int d) {
    NSString *ind = [@"" stringByPaddingToLength:d * 2 withString:@" " startingAtIndex:0];
    NSString *cn = NSStringFromClass([v class]);
    [s appendFormat:@"%@[%@] frame=%@ hidden=%ld\n", ind, cn, Short(G(v, @"frame")), (long)GI(v, "isHidden")];
    if (![cn hasPrefix:@"_Tt"] && ![cn containsString:@"."] && (IsA(v, "NSControl") || [cn containsString:@"Toolbar"] || [cn containsString:@"Search"])) {
        Dump(s, [ind stringByAppendingString:@"  v"], v);
        if (IsA(v, "NSControl")) {
            id cell = G(v, @"cell"); if (cell) { [s appendFormat:@"%@  cell %@\n", ind, NSStringFromClass([cell class])]; Dump(s, [ind stringByAppendingString:@"    c"], cell);
                [s appendFormat:@"%@    _applicableArrowLocation = %ld\n", ind, (long)GI(cell, "_applicableArrowLocation")];
                [s appendFormat:@"%@    _showsDisclosureChevron = %ld\n", ind, (long)GI(cell, "_showsDisclosureChevron")];
                if (IsA(cell, "NSPopUpButtonCell")) { id ii = nil; @try { ii = ((id (*)(id, SEL))objc_msgSend)(cell, NSSelectorFromString(@"_indicatorImage")); } @catch (id e) {} [s appendFormat:@"%@    _indicatorImage = %@\n", ind, Short(ii)]; DumpImage(s, [ind stringByAppendingString:@"      "], ii);
                    id vp = G(cell, @"_visualProvider"); id vi = nil; @try { vi = ((id (*)(id, SEL))objc_msgSend)(vp, NSSelectorFromString(@"indicatorImage")); } @catch (id e) {} [s appendFormat:@"%@    visualProvider %@ indicatorImage = %@\n", ind, NSStringFromClass([vp class]), Short(vi)]; DumpImage(s, [ind stringByAppendingString:@"      "], vi); }
            }
            if (IsA(v, "NSSegmentedControl")) { NSInteger n = GI(v, "segmentCount"); for (NSInteger i = 0; i < n; i++) { id im = ((id (*)(id, SEL, NSInteger))objc_msgSend)(v, NSSelectorFromString(@"imageForSegment:"), i); [s appendFormat:@"%@  segment %ld\n", ind, (long)i]; DumpImage(s, [ind stringByAppendingString:@"    "], im); } }
            if (IsA(v, "NSButton")) DumpImage(s, [ind stringByAppendingString:@"  "], G(v, @"image"));
            if (IsA(v, "NSPopUpButton")) for (id mi in G(v, @"itemArray") ?: @[]) { [s appendFormat:@"%@  menuitem '%@'\n", ind, G(mi, @"title")]; DumpImage(s, [ind stringByAppendingString:@"    "], G(mi, @"image")); }
        }
    }
    for (id c in G(v, @"subviews") ?: @[]) Walk(s, c, d + 1);
}
void FCToolbarProbe(void) {
    NSMutableString *s = [NSMutableString string];
    for (id w in G(NSApp, @"windows") ?: @[]) {
        id tb = G(w, @"toolbar"); if (!tb || !GI(w, "isVisible")) continue;
        [s appendFormat:@"=== window %@ frame %@ toolbar %@\n", NSStringFromClass([w class]), Short(G(w, @"frame")), NSStringFromClass([tb class])];
        Dump(s, @"toolbar", tb);
        int i = 0;
        for (id it in G(tb, @"items") ?: @[]) {
            [s appendFormat:@"--- item %d <%@> id=%@ view=%@\n", i++, NSStringFromClass([it class]), G(it, @"itemIdentifier"), NSStringFromClass([G(it, @"view") class])];
            Dump(s, @"  item", it);
            DumpImage(s, @"  ", G(it, @"image"));
            if (IsA(it, "NSToolbarItemGroup")) for (id sub in G(it, @"subitems") ?: @[]) { [s appendFormat:@"  sub <%@> id=%@ label=%@\n", NSStringFromClass([sub class]), G(sub, @"itemIdentifier"), G(sub, @"label")]; DumpImage(s, @"    ", G(sub, @"image")); }
        }
        [s appendString:@"--- views\n"];
        Walk(s, G(G(w, @"contentView"), @"superview"), 0);
    }
    [s writeToFile:[NSString stringWithFormat:@"/tmp/tbprobe-%d.txt", getpid()] atomically:YES encoding:NSUTF8StringEncoding error:nil];
}

/* ---- symbol trace (test aid, only when /tmp/fc-symhook exists): what asks the symbol catalogues for what, and what answers.  SwiftUI's Image(systemName:) reaches CoreUI through SFSCoreGlyphsBundle (namedVectorGlyphWithName:...glyphContinuousSize:...locale:) and
 * NSImage's imageWithSystemSymbolName: through the older call; the toolbar pop-ups of AppKit draw their chevrons as SwiftUI symbols, so a request that is answered with nil there is a chevron that is missing here.  Lines go to /tmp/symhook.txt. ---- */
static void SymLog(NSString *fmt, ...) { va_list ap; va_start(ap, fmt); NSString *s = [[NSString alloc] initWithFormat: fmt arguments: ap]; va_end(ap); FILE *f = fopen("/tmp/symhook.txt", "a"); if (f) { fputs(s.UTF8String, f); fputc('\n', f); fclose(f); } }
static NSString *GlyphProps(id g) { if (!g) return @"NIL"; NSMutableString *o = [NSMutableString stringWithFormat:@"%@", g]; unsigned n = 0; objc_property_t *pl = class_copyPropertyList([g class], &n); for (unsigned i = 0; i < n; i++) { NSString *k = @(property_getName(pl[i])); id v = nil; @try { v = [g valueForKey:k]; } @catch (id e) { v = @"?"; } NSString *d = [[v description] stringByReplacingOccurrencesOfString:@"\n" withString:@" "]; [o appendFormat:@" | %@=%@", k, d.length > 80 ? [d substringToIndex:80] : d]; } free(pl); return o; }	/* the glyph's own metrics (the Mac side: tools/layer-dump/symhook.m): contentBounds is what NSImage's symbol size is made of */
static IMP gO1, gO2, gO3, gO4, gO5;
static id H1(id self, SEL _cmd, id name, double sf, long idiom, long dir, double csz, double cwt, double pt, id app, id loc) { id r = ((id (*)(id, SEL, id, double, long, long, double, double, double, id, id))gO1)(self, _cmd, name, sf, idiom, dir, csz, cwt, pt, app, loc); SymLog(@"CUICatalog continuous %@ scale %g idiom %ld dir %ld size %g weight %g pt %g appearance %@ locale %@ -> %@", name, sf, idiom, dir, csz, cwt, pt, app, loc, GlyphProps(r)); return r; }
static id H2(id self, SEL _cmd, id name, double sf, long idiom, long dir, long gs, long gw, double pt, id app, id loc) { id r = ((id (*)(id, SEL, id, double, long, long, long, long, double, id, id))gO2)(self, _cmd, name, sf, idiom, dir, gs, gw, pt, app, loc); SymLog(@"CUICatalog discrete+locale %@ scale %g size %ld weight %ld pt %g appearance %@ -> %@", name, sf, gs, gw, pt, app, GlyphProps(r)); return r; }
static id H3(id self, SEL _cmd, id name, double sf, long idiom, long dir, long gs, long gw, double pt, id app) { id r = ((id (*)(id, SEL, id, double, long, long, long, long, double, id))gO3)(self, _cmd, name, sf, idiom, dir, gs, gw, pt, app); SymLog(@"CUICatalog discrete %@ scale %g size %ld weight %ld pt %g appearance %@ -> %@", name, sf, gs, gw, pt, app, GlyphProps(r)); return r; }
static id H4(id self, SEL _cmd, id name, id arg2, id arg3) { id r = ((id (*)(id, SEL, id, id, id))gO4)(self, _cmd, name, arg2, arg3); SymLog(@"%s %@ -> %@", sel_getName(_cmd), name, r ? @"image" : @"NIL"); return r; }
static id H5(id self, SEL _cmd, id name, id bundle, id vv, id desc) { id r = ((id (*)(id, SEL, id, id, id, id))gO5)(self, _cmd, name, bundle, vv, desc); SymLog(@"%s %@ bundle %@ -> %@", sel_getName(_cmd), name, bundle, r ? @"image" : @"NIL"); return r; }
static void SymMethods(const char *cls, BOOL meta, NSString *filter) { Class c = NSClassFromString(@(cls)); if (!c) { SymLog(@"class %s: not loaded", cls); return; } if (meta) c = object_getClass(c); unsigned n = 0; Method *m = class_copyMethodList(c, &n); for (unsigned i = 0; i < n; i++) { NSString *nm = NSStringFromSelector(method_getName(m[i])); if (!filter || [nm rangeOfString: filter options: NSCaseInsensitiveSearch].location != NSNotFound) SymLog(@"  %s%s %@ (%s)", meta ? "+" : "-", cls, nm, method_getTypeEncoding(m[i])); } free(m); }
void FCSymHookInstall(void)
{
	static BOOL done; if (done || access("/tmp/fc-symhook", F_OK) != 0) return; done = YES;
	dlopen("/System/Library/PrivateFrameworks/CoreUI.framework/CoreUI", RTLD_NOW); dlopen("/System/Library/PrivateFrameworks/SFSymbols.framework/SFSymbols", RTLD_NOW);
	Class cat = NSClassFromString(@"CUICatalog"); Class img = NSClassFromString(@"NSImage");
	SymLog(@"--- symhook installed: CUICatalog %@ SFSCoreGlyphsBundle %@ NSImage %@", cat, NSClassFromString(@"SFSCoreGlyphsBundle"), img);
	SEL s1 = NSSelectorFromString(@"namedVectorGlyphWithName:scaleFactor:deviceIdiom:layoutDirection:glyphContinuousSize:glyphContinuousWeight:glyphPointSize:appearanceName:locale:");
	SEL s2 = NSSelectorFromString(@"namedVectorGlyphWithName:scaleFactor:deviceIdiom:layoutDirection:glyphSize:glyphWeight:glyphPointSize:appearanceName:locale:");
	SEL s3 = NSSelectorFromString(@"namedVectorGlyphWithName:scaleFactor:deviceIdiom:layoutDirection:glyphSize:glyphWeight:glyphPointSize:appearanceName:");
	Method m;
	if ((m = class_getInstanceMethod(cat, s1))) { gO1 = method_setImplementation(m, (IMP)H1); SymLog(@"hooked continuous"); } else SymLog(@"no continuous variant in CUICatalog");
	if ((m = class_getInstanceMethod(cat, s2))) { gO2 = method_setImplementation(m, (IMP)H2); SymLog(@"hooked discrete+locale"); }
	if ((m = class_getInstanceMethod(cat, s3))) { gO3 = method_setImplementation(m, (IMP)H3); SymLog(@"hooked discrete"); }
	SEL s4 = NSSelectorFromString(@"imageWithSystemSymbolName:variableValue:accessibilityDescription:");
	if ((m = class_getClassMethod(img, s4))) { gO4 = method_setImplementation(m, (IMP)H4); SymLog(@"hooked NSImage variableValue"); }
	SEL s5 = NSSelectorFromString(@"imageWithSymbolName:bundle:variableValue:accessibilityDescription:");
	if ((m = class_getClassMethod(img, s5))) { gO5 = method_setImplementation(m, (IMP)H5); SymLog(@"hooked NSImage bundle"); }
	SymMethods("SFSCoreGlyphsBundle", NO, nil); SymMethods("SFSCoreGlyphsBundle", YES, nil);
	SymMethods("CUICatalog", NO, @"VectorGlyph"); SymMethods("NSImage", YES, @"symbol");
}

/* test aid "symexp": the steps of -[NSPopUpButtonCell _indicatorImage] by hand (the chevron of a toolbar pop-up: a symbol image 12 x 8, point size 13, weight 0.30, scale small on the Mac), results to /tmp/symhook.txt */
void FCSymExp(void)
{
	Class I = NSClassFromString(@"NSImage"); SEL mk = NSSelectorFromString(@"imageWithSystemSymbolName:accessibilityDescription:");
	for (NSString *n in @[ @"chevron.down", @"chevron.up.chevron.down", @"chevron.right" ]) {
		id a = ((id (*)(id, SEL, id, id))objc_msgSend)(I, mk, n, nil); id sz = a ? G(a, @"size") : nil;
		SymLog(@"symexp %@: image %@ size %@", n, a ? @"yes" : @"NIL", sz);
		Class C = NSClassFromString(@"NSImageSymbolConfiguration"); id cfg = nil;
		SEL cs = NSSelectorFromString(@"configurationWithPointSize:weight:scale:");
		if ([C respondsToSelector: cs]) cfg = ((id (*)(id, SEL, double, double, long))objc_msgSend)(C, cs, 13.0, 0.30, 1);
		id b = (a && cfg) ? ((id (*)(id, SEL, id))objc_msgSend)(a, NSSelectorFromString(@"imageWithSymbolConfiguration:"), cfg) : nil;
		SymLog(@"symexp %@ with config(13, 0.30, small): %@ size %@", n, b ? @"yes" : @"NIL", b ? G(b, @"size") : nil);
		if (b) { double w = ((double (*)(id, SEL))objc_msgSend)(b, NSSelectorFromString(@"size")) ; (void)w; }
	}
}

/* test aid "popexp": the size of a toolbar-style pull-down pop-up (arrow 2) with the indicator of -[NSPopUpButtonCell _indicatorImage] replaced: what decides that the chevron is missing here (/tmp/symhook.txt) */
static int gIndMode;      /* 0 = AppKit's own, 1 = a bitmap 12 x 8, 2 = nil, 3 = the symbol with a plain configuration */
static IMP gOrigInd;
static id IndHook(id self, SEL _cmd)
{
	if (gIndMode == 0) return ((id (*)(id, SEL))gOrigInd)(self, _cmd);
	if (gIndMode == 2) return nil;
	if (gIndMode == 3) return ((id (*)(id, SEL, id, id))objc_msgSend)(NSClassFromString(@"NSImage"), NSSelectorFromString(@"imageWithSystemSymbolName:accessibilityDescription:"), @"chevron.down", nil);
	static id bm; if (!bm) { CGColorSpaceRef cs = CGColorSpaceCreateDeviceRGB(); CGContextRef cx = CGBitmapContextCreate(NULL, 24, 16, 8, 0, cs, kCGImageAlphaPremultipliedLast); CGContextSetRGBFillColor(cx, 0, 0, 0, 1); CGContextFillRect(cx, CGRectMake(0, 0, 24, 16)); CGImageRef ci = CGBitmapContextCreateImage(cx);
		bm = ((id (*)(id, SEL, CGImageRef, NSSize))objc_msgSend)([NSClassFromString(@"NSImage") alloc], NSSelectorFromString(@"initWithCGImage:size:"), ci, NSMakeSize(12, 8)); ((void (*)(id, SEL, BOOL))objc_msgSend)(bm, NSSelectorFromString(@"setTemplate:"), YES); }
	return bm;
}
void FCPopExp(void)
{
	Class pc = NSClassFromString(@"NSPopUpButtonCell"); Method m = class_getInstanceMethod(pc, NSSelectorFromString(@"_indicatorImage"));
	if (!gOrigInd) gOrigInd = method_setImplementation(m, (IMP)IndHook);
	for (int mode = 0; mode < 4; mode++) {
		gIndMode = mode;
		id p = ((id (*)(id, SEL, NSRect, BOOL))objc_msgSend)([NSClassFromString(@"NSPopUpButton") alloc], NSSelectorFromString(@"initWithFrame:pullsDown:"), NSMakeRect(0, 0, 36, 36), YES);
		id menu = G(p, @"menu"); id ti = ((id (*)(id, SEL, id, SEL, id))objc_msgSend)(menu, NSSelectorFromString(@"addItemWithTitle:action:keyEquivalent:"), @"", NULL, @"");
		((void (*)(id, SEL, id))objc_msgSend)(ti, NSSelectorFromString(@"setImage:"), ((id (*)(id, SEL, id, id))objc_msgSend)(NSClassFromString(@"NSImage"), NSSelectorFromString(@"imageWithSystemSymbolName:accessibilityDescription:"), @"square.grid.3x1.below.line.grid.1x2", nil));
		((void (*)(id, SEL, id, SEL, id))objc_msgSend)(menu, NSSelectorFromString(@"addItemWithTitle:action:keyEquivalent:"), @"Item", NULL, @"");
		((void (*)(id, SEL, NSInteger))objc_msgSend)(p, NSSelectorFromString(@"setBezelStyle:"), 11); ((void (*)(id, SEL, NSInteger))objc_msgSend)(p, NSSelectorFromString(@"setImagePosition:"), 1); ((void (*)(id, SEL, NSInteger))objc_msgSend)(p, NSSelectorFromString(@"setImageScaling:"), 2); ((void (*)(id, SEL, NSInteger))objc_msgSend)(p, NSSelectorFromString(@"setControlSize:"), 4);
		id cell = G(p, @"cell"); ((void (*)(id, SEL, NSInteger))objc_msgSend)(cell, NSSelectorFromString(@"setArrowPosition:"), 2);
		typedef struct { double w, h; } Sz; Sz cs = ((Sz (*)(id, SEL))objc_msgSend)(cell, NSSelectorFromString(@"cellSize")); Sz fs = ((Sz (*)(id, SEL))objc_msgSend)(p, NSSelectorFromString(@"fittingSize")); Sz is = ((Sz (*)(id, SEL))objc_msgSend)(p, NSSelectorFromString(@"intrinsicContentSize"));
		SymLog(@"popexp indicator mode %d: cellSize %g x %g fittingSize %g x %g intrinsic %g x %g applicable %ld", mode, cs.w, cs.h, fs.w, fs.h, is.w, is.h, (long)GI(cell, "_applicableArrowLocation"));
	}
	gIndMode = 0;
}

/* test aid "popfix": every NSPopUpButton of the front toolbar gets its arrow position set again and its size invalidated; the cell sizes before and after go to /tmp/symhook.txt (is the chevron a first-measure problem?) */
static void PopFixWalk(id v, int d)
{
	if (IsA(v, "NSPopUpButton")) {
		typedef struct { double w, h; } Sz; id cell = G(v, @"cell");
		Sz b = ((Sz (*)(id, SEL))objc_msgSend)(cell, NSSelectorFromString(@"cellSize")); long ap = (long)GI(cell, "arrowPosition");
		((void (*)(id, SEL, NSInteger))objc_msgSend)(cell, NSSelectorFromString(@"setArrowPosition:"), 0); ((void (*)(id, SEL, NSInteger))objc_msgSend)(cell, NSSelectorFromString(@"setArrowPosition:"), ap);
		((void (*)(id, SEL))objc_msgSend)(v, NSSelectorFromString(@"invalidateIntrinsicContentSize")); ((void (*)(id, SEL, BOOL))objc_msgSend)(v, NSSelectorFromString(@"setNeedsLayout:"), YES);
		Sz a = ((Sz (*)(id, SEL))objc_msgSend)(cell, NSSelectorFromString(@"cellSize"));
		SymLog(@"popfix %@ arrow %ld: cellSize %g x %g -> %g x %g, frame %@", NSStringFromClass([v class]), ap, b.w, b.h, a.w, a.h, G(v, @"frame"));
	}
	for (id c in G(v, @"subviews") ?: @[]) PopFixWalk(c, d + 1);
}
void FCPopFix(void)
{
	for (id w in G(NSApp, @"windows") ?: @[]) { id tb = G(w, @"toolbar"); if (!tb || !GI(w, "isVisible")) continue; PopFixWalk(G(G(w, @"contentView"), @"superview"), 0); }
}
