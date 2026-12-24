/* show MECHANISM [hint=value ...]: one window of SecurityAgent without authd or securityd, to look at it and compare it with the Mac's (no Mach service is taken).
 * reason=N is securityd's SecurityAgent::Reason of a repeated question, client-signature-validity=N the code check of the client. */
#define main agent_main
#include "../src/main.m"
#undef main
@implementation Server (Show)
- (void)showAndExit: (Agent *)a { [self show: a]; exit(0); }
@end
int main(int argc, char **argv) {
	@autoreleasepool {
		if (argc < 2) { fprintf(stderr, "usage: show MECHANISM [hint=value ...]\n"); return 2; }
		NSApplication.sharedApplication.activationPolicy = NSApplicationActivationPolicyAccessory;
		Agent *a = [Agent new];
		a.mechanism = [NSString stringWithUTF8String: argv[1]];
		NSMutableDictionary *h = [NSMutableDictionary dictionary];
		for (int i = 2; i < argc; i++) {
			char *eq = strchr(argv[i], '=');
			if (!eq) continue;
			NSString *k = [[NSString alloc] initWithBytes: argv[i] length: (NSUInteger)(eq - argv[i]) encoding: NSUTF8StringEncoding];
			int v = atoi(eq + 1);
			h[k] = [k isEqualToString: @"reason"] || [k isEqualToString: @"client-signature-validity"] ? [NSData dataWithBytes: &v length: 4] : [NSData dataWithBytes: eq + 1 length: strlen(eq + 1)];
		}
		a.hints = h;
		gServer = [Server new];
		[gServer performSelector: @selector(showAndExit:) withObject: a afterDelay: 0];
		[NSApp run];
	}
	return 0;
}
