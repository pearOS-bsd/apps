/* cgev: post pointer and keyboard events on a Mac (CGEvent), for the Finder tests over ssh.
 * Needs the Accessibility (and PostEvent) TCC row of /usr/libexec/sshd-keygen-wrapper.  Build on the Mac:
 *   clang -fobjc-arc -o cgev cgev.m -framework Cocoa -framework CoreGraphics
 * Usage (coordinates are points of the main display, origin top left):
 *   cgev move X Y | click X Y | dclick X Y | rclick X Y | cmdclick X Y | altclick X Y | drag X1 Y1 X2 Y2
 *   cgev dragshot X1 Y1 X2 Y2 OUT.png HOLD [alt]   (drag, screenshot with the button still down, release)
 *   cgev key [cmd+][shift+][alt+][ctrl+]NAME      NAME: a letter or digit, return tab space esc delete up down left right slash ...
 *   cgev type TEXT                                types TEXT as unicode key events
 *   cgev where                                    prints the pointer position */
#import <Cocoa/Cocoa.h>
#include <unistd.h>

static void Post(CGEventRef e) { CGEventPost(kCGHIDEventTap, e); CFRelease(e); }
static void Move(CGPoint p) { Post(CGEventCreateMouseEvent(NULL, kCGEventMouseMoved, p, kCGMouseButtonLeft)); usleep(120000); }
static void Button(CGPoint p, int right, CGEventFlags fl, int count)
{
	CGEventType dn = right ? kCGEventRightMouseDown : kCGEventLeftMouseDown, up = right ? kCGEventRightMouseUp : kCGEventLeftMouseUp; CGMouseButton b = right ? kCGMouseButtonRight : kCGMouseButtonLeft;
	for (int i = 1; i <= count; i++) {
		CGEventRef e = CGEventCreateMouseEvent(NULL, dn, p, b); CGEventSetIntegerValueField(e, kCGMouseEventClickState, i); CGEventSetFlags(e, fl); Post(e); usleep(70000);
		e = CGEventCreateMouseEvent(NULL, up, p, b); CGEventSetIntegerValueField(e, kCGMouseEventClickState, i); CGEventSetFlags(e, fl); Post(e); usleep(90000);
	}
}
static int Code(NSString *n)
{
	static NSDictionary *d; if (!d) d = @{ @"a":@0,@"s":@1,@"d":@2,@"f":@3,@"h":@4,@"g":@5,@"z":@6,@"x":@7,@"c":@8,@"v":@9,@"b":@11,@"q":@12,@"w":@13,@"e":@14,@"r":@15,@"y":@16,@"t":@17,
		@"1":@18,@"2":@19,@"3":@20,@"4":@21,@"6":@22,@"5":@23,@"=":@24,@"9":@25,@"7":@26,@"-":@27,@"8":@28,@"0":@29,@"]":@30,@"o":@31,@"u":@32,@"[":@33,@"i":@34,@"p":@35,@"return":@36,@"l":@37,@"j":@38,@"k":@40,@"slash":@44,@"n":@45,@"m":@46,@"comma":@43,@"period":@47,
		@"tab":@48,@"space":@49,@"delete":@51,@"esc":@53,@"left":@123,@"right":@124,@"down":@125,@"up":@126,@",":@43,@".":@47,@"/":@44 };
	NSNumber *c = d[n.lowercaseString]; return c ? c.intValue : -1;
}
int main(int argc, char **argv)
{
	@autoreleasepool {
		if (argc < 2) return 2; NSString *cmd = @(argv[1]); double a[4] = {0}; for (int i = 2; i < argc && i < 6; i++) a[i - 2] = atof(argv[i]);
		CGPoint p = CGPointMake(a[0], a[1]);
		if ([cmd isEqualToString: @"where"]) { CGEventRef e = CGEventCreate(NULL); CGPoint q = CGEventGetLocation(e); printf("%d %d\n", (int)q.x, (int)q.y); return 0; }
		if ([cmd isEqualToString: @"move"]) { Move(p); return 0; }
		if ([cmd isEqualToString: @"click"]) { Move(p); Button(p, 0, 0, 1); return 0; }
		if ([cmd isEqualToString: @"dclick"]) { Move(p); Button(p, 0, 0, 2); return 0; }
		if ([cmd isEqualToString: @"altclick"]) { Move(p); Button(p, 0, kCGEventFlagMaskAlternate, 1); return 0; }
		if ([cmd isEqualToString: @"cmdclick"]) { Move(p); Button(p, 0, kCGEventFlagMaskCommand, 1); return 0; }
		if ([cmd isEqualToString: @"rclick"]) { Move(p); Button(p, 1, 0, 1); return 0; }
		if ([cmd isEqualToString: @"drag"]) {
			CGPoint b = CGPointMake(a[2], a[3]); Move(p); Post(CGEventCreateMouseEvent(NULL, kCGEventLeftMouseDown, p, kCGMouseButtonLeft)); usleep(150000);
			for (int i = 1; i <= 24; i++) { Post(CGEventCreateMouseEvent(NULL, kCGEventLeftMouseDragged, CGPointMake(p.x + (b.x - p.x) * i / 24, p.y + (b.y - p.y) * i / 24), kCGMouseButtonLeft)); usleep(35000); }
			usleep(200000); Post(CGEventCreateMouseEvent(NULL, kCGEventLeftMouseUp, b, kCGMouseButtonLeft)); return 0;
		}
		if ([cmd isEqualToString: @"dragshot"] && argc > 7) {       /* dragshot X1 Y1 X2 Y2 OUT.png HOLDSECONDS [alt]: press at 1, drag to 2, hold the button for HOLDSECONDS, take a screenshot WITH THE BUTTON DOWN (the tile preview of a window drag), release; alt: Option held for the whole drag */
			CGPoint b = CGPointMake(a[2], a[3]); CGEventFlags fl = (argc > 8 && !strcmp(argv[8], "alt")) ? kCGEventFlagMaskAlternate : 0;
			Move(p); CGEventRef e = CGEventCreateMouseEvent(NULL, kCGEventLeftMouseDown, p, kCGMouseButtonLeft); CGEventSetFlags(e, fl); Post(e); usleep(150000);
			for (int i = 1; i <= 24; i++) { e = CGEventCreateMouseEvent(NULL, kCGEventLeftMouseDragged, CGPointMake(p.x + (b.x - p.x) * i / 24, p.y + (b.y - p.y) * i / 24), kCGMouseButtonLeft); CGEventSetFlags(e, fl); Post(e); usleep(35000); }
			usleep((useconds_t)(atof(argv[7]) * 1e6)); { char cmdl[600]; snprintf(cmdl, sizeof cmdl, "/usr/sbin/screencapture -x '%s'", argv[6]); system(cmdl); }
			e = CGEventCreateMouseEvent(NULL, kCGEventLeftMouseUp, b, kCGMouseButtonLeft); CGEventSetFlags(e, fl); Post(e); return 0;
		}
		if ([cmd isEqualToString: @"key"] && argc > 2) {
			CGEventFlags fl = 0; NSString *name = nil;
			for (NSString *part in [@(argv[2]) componentsSeparatedByString: @"+"]) {
				NSString *l = part.lowercaseString;
				if ([l isEqualToString: @"cmd"]) fl |= kCGEventFlagMaskCommand; else if ([l isEqualToString: @"shift"]) fl |= kCGEventFlagMaskShift; else if ([l isEqualToString: @"alt"]) fl |= kCGEventFlagMaskAlternate; else if ([l isEqualToString: @"ctrl"]) fl |= kCGEventFlagMaskControl; else name = part;
			}
			int c = Code(name); if (c < 0) { fprintf(stderr, "unknown key %s\n", name.UTF8String); return 3; }
			for (int dn = 1; dn >= 0; dn--) { CGEventRef e = CGEventCreateKeyboardEvent(NULL, c, dn); CGEventSetFlags(e, fl); Post(e); usleep(90000); }
			return 0;
		}
		if ([cmd isEqualToString: @"type"] && argc > 2) {
			/* a letter, digit, space or punctuation that has a key goes out with its key code (AppKit text fields take the code, not the unicode string); the rest as unicode */
			NSString *s = @(argv[2]);
			for (NSUInteger i = 0; i < s.length; i++) { UniChar ch = [s characterAtIndex: i]; BOOL up = ch >= 'A' && ch <= 'Z'; NSString *k = ch == ' ' ? @"space" : [[NSString stringWithCharacters: &ch length: 1] lowercaseString];
				int c = Code(k); if (ch == '.') c = 47; if (ch == '-') c = 27;
				for (int dn = 1; dn >= 0; dn--) { CGEventRef e = CGEventCreateKeyboardEvent(NULL, c >= 0 ? c : 0, dn);
					if (c >= 0) CGEventSetFlags(e, up ? kCGEventFlagMaskShift : 0); else CGEventKeyboardSetUnicodeString(e, 1, &ch);
					Post(e); usleep(30000); } usleep(40000); }
			return 0;
		}
		return 2;
	}
}
