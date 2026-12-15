#import "CCPassword.h"
#import <objc/message.h>
#import <dlfcn.h>
#define MSG(ret, ...) ((ret (*)(__VA_ARGS__))objc_msgSend)
#define S(x) sel_registerName(x)

static id gPanel, gField, gTarget; static void (^gDone)(NSString *);

@interface CCPwTarget : NSObject
- (void)join:(id)sender; - (void)cancel:(id)sender;
@end
static void finish(NSString *pw)
{
	void (^d)(NSString *) = gDone; gDone = nil; id p = gPanel; gPanel = nil; gField = nil;
	if (p) { MSG(void, id, SEL, id)(p, S("orderOut:"), nil); }
	if (d) d(pw);
}
@implementation CCPwTarget
- (void)join:(id)sender { NSString *s = gField ? MSG(id, id, SEL)(gField, S("stringValue")) : nil; finish(s.length ? s : nil); }
- (void)cancel:(id)sender { finish(nil); }
@end

static id label(NSString *t, CGRect f, double size, id color)
{
	id l = MSG(id, Class, SEL, id)(NSClassFromString(@"NSTextField"), S("labelWithString:"), t);
	MSG(void, id, SEL, CGRect)(l, S("setFrame:"), f); MSG(void, id, SEL, id)(l, S("setFont:"), MSG(id, Class, SEL, double)(NSClassFromString(@"NSFont"), S("systemFontOfSize:"), size));
	if (color) MSG(void, id, SEL, id)(l, S("setTextColor:"), color); return l;
}
void CCAskWiFiPassword(NSString *ssid, NSString *problem, void (^done)(NSString *))
{
	if (!NSClassFromString(@"NSPanel")) dlopen("/System/Library/Frameworks/AppKit.framework/AppKit", RTLD_LAZY | RTLD_GLOBAL);
	Class Panel = NSClassFromString(@"NSPanel"), Secure = NSClassFromString(@"NSSecureTextField"), Button = NSClassFromString(@"NSButton"), View = NSClassFromString(@"NSView");
	if (!Panel || !Secure || !Button || !View) { if (done) done(nil); return; }
	if (gPanel) finish(nil);                                         /* one question at a time: the older one is cancelled */
	gDone = [done copy]; if (!gTarget) gTarget = [CCPwTarget new];
	CGRect fr = CGRectMake(0, 0, 400, 170);
	id p = MSG(id, id, SEL, CGRect, unsigned long, unsigned long, BOOL)([Panel alloc], S("initWithContentRect:styleMask:backing:defer:"), fr, 1 | 2 /* titled, closable */, 2, NO);
	MSG(void, id, SEL, BOOL)(p, S("setReleasedWhenClosed:"), NO); MSG(void, id, SEL, id)(p, S("setTitle:"), @"Wi-Fi");
	id v = MSG(id, id, SEL, CGRect)([View alloc], S("initWithFrame:"), fr); MSG(void, id, SEL, id)(p, S("setContentView:"), v);
	id Color = (id)NSClassFromString(@"NSColor");
	id head = label([NSString stringWithFormat: @"The Wi-Fi network “%@” requires a password.", ssid], CGRectMake(20, 130, 360, 18), 13, nil);
	id field = MSG(id, id, SEL, CGRect)([Secure alloc], S("initWithFrame:"), CGRectMake(20, 94, 360, 26));
	MSG(void, id, SEL, id)(field, S("setPlaceholderString:"), @"Password");
	id err = label(problem ?: @"", CGRectMake(22, 70, 356, 16), 11, MSG(id, Class, SEL)(Color, S("systemRedColor")));
	id cancel = MSG(id, Class, SEL, id, id, SEL)(Button, S("buttonWithTitle:target:action:"), @"Cancel", gTarget, S("cancel:")); MSG(void, id, SEL, CGRect)(cancel, S("setFrame:"), CGRectMake(210, 14, 82, 26)); MSG(void, id, SEL, id)(cancel, S("setKeyEquivalent:"), @"\033");
	id join = MSG(id, Class, SEL, id, id, SEL)(Button, S("buttonWithTitle:target:action:"), @"Join", gTarget, S("join:")); MSG(void, id, SEL, CGRect)(join, S("setFrame:"), CGRectMake(298, 14, 82, 26)); MSG(void, id, SEL, id)(join, S("setKeyEquivalent:"), @"\r");
	for (id s in @[head, field, err, cancel, join]) MSG(void, id, SEL, id)(v, S("addSubview:"), s);
	id app = MSG(id, Class, SEL)(NSClassFromString(@"NSApplication"), S("sharedApplication"));
	MSG(void, id, SEL)(p, S("center")); MSG(void, id, SEL, long)(p, S("setLevel:"), 3);
	gPanel = p; gField = field; MSG(void, id, SEL, BOOL)(app, S("activateIgnoringOtherApps:"), YES);
	MSG(void, id, SEL, id)(p, S("makeKeyAndOrderFront:"), nil); MSG(BOOL, id, SEL, id)(p, S("makeFirstResponder:"), field);
}
