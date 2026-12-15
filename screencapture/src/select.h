/* The interactive selection (-i, -s): a drag over the screen names a rectangle. */
#include <CoreGraphics/CoreGraphics.h>
/* 1: *rect (global coordinates, top left origin) was chosen; 0: cancelled with Escape or an empty drag.  *control: Control was held, the picture goes to the clipboard. */
int SCSelect(CGRect *rect, int *control);
