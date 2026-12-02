/* NotificationCenter (Cocoa): the desktop widgets.  Measured on the real Mac (VM 26.7.2, 1280 x 800, 2026-12-01): the widgets are not windows of the Finder but of Notification Center, one window per widget at level
 * -2147483601 (two above the desktop icons' -2147483603), 180 x 180 for a small one and 360 x 180 for a medium one, the first at 8, 38 (the 8 point margin of the placement + the menu bar's 30), a column and a row 180
 * apart.  Their state is in the preferences of com.apple.notificationcenterui (NCModel.h); this program reads and keeps them in the Mac's format, draws the widgets that it can draw itself (Calendar Month and Date, World
 * Clock) and shows the placeholder of the Mac for those of an extension it cannot run (WidgetKit extensions need chronod and PlugInKit).  Right click: size, Remove Widget, Edit Widgets…; a drag moves a widget on the grid.
 * docs/development/WIDGETS.md. */
#import "NCHost.h"

int NCSelfTest(const char *dir, const char *sample);

int main(int argc, char **argv)
{
	@autoreleasepool {
		if (argc > 1 && strcmp(argv[1], "--selftest") == 0) return NCSelfTest(argc > 2 ? argv[2] : "/tmp", argc > 3 ? argv[3] : NULL);
		if (getenv("NC_DEBUG")) fprintf(stderr, "NC: main\n");
		if (argc > 1 && strcmp(argv[1], "--reset") == 0) { CFPreferencesSetAppValue(CFSTR("widgets"), NULL, (__bridge CFStringRef)NCDomain()); CFPreferencesAppSynchronize((__bridge CFStringRef)NCDomain()); return 0; }       /* back to the first layout */
		NSApplication *a = [NSApplication sharedApplication]; if (getenv("NC_DEBUG")) fprintf(stderr, "NC: app\n"); a.activationPolicy = NSApplicationActivationPolicyAccessory;
		NCHost *h = [NCHost new]; a.delegate = h; [a run];
	}
	return 0;
}
