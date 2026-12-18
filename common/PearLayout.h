/* PearLayout.h: builds windows and views from OUR layout files (layout/<name>.json inside the app: geometry, classes, texts, fonts, key equivalents and
 * images/symbol names that were MEASURED on macOS 26.7.2 by walking the live view tree of the original's nib: facts about a layout, no Apple nib, no Apple image).
 * An app does   NSDictionary *L = PearLayoutLoad(@"JustWorks");   NSWindow *w = PearLayoutWindow(L, @"JustWorksWindowController", target);
 * and finds the controls with PearFind (SystemNib.h) or by view.identifier.  The frames are the file's own (origin bottom left, as in the nib); constraints of the
 * nib are kept in the file as data but are not applied.  Searched for in this order: $PEAR_LAYOUT_DIR/<name>.json, <app>/Contents/Resources/layout/<name>.json,
 * <app>/Contents/Resources/<name>.json.  Images are SF Symbol names ("symbol" in the file) drawn by us; the nib's own picture names are only kept as a comment.
 * Header-only, static functions.  Written for pearOS, BSD-2-Clause. */
#import <Cocoa/Cocoa.h>
#import <objc/message.h>

__attribute__((unused)) static NSDictionary *PearLayoutLoad(NSString *name) {
	NSMutableArray *paths = [NSMutableArray array]; const char *e = getenv("PEAR_LAYOUT_DIR");
	if (e) [paths addObject: [[@(e) stringByAppendingPathComponent: name] stringByAppendingPathExtension: @"json"]];
	NSString *r = NSBundle.mainBundle.resourcePath;
	if (r) { [paths addObject: [[[r stringByAppendingPathComponent: @"layout"] stringByAppendingPathComponent: name] stringByAppendingPathExtension: @"json"]]; [paths addObject: [[r stringByAppendingPathComponent: name] stringByAppendingPathExtension: @"json"]]; }
	for (NSString *p in paths) {
		NSData *d = [NSData dataWithContentsOfFile: p]; if (!d) continue;
		id j = [NSJSONSerialization JSONObjectWithData: d options: 0 error: nil]; if ([j isKindOfClass: [NSDictionary class]]) return j;
	}
	return nil;
}

static NSRect PearLRect(id a) { NSArray *n = a; return n.count >= 4 ? NSMakeRect([n[0] doubleValue], [n[1] doubleValue], [n[2] doubleValue], [n[3] doubleValue]) : NSZeroRect; }

static NSColor *PearLColor(id c) {
	if ([c isKindOfClass: [NSDictionary class]]) {
		NSArray *rgba = c[@"rgba"]; if (rgba.count >= 4) return [NSColor colorWithSRGBRed: [rgba[0] doubleValue] green: [rgba[1] doubleValue] blue: [rgba[2] doubleValue] alpha: [rgba[3] doubleValue]];
		NSString *n = c[@"name"]; SEL s = n ? NSSelectorFromString(n) : NULL; if (s && [NSColor respondsToSelector: s]) { id (*f)(id, SEL) = (void *)objc_msgSend; return f(NSColor.class, s); }
	}
	return nil;
}
static NSFont *PearLFont(NSDictionary *f) {
	if (![f isKindOfClass: [NSDictionary class]]) return nil;
	CGFloat sz = [f[@"size"] doubleValue] ?: 13; NSFont *r = nil;
	if ([f[@"system"] boolValue]) r = [NSFont systemFontOfSize: sz weight: [f[@"weight"] doubleValue]];
	else r = [NSFont fontWithName: f[@"name"] size: sz];
	if (!r) r = [NSFont systemFontOfSize: sz];
	if ([f[@"italic"] boolValue]) r = [NSFontManager.sharedFontManager convertFont: r toHaveTrait: NSItalicFontMask];
	return r;
}
static NSImage *PearLImage(NSDictionary *i) {
	if (![i isKindOfClass: [NSDictionary class]]) return nil;
	NSString *s = i[@"symbol"]; if (s.length) { NSImage *r = [NSImage imageWithSystemSymbolName: s accessibilityDescription: nil]; if (r) return r; }
	return nil;
}
static NSTextAlignment PearLAlign(NSNumber *n) { return n ? (NSTextAlignment)n.integerValue : NSTextAlignmentNatural; }

static NSView *PearLayoutView(NSDictionary *d, id target);
static void PearLayoutKids(NSView *v, NSDictionary *d, id target) {
	for (NSDictionary *k in d[@"children"]) { NSView *s = PearLayoutView(k, target); if (s) [v addSubview: s]; }
}

/* one view from its description (class names the kind; unknown classes become plain views holding their children) */
static NSView *PearLayoutView(NSDictionary *d, id target) {
	NSString *cls = d[@"class"]; NSRect fr = PearLRect(d[@"frame"]); NSView *v = nil; NSString *text = d[@"text"] ?: @"", *title = d[@"title"] ?: @"";
	if ([cls isEqual: @"NSButton"]) {
		NSString *bt = d[@"buttonType"] ?: @"push"; NSButton *b;
		if ([bt isEqual: @"checkbox"]) b = [NSButton checkboxWithTitle: title target: nil action: nil];
		else if ([bt isEqual: @"radio"]) b = [NSButton radioButtonWithTitle: title target: nil action: nil];
		else { b = [NSButton buttonWithTitle: title target: nil action: nil]; if (d[@"bezelStyle"]) b.bezelStyle = (NSBezelStyle)[d[@"bezelStyle"] integerValue]; b.bordered = d[@"bordered"] ? [d[@"bordered"] boolValue] : YES; }
		if (d[@"state"]) b.state = [d[@"state"] integerValue];
		if ([d[@"keyEquivalent"] length]) b.keyEquivalent = d[@"keyEquivalent"];
		if (d[@"imagePosition"]) b.imagePosition = (NSCellImagePosition)[d[@"imagePosition"] integerValue];
		NSImage *im = PearLImage(d[@"image"]); if (im) b.image = im;
		v = b;
	} else if ([cls isEqual: @"NSSecureTextField"] || [cls isEqual: @"NSTextField"]) {
		NSTextField *t = [cls isEqual: @"NSSecureTextField"] ? [[NSSecureTextField alloc] initWithFrame: fr] : [[NSTextField alloc] initWithFrame: fr];
		t.stringValue = text; t.editable = [d[@"editable"] boolValue]; t.selectable = d[@"selectable"] ? [d[@"selectable"] boolValue] : t.editable; t.bezeled = [d[@"bezeled"] boolValue]; t.bordered = [d[@"bordered"] boolValue];
		if (d[@"bezelStyle"]) t.bezelStyle = (NSTextFieldBezelStyle)[d[@"bezelStyle"] integerValue];
		t.drawsBackground = [d[@"drawsBackground"] boolValue]; if (d[@"backgroundColor"]) t.backgroundColor = PearLColor(d[@"backgroundColor"]);
		if (d[@"lineBreak"]) { NSInteger lb = [d[@"lineBreak"] integerValue]; t.lineBreakMode = (NSLineBreakMode)lb; t.cell.wraps = (lb == NSLineBreakByWordWrapping || lb == NSLineBreakByCharWrapping); }
		if (d[@"maxLines"]) t.maximumNumberOfLines = [d[@"maxLines"] integerValue];
		if (d[@"preferredMaxWidth"]) t.preferredMaxLayoutWidth = [d[@"preferredMaxWidth"] doubleValue];
		if ([d[@"placeholder"] length]) t.placeholderString = d[@"placeholder"];
		if (d[@"usesSingleLineMode"]) t.usesSingleLineMode = [d[@"usesSingleLineMode"] boolValue];
		v = t;
	} else if ([cls isEqual: @"NSImageView"]) {
		NSImageView *i = [[NSImageView alloc] initWithFrame: fr]; i.image = PearLImage(d[@"image"]);
		if (i.image) i.symbolConfiguration = [NSImageSymbolConfiguration configurationWithPointSize: MIN(fr.size.width, fr.size.height) * 0.8 weight: NSFontWeightLight];   /* a symbol fills the picture's frame */
		if (d[@"imageScaling"]) i.imageScaling = (NSImageScaling)[d[@"imageScaling"] integerValue];
		if (d[@"imageAlignment"]) i.imageAlignment = (NSImageAlignment)[d[@"imageAlignment"] integerValue];
		v = i;
	} else if ([cls isEqual: @"NSProgressIndicator"]) {
		NSProgressIndicator *p = [[NSProgressIndicator alloc] initWithFrame: fr]; p.style = (NSProgressIndicatorStyle)[d[@"style"] integerValue]; p.indeterminate = d[@"indeterminate"] ? [d[@"indeterminate"] boolValue] : YES;
		if (d[@"min"]) p.minValue = [d[@"min"] doubleValue]; if (d[@"max"]) p.maxValue = [d[@"max"] doubleValue]; p.displayedWhenStopped = d[@"displayedWhenStopped"] ? [d[@"displayedWhenStopped"] boolValue] : YES;
		if (d[@"controlSize"]) p.controlSize = (NSControlSize)[d[@"controlSize"] integerValue];
		v = p;
	} else if ([cls isEqual: @"NSPopUpButton"]) {
		NSPopUpButton *p = [[NSPopUpButton alloc] initWithFrame: fr pullsDown: [d[@"pullsDown"] boolValue]]; [p addItemsWithTitles: d[@"items"] ?: @[]]; if (d[@"selectedIndex"]) [p selectItemAtIndex: [d[@"selectedIndex"] integerValue]]; v = p;
	} else if ([cls isEqual: @"NSSegmentedControl"]) {
		NSArray *segs = d[@"segments"]; NSSegmentedControl *s = [[NSSegmentedControl alloc] initWithFrame: fr]; s.segmentCount = segs.count;
		if (d[@"segmentStyle"]) s.segmentStyle = (NSSegmentStyle)[d[@"segmentStyle"] integerValue];
		if (d[@"trackingMode"]) s.trackingMode = (NSSegmentSwitchTracking)[d[@"trackingMode"] integerValue];
		for (NSUInteger i = 0; i < segs.count; i++) {
			NSDictionary *g = segs[i]; if ([g[@"label"] length]) [s setLabel: g[@"label"] forSegment: i]; NSImage *im = PearLImage(g[@"image"]); if (im) [s setImage: im forSegment: i];
			if ([g[@"width"] doubleValue] > 0) [s setWidth: [g[@"width"] doubleValue] forSegment: i]; [s setEnabled: g[@"enabled"] ? [g[@"enabled"] boolValue] : YES forSegment: i];
		}
		v = s;
	} else if ([cls isEqual: @"NSMatrix"]) {   /* a radio matrix: one radio button per cell at the cell's own frame */
		v = [[NSView alloc] initWithFrame: fr];
		for (NSDictionary *c in d[@"cells"]) {
			NSButton *b = [NSButton radioButtonWithTitle: c[@"title"] ?: @"" target: nil action: nil]; b.frame = PearLRect(c[@"frame"]); b.state = [c[@"state"] integerValue]; b.tag = [c[@"tag"] integerValue]; [v addSubview: b];
		}
		v.identifier = d[@"identifier"];
	} else if ([cls isEqual: @"NSBox"]) {
		NSBox *b = [[NSBox alloc] initWithFrame: fr]; b.title = title; b.boxType = (NSBoxType)[d[@"boxType"] integerValue]; b.titlePosition = (NSTitlePosition)[d[@"titlePosition"] integerValue];
		if (d[@"fillColor"]) b.fillColor = PearLColor(d[@"fillColor"]); if (d[@"transparent"]) b.transparent = [d[@"transparent"] boolValue];
		if (d[@"borderWidth"]) b.borderWidth = [d[@"borderWidth"] doubleValue]; if (d[@"cornerRadius"]) b.cornerRadius = [d[@"cornerRadius"] doubleValue]; if (d[@"borderType"]) b.borderType = (NSBorderType)[d[@"borderType"] integerValue];
		if (d[@"borderColor"]) b.borderColor = PearLColor(d[@"borderColor"]);
		NSDictionary *cv = [d[@"children"] firstObject];
		if (cv) { NSRect cf = PearLRect(cv[@"frame"]); b.contentViewMargins = NSMakeSize(cf.origin.x, cf.origin.y); b.contentView.frame = cf; PearLayoutKids(b.contentView, cv, target); }   /* the content view sits where the nib's did */
		v = b; d = @{ @"class": cls, @"frame": d[@"frame"] ?: @[], @"hidden": d[@"hidden"] ?: @NO, @"tooltip": d[@"tooltip"] ?: @"", @"identifier": d[@"identifier"] ?: @"", @"font": d[@"font"] ?: @{} };
	} else if ([cls isEqual: @"NSStackView"]) {   /* the arranged views are placed by the stack itself; the app adds its own */
		NSStackView *s = [[NSStackView alloc] initWithFrame: fr]; s.orientation = (NSUserInterfaceLayoutOrientation)[d[@"orientation"] integerValue]; s.spacing = [d[@"spacing"] doubleValue];
		s.alignment = (NSLayoutAttribute)[d[@"stackAlignment"] integerValue]; s.distribution = (NSStackViewDistribution)[d[@"distribution"] integerValue];
		NSArray *ei = d[@"edgeInsets"]; if (ei.count == 4) s.edgeInsets = NSEdgeInsetsMake([ei[0] doubleValue], [ei[1] doubleValue], [ei[2] doubleValue], [ei[3] doubleValue]);
		for (NSDictionary *k in d[@"children"]) { NSView *a = PearLayoutView(k, target); if (a) [s addArrangedSubview: a]; }
		v = s;
	} else v = [[NSView alloc] initWithFrame: fr];
	v.frame = fr;
	if ([v isKindOfClass: [NSControl class]]) {
		NSControl *c = (NSControl *)v; NSFont *f = PearLFont(d[@"font"]); if (f) c.font = f;
		if (d[@"alignment"]) c.alignment = PearLAlign(d[@"alignment"]); if (d[@"enabled"]) c.enabled = [d[@"enabled"] boolValue]; if (d[@"tag"]) c.tag = [d[@"tag"] integerValue];
		if (d[@"controlSize"] && ![cls isEqual: @"NSProgressIndicator"]) c.controlSize = (NSControlSize)[d[@"controlSize"] integerValue];
		NSColor *tc = PearLColor(d[@"textColor"]); if (tc && [c isKindOfClass: [NSTextField class]]) ((NSTextField *)c).textColor = tc;
		NSString *a = d[@"action"]; if (a.length && target && [target respondsToSelector: NSSelectorFromString(a)]) { c.target = target; c.action = NSSelectorFromString(a); }
	}
	if ([d[@"identifier"] length]) v.identifier = d[@"identifier"];
	if ([d[@"tooltip"] length]) v.toolTip = d[@"tooltip"];
	if ([d[@"axLabel"] length]) v.accessibilityLabel = d[@"axLabel"];
	if (d[@"hidden"]) v.hidden = [d[@"hidden"] boolValue];
	/* the file's "autoresizingMask" is a fact about the nib; the frames are absolute here, so the views stay where they are when an app resizes the window */
	if (![cls isEqual: @"NSBox"] && ![cls isEqual: @"NSMatrix"] && ![cls isEqual: @"NSStackView"] && ![v isKindOfClass: [NSControl class]]) PearLayoutKids(v, d, target);
	return v;
}

/* dev check: with PEAR_DUMP_TREE=FILE in the environment, writes the window's size and every view (class, frame in window coordinates, hidden, text) to FILE, so that
 * our window (default) can be compared with the window of Apple's nib (PEAR_APPLE_RESOURCES=1).  Call it once the window is on screen.  Does nothing otherwise. */
static void PearDumpRec(NSView *v, NSMutableString *o) {
	NSString *t = [v isKindOfClass: [NSButton class]] ? [(NSButton *)v title] : [v isKindOfClass: [NSTextField class]] ? [(NSTextField *)v stringValue] : @"";
	NSRect r = [v convertRect: v.bounds toView: nil];
	[o appendFormat: @"%@\t%g,%g,%g,%g\t%d\t%@\n", NSStringFromClass([v class]), r.origin.x, r.origin.y, r.size.width, r.size.height, v.hidden ? 1 : 0, [t stringByReplacingOccurrencesOfString: @"\n" withString: @"\\n"]];
	if ([v isKindOfClass: [NSControl class]]) return;
	for (NSView *s in v.subviews) { if ([NSStringFromClass([s class]) hasPrefix: @"_"] || [s isKindOfClass: [NSScroller class]]) continue; PearDumpRec(s, o); }
}
__attribute__((unused)) static void PearDumpTree(NSWindow *w) {
	const char *p = getenv("PEAR_DUMP_TREE"); if (!p || !w) return;
	[w displayIfNeeded]; [w.contentView layoutSubtreeIfNeeded];
	NSMutableString *o = [NSMutableString stringWithFormat: @"WINDOW\t%g,%g\t%g,%g\t%@\n", w.contentView.frame.size.width, w.contentView.frame.size.height, w.frame.size.width, w.frame.size.height, w.title ?: @""];
	for (NSView *s in w.contentView.subviews) PearDumpRec(s, o);
	[o writeToFile: @(p) atomically: YES encoding: NSUTF8StringEncoding error: nil];
}

/* the window `windowId` (the file's first when nil) of a loaded layout file, with its content view built from the description */
__attribute__((unused)) static NSWindow *PearLayoutWindow(NSDictionary *file, NSString *windowId, id target) {
	NSDictionary *wd = nil; for (NSDictionary *x in file[@"windows"]) if (!windowId || [x[@"id"] isEqual: windowId]) { wd = x; break; }
	if (!wd) return nil;
	NSArray *cs = wd[@"contentSize"]; NSSize cz = NSMakeSize([cs[0] doubleValue], [cs[1] doubleValue]);
	NSUInteger style = [wd[@"styleMask"] unsignedIntegerValue]; Class wc = [wd[@"class"] isEqual: @"NSPanel"] ? [NSPanel class] : [NSWindow class];
	NSWindow *w = [[wc alloc] initWithContentRect: NSMakeRect(0, 0, cz.width, cz.height) styleMask: style backing: NSBackingStoreBuffered defer: NO];
	w.title = wd[@"title"] ?: @""; w.releasedWhenClosed = NO; if (wd[@"level"]) w.level = [wd[@"level"] integerValue];
	if (wd[@"minSize"]) { NSArray *m = wd[@"minSize"]; w.minSize = NSMakeSize([m[0] doubleValue], [m[1] doubleValue]); }
	NSDictionary *cv = wd[@"contentView"]; if (cv) PearLayoutKids(w.contentView, cv, target);
	NSString *dk = wd[@"defaultButton"]; if (dk.length) for (NSView *s in w.contentView.subviews) if ([s isKindOfClass: [NSButton class]] && [[(NSButton *)s title] isEqual: dk]) w.defaultButtonCell = [(NSButton *)s cell];
	return w;
}
/* a top-level view of the file that is not in a window (an item view the app adds itself) */
__attribute__((unused)) static NSView *PearLayoutObject(NSDictionary *file, NSString *objectId, id target) {
	for (NSDictionary *x in file[@"objects"]) if ([x[@"id"] isEqual: objectId]) return PearLayoutView(x[@"view"], target);
	return nil;
}
