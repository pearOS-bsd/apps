/* Codes.h: FICCodesForString(text) -> rows of {character, pinyin, wubi, stroke, structural} from Apple's libmecabra (loaded at run time from
 * /usr/lib; its data is not in this repository).  The original (CIMFindInputCodeDataController) asks MecabraWordPropertiesCreate(string, 1)
 * for the simplified-Chinese word properties and reads, by property number: 2 = pinyin with tone marks (array), 8 = Wubixing codes (array;
 * the original calls MecabraCreateWubixingCodesFromSurface for the same codes), 9 = Wubi-hua strokes (array), 13 = the structural
 * ("chaibai") decomposition (an array of strings), "kou,gun".  Measured on the Mac VM for U+4E2D: zhong1/zhong4 with marks, k / kh / khk, one stroke string, "kou,gun"
 * (the window shows "kou, gun").  One row per character; a typed word of several characters gets one more row for the whole word.
 * Not decompiled: the original's row-height and colouring rules (_setHeightForRow:, _stringFromArray:colorString:) and its traditional window.
 * Empty when the library is not there.  Written for pearOS, BSD-2-Clause. */
#import <Foundation/Foundation.h>
#import <dlfcn.h>

static NSArray<NSArray<NSString *> *> *FICCodesForString(NSString *text) {
	static void *(*create)(CFStringRef, int); static CFTypeRef (*get)(void *, int); static void (*release)(void *); static BOOL tried;
	if (!tried) { tried = YES; void *h = dlopen("/usr/lib/libmecabra.dylib", RTLD_NOW); if (h) { create = dlsym(h, "MecabraWordPropertiesCreate"); get = dlsym(h, "MecabraWordPropertiesGetProperty"); release = dlsym(h, "MecabraWordPropertiesRelease"); } }
	if (!create || !get || !text.length) return @[];
	NSMutableArray *rows = [NSMutableArray array]; NSMutableArray<NSString *> *items = [NSMutableArray array];
	[text enumerateSubstringsInRange: NSMakeRange(0, text.length) options: NSStringEnumerationByComposedCharacterSequences usingBlock: ^(NSString *s, NSRange r, NSRange e, BOOL *stop) { [items addObject: s]; }];
	if (items.count > 1) [items addObject: text];
	for (NSString *s in items) {
		void *w = create((__bridge CFStringRef)s, 1); if (!w) continue;
		NSArray *py = (__bridge NSArray *)get(w, 2), *wb = (__bridge NSArray *)get(w, 8), *st = (__bridge NSArray *)get(w, 9); id ch = (__bridge id)get(w, 13);
		NSString *pys = [py isKindOfClass: NSArray.class] ? [py componentsJoinedByString: @"\n"] : @"", *wbs = [wb isKindOfClass: NSArray.class] ? [wb componentsJoinedByString: @"\n"] : @"";
		NSString *sts = [st isKindOfClass: NSArray.class] ? [st componentsJoinedByString: @"\n"] : @"";
		if ([ch isKindOfClass: NSArray.class]) ch = [ch componentsJoinedByString: @"\n"];
		NSString *chs = [ch isKindOfClass: NSString.class] ? [ch stringByReplacingOccurrencesOfString: @"," withString: @", "] : @"";
		if (pys.length || wbs.length || sts.length || chs.length) [rows addObject: @[s, pys, wbs, sts, chs]];
		if (release) release(w);
	}
	return rows;
}
