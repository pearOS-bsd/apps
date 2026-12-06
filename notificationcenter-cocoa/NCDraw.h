/* The drawing of the widgets that are drawn here (Calendar Month and Date, World Clock) and of the placeholder a widget of an extension that cannot run shows.  Called with a flipped graphics context: the origin of
 * `card` is its top left.  The material (the glass) is not drawn here: it is the window's. */
#import "NCModel.h"

void NCDrawWidget(NCKind *info, NSString *extension, NCSize size, NSRect card, BOOL color, NSDate *now);
NSString *NCLocalCity(void);                 /* "Los Angeles" for the zone America/Los_Angeles */
void NCSetDarkAppearance(BOOL dark);        /* the appearance the glass is in: light ink on dark glass, dark ink on light glass */
BOOL NCIsDark(void);
void NCFillCard(NCKind *info, NSRect card, CGFloat radius);        /* the opaque card of the colour style */
