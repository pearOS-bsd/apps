// BSD-2-Clause. Copy of Solarium/tools/layer-dump, built into the Finder for the pearOS test aid.
// layer-dump: a dylib loaded into a running AppKit program (DYLD_INSERT_LIBRARIES) that writes, on SIGUSR1,
// the view hierarchy and the Core Animation layer tree of every window to /tmp/layerdump-<pid>.txt: class, frame, corner
// radius, background, filters with their input values, SDF effects, and every property of backdrop / glass / material
// layers.  Used to read where a Mac program takes its material from (Solarium, ControlCenter).
// Build on the Mac: clang -fobjc-arc -dynamiclib -o layerdump.dylib layerdump.m -framework Cocoa -framework QuartzCore
#import "FCCommon.h"
#import <QuartzCore/QuartzCore.h>
#import <ImageIO/ImageIO.h>
extern CFTypeID CGImageGetTypeID(void);
@interface NSView (FCLD) @property (readonly, copy) NSArray<NSView *> *subviews; @end
@interface NSWindow (FCLD) @property (readonly) NSInteger windowNumber; @end
@interface NSValue (FCLD) - (void)getValue:(void *)v size:(NSUInteger)s; @end
#include <signal.h>
#include <dlfcn.h>
#include <objc/message.h>

static void Dump(NSMutableString *s, NSString *indent, NSString *title, id obj) {
    // all Objective-C properties of obj (class chain up to NSObject) with their current values
    for (Class c = [obj class]; c && c != [NSObject class]; c = class_getSuperclass(c)) {
        unsigned n = 0; objc_property_t *pl = class_copyPropertyList(c, &n);
        for (unsigned i = 0; i < n; i++) {
            NSString *k = @(property_getName(pl[i])); id v = nil;
            @try { v = [obj valueForKey:k]; } @catch (id e) { v = @"<unreadable>"; }
            NSString *vs = v ? [[[v description] stringByReplacingOccurrencesOfString:@"\n" withString:@" "] copy] : @"nil";
            if (vs.length > 300) vs = [[vs substringToIndex:300] stringByAppendingString:@"..."];
            [s appendFormat:@"%@%@.%@ = %@\n", indent, title, k, vs];
        }
        free(pl);
    }
}

static void DumpEffect(NSMutableString *s, NSString *ind, id e, int depth) {
    if (depth > 6) return;
    NSString *i2 = [ind stringByAppendingString:[@"" stringByPaddingToLength:2 + depth*2 withString:@" " startingAtIndex:0]];
    [s appendFormat:@"%@effect <%@>\n", i2, NSStringFromClass([e class])];
    Dump(s, [i2 stringByAppendingString:@"  "], @"effect", e);
    for (Class c = [e class]; c && c != [NSObject class]; c = class_getSuperclass(c)) {   // nested effects
        unsigned n = 0; objc_property_t *pl = class_copyPropertyList(c, &n);
        for (unsigned k = 0; k < n; k++) { id v = nil; @try { v = [e valueForKey:@(property_getName(pl[k]))]; } @catch (id x) {}
            NSArray *arr = [v isKindOfClass:[NSArray class]] ? v : (v ? @[v] : @[]);
            for (id sub in arr) if ([NSStringFromClass([sub class]) hasPrefix:@"CASDF"] && sub != e) DumpEffect(s, ind, sub, depth + 1); }
        free(pl);
    }
}

static void DumpLayer(NSMutableString *s, CALayer *l, int depth) {
    NSString *ind = [@"" stringByPaddingToLength:depth*2 withString:@" " startingAtIndex:0];
    [s appendFormat:@"%@<%@> name=%@ frame=%@ cornerRadius=%g curve=%@ opacity=%g bg=%@ delegate=%@ hidden=%d\n", ind, NSStringFromClass([l class]), l.name, NSStringFromRect(l.frame), l.cornerRadius, l.cornerCurve, l.opacity, l.backgroundColor ? [[(__bridge id)l.backgroundColor description] stringByReplacingOccurrencesOfString:@"\n" withString:@" "] : @"-", l.delegate ? NSStringFromClass([(id)l.delegate class]) : @"-", l.hidden];
    NSArray *lists = @[@"filters", @"backgroundFilters"];
    for (NSString *name in lists) {
        NSArray *fs = [l valueForKey:name];
        for (id f in fs) {
            [s appendFormat:@"%@  %@: %@\n", ind, name, f];
            @try {
                NSArray *ks = [f respondsToSelector:NSSelectorFromString(@"inputKeys")] ? [f valueForKey:@"inputKeys"] : nil;
                for (NSString *k in ks) { id v = nil; @try { v = [f valueForKey:k]; } @catch (id e) {}
                    NSString *vs = v ? [[v description] stringByReplacingOccurrencesOfString:@"\n" withString:@" "] : @"nil";
                    if ([v isKindOfClass:[NSData class]] || ([v isKindOfClass:[NSValue class]] && strcmp([(NSValue *)v objCType], @encode(float[20])) != 0 && [v respondsToSelector:@selector(getValue:size:)] && strlen([(NSValue *)v objCType]) > 8)) {
                        NSData *d = [v isKindOfClass:[NSData class]] ? v : nil;
                        if (!d) { NSUInteger sz = 0; NSGetSizeAndAlignment([(NSValue *)v objCType], &sz, NULL); NSMutableData *m = [NSMutableData dataWithLength:sz]; [(NSValue *)v getValue:m.mutableBytes size:sz]; d = m; }
                        if (d.length % 4 == 0 && d.length <= 256) { NSMutableString *fl = [NSMutableString string]; const float *fp = d.bytes; for (NSUInteger q = 0; q < d.length / 4; q++) [fl appendFormat:@"%s%g", q ? " " : "", fp[q]]; vs = [NSString stringWithFormat:@"floats(%@)", fl]; }
                    }
                    [s appendFormat:@"%@    %@ = %@\n", ind, k, vs]; }
            } @catch (id e) {}
        }
    }
    if (l.compositingFilter) [s appendFormat:@"%@  compositingFilter: %@\n", ind, l.compositingFilter];
    for (NSString *key in @[@"effect", @"effects"]) {   // CASDFLayer.effect (and arrays of effects)
        if (![l respondsToSelector:NSSelectorFromString(key)]) continue;
        id v = [l valueForKey:key]; NSArray *es = [v isKindOfClass:[NSArray class]] ? v : (v ? @[v] : @[]);
        for (id e in es) DumpEffect(s, ind, e, 0);
    }
    NSString *cn = NSStringFromClass([l class]); if (depth == 0 || [cn hasPrefix:@"CASDF"] || [cn containsString:@"Glass"] || [cn containsString:@"Backdrop"] || [cn containsString:@"Material"] || [cn containsString:@"Portal"]) Dump(s, [ind stringByAppendingString:@"  "], @"layer", l);
    for (CALayer *c in l.sublayers) DumpLayer(s, c, depth + 1);
}

static void DumpView(NSMutableString *s, NSView *v, int depth) {
    NSString *ind = [@"" stringByPaddingToLength:depth*2 withString:@" " startingAtIndex:0];
    [s appendFormat:@"%@[%@] frame=%@ layer=%@%@\n", ind, NSStringFromClass([v class]), NSStringFromRect(v.frame), v.layer ? NSStringFromClass([v.layer class]) : @"-", v.hidden ? @" hidden" : @""];
    NSString *cn = NSStringFromClass([v class]);
    if ([cn containsString:@"Glass"] || [cn containsString:@"Visual"] || [cn containsString:@"Material"] || [cn containsString:@"Backdrop"]) Dump(s, [ind stringByAppendingString:@"  "], @"view", v);
    for (NSView *c in v.subviews) DumpView(s, c, depth + 1);
}

static void DumpAll(void) {
    NSMutableString *s = [NSMutableString string];
    for (NSWindow *w in [NSApp windows]) {
        [s appendFormat:@"=== window %ld <%@> frame=%@ level=%ld visible=%d title=%@\n", (long)w.windowNumber, NSStringFromClass([w class]), NSStringFromRect(w.frame), (long)w.level, w.isVisible, w.title];
        NSView *top = w.contentView.superview ?: w.contentView;
        [s appendString:@"--- views\n"]; DumpView(s, top, 0);
        [s appendString:@"--- layers\n"]; if (top.layer) DumpLayer(s, top.layer, 0);
    }
    [s writeToFile:[NSString stringWithFormat:@"/tmp/layerdump-%d.txt", getpid()] atomically:YES encoding:NSUTF8StringEncoding error:NULL];
}

/* test aid "layerdump": the view and layer tree of every window to /tmp/layerdump-PID.txt (same code as Solarium/tools/layer-dump, which has the signal driven dylib for the Mac) */
void FCLayerDump(void) { DumpAll(); }

/* test aid "solprobe": what AppKit says about Liquid Glass for this program and its front window (appended to /tmp/solprobe.txt) */
typedef struct { uint32_t platform; uint32_t version; } FCDyldBV;
extern bool dyld_program_sdk_at_least(FCDyldBV v); extern uint32_t dyld_get_program_sdk_version(void);
static BOOL FCSendB(id o, const char *sel) { SEL s = NSSelectorFromString([NSString stringWithUTF8String: sel]); if (![o respondsToSelector: s]) return (BOOL)-1; return ((BOOL (*)(id, SEL))objc_msgSend)(o, s); }
void FCSolProbe(NSWindow *w)
{
	NSMutableString *s = [NSMutableString string]; FCDyldBV a = { 1, 0x001a0000 }, b = { 0xffffffff, 0x07e90000 }; Class sol = NSClassFromString(@"_NSSolarium");
	[s appendFormat: @"sdk version %08x; sdk_at_least(macOS 26) %d, (any platform fall 2025 0x07e90000) %d\n", dyld_get_program_sdk_version(), (int)dyld_program_sdk_at_least(a), (int)dyld_program_sdk_at_least(b)];
	{ uint32_t lo = 0, hi = 0x08000000; while (hi - lo > 0x100) { uint32_t m = (lo + hi) / 2; FCDyldBV q = { 0xffffffff, m }; if (dyld_program_sdk_at_least(q)) lo = m; else hi = m; } [s appendFormat: @"program SDK version set ~ %08x\n", lo]; }
	[s appendFormat: @"_NSSolarium class %@ isEnabled %d isEnabledIgnoringCompatibility %d\n", sol, (int)FCSendB((id)sol, "isEnabled"), (int)FCSendB((id)sol, "isEnabledIgnoringCompatibility")];
	void *f1 = dlsym(RTLD_DEFAULT, "NSSolariumEnabled"), *f2 = dlsym(RTLD_DEFAULT, "NSSolariumEnabledIgnoringCompatibility");
	[s appendFormat: @"NSSolariumEnabled() %d  NSSolariumEnabledIgnoringCompatibility() %d\n", f1 ? (int)((bool (*)(void))f1)() : -1, f2 ? (int)((bool (*)(void))f2)() : -1];
	[s appendFormat: @"window %@: _hasSolariumAppearance %d _prefersSolariumAppearance %d\n", w, (int)FCSendB(w, "_hasSolariumAppearance"), (int)FCSendB(w, "_prefersSolariumAppearance")];
	id ap = [w valueForKey: @"effectiveAppearance"]; [s appendFormat: @"effective appearance %@: _wantsSolarium %d\n", ap, (int)FCSendB(ap, "_wantsSolarium")];
	NSString *old = [NSString stringWithContentsOfFile: @"/tmp/solprobe.txt" encoding: NSUTF8StringEncoding error: NULL] ?: @""; [[old stringByAppendingString: s] writeToFile: @"/tmp/solprobe.txt" atomically: YES encoding: NSUTF8StringEncoding error: NULL];
}

/* test aid "viewshot CLASS": the first view of the front window whose class name contains CLASS is drawn (cacheDisplayInRect: AppKit's own drawRect, no layer tree) into /tmp/viewshot-CLASS.png, and the image of its
 * layer (and of its first content sublayer) when it is a CGImage into /tmp/viewshot-CLASS-layer.png: what AppKit really painted, to tell an empty view from a layer WindowServer does not paint */
static NSView *FCFindView(NSView *v, NSString *cls) { if ([NSStringFromClass([v class]) containsString: cls]) return v; for (NSView *c in v.subviews) { NSView *r = FCFindView(c, cls); if (r) return r; } return nil; }
static void FCWritePNG(CGImageRef im, NSString *path) { if (!im) return; CGImageDestinationRef d = CGImageDestinationCreateWithURL((__bridge CFURLRef)[NSURL fileURLWithPath: path], CFSTR("public.png"), 1, NULL); if (!d) return; CGImageDestinationAddImage(d, im, NULL); CGImageDestinationFinalize(d); CFRelease(d); }
void FCViewShot(NSWindow *w, NSString *cls)
{
	NSView *v = FCFindView(w.contentView.superview ?: w.contentView, cls); if (!v) { FCDebug(@"viewshot: no view %@", cls); return; }
	CALayer *l = v.layer; NSMutableString *s = [NSMutableString stringWithFormat: @"%@ layer %@ contents %@\n", v, l, l.contents];
	if (l.contents && CFGetTypeID((__bridge CFTypeRef)l.contents) == CGImageGetTypeID()) FCWritePNG((__bridge CGImageRef)l.contents, [NSString stringWithFormat: @"/tmp/viewshot-%@-layer.png", cls]);
	int i = 0; for (CALayer *c in l.sublayers) { [s appendFormat: @"  sub %d %@ frame %@ contents %@ filter %@\n", i, c, NSStringFromRect(c.frame), c.contents, c.compositingFilter]; if (c.contents && CFGetTypeID((__bridge CFTypeRef)c.contents) == CGImageGetTypeID()) FCWritePNG((__bridge CGImageRef)c.contents, [NSString stringWithFormat: @"/tmp/viewshot-%@-sub%d.png", cls, i]); i++; }
	[s writeToFile: [NSString stringWithFormat: @"/tmp/viewshot-%@.txt", cls] atomically: YES encoding: NSUTF8StringEncoding error: NULL];
	if (!getenv("FC_NO_DRAW") && access("/tmp/viewshot-nodraw", F_OK) != 0) { id rep = ((id (*)(id, SEL, NSRect))objc_msgSend)(v, NSSelectorFromString(@"bitmapImageRepForCachingDisplayInRect:"), v.bounds); ((void (*)(id, SEL, NSRect, id))objc_msgSend)(v, NSSelectorFromString(@"cacheDisplayInRect:toBitmapImageRep:"), v.bounds, rep);
	  CGImageRef ci = (__bridge CGImageRef)((id (*)(id, SEL))objc_msgSend)(rep, NSSelectorFromString(@"CGImage")); if (ci) FCWritePNG(ci, [NSString stringWithFormat: @"/tmp/viewshot-%@.png", cls]); }
}
