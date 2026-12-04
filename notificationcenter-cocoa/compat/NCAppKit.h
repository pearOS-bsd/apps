/* AppKit declarations that NotificationCenter uses and ../finder-cocoa/compat/FCAppKit.h does not have, for the build on FreeBSD (no AppKit header tree is open there; the run time has the Mac's AppKit).
 * Only Apple's documented API names and types.  A class that FCAppKit.h declares is extended by a category (never redeclared); a class it does not declare is declared here unless build-bsd.sh finds it there
 * (-DNC_HAVE_<Class>).  A build on a Mac imports <Cocoa/Cocoa.h> and does not see this file. */
#import <Foundation/Foundation.h>
#define NSTask NCUnusedTask      /* FCAppKit.h declares an NSTask that the open Foundation headers (imported above) already have */
#import "../../finder-cocoa/compat/FCAppKit.h"
#undef NSTask
enum { NSCalendarUnitYear = 4, NSCalendarUnitMonth = 8, NSCalendarUnitDay = 16, NSCalendarUnitHour = 32, NSCalendarUnitMinute = 64, NSCalendarUnitSecond = 128, NSCalendarUnitWeekday = 512 };

/* NSEventType and NSEventMask (with their key-down members) come from FCAppKit.h (Quick Look); the mouse members are added here, with Apple's values (a second typedef of the two types does not compile) */
enum { NSEventTypeLeftMouseDown = 1, NSEventTypeLeftMouseUp = 2, NSEventTypeRightMouseDown = 3, NSEventTypeLeftMouseDragged = 6 };
enum { NSEventMaskLeftMouseUp = 1 << 2, NSEventMaskLeftMouseDragged = 1 << 6 };
enum { NSVisualEffectMaterialUnderWindowBackground = 21, NSVisualEffectMaterialHUDWindow = 13, NSVisualEffectMaterialPopover = 6, NSVisualEffectMaterialWindowBackground = 12 };
enum { NSVisualEffectStateActive = 1 };
enum { NSWindowStyleMaskFullSizeContentView = 1 << 15 };
enum { NSWindowCloseButton = 0, NSWindowMiniaturizeButton = 1, NSWindowZoomButton = 2 };
extern NSString *const NSBackgroundColorAttributeName, *const NSKernAttributeName;

#ifndef NC_HAVE_NSGraphicsContext
@interface NSGraphicsContext : NSObject + (void)saveGraphicsState; + (void)restoreGraphicsState; + (NSGraphicsContext *)currentContext; @property (readonly) CGContextRef CGContext; @end
#endif
void NSRectFill(NSRect r);
void NSRectClip(NSRect r);

@interface NSBezierPath (NC)
+ (NSBezierPath *)bezierPath; + (NSBezierPath *)bezierPathWithOvalInRect:(NSRect)r; + (NSBezierPath *)bezierPathWithRect:(NSRect)r;
- (void)addClip; - (void)moveToPoint:(NSPoint)p; - (void)lineToPoint:(NSPoint)p; - (void)closePath; - (void)setLineCapStyle:(NSInteger)s; - (void)appendBezierPathWithArcWithCenter:(NSPoint)c radius:(CGFloat)r startAngle:(CGFloat)a endAngle:(CGFloat)e clockwise:(BOOL)cw;
@end
@interface NSColor (NC) + (NSColor *)blackColor; + (NSColor *)colorWithCalibratedWhite:(CGFloat)w alpha:(CGFloat)a; + (NSColor *)redColor; + (NSColor *)systemRedColor; + (NSColor *)orangeColor; @end
@interface NSImage (NC) + (NSImage *)imageWithSize:(NSSize)s flipped:(BOOL)f drawingHandler:(BOOL (^)(NSRect r))h; - (instancetype)initWithSize:(NSSize)s; @end
@interface NSVisualEffectView (NC) @property (strong) NSImage *maskImage; @property (getter=isEmphasized) BOOL emphasized; @end
@interface NSWindow (NC) @property BOOL ignoresMouseEvents, movableByWindowBackground, canHide; @property (readonly) NSRect frame; - (void)setFrame:(NSRect)f display:(BOOL)d; - (void)setFrame:(NSRect)f display:(BOOL)d animate:(BOOL)a;
- (void)orderFront:(id)s; - (void)orderOut:(id)s; - (void)close; - (void)makeKeyAndOrderFront:(id)s; - (void)setReleasedWhenClosed:(BOOL)f; @property (readonly) NSPoint mouseLocationOutsideOfEventStream; - (NSPoint)convertPointToScreen:(NSPoint)p; - (BOOL)isVisible; - (void)center; - (void)setIsVisible:(BOOL)v; - (NSEvent *)nextEventMatchingMask:(NSEventMask)m; @end
@interface NSEvent (NC) @property (readonly) NSWindow *window; @property (readonly) CGFloat deltaX, deltaY; + (NSPoint)mouseLocation; @end
@interface NSView (NC) @property (readonly, copy) NSArray *subviews; - (void)mouseDown:(NSEvent *)e; - (void)mouseDragged:(NSEvent *)e; - (void)mouseUp:(NSEvent *)e; - (void)rightMouseDown:(NSEvent *)e; - (BOOL)acceptsFirstMouse:(NSEvent *)e;
- (NSView *)hitTest:(NSPoint)p; - (BOOL)mouseDownCanMoveWindow; - (void)addTrackingRect:(NSRect)r; @property (copy) NSString *toolTip; @end
@interface NSMenu (NC) + (void)popUpContextMenu:(NSMenu *)m withEvent:(NSEvent *)e forView:(NSView *)v; - (BOOL)popUpMenuPositioningItem:(NSMenuItem *)i atLocation:(NSPoint)l inView:(NSView *)v; @property BOOL autoenablesItems; @end
@interface NSMenuItem (NC) - (instancetype)initWithTitle:(NSString *)t action:(SEL)a keyEquivalent:(NSString *)k; @property (getter=isEnabled) BOOL enabled; @property NSInteger tag; @end
@interface NSApplication (NC) @property (readonly, strong) NSArray<NSWindow *> *windows; - (void)terminate:(id)s; - (void)stop:(id)s; @end
@interface NSTextField (NC) + (instancetype)labelWithString:(NSString *)s; @end
@interface NSButton (NC) + (instancetype)buttonWithTitle:(NSString *)t target:(id)target action:(SEL)a; @property (copy) NSString *title; @property NSInteger bezelStyle; @end
@interface NSScreen (NC) @property (readonly) NSRect visibleFrame; @end
extern const NSFontWeight NSFontWeightBold, NSFontWeightLight, NSFontWeightThin, NSFontWeightHeavy;
enum { NSApplicationActivationPolicyAccessory = 1, NSApplicationActivationPolicyProhibited = 2 };
@interface NSCalendar (NC) - (NSInteger)component:(NSCalendarUnit)u fromDate:(NSDate *)d; - (NSDate *)startOfDayForDate:(NSDate *)d; @end
@interface NSDateFormatter (NCSymbols) @property (readonly, copy) NSArray *veryShortStandaloneWeekdaySymbols; @end
@interface NSCalendar (NCZone) @property (copy) NSTimeZone *timeZone; @end
@interface NSTimeZone (NC) - (NSInteger)secondsFromGMTForDate:(NSDate *)d; @end
@interface NSString (NCReplace) - (NSString *)stringByReplacingOccurrencesOfString:(NSString *)a withString:(NSString *)b; @end
void NSBeep(void);
@interface NSWorkspace (NCFront) @end
@interface NSWindow (NCSend) - (void)sendEvent:(NSEvent *)e; @end
@interface NSWindow (NCMouseMoved) @property BOOL acceptsMouseMovedEvents; @end
@interface NSView (NCMouseMoved) - (void)mouseMoved:(NSEvent *)e; @end
