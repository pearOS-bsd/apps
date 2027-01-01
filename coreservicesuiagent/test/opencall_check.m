/* The agent makes the opens of other programs (cmd 3) with +[_LSRemoteOpenCall invokeWithXPCConnection:object:] of Launch Services.  Without that method
 * `open` and Dock clicks fail, so this checks that the Launch Services here has it.  The launch itself is tested on a running pearOS (iso test/open-launch.sh). */
#import <CoreServices/CoreServices.h>
#import <objc/runtime.h>

int main(void)
{
	volatile const void *launchServices = (const void *)LSOpenCFURLRef;	/* keeps the framework linked */
	(void)launchServices;
	Class c = objc_getClass("_LSRemoteOpenCall");
	if (!c || !class_getClassMethod(c, sel_registerName("invokeWithXPCConnection:object:"))) { fprintf(stderr, "no _LSRemoteOpenCall invokeWithXPCConnection:object:\n"); return 1; }
	puts("ok");
	return 0;
}
