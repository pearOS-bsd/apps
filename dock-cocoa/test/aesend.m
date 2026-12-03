/* aesend: sends one Apple Event to an application by bundle identifier, as the Dock does for Quit (DockActions.m).  The first test of the Apple Event path of pearOS
 * (LaunchServices sends 'rapp' when the Dock tile of a running application is clicked; the Dock's AESendMessage for 'quit' is the same call).
 *   aesend [-r] CLASS ID BUNDLE-ID      e.g.  aesend aevt rapp com.apple.finder      (-r: wait for the reply, prints its error number)
 * Prints the status of AECreateAppleEvent and AESendMessage. */
#import <Foundation/Foundation.h>
#import <CoreServices/CoreServices.h>
static uint32_t Code(const char *s) { return ((uint32_t)(uint8_t)s[0] << 24) | ((uint32_t)(uint8_t)s[1] << 16) | ((uint32_t)(uint8_t)s[2] << 8) | (uint32_t)(uint8_t)s[3]; }
int main(int argc, char **argv)
{
	int reply = 0; int a = 1; if (a < argc && !strcmp(argv[a], "-r")) { reply = 1; a++; }
	if (argc - a != 3 || strlen(argv[a]) != 4 || strlen(argv[a + 1]) != 4) { fprintf(stderr, "usage: aesend [-r] CLASS ID BUNDLE-ID\n"); return 2; }
	@autoreleasepool {
		AEDesc target; AppleEvent ev, rep = { 0, NULL }; const char *bid = argv[a + 2];
		OSErr e = AECreateDesc(typeApplicationBundleID, bid, strlen(bid), &target); printf("AECreateDesc %d\n", (int)e); if (e) return 1;
		e = AECreateAppleEvent(Code(argv[a]), Code(argv[a + 1]), &target, kAutoGenerateReturnID, kAnyTransactionID, &ev); printf("AECreateAppleEvent %d\n", (int)e); if (e) return 1;
		OSStatus s = AESendMessage(&ev, reply ? &rep : NULL, reply ? 3 /* kAEWaitReply */ : kAENoReply, reply ? 600 : kAEDefaultTimeout); printf("AESendMessage %d\n", (int)s);
		AEDisposeDesc(&ev); AEDisposeDesc(&target); return s ? 1 : 0;
	}
}
