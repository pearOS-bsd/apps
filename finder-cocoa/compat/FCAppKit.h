/* The AppKit declarations that main.m uses, for the build on FreeBSD where no AppKit header tree is open (the run time has the real AppKit: it is the Mac's, in the shared cache).  Only API names, types and
 * constants as Apple documents them; the bodies are the Mac's.  A build on a Mac does not use this file (it imports <Cocoa/Cocoa.h>). */
#import <Foundation/Foundation.h>
#import <CoreGraphics/CoreGraphics.h>
typedef CGFloat NSFontWeight; extern const NSFontWeight NSFontWeightMedium, NSFontWeightRegular, NSFontWeightSemibold;
typedef NS_ENUM(NSInteger, NSBackingStoreType) { NSBackingStoreBuffered = 2 };
typedef NS_OPTIONS(NSUInteger, NSWindowStyleMask) { NSWindowStyleMaskBorderless = 0, NSWindowStyleMaskTitled = 1 << 0, NSWindowStyleMaskClosable = 1 << 1, NSWindowStyleMaskMiniaturizable = 1 << 2, NSWindowStyleMaskResizable = 1 << 3 };
typedef NS_OPTIONS(NSUInteger, NSWindowCollectionBehavior) { NSWindowCollectionBehaviorCanJoinAllSpaces = 1 << 0, NSWindowCollectionBehaviorStationary = 1 << 4, NSWindowCollectionBehaviorIgnoresCycle = 1 << 6 };
typedef NS_OPTIONS(NSUInteger, NSEventModifierFlags) { NSEventModifierFlagShift = 1 << 17, NSEventModifierFlagControl = 1 << 18, NSEventModifierFlagOption = 1 << 19, NSEventModifierFlagCommand = 1 << 20, NSEventModifierFlagFunction = 1 << 23 };
typedef NSInteger NSControlStateValue; enum { NSControlStateValueOff = 0, NSControlStateValueOn = 1 };
typedef NS_OPTIONS(NSUInteger, NSURLBookmarkCreationOptions) { NSURLBookmarkCreationSuitableForBookmarkFile = 1UL << 10 };
enum { NSAlertFirstButtonReturn = 1000 };
typedef NS_ENUM(NSInteger, NSCompositingOperation) { NSCompositingOperationSourceOver = 2 };
typedef NS_ENUM(NSInteger, NSTextAlignment) { NSTextAlignmentLeft = 0, NSTextAlignmentRight = 1, NSTextAlignmentCenter = 2 };
typedef NS_ENUM(NSInteger, NSLineBreakMode) { NSLineBreakByWordWrapping = 0, NSLineBreakByTruncatingMiddle = 5 };
typedef NS_OPTIONS(NSUInteger, NSStringDrawingOptions) { NSStringDrawingUsesLineFragmentOrigin = 1 << 0 };
typedef NS_OPTIONS(NSUInteger, NSAutoresizingMaskOptions) { NSViewWidthSizable = 2, NSViewHeightSizable = 16 };
typedef NS_ENUM(NSInteger, NSApplicationActivationPolicy) { NSApplicationActivationPolicyRegular = 0 };
typedef NSInteger NSWindowLevel;
typedef NSString *NSAccessibilityRole;
extern NSAccessibilityRole const NSAccessibilityImageRole, NSAccessibilityGroupRole;
extern NSString *const NSFontAttributeName, *const NSForegroundColorAttributeName, *const NSParagraphStyleAttributeName, *const NSShadowAttributeName;
@class NSWindow, NSScreen, NSMenu, NSImage, NSColor, NSFont, NSEvent, NSNotification;
@interface NSColor : NSObject
+ (NSColor *)colorWithWhite:(CGFloat)w alpha:(CGFloat)a; + (NSColor *)colorWithSRGBRed:(CGFloat)r green:(CGFloat)g blue:(CGFloat)b alpha:(CGFloat)a; + (NSColor *)whiteColor; + (NSColor *)clearColor;
- (void)set; - (void)setFill; - (void)setStroke;
@end
@interface NSFont : NSObject + (NSFont *)systemFontOfSize:(CGFloat)s weight:(NSFontWeight)w; @end
@interface NSShadow : NSObject @property NSSize shadowOffset; @property CGFloat shadowBlurRadius; @property (copy) NSColor *shadowColor; @end
@interface NSParagraphStyle : NSObject @end
@interface NSMutableParagraphStyle : NSParagraphStyle @property NSTextAlignment alignment; @property NSLineBreakMode lineBreakMode; @end
@interface NSBezierPath : NSObject
+ (NSBezierPath *)bezierPathWithOvalInRect:(NSRect)r; + (NSBezierPath *)bezierPathWithRoundedRect:(NSRect)r xRadius:(CGFloat)x yRadius:(CGFloat)y; @property CGFloat lineWidth; - (void)fill; - (void)stroke;
@end
@interface NSImage : NSObject
- (instancetype)initWithCGImage:(CGImageRef)c size:(NSSize)s; @property NSSize size;
- (void)drawInRect:(NSRect)dst fromRect:(NSRect)src operation:(NSCompositingOperation)op fraction:(CGFloat)f respectFlipped:(BOOL)flipped hints:(NSDictionary *)hints;
@end
@interface NSString (NSStringDrawing)
- (NSRect)boundingRectWithSize:(NSSize)size options:(NSStringDrawingOptions)o attributes:(NSDictionary *)at;
- (void)drawWithRect:(NSRect)r options:(NSStringDrawingOptions)o attributes:(NSDictionary *)at;
@end
void NSRectFillUsingOperation(NSRect r, NSCompositingOperation op); void NSFrameRect(NSRect r);
@interface NSAccessibilityElement : NSObject
+ (instancetype)accessibilityElementWithRole:(NSAccessibilityRole)role frame:(NSRect)frame label:(NSString *)label parent:(id)parent;
@property (copy) NSString *accessibilityTitle;
@end
@interface NSEvent : NSObject @property (readonly) NSPoint locationInWindow; @property (readonly) NSEventModifierFlags modifierFlags; @property (readonly) NSInteger clickCount; @property (readonly) unsigned short keyCode; @property (readonly, copy) NSString *charactersIgnoringModifiers; @end
@interface NSScreen : NSObject + (NSScreen *)mainScreen; @property (readonly) NSRect frame; @end
@interface NSMenuItem : NSObject
+ (NSMenuItem *)separatorItem; @property (assign) id target; @property (strong) NSMenu *submenu; @property SEL action; @property (copy) NSString *title; @property NSControlStateValue state; @property NSEventModifierFlags keyEquivalentModifierMask;
@end
@interface NSMenu : NSObject
- (instancetype)initWithTitle:(NSString *)t; - (NSMenuItem *)addItemWithTitle:(NSString *)t action:(SEL)a keyEquivalent:(NSString *)k; - (void)addItem:(NSMenuItem *)i; @property (readonly, copy) NSArray<NSMenuItem *> *itemArray; @property (copy) NSString *title; - (NSMenuItem *)itemWithTitle:(NSString *)t;
@end
@interface NSView : NSObject
- (instancetype)initWithFrame:(NSRect)f; @property (readonly) NSRect bounds; @property (readonly, strong) NSWindow *window; @property NSAutoresizingMaskOptions autoresizingMask;
- (void)setNeedsDisplay:(BOOL)f; - (NSPoint)convertPoint:(NSPoint)p fromView:(NSView *)v; - (NSRect)convertRect:(NSRect)r toView:(NSView *)v; - (void)viewDidMoveToWindow;
- (BOOL)isFlipped; - (BOOL)isOpaque; - (void)drawRect:(NSRect)r; - (NSMenu *)menuForEvent:(NSEvent *)e; - (void)setNeedsDisplayInRect:(NSRect)r;
@property (readonly, getter=isAccessibilityElement) BOOL accessibilityElement; @property (copy) NSString *accessibilityLabel; @property (copy) NSAccessibilityRole accessibilityRole;
@end
@interface NSResponder : NSObject @end
@interface NSScrollView : NSView @property BOOL hasVerticalScroller, hasHorizontalScroller, drawsBackground; @property (strong) NSView *documentView; @end
@interface NSWindow : NSObject
- (instancetype)initWithContentRect:(NSRect)r styleMask:(NSWindowStyleMask)m backing:(NSBackingStoreType)b defer:(BOOL)d screen:(NSScreen *)s;
@property NSWindowLevel level; @property (getter=isOpaque) BOOL opaque; @property (strong) NSColor *backgroundColor; @property BOOL hasShadow, releasedWhenClosed; @property (copy) NSString *title; @property NSWindowCollectionBehavior collectionBehavior; @property (strong) NSView *contentView; @property (assign) id delegate;
- (void)makeKeyAndOrderFront:(id)s; - (void)makeKeyWindow; - (NSRect)convertRectToScreen:(NSRect)r;
@end
@protocol NSApplicationDelegate <NSObject> @optional - (void)applicationDidFinishLaunching:(NSNotification *)n; @end
@interface NSApplication : NSObject
+ (NSApplication *)sharedApplication; @property NSApplicationActivationPolicy activationPolicy; @property (assign) id<NSApplicationDelegate> delegate; @property (strong) NSMenu *mainMenu, *servicesMenu, *windowsMenu, *helpMenu; @property (readonly, strong) NSWindow *keyWindow; - (void)run; - (void)activateIgnoringOtherApps:(BOOL)f;
@end
extern NSApplication *NSApp;
@interface NSWorkspace : NSObject + (NSWorkspace *)sharedWorkspace; - (NSImage *)iconForFile:(NSString *)p; - (BOOL)openURL:(NSURL *)u; @end
@interface NSFileManager (FCTrash) - (BOOL)trashItemAtURL:(NSURL *)url resultingItemURL:(NSURL **)out error:(NSError **)err; @end
@interface NSTimer (FCBlock) + (NSTimer *)scheduledTimerWithTimeInterval:(NSTimeInterval)i repeats:(BOOL)r block:(void (^)(NSTimer *t))b; @end
@interface NSControl : NSView @property (assign) id target; @property SEL action; @property (copy) NSString *stringValue; @property (strong) NSFont *font; @property NSTextAlignment alignment; @property (assign) id delegate; @end
@interface NSTextField : NSControl - (void)selectText:(id)sender; @end
@protocol NSTextFieldDelegate <NSObject> @optional - (void)controlTextDidEndEditing:(NSNotification *)n; @end
@interface NSWindow (FCResponder) - (BOOL)makeFirstResponder:(id)r; @property (readonly, strong) NSResponder *firstResponder; @end
@interface NSResponder (FCTry) - (BOOL)tryToPerform:(SEL)a with:(id)o; @end
@interface NSText : NSView @end
@interface NSText (FCTry2) - (BOOL)tryToPerform:(SEL)a with:(id)o; @end
@interface NSApplication (FCActive) @property (readonly, getter=isActive) BOOL active; @end
@interface NSPasteboard : NSObject + (NSPasteboard *)generalPasteboard; - (NSInteger)clearContents; - (BOOL)writeObjects:(NSArray *)o; - (NSArray *)readObjectsForClasses:(NSArray *)c options:(NSDictionary *)o; - (BOOL)canReadObjectForClasses:(NSArray *)c options:(NSDictionary *)o; @end
extern NSString *const NSPasteboardURLReadingFileURLsOnlyKey;
@class NSButton;
@interface NSAlert : NSObject @property (copy) NSString *messageText, *informativeText; - (NSButton *)addButtonWithTitle:(NSString *)t; - (NSInteger)runModal; @end
@interface NSButton : NSControl @end
@interface NSURL (FCBookmark)
- (NSData *)bookmarkDataWithOptions:(NSURLBookmarkCreationOptions)o includingResourceValuesForKeys:(NSArray *)k relativeToURL:(NSURL *)r error:(NSError **)e;
+ (BOOL)writeBookmarkData:(NSData *)d toURL:(NSURL *)u options:(NSURLBookmarkCreationOptions)o error:(NSError **)e;
@end
/* Foundation parts that the open Foundation headers lack */
extern NSString *const NSURLIsDirectoryKey, *const NSURLIsPackageKey;
@interface NSString (FCFoundation) - (NSComparisonResult)localizedStandardCompare:(NSString *)s; - (BOOL)containsString:(NSString *)s; @end
#import <ImageIO/ImageIO.h>
extern const CFStringRef kCGImageSourceCreateThumbnailFromImageAlways, kCGImageSourceCreateThumbnailWithTransform, kCGImageSourceThumbnailMaxPixelSize;
CGImageRef CGImageSourceCreateThumbnailAtIndex(CGImageSourceRef isrc, size_t index, CFDictionaryRef options);
@interface NSView (FCSubviews) - (void)addSubview:(NSView *)v; - (void)removeFromSuperview; - (void)keyDown:(NSEvent *)e; @end
/* ---- windows with toolbars, the sidebar's material, controls ---- */
typedef NS_ENUM(NSUInteger, NSToolbarDisplayMode) { NSToolbarDisplayModeDefault, NSToolbarDisplayModeIconAndLabel, NSToolbarDisplayModeIconOnly, NSToolbarDisplayModeLabelOnly };
typedef NS_ENUM(NSInteger, NSSegmentSwitchTracking) { NSSegmentSwitchTrackingSelectOne = 0, NSSegmentSwitchTrackingSelectAny = 1, NSSegmentSwitchTrackingMomentary = 2 };
typedef NS_ENUM(NSInteger, NSVisualEffectMaterial) { NSVisualEffectMaterialSidebar = 7 };
typedef NS_ENUM(NSInteger, NSVisualEffectBlendingMode) { NSVisualEffectBlendingModeBehindWindow = 0 };
typedef NS_ENUM(NSInteger, NSVisualEffectState) { NSVisualEffectStateFollowsWindowActiveState = 0 };
typedef NSString *NSToolbarItemIdentifier;
extern NSString *const NSToolbarFlexibleSpaceItemIdentifier;
@class NSToolbar;
@interface NSToolbarItem : NSObject
- (instancetype)initWithItemIdentifier:(NSString *)i; @property (copy) NSString *label, *toolTip; @property (strong) NSImage *image; @property (strong) NSView *view; @property (assign) id target; @property SEL action; @property (getter=isEnabled) BOOL enabled;
@end
@protocol NSToolbarDelegate <NSObject>
- (NSArray<NSString *> *)toolbarDefaultItemIdentifiers:(NSToolbar *)t; - (NSArray<NSString *> *)toolbarAllowedItemIdentifiers:(NSToolbar *)t;
- (NSToolbarItem *)toolbar:(NSToolbar *)t itemForItemIdentifier:(NSString *)i willBeInsertedIntoToolbar:(BOOL)f;
@end
@interface NSToolbar : NSObject - (instancetype)initWithIdentifier:(NSString *)i; @property (assign) id<NSToolbarDelegate> delegate; @property NSToolbarDisplayMode displayMode; @end
@interface NSSegmentedControl : NSControl
+ (instancetype)segmentedControlWithImages:(NSArray<NSImage *> *)images trackingMode:(NSSegmentSwitchTracking)m target:(id)t action:(SEL)a;
@property NSInteger selectedSegment; - (void)setEnabled:(BOOL)e forSegment:(NSInteger)s;
@end
@interface NSVisualEffectView : NSView @property NSVisualEffectMaterial material; @property NSVisualEffectBlendingMode blendingMode; @property NSVisualEffectState state; @end
@protocol NSWindowDelegate <NSObject> @optional - (void)windowWillClose:(NSNotification *)n; - (void)windowDidBecomeKey:(NSNotification *)n; @end
@interface NSWindow (FCBrowserWindow)
@property (strong) NSToolbar *toolbar; @property NSSize minSize; @property (copy) NSString *representedFilename; @property (readonly, getter=isKeyWindow) BOOL keyWindow; @property (readonly, getter=isVisible) BOOL visible;
- (void)close; - (void)miniaturize:(id)s;
@end
@interface NSApplication (FCWindows) @property (readonly, copy) NSArray<NSWindow *> *windows; @end
@interface NSControl (FCText) @property (strong) NSColor *textColor; @property (getter=isEditable) BOOL editable; @property (getter=isBordered) BOOL bordered; @end
@interface NSColor (FCSystem) + (NSColor *)secondaryLabelColor; + (NSColor *)labelColor; + (NSColor *)alternateSelectedControlTextColor; + (NSColor *)selectedContentBackgroundColor; @end
@interface NSImage (FCTemplate) - (void)setTemplate:(BOOL)t; @end
@interface NSAlert (FCAccessory) @property (strong) NSView *accessoryView; @end
@interface NSView (FCGeometry) @property (readonly, assign) NSView *superview; - (void)setFrameSize:(NSSize)s; @property NSRect frame; @end
@interface NSFont (FCSize) + (NSFont *)systemFontOfSize:(CGFloat)s; @end
@interface NSWindow (FCInit) - (instancetype)initWithContentRect:(NSRect)r styleMask:(NSWindowStyleMask)m backing:(NSBackingStoreType)b defer:(BOOL)d; @end
@interface NSControl (FCBackground) @property BOOL drawsBackground; @end
@interface NSView (FCLayout) - (void)layout; @end
@interface NSString (FCDrawAt) - (void)drawAtPoint:(NSPoint)p withAttributes:(NSDictionary *)a; @end
@interface NSView (FCScroll) - (void)scrollPoint:(NSPoint)p; @end
@interface NSScrollView (FCTile) - (void)tile; @end
@interface NSView (FCResize) - (void)resizeSubviewsWithOldSize:(NSSize)o; @end
/* ---- the list view, the column view, the gallery ---- */
typedef NS_ENUM(NSUInteger, NSBrowserColumnResizingType) { NSBrowserNoColumnResizing = 0 };
@class NSTableView, NSTableColumn, NSBrowser, NSTableCellView, NSIndexPath;
@interface NSImageView : NSView @property (strong) NSImage *image; @end
@interface NSTableCellView : NSView @property (strong) NSImageView *imageView; @property (strong) NSTextField *textField; @property (copy) NSString *identifier; @end
@interface NSTableColumn : NSObject - (instancetype)initWithIdentifier:(NSString *)i; @property (copy) NSString *title; @property CGFloat width, minWidth; @property (copy, readonly) NSString *identifier; @end
@protocol NSTableViewDataSource <NSObject> @optional - (NSInteger)numberOfRowsInTableView:(NSTableView *)t; @end
@protocol NSTableViewDelegate <NSObject> @optional
- (NSView *)tableView:(NSTableView *)t viewForTableColumn:(NSTableColumn *)c row:(NSInteger)r; - (void)tableView:(NSTableView *)t didClickTableColumn:(NSTableColumn *)c; - (void)tableViewSelectionDidChange:(NSNotification *)n;
@end
@interface NSTableView : NSControl
@property (assign) id<NSTableViewDataSource> dataSource; @property (assign) id<NSTableViewDelegate> delegate; @property BOOL allowsMultipleSelection, usesAlternatingRowBackgroundColors; @property CGFloat rowHeight; @property SEL doubleAction;
@property (readonly, copy) NSIndexSet *selectedRowIndexes; @property (readonly) NSInteger selectedRow, clickedRow;
- (void)addTableColumn:(NSTableColumn *)c; - (void)reloadData; - (void)selectRowIndexes:(NSIndexSet *)i byExtendingSelection:(BOOL)e; - (void)selectAll:(id)s; - (void)deselectAll:(id)s;
- (id)viewAtColumn:(NSInteger)c row:(NSInteger)r makeIfNecessary:(BOOL)m; - (id)makeViewWithIdentifier:(NSString *)i owner:(id)o; - (void)editColumn:(NSInteger)c row:(NSInteger)r withEvent:(NSEvent *)e select:(BOOL)s; - (NSInteger)rowForView:(NSView *)v;
@end
@protocol NSBrowserDelegate <NSObject> @optional
- (id)rootItemForBrowser:(NSBrowser *)b; - (NSInteger)browser:(NSBrowser *)b numberOfChildrenOfItem:(id)i; - (id)browser:(NSBrowser *)b child:(NSInteger)ix ofItem:(id)i; - (BOOL)browser:(NSBrowser *)b isLeafItem:(id)i; - (id)browser:(NSBrowser *)b objectValueForItem:(id)i; - (void)browserSelectionDidChange:(NSBrowser *)b;
@end
@interface NSBrowser : NSControl
@property (assign) id<NSBrowserDelegate> delegate; @property BOOL allowsMultipleSelection, hasHorizontalScroller; @property SEL doubleAction; @property (copy) NSArray<NSIndexPath *> *selectionIndexPaths; @property NSBrowserColumnResizingType columnResizingType; @property CGFloat defaultColumnWidth; @property BOOL separatesColumns; @property (readonly) NSInteger lastColumn;
- (void)loadColumnZero; - (void)reloadColumn:(NSInteger)c; - (id)itemAtIndexPath:(NSIndexPath *)p; - (NSIndexSet *)selectedRowIndexesInColumn:(NSInteger)c;
@end
@interface NSControl (FCLineBreak) @property NSLineBreakMode lineBreakMode; @end
@interface NSIndexPath (FCIndex) + (instancetype)indexPathWithIndex:(NSUInteger)i; @end
@interface NSDateFormatter (FCRelative) @property BOOL doesRelativeDateFormatting; @end
@interface NSScrollView (FCScroller) @property BOOL hasVerticalScroller; @end
@interface NSBezierPath (FCLine) @end
@interface NSView (FCHidden) @property (getter=isHidden) BOOL hidden; @end
@interface NSString (FCSize) - (NSSize)sizeWithAttributes:(NSDictionary *)a; @end
@interface NSDateFormatter (FCStyle) @property NSUInteger dateStyle, timeStyle; @end
@interface NSIndexSet (FCEnum) - (void)enumerateIndexesUsingBlock:(void (^)(NSUInteger idx, BOOL *stop))b; @end
@interface NSSlider : NSControl @property double minValue, maxValue, doubleValue; @end
@interface NSSearchField : NSTextField @end
@interface NSButton (FCCheckbox) + (instancetype)checkboxWithTitle:(NSString *)t target:(id)target action:(SEL)a; @property NSControlStateValue state; @property (copy) NSString *identifier; @end
@interface NSView (FCAccessibility2) @property (copy) NSString *identifier; @end
@interface NSView (FCMargins) @end
enum { NSViewMinXMargin = 1 };
@protocol NSMenuDelegate <NSObject> @optional - (void)menuNeedsUpdate:(NSMenu *)m; - (void)menuWillOpen:(NSMenu *)m; @end
@interface NSMenu (FCInsert) - (void)insertItem:(NSMenuItem *)i atIndex:(NSInteger)n; @end
@interface NSMenu (FCDelegate) @property BOOL autoenablesItems; - (void)cancelTracking; @property (assign) id<NSMenuDelegate> delegate; - (void)removeAllItems; @end
@interface NSMenuItem (FCRepresented) @property (strong) id representedObject; @property (getter=isAlternate) BOOL alternate; @property (strong) NSImage *image; @property (readonly, getter=isSeparatorItem) BOOL separatorItem; @property (strong) NSView *view; @property (readonly) NSMenu *menu; @end
@interface NSWorkspace (FCOpenWith) - (BOOL)openFile:(NSString *)p withApplication:(NSString *)a; @end
@interface NSFileManager (FCDisplayName) - (NSString *)displayNameAtPath:(NSString *)p; @end
/* ---- drag and drop ---- */
typedef NS_OPTIONS(NSUInteger, NSDragOperation) { NSDragOperationNone = 0, NSDragOperationCopy = 1, NSDragOperationMove = 16 };
typedef NS_ENUM(NSInteger, NSDraggingContext) { NSDraggingContextOutsideApplication = 0, NSDraggingContextWithinApplication = 1 };
@protocol NSDraggingInfo <NSObject> - (NSPasteboard *)draggingPasteboard; - (NSPoint)draggingLocation; - (NSDragOperation)draggingSourceOperationMask; @end
@protocol NSDraggingSource <NSObject> - (NSDragOperation)draggingSession:(id)s sourceOperationMaskForDraggingContext:(NSDraggingContext)c; @end
@protocol NSDraggingDestination <NSObject> @optional - (NSDragOperation)draggingEntered:(id<NSDraggingInfo>)i; - (NSDragOperation)draggingUpdated:(id<NSDraggingInfo>)i; - (BOOL)performDragOperation:(id<NSDraggingInfo>)i; @end
@interface NSDraggingItem : NSObject - (instancetype)initWithPasteboardWriter:(id)w; - (void)setDraggingFrame:(NSRect)f contents:(id)c; @end
@interface NSView (FCDragging) - (id)beginDraggingSessionWithItems:(NSArray *)items event:(NSEvent *)e source:(id<NSDraggingSource>)s; - (void)registerForDraggedTypes:(NSArray<NSString *> *)t; @end
@interface NSEvent (FCModifiers) + (NSEventModifierFlags)modifierFlags; @end
extern NSString *const NSPasteboardTypeFileURL;
@interface NSWorkspace (FCEject) - (BOOL)unmountAndEjectDeviceAtPath:(NSString *)p; @end
typedef NS_OPTIONS(NSUInteger, NSURLBookmarkResolutionOptions) { NSURLBookmarkResolutionWithoutUI = 1UL << 8 };
@interface NSURL (FCAlias) + (NSURL *)URLByResolvingAliasFileAtURL:(NSURL *)u options:(NSURLBookmarkResolutionOptions)o error:(NSError **)e; @end
enum { NSModalResponseOK = 1 };
@interface NSSavePanel : NSObject - (NSInteger)runModal; @property (copy) NSString *message; @property (copy) NSURL *directoryURL; @property (readonly, copy) NSURL *URL; @end
@interface NSOpenPanel : NSSavePanel + (NSOpenPanel *)openPanel; @property BOOL canChooseDirectories, allowsMultipleSelection; @property (copy) NSArray<NSString *> *allowedFileTypes; @end
@interface NSDistributedNotificationCenter (FCPost) - (void)postNotificationName:(NSString *)n object:(NSString *)o userInfo:(NSDictionary *)u deliverImmediately:(BOOL)d; @end
@interface NSWindow (FCFrame) @property (readonly) NSRect frame; - (void)setFrame:(NSRect)f display:(BOOL)d; @end
@interface NSURL (FCTags) - (BOOL)setResourceValue:(id)value forKey:(NSString *)key error:(NSError **)error; @end
@interface NSView (FCMenuItem) @property (readonly) NSMenuItem *enclosingMenuItem; @end
@interface NSMenuItem (FCHidden) @property (getter=isHidden) BOOL hidden; @end
@interface NSSearchField (FCPlaceholder) @property (copy) NSString *placeholderString; @end
@interface NSCharacterSet (FCURL) + (NSCharacterSet *)URLQueryAllowedCharacterSet; @end
@interface NSString (FCPercent) - (NSString *)stringByAddingPercentEncodingWithAllowedCharacters:(NSCharacterSet *)set; @end
/* Quick Look (FCQuickLook.m) */
typedef NS_ENUM(NSUInteger, NSEventType) { NSEventTypeKeyDown = 10 };
typedef NS_OPTIONS(unsigned long long, NSEventMask) { NSEventMaskKeyDown = 1ULL << NSEventTypeKeyDown };
@interface NSEvent (FCQuickLook) @property (readonly) NSEventType type; @property (readonly, getter=isARepeat) BOOL ARepeat; + (id)addLocalMonitorForEventsMatchingMask:(NSEventMask)mask handler:(NSEvent *(^)(NSEvent *))block; @end
@interface NSWindow (FCQuickLook) - (void)orderOut:(id)s; - (void)sendEvent:(NSEvent *)e; @property (readonly, getter=isVisible) BOOL visible; @end
@interface NSView (FCQuickLookGeometry) - (NSRect)convertRect:(NSRect)r fromView:(NSView *)v; @property (readonly) NSRect visibleRect; @end
@interface NSTableView (FCQuickLook) - (NSRect)frameOfCellAtColumn:(NSInteger)c row:(NSInteger)r; - (NSRect)rectOfRow:(NSInteger)r; @end
@interface NSBrowser (FCQuickLook) - (NSRect)frameOfRow:(NSInteger)row inColumn:(NSInteger)col; @end
/* the desktop's stacks (FCDesktop.m): a turned, shadowed pile of icons and a chevron badge */
typedef NS_ENUM(NSUInteger, NSLineCapStyle) { NSLineCapStyleButt = 0, NSLineCapStyleRound = 1, NSLineCapStyleSquare = 2 };
typedef NS_ENUM(NSUInteger, NSLineJoinStyle) { NSLineJoinStyleMiter = 0, NSLineJoinStyleRound = 1, NSLineJoinStyleBevel = 2 };
@interface NSBezierPath (FCPath) + (NSBezierPath *)bezierPath; - (void)moveToPoint:(NSPoint)p; - (void)lineToPoint:(NSPoint)p; @property NSLineCapStyle lineCapStyle; @property NSLineJoinStyle lineJoinStyle; @end
@interface NSGraphicsContext : NSObject + (NSGraphicsContext *)currentContext; + (void)saveGraphicsState; + (void)restoreGraphicsState; - (void)saveGraphicsState; - (void)restoreGraphicsState; @property (readonly) CGContextRef CGContext; @end       /* the class methods and CGContext: NotificationCenter's sources use them and skip their own declaration (NC_HAVE_NSGraphicsContext) when this one exists */
@interface NSAffineTransform (FCApp) - (void)concat; @end
@interface NSShadow (FCSet) - (void)set; @end
@interface NSMutableParagraphStyle (FCIndent) @property CGFloat firstLineHeadIndent; @end
@interface NSBrowser (FCParent) - (id)parentForItemsInColumn:(NSInteger)c; @end
