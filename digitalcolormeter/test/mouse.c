#include <ApplicationServices/ApplicationServices.h>
#include <stdlib.h>
int main(int c, char **v) { CGWarpMouseCursorPosition(CGPointMake(atof(v[1]), atof(v[2]))); CGAssociateMouseAndMouseCursorPosition(1); return 0; }
