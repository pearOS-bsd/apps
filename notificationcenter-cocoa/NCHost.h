/* The host of the desktop widgets: one window per widget (level -2147483601), the context menu, dragging on the 180 point grid, the gallery of Edit Widgets, the clock that redraws them. */
#import "NCModel.h"

@class NCWidgetView, NCGallery;

@interface NCHost : NSObject <NSApplicationDelegate>
@property (readonly) NCStore *store;
@property (readonly) BOOL colorStyle;        /* the full colour style of a widget (the desktop is in front) against the monochrome one (an application is) */
@property (readonly) BOOL drawnTint;         /* the tint is drawn by the widget's view (NC_OVERLAY=draw) instead of being a layer under it */
@property (readonly) BOOL ownMaterial;       /* no system glass: the widget draws a translucent card itself */
- (NSMenu *)menuForWidget:(NCWidget *)w;
- (void)showMenuForWidget:(NCWidget *)w atPoint:(NSPoint)p;          /* p: screen point of the click (AppKit coordinates): the program's own menu on pearOS, NSMenu on a Mac */
- (void)widget:(NCWidget *)w droppedAtPoint:(NSPoint)p;       /* p: top left of the dragged window, in points below the menu bar */
- (NCWidget *)addKind:(NCKind *)k size:(NCSize)s;             /* from the gallery; nil when there is no room */
- (void)editWidgets:(id)sender;                                 /* the gallery, and the widgets get their minus badges */
- (void)endEditing;                                             /* Done */
- (void)removeWidgetObject:(NCWidget *)w;
@property (readonly) BOOL editing;
- (void)syncWindows;
@end

@interface NCWidgetView : NSView
{ @public NCWidget *widget; __weak NCHost *host; NSPoint startMouse; BOOL dragging, pressed; }
@end

@interface NCGallery : NSObject
- (instancetype)initWithHost:(NCHost *)h;
- (void)show;
@end
