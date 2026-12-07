/* AppKit declarations for the Finder window's chrome (split view with the sidebar, outline view, toolbar item groups, inspector), for the build on FreeBSD where no AppKit header tree is open.
 * Only API names and types as Apple documents them; the bodies are the Mac's AppKit.  A build on a Mac imports <Cocoa/Cocoa.h> and does not use this file.
 * Kept apart from FCAppKit.h (other people edit that one); imported by FCCommon.h. */
#import <Foundation/Foundation.h>
#import <CoreGraphics/CoreGraphics.h>

enum { NSWindowStyleMaskFullSizeContentView = 1 << 15 };
typedef NS_ENUM(NSInteger, NSWindowToolbarStyle) { NSWindowToolbarStyleAutomatic = 0, NSWindowToolbarStyleExpanded, NSWindowToolbarStylePreference, NSWindowToolbarStyleUnified, NSWindowToolbarStyleUnifiedCompact };
typedef NS_ENUM(NSInteger, NSWindowTitleVisibility) { NSWindowTitleVisible = 0, NSWindowTitleHidden = 1 };

/* view controllers and split views */
@interface NSViewController : NSResponder
@property (strong) NSView *view; - (void)loadView; - (void)viewDidLoad; @property (copy) NSString *title;
@end
@interface NSSplitView : NSView
@property (getter=isVertical) BOOL vertical; - (void)setPosition:(CGFloat)p ofDividerAtIndex:(NSInteger)i; @property (copy) NSString *autosaveName;
@end
@interface NSSplitViewItem : NSObject
+ (instancetype)sidebarWithViewController:(NSViewController *)vc; + (instancetype)splitViewItemWithViewController:(NSViewController *)vc; + (instancetype)contentListWithViewController:(NSViewController *)vc;
@property CGFloat minimumThickness, maximumThickness, preferredThicknessFraction; @property BOOL canCollapse; @property (getter=isCollapsed) BOOL collapsed; @property (readonly, strong) NSViewController *viewController;
- (void)setAutomaticallyAdjustsSafeAreaInsets:(BOOL)b;
@end
@interface NSSplitViewController : NSViewController
@property (strong) NSSplitView *splitView; @property (copy) NSArray<NSSplitViewItem *> *splitViewItems; - (void)addSplitViewItem:(NSSplitViewItem *)i;
@end
@interface NSWindow (FCChromeWindow)
@property (strong) NSViewController *contentViewController; @property (readonly) NSRect contentLayoutRect; @property BOOL titlebarAppearsTransparent; @property NSWindowToolbarStyle toolbarStyle; @property NSWindowTitleVisibility titleVisibility;
@property (copy) NSString *subtitle; @property (copy) NSString *frameAutosaveName; - (void)setFrameOrigin:(NSPoint)p; - (BOOL)setFrameUsingName:(NSString *)n; - (void)setContentSize:(NSSize)s;
@end

/* outline view of the sidebar */
typedef NS_ENUM(NSInteger, NSTableViewStyle) { NSTableViewStyleAutomatic = 0, NSTableViewStyleFullWidth, NSTableViewStyleInset, NSTableViewStyleSourceList, NSTableViewStylePlain };
typedef NS_ENUM(NSInteger, NSTableViewRowSizeStyle) { NSTableViewRowSizeStyleDefault = -1, NSTableViewRowSizeStyleCustom = 0, NSTableViewRowSizeStyleSmall = 1, NSTableViewRowSizeStyleMedium = 2, NSTableViewRowSizeStyleLarge = 3 };
typedef NS_ENUM(NSInteger, NSTableViewSelectionHighlightStyle) { NSTableViewSelectionHighlightStyleNone = -1, NSTableViewSelectionHighlightStyleRegular = 0, NSTableViewSelectionHighlightStyleSourceList = 1 };
@class NSOutlineView;
@protocol NSOutlineViewDataSource <NSObject> @optional
- (NSInteger)outlineView:(NSOutlineView *)o numberOfChildrenOfItem:(id)item; - (id)outlineView:(NSOutlineView *)o child:(NSInteger)i ofItem:(id)item; - (BOOL)outlineView:(NSOutlineView *)o isItemExpandable:(id)item;
@end
@protocol NSOutlineViewDelegate <NSObject> @optional
- (NSView *)outlineView:(NSOutlineView *)o viewForTableColumn:(NSTableColumn *)c item:(id)item; - (BOOL)outlineView:(NSOutlineView *)o isGroupItem:(id)item; - (BOOL)outlineView:(NSOutlineView *)o shouldSelectItem:(id)item;
- (void)outlineViewSelectionDidChange:(NSNotification *)n; - (void)outlineView:(NSOutlineView *)o didClickTableColumn:(NSTableColumn *)c; - (void)outlineViewItemDidExpand:(NSNotification *)n; - (void)outlineViewItemDidCollapse:(NSNotification *)n; - (CGFloat)outlineView:(NSOutlineView *)o heightOfRowByItem:(id)item; - (BOOL)outlineView:(NSOutlineView *)o shouldShowOutlineCellForItem:(id)item;
@end
@interface NSOutlineView : NSTableView
@property (assign) id<NSOutlineViewDataSource> dataSource; @property (assign) id<NSOutlineViewDelegate> delegate;
@property CGFloat indentationPerLevel; @property BOOL floatsGroupRows, autoresizesOutlineColumn; @property (strong) NSTableColumn *outlineTableColumn;
- (void)expandItem:(id)item; - (void)expandItem:(id)item expandChildren:(BOOL)c; - (void)collapseItem:(id)item; - (NSInteger)rowForItem:(id)item; - (id)itemAtRow:(NSInteger)r; - (void)reloadItem:(id)item reloadChildren:(BOOL)c;
@end
@interface NSTableView (FCChromeTable)
@property NSTableViewStyle style; @property NSTableViewRowSizeStyle rowSizeStyle; @property NSTableViewSelectionHighlightStyle selectionHighlightStyle; @property (strong) NSView *headerView; @property BOOL allowsEmptySelection; @property (strong) NSColor *backgroundColor;
@property NSSize intercellSpacing; @property BOOL allowsColumnReordering, allowsColumnResizing, allowsColumnSelection;
- (void)deselectRow:(NSInteger)r; - (void)selectRowIndexes:(NSIndexSet *)i byExtendingSelection:(BOOL)e; - (void)noteHeightOfRowsWithIndexesChanged:(NSIndexSet *)i;
@end
@interface NSTableColumn (FCChromeColumn) @property (strong) id sortDescriptorPrototype; @property (strong) NSTableColumn *headerCell; @property (getter=isEditable) BOOL editable; @property CGFloat maxWidth; @property NSUInteger resizingMask; @end
@interface NSTextField (FCChromeText) @property (strong) NSColor *backgroundColor; @property NSInteger maximumNumberOfLines; @property (getter=isSelectable) BOOL selectable; @property NSLineBreakMode lineBreakMode; @property BOOL usesSingleLineMode; @property (copy) NSString *placeholderString;
+ (instancetype)labelWithString:(NSString *)s; @end
@interface NSImageView (FCChromeImage) @property NSInteger imageScaling; @property (strong) NSColor *contentTintColor; @end
@interface NSView (FCChromeView) @property (readonly) NSEdgeInsets safeAreaInsets; @property (readonly) NSRect safeAreaRect; @property BOOL wantsLayer; @property (readonly) id layer; - (void)setNeedsLayout:(BOOL)b; - (NSView *)hitTest:(NSPoint)p; - (void)updateTrackingAreas; @end

/* toolbar */
extern NSString *const NSToolbarSpaceItemIdentifier, *const NSToolbarSidebarTrackingSeparatorItemIdentifier, *const NSToolbarToggleSidebarItemIdentifier;
typedef NS_ENUM(NSInteger, NSToolbarItemGroupSelectionMode) { NSToolbarItemGroupSelectionModeSelectOne = 0, NSToolbarItemGroupSelectionModeSelectAny = 1, NSToolbarItemGroupSelectionModeMomentary = 2 };
typedef NS_ENUM(NSInteger, NSToolbarItemGroupControlRepresentation) { NSToolbarItemGroupControlRepresentationAutomatic = 0, NSToolbarItemGroupControlRepresentationExpanded, NSToolbarItemGroupControlRepresentationCollapsed };
@interface NSToolbarItem (FCChromeItem) @property (copy) NSString *paletteLabel; @property (getter=isBordered) BOOL bordered; @property BOOL isNavigational; @property (getter=isNavigational) BOOL navigational; @property NSInteger visibilityPriority; @property (copy) NSString *itemIdentifier; @end
@interface NSToolbarItemGroup : NSToolbarItem
+ (instancetype)groupWithItemIdentifier:(NSString *)i titles:(NSArray<NSString *> *)t selectionMode:(NSToolbarItemGroupSelectionMode)m labels:(NSArray<NSString *> *)l target:(id)target action:(SEL)a;
+ (instancetype)groupWithItemIdentifier:(NSString *)i images:(NSArray<NSImage *> *)im selectionMode:(NSToolbarItemGroupSelectionMode)m labels:(NSArray<NSString *> *)l target:(id)target action:(SEL)a;
@property (copy) NSArray<NSToolbarItem *> *subitems; @property NSToolbarItemGroupSelectionMode selectionMode; @property NSInteger selectedIndex; @property NSToolbarItemGroupControlRepresentation controlRepresentation;
- (void)setSelected:(BOOL)s atIndex:(NSInteger)i; - (BOOL)isSelectedAtIndex:(NSInteger)i;
@end
@interface NSMenuToolbarItem : NSToolbarItem @property (strong) NSMenu *menu; @property BOOL showsIndicator; @end
@interface NSSearchToolbarItem : NSToolbarItem @property (strong) NSSearchField *searchField; @property CGFloat preferredWidthForSearchField; @property BOOL resignsFirstResponderWithCancel; @end
@interface NSToolbar (FCChromeToolbar) @property BOOL allowsUserCustomization, autosavesConfiguration, showsBaselineSeparator; @end
@interface NSControl (FCChromeControl) @property NSInteger controlSize; - (void)sizeToFit; @end
@interface NSButton (FCChromeButton) @property (copy) NSString *title; @property (strong) NSImage *image; @property NSInteger bezelStyle, imagePosition; @property (getter=isBordered) BOOL bordered; + (instancetype)buttonWithTitle:(NSString *)t target:(id)target action:(SEL)a; + (instancetype)buttonWithImage:(NSImage *)i target:(id)target action:(SEL)a; @end
@interface NSSearchField (FCChromeSearch) @property (copy) NSString *placeholderString; @end
@interface NSMenuItem (FCChromeMenuItem) @property (strong) NSImage *image; @property (copy) NSString *keyEquivalent; @end
@interface NSMenu (FCChromeMenu) - (NSMenuItem *)addItemWithTitle:(NSString *)t action:(SEL)a keyEquivalent:(NSString *)k; - (NSInteger)numberOfItems; @end
/* context menus of the list, column and gallery views, the toolbar toggle of the View menu */
@interface NSView (FCChromeMenuProp) @property (strong) NSMenu *menu; @end
@interface NSMenu (FCChromeMenuRemove) - (void)removeItem:(NSMenuItem *)i;  @end
@interface NSToolbar (FCChromeVisible) @property (getter=isVisible) BOOL visible; @end
@interface NSWindow (FCChromeToggleToolbar) - (void)toggleToolbarShown:(id)s; @end
@interface NSColor (FCChromeColors2) + (NSColor *)textBackgroundColor; @end
@interface NSColor (FCChromeColors) + (NSColor *)systemRedColor; + (NSColor *)systemOrangeColor; + (NSColor *)systemYellowColor; + (NSColor *)systemGreenColor; + (NSColor *)systemBlueColor; + (NSColor *)systemPurpleColor; + (NSColor *)systemGrayColor;
+ (NSColor *)tertiaryLabelColor; + (NSColor *)separatorColor; + (NSColor *)controlAccentColor; + (NSColor *)windowBackgroundColor; + (NSColor *)controlBackgroundColor; + (NSColor *)selectedTextBackgroundColor; + (NSColor *)unemphasizedSelectedContentBackgroundColor; @end
@interface NSBezierPath (FCChromePath) + (NSBezierPath *)bezierPathWithOvalInRect:(NSRect)r; + (NSBezierPath *)bezierPathWithRect:(NSRect)r; + (void)fillRect:(NSRect)r; + (void)strokeLine:(NSPoint)a toPoint:(NSPoint)b; @end
@interface NSTableView (FCChromeRows) @property (readonly) NSInteger numberOfRows; @end
@interface NSColor (FCChromeAlpha) - (NSColor *)colorWithAlphaComponent:(CGFloat)a; @end
void NSRectFill(NSRect r);
@interface NSToolbarItem (FCChromeEnable) @end
@protocol FCChromeWindowDelegate <NSObject> @optional - (void)windowDidResize:(NSNotification *)n; - (void)windowDidEndLiveResize:(NSNotification *)n; @end
enum { NSLineBreakByTruncatingTail = 4 };
enum { NSDataReadingMappedIfSafe = 1 };
@interface NSWorkspace (FCChromeOpenWith) - (NSURL *)URLForApplicationToOpenURL:(NSURL *)u; @end
@interface NSToolbar (FCChromeSelected) @property (copy) NSString *selectedItemIdentifier; @end
@interface NSWindow (FCChromeContentRect) - (NSRect)contentRectForFrameRect:(NSRect)f; @end
extern const CFStringRef kCFPreferencesAnyApplication;
@interface NSBrowser (FCChromeBrowser) - (void)scrollColumnToVisible:(NSInteger)c; @property (readonly) NSInteger clickedColumn, clickedRow; - (id)itemAtRow:(NSInteger)r inColumn:(NSInteger)c; @end
@interface NSIndexPath (FCChromeIndexPath) - (NSIndexPath *)indexPathByAddingIndex:(NSUInteger)i; @end
/* a filled shape drawn into an image (the sidebar's tag dots) */
@interface NSImage (FCChromeDraw) - (instancetype)initWithSize:(NSSize)s; - (void)lockFocus; - (void)unlockFocus; @end

/* Finder Settings: AppKit's toolbar-tab preferences window */
typedef NS_ENUM(NSInteger, NSTabViewControllerTabStyle) { NSTabViewControllerTabStyleSegmentedControlOnTop = 0, NSTabViewControllerTabStyleToolbar = 2 };
@interface NSTabViewItem : NSObject + (instancetype)tabViewItemWithViewController:(NSViewController *)vc; @property (copy) NSString *label; @property (strong) NSImage *image; @property (readonly, strong) NSViewController *viewController; @end
@interface NSTabViewController : NSViewController @property NSTabViewControllerTabStyle tabStyle; @property NSInteger selectedTabViewItemIndex; @property (readonly, copy) NSArray<NSTabViewItem *> *tabViewItems; - (void)addTabViewItem:(NSTabViewItem *)i; @end
@interface NSViewController (FCPreferred) @property NSSize preferredContentSize; @end
@interface NSWindow (FCContentVC) + (instancetype)windowWithContentViewController:(NSViewController *)vc; @property (strong) NSViewController *contentViewController; @end
@interface NSImageView (FCCreate) + (instancetype)imageViewWithImage:(NSImage *)i; @end
@interface NSWindow (FCStyle) @property NSWindowStyleMask styleMask; @end
@interface NSBrowser (FCTitled) @property (getter=isTitled) BOOL titled; @end
@interface NSTextAttachment : NSObject @property (strong) NSImage *image; @end
@interface NSAttributedString (FCAttach) + (NSAttributedString *)attributedStringWithAttachment:(NSTextAttachment *)a; @end
@interface NSImage (FCDraw) + (NSImage *)imageWithSize:(NSSize)s flipped:(BOOL)f drawingHandler:(BOOL (^)(NSRect))h; @end
@interface NSControl (FCAttrValue) @property (copy) NSAttributedString *attributedStringValue; @end
@interface NSWindow (FCChild) - (void)addChildWindow:(NSWindow *)w ordered:(NSInteger)o; - (void)removeChildWindow:(NSWindow *)w; @end
@interface NSPasteboard (FCServices) - (NSInteger)declareTypes:(NSArray *)t owner:(id)o; - (BOOL)setString:(NSString *)s forType:(NSString *)t; - (BOOL)setPropertyList:(id)p forType:(NSString *)t; @end
