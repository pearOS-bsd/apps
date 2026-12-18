/* PearApple.h: the dev-only switch that lets an app read Apple's own nibs and loctables at run time, to compare them with our layout files and our
 * Localizable.strings.  PEAR_APPLE_RESOURCES=1 in the environment turns it on; the default is OFF (pearOS must not need an Apple file).
 * Written for pearOS, BSD-2-Clause. */
#import <Foundation/Foundation.h>

__attribute__((unused)) static BOOL PearAppleResources(void) { const char *e = getenv("PEAR_APPLE_RESOURCES"); return e && *e && *e != '0'; }
