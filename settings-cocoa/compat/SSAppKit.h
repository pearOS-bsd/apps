/* What System Settings uses that the Finder's compat headers (FCAppKit.h, FCChrome.h, FCParity.h) do not declare: public AppKit API, values as in the macOS SDK. */
#import <Foundation/Foundation.h>
#ifndef NSViewMinYMargin
enum { NSViewMinYMargin = 8 };
#endif
#ifndef NSTableColumnAutoresizingMask
enum { NSTableColumnAutoresizingMask = 1 };
#endif
#ifndef NSSplitViewDividerStyleThin
typedef NS_ENUM(NSInteger, NSSplitViewDividerStyle) { NSSplitViewDividerStyleThick = 1, NSSplitViewDividerStyleThin = 2, NSSplitViewDividerStylePaneSplitter = 3 };
@interface NSSplitView (SSCompat)
@property NSSplitViewDividerStyle dividerStyle;
@end
#endif
static const CGFloat NSFontWeightBold = 0.4;
@interface NSScrollView (SSCompat)
@property BOOL autohidesScrollers;
@end
@protocol NSSearchFieldDelegate <NSTextFieldDelegate> @end
@interface NSTableView (SSCompat)
- (void)scrollRowToVisible:(NSInteger)row;
@end
@interface NSApplication (SSCompat)
- (void)terminate:(id)sender;
@end
@interface NSMenuItem (SSCompat)
- (instancetype)initWithTitle:(NSString *)title action:(SEL)action keyEquivalent:(NSString *)key;
@end
@interface NSView (SSCompat)
@property BOOL translatesAutoresizingMaskIntoConstraints;
@end
@interface NSWindow (SSCompat)
@property (assign) NSView *initialFirstResponder;
@end
#ifndef NSTableViewUniformColumnAutoresizingStyle
typedef NSUInteger NSTableViewColumnAutoresizingStyle;
@interface NSTableView (SSCompat2)
@property NSTableViewColumnAutoresizingStyle columnAutoresizingStyle;
- (id)viewAtColumn:(NSInteger)column row:(NSInteger)row makeIfNecessary:(BOOL)makeIfNecessary;
@end
#endif
