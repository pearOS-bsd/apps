/* Plain C with its own declarations of Quartz Event Services (Apple's values): the header tree of the FreeBSD build has two CGEvent.h that cannot be included together. */
#include <stdint.h>
#include <CoreFoundation/CoreFoundation.h>
#include "HotKey.h"
#ifdef PEAR_OPEN_HEADERS	/* that tree's CoreFoundation has no CFMachPort.h */
typedef struct __CFMachPort *CFMachPortRef;
extern CFRunLoopSourceRef CFMachPortCreateRunLoopSource(CFAllocatorRef, CFMachPortRef, CFIndex);
#endif
typedef void *CGEventRef, *CGEventTapProxy;
typedef CGEventRef (*CGEventTapCallBack)(CGEventTapProxy, uint32_t type, CGEventRef, void *);
extern CFMachPortRef CGEventTapCreate(uint32_t tap, uint32_t place, uint32_t options, uint64_t events, CGEventTapCallBack, void *);
extern int64_t CGEventGetIntegerValueField(CGEventRef, uint32_t field);
extern uint64_t CGEventGetFlags(CGEventRef);
enum { KeyDown = 10, KeycodeField = 9, SessionTap = 1, TailAppend = 1, ListenOnly = 1, Escape = 53 };
#define Shift 0x00020000ULL
#define Control 0x00040000ULL
#define Option 0x00080000ULL
#define Command 0x00100000ULL

static CGEventRef Tap(CGEventTapProxy p, uint32_t type, CGEventRef e, void *ctx)
{
	if (type == KeyDown && CGEventGetIntegerValueField(e, KeycodeField) == Escape && (CGEventGetFlags(e) & (Command | Option | Shift | Control)) == (Command | Option))
		((void (*)(void))ctx)();
	return e;
}
int LWWatchForceQuitKey(void (*pressed)(void))
{
	CFMachPortRef tap = CGEventTapCreate(SessionTap, TailAppend, ListenOnly, 1ULL << KeyDown, Tap, (void *)pressed);
	if (!tap) return 0;
	CFRunLoopAddSource(CFRunLoopGetMain(), CFMachPortCreateRunLoopSource(NULL, tap, 0), kCFRunLoopCommonModes);
	return 1;
}
