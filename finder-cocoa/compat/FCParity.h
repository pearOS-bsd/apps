/* AppKit declarations for the function-parity work (View Options panel, tabs, Connect to Server, Go to Folder, permissions): the open header tree has no AppKit headers, the real classes are in the system's AppKit at run time. */
#import <Foundation/Foundation.h>
typedef NS_ENUM(NSInteger, NSControlSize) { NSControlSizeRegular = 0, NSControlSizeSmall = 1, NSControlSizeMini = 2 };
typedef NS_ENUM(NSInteger, NSBoxType) { NSBoxPrimary = 0, NSBoxSeparator = 2 };
@interface NSTableView (FCParityColumns) @property (readonly, copy) NSArray<NSTableColumn *> *tableColumns; @property (readonly) NSInteger numberOfColumns; - (void)removeTableColumn:(NSTableColumn *)c; - (void)reloadDataForRowIndexes:(NSIndexSet *)r columnIndexes:(NSIndexSet *)c; @end
@interface NSControl (FCParityControl) @property NSInteger tag; @property (getter=isEnabled) BOOL enabled; @property (copy) NSString *accessibilityValueDescription; @end
@interface NSView (FCParityView) @property (copy) NSString *identifier; @property (readonly) NSWindow *window; @end
@interface NSBox : NSView @property NSBoxType boxType; @end
@interface NSColorWell : NSControl @property (strong) NSColor *color; @end
@interface NSPopUpButton : NSButton - (instancetype)initWithFrame:(NSRect)f pullsDown:(BOOL)p; - (void)addItemWithTitle:(NSString *)t; @property (readonly) NSMenuItem *lastItem, *selectedItem; - (void)selectItemAtIndex:(NSInteger)i; @property (readonly) NSInteger indexOfSelectedItem; - (void)removeAllItems; @end
@interface NSPanel : NSWindow @property (getter=isFloatingPanel) BOOL floatingPanel; @property BOOL becomesKeyOnlyIfNeeded, hidesOnDeactivate; @end
@interface NSWindow (FCParityWindow) - (instancetype)initWithContentRect:(NSRect)r styleMask:(NSWindowStyleMask)m backing:(NSBackingStoreType)b defer:(BOOL)d; @property (strong) id contentView; - (void)setContentSize:(NSSize)s; - (void)setFrameTopLeftPoint:(NSPoint)p; - (void)orderFront:(id)s; @property (readonly) NSRect frame; @end
@interface NSButton (FCParityButton) + (instancetype)radioButtonWithTitle:(NSString *)t target:(id)target action:(SEL)a; @property (assign) id target; @property SEL action; @end
@interface NSSlider (FCParitySlider) + (instancetype)sliderWithValue:(double)v minValue:(double)lo maxValue:(double)hi target:(id)t action:(SEL)a; @property (getter=isContinuous) BOOL continuous; @end
@interface NSColor (FCParityColor) + (NSColor *)colorWithSRGBRed:(CGFloat)r green:(CGFloat)g blue:(CGFloat)b alpha:(CGFloat)a; - (NSColor *)colorUsingColorSpace:(id)cs; @property (readonly) CGFloat redComponent, greenComponent, blueComponent; @end
@interface NSColorSpace : NSObject + (NSColorSpace *)sRGBColorSpace; @end
enum { NSWindowStyleMaskUtilityWindow = 1 << 4 };
enum { NSCalendarUnitYear = 4, NSCalendarUnitMonth = 8, NSCalendarUnitDay = 16 };
@interface NSCalendar (FCParityCal) - (NSDate *)startOfDayForDate:(NSDate *)d; @end
@interface NSString (FCParityDraw) - (void)drawInRect:(NSRect)r withAttributes:(NSDictionary *)a; @end
@interface NSURL (FCParityBookmark) + (NSURL *)URLByResolvingBookmarkData:(NSData *)d options:(NSUInteger)o relativeToURL:(NSURL *)r bookmarkDataIsStale:(BOOL *)st error:(NSError **)e; @end
@interface NSWindow (FCParityCenter) - (void)center; @end
@interface NSTextView : NSView @end
@protocol FCParityTextDelegate <NSObject> @optional - (BOOL)control:(NSControl *)c textView:(NSTextView *)tv doCommandBySelector:(SEL)sel; - (void)controlTextDidChange:(NSNotification *)n; @end
typedef NS_ENUM(NSInteger, NSWindowTabbingMode) { NSWindowTabbingModeAutomatic = 0, NSWindowTabbingModePreferred = 1, NSWindowTabbingModeDisallowed = 2 };
typedef NS_ENUM(NSInteger, NSWindowOrderingMode) { NSWindowAbove = 1, NSWindowBelow = -1, NSWindowOut = 0 };
@interface NSWindow (FCParityTabs) @property NSWindowTabbingMode tabbingMode; @property (copy) NSString *tabbingIdentifier; - (void)addTabbedWindow:(NSWindow *)w ordered:(NSWindowOrderingMode)o; @property (readonly, copy) NSArray<NSWindow *> *tabbedWindows; @end
extern NSString *const NSURLHasHiddenExtensionKey;
@interface NSTextField (FCParityField) @property (copy) NSString *identifier; @end
@interface NSView (FCParitySubviews) @property (readonly, copy) NSArray<NSView *> *subviews; @end
@interface NSEvent (FCParityEvent) @property (readonly, copy) NSString *characters; @end
@interface NSView (FCParityScroll) - (BOOL)scrollRectToVisible:(NSRect)r; @end
