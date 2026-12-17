/* SafeSymbol.h: +[NSImage pearSymbol:accessibilityDescription:], the system symbol of a name or, when the catalog has no such name, a blank picture.
 *
 * Why: +[NSImage imageWithSystemSymbolName:accessibilityDescription:] returns nil for a name that CoreGlyphs.car does not hold (pearOS ships its own
 * catalog, pearOS-bsd/glyphs, and it can lag behind the names the programs ask for).  A program that puts the nil into an array literal, a toolbar
 * group, a button or an image view raises an exception inside applicationDidFinishLaunching: AppKit swallows it (nothing on stderr), the rest of the
 * method never runs, and the window that was already made is never ordered in: the process lives and no window shows.  A missing glyph must cost one
 * picture, never the window.  One translation unit per program (the category is implemented here).
 * Written for pearOS, BSD-2-Clause. */
#import <Cocoa/Cocoa.h>

@interface NSImage (PearSymbol)
+ (NSImage *)pearSymbol: (NSString *)name accessibilityDescription: (NSString *)description;
@end

@implementation NSImage (PearSymbol)
+ (NSImage *)pearSymbol: (NSString *)name accessibilityDescription: (NSString *)description {
	NSImage *i = name.length ? [NSImage imageWithSystemSymbolName: name accessibilityDescription: description] : nil;
	if (i) return i;
	NSLog(@"pearSymbol: the glyph catalog has no symbol named '%@': a blank picture is used", name);
	NSImage *blank = [NSImage imageWithSize: NSMakeSize(16, 16) flipped: NO drawingHandler: ^BOOL(NSRect r) { return YES; }];
	blank.accessibilityDescription = description; return blank;
}
@end
