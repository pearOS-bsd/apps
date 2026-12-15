/* What screencapture uses and the open header tree of pearOS does not declare (the run time has the Mac's frameworks). */
#import <Foundation/Foundation.h>
#include <ImageIO/ImageIO.h>
CGContextRef CGPDFContextCreateWithURL(CFURLRef url, const CGRect *mediaBox, CFDictionaryRef info);
void CGPDFContextBeginPage(CGContextRef c, CFDictionaryRef info);
void CGPDFContextEndPage(CGContextRef c);
void CGPDFContextClose(CGContextRef c);
CFArrayRef CGWindowListCopyWindowInfo(uint32_t option, uint32_t window);
bool CGRectMakeWithDictionaryRepresentation(CFDictionaryRef d, CGRect *r);
extern const CFStringRef kCGWindowBounds;
@interface NSLocale (SCLocale)
+ (NSLocale *)localeWithLocaleIdentifier:(NSString *)identifier;
+ (NSLocale *)currentLocale;
@end
@interface NSDateFormatter (SCLocale)
@property (copy) NSLocale *locale;
+ (NSString *)dateFormatFromTemplate:(NSString *)tmplate options:(NSUInteger)opts locale:(NSLocale *)locale;
@end
@interface NSSound : NSObject
- (instancetype)initWithContentsOfFile:(NSString *)path byReference:(BOOL)byRef;
- (BOOL)play;
@property (readonly) double duration;
@end
extern NSString *const NSPasteboardTypePNG;
@interface NSPasteboard : NSObject
+ (NSPasteboard *)generalPasteboard;
- (NSInteger)clearContents;
- (BOOL)setData:(NSData *)data forType:(NSString *)type;
@end
enum { NSBitmapImageFileTypePNG = 4 };
@interface NSBitmapImageRep : NSObject
- (instancetype)initWithCGImage:(CGImageRef)image;
- (NSData *)representationUsingType:(NSUInteger)type properties:(NSDictionary *)properties;
@end
