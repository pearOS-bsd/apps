#include <CoreServices/CoreServices.h>
#include "SystemEvent.h"

/* SendCoreAppleEventToSystemProcess of AppKit: the events that end the session without a dialog also carry the attribute 'rsst' (type 'magn', four zero bytes). */
int LWSendSystemEvent(uint32_t eventID)
{
	const uint32_t psn[2] = { 0, 1 /* kSystemProcess */ }, zero = 0;
	AEAddressDesc target;
	AppleEvent ev;
	OSStatus err = AECreateDesc(typeProcessSerialNumber, psn, sizeof psn, &target);
	if (err) return err;
	err = AECreateAppleEvent(kCoreEventClass, eventID, &target, kAutoGenerateReturnID, kAnyTransactionID, &ev);
	AEDisposeDesc(&target);
	if (err) return err;
	if (eventID == kLWRestart || eventID == kLWShutDown || eventID == kLWReallyLogOut)
		AEPutAttributePtr(&ev, 'rsst', 'magn', &zero, sizeof zero);
	err = AESendMessage(&ev, NULL, kAENoReply, kAEDefaultTimeout);
	AEDisposeDesc(&ev);
	return err;
}
