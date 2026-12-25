#import "DockServer.h"
#import "DockAlea.h"
#import <mach/mach.h>
extern kern_return_t vm_deallocate(vm_map_t task, vm_address_t address, vm_size_t size);	/* <mach/vm_map.h>, not in the FreeBSD header tree */
#import <servers/bootstrap.h>
#import <dispatch/dispatch.h>
/* MIG replies: header (id request + 100, MOVE_SEND_ONCE to the reply port), NDR record, return code, then `value` (0 = none). Evidence for the ids: the messages AppKit sends to com.apple.dock.server
 * when a window is made (dock-server.log of 2026-11-16): 96519 (complex, one port descriptor, no reply: a client registers) and 96521 (simple, reply port, two ints: 4 and 0). */
static void reply(mach_msg_header_t *req, int32_t retcode, int hasValue, int32_t value)
{
	struct { mach_msg_header_t h; NDR_record_t ndr; int32_t ret; int32_t val; } r; memset(&r, 0, sizeof r);
	r.h.msgh_bits = MACH_MSGH_BITS(MACH_MSG_TYPE_MOVE_SEND_ONCE, 0); r.h.msgh_remote_port = req->msgh_remote_port; r.h.msgh_id = req->msgh_id + 100;
	r.h.msgh_size = (mach_msg_size_t)(hasValue ? sizeof r : sizeof r - 4); r.ndr = NDR_record; r.ret = retcode; r.val = value;
	mach_msg(&r.h, MACH_SEND_MSG, r.h.msgh_size, 0, MACH_PORT_NULL, MACH_MSG_TIMEOUT_NONE, MACH_PORT_NULL);
}
/* the debug log of the Dock: while /tmp/dock-server.debug exists, one line per event goes to the file named on its first line (default: NSLog) */
void DockDebugLog(NSString *line)
{
	if (access("/tmp/dock-server.debug", F_OK) != 0 && !getenv("DOCK_LOG")) return;
	FILE *f = fopen("/tmp/dock-server.debug", "r"); char path[256] = ""; if (f) { if (fgets(path, sizeof path, f)) path[strcspn(path, "\n")] = 0; fclose(f); }
	if (path[0] == '/') { FILE *o = fopen(path, "a"); if (o) { fprintf(o, "%s\n", line.UTF8String); fclose(o); return; } }
	NSLog(@"%@", line);
}
static void logMessage(const char *service, mach_msg_header_t *h, size_t total)
{
	if (access("/tmp/dock-server.debug", F_OK) != 0) return;               /* logging only while the file /tmp/dock-server.debug exists */
	FILE *f = fopen("/tmp/dock-server.log", "a"); if (!f) return;
	fprintf(f, "%s: id %d size %u bits 0x%x remote %u local %u total %zu\n   ", service, h->msgh_id, h->msgh_size, h->msgh_bits, h->msgh_remote_port, h->msgh_local_port, total);
	const unsigned char *b = (const unsigned char *)h; for (size_t i = 0; i < total && i < 160; i++) { fprintf(f, "%02x", b[i]); if (i % 4 == 3) fputc(' ', f); } fputc('\n', f); fclose(f);
}
static DockMinimizeHandler minimizeHandler;
static DockRestoreHandler restoreHandler;
void DockServerSetRestoreHandler(DockRestoreHandler h) { restoreHandler = [h copy]; }
/* the result of TransactionComplete says what has happened: HIServices calls the application with kind 8 for 0 and kind 7 for anything else, and AppKit's receiver of those kinds
 * (__NSCGSDockMessageReceive) takes kind 8 as "back from the Dock" (-[NSWindow _finishDeminiaturizeFromDock:], makeKeyAndOrderFront:).  A minimize answered with 0 was undone at once:
 * AppKit asked for the window back (96509), and put it on the screen again after its 8 s wait. */
enum { DockTransactionRestored = 0, DockTransactionMinimized = 1 };
void DockServerSetMinimizeHandler(DockMinimizeHandler h) { minimizeHandler = [h copy]; }
/* The clients (CoreDock in every application: HIServices _DSRegisterClient, message 96519: a send right to the client's port and its process serial number as two u32).  CoreDock's DockClientDefs
 * subsystem (id 97000 +: _DockClientDefs_server_routine, table decoded in HIServices 26.7.2) is what the Dock sends back: 97003 = _XTransactionComplete (NDR, three ints: the item, the transaction id
 * the client sent in its request, the result; HIServices _DCXTransactionComplete: result 0 calls the client with kind 8, another result with kind 7, then counts the transaction down: the application
 * waits for one such message per item in the run loop mode of its CoreDock source ("dockmsg-mode", 8 s) and stays blocked until they all came). */
void DockServerSendSelectWindow(mach_port_t client, uint32_t windowID)
{
	struct { mach_msg_header_t h; NDR_record_t ndr; int32_t window; } m; memset(&m, 0, sizeof m);
	m.h.msgh_bits = MACH_MSGH_BITS(MACH_MSG_TYPE_COPY_SEND, 0); m.h.msgh_remote_port = client; m.h.msgh_id = 97000; m.h.msgh_size = sizeof m; m.ndr = NDR_record; m.window = (int32_t)windowID;
	kern_return_t k = mach_msg(&m.h, MACH_SEND_MSG | MACH_SEND_TIMEOUT, m.h.msgh_size, 0, MACH_PORT_NULL, 1000, MACH_PORT_NULL);
	DockDebugLog([NSString stringWithFormat: @"dock: SelectWindow (97000) window %u to port %u: %s", windowID, client, mach_error_string(k)]);
}
static NSMutableDictionary<NSNumber *, NSNumber *> *clients;        /* psn (u64) -> send right */
static void sendTransactionComplete(mach_port_t client, uint32_t item, uint32_t transaction, int32_t result)
{
	struct { mach_msg_header_t h; NDR_record_t ndr; int32_t item, transaction, result; } m; memset(&m, 0, sizeof m);
	m.h.msgh_bits = MACH_MSGH_BITS(MACH_MSG_TYPE_COPY_SEND, 0); m.h.msgh_remote_port = client; m.h.msgh_id = 97003; m.h.msgh_size = sizeof m;
	m.ndr = NDR_record; m.item = (int32_t)item; m.transaction = (int32_t)transaction; m.result = result;
	kern_return_t k = mach_msg(&m.h, MACH_SEND_MSG | MACH_SEND_TIMEOUT, m.h.msgh_size, 0, MACH_PORT_NULL, 1000, MACH_PORT_NULL);
	DockDebugLog([NSString stringWithFormat: @"dock: TransactionComplete (97003) item %u transaction %u result %d to port %u: %s", item, transaction, result, client, mach_error_string(k)]);
}
void DockServerStart(const char *name)
{
	mach_port_t port = MACH_PORT_NULL; kern_return_t kr = bootstrap_check_in(bootstrap_port, name, &port);
	if (kr != KERN_SUCCESS) { NSLog(@"dock: check-in of %s failed: %s (%d)", name, mach_error_string(kr), kr); return; }	/* always logged: without this service no application reaches the Dock */
	dispatch_source_t src = dispatch_source_create(DISPATCH_SOURCE_TYPE_MACH_RECV, port, 0, dispatch_get_main_queue());
	char *service = strdup(name);
	dispatch_source_set_event_handler(src, ^{
		union { mach_msg_header_t h; char buf[8192]; } m; memset(&m, 0, sizeof m);
		kern_return_t r = mach_msg(&m.h, MACH_RCV_MSG | MACH_RCV_LARGE, 0, sizeof m, port, MACH_MSG_TIMEOUT_NONE, MACH_PORT_NULL);
		if (r != KERN_SUCCESS) return;
		logMessage(service, &m.h, m.h.msgh_size);
		if (m.h.msgh_id == 96544 && (m.h.msgh_bits & MACH_MSGH_BITS_COMPLEX) && m.h.msgh_size >= 60) {    /* CoreDockSendNotification (HIServices __DSSendNotification 26.7.2): one OOL descriptor at 28 with the serialized name, then NDR, size, flags */
			mach_msg_ool_descriptor_t od; memcpy(&od, (char *)&m + 28, sizeof od);
			/* the data is CoreDock's "alea" serialization (DockAlea.h): "alea", u32 0, u32 length, u32 0, the name in UTF-16LE */
			NSData *toggle = [@"com.apple.launchpad.toggle" dataUsingEncoding: NSUTF16LittleEndianStringEncoding];	/* what Apps.app sends */
			if (od.address && memmem(od.address, od.size, toggle.bytes, toggle.length)) {
				DockDebugLog(@"dock: launchpad toggle: the applications view of Spotlight");
				[[NSDistributedNotificationCenter defaultCenter] postNotificationName: @"com.apple.launchpad.toggle" object: nil userInfo: nil deliverImmediately: YES];
			}
			if (od.address) vm_deallocate(mach_task_self(), (vm_address_t)od.address, od.size);
		}
		if (m.h.msgh_id == 96519 && (m.h.msgh_bits & MACH_MSGH_BITS_COMPLEX) && m.h.msgh_size >= 56) {          /* a client registers: port descriptor (12 bytes at 28), NDR, psn */
			mach_msg_port_descriptor_t *pd = (mach_msg_port_descriptor_t *)((char *)&m + 28); uint32_t psn[2]; memcpy(psn, (char *)&m + 48, 8);
			if (!clients) clients = [NSMutableDictionary dictionary];
			uint64_t key = ((uint64_t)psn[0] << 32) | psn[1]; clients[@(key)] = @(pd->name);
			DockDebugLog([NSString stringWithFormat: @"dock: client registered: psn %u/%u, port %u", psn[0], psn[1], pd->name]);
		}
		if (m.h.msgh_id == 96509 && !(m.h.msgh_bits & MACH_MSGH_BITS_COMPLEX) && m.h.msgh_size >= 56) {     /* CoreDockRestoreItem (_DSRestoreWindowWithOrder): NDR at 24, psn at 32, the window at 40, two order words, the transaction id at 52; the application waits (8 s) for TransactionComplete */
			uint32_t psn[2], window, trans; memcpy(psn, (char *)&m + 32, 8); memcpy(&window, (char *)&m + 40, 4); memcpy(&trans, (char *)&m + 52, 4);
			mach_port_t client = clients[@(((uint64_t)psn[0] << 32) | psn[1])].unsignedIntValue;
			DockDebugLog([NSString stringWithFormat: @"dock: restore request: window %u, psn %u/%u, transaction %u, client port %u", window, psn[0], psn[1], trans, client]);
			if (restoreHandler) restoreHandler(window);
			if (client) sendTransactionComplete(client, window, trans, DockTransactionRestored);
		}
		if ((m.h.msgh_bits & MACH_MSGH_BITS_COMPLEX) && m.h.msgh_size >= 24 + 4 + 16) {       /* an out-of-line descriptor: keep the data for reading (/tmp/dock-ool-<id>-<n>.bin) */
			mach_msg_body_t *body = (mach_msg_body_t *)(&m.h + 1); mach_msg_ool_descriptor_t *d = (mach_msg_ool_descriptor_t *)(body + 1);
			if (m.h.msgh_id == 96508 && d->address && m.h.msgh_size >= 68) {      /* CoreDockMinimizeItemsWithTitle: ool data (the items), NDR at 44, psn at 52, the data's size at 60, the transaction id at 64 */
				uint32_t psn[2], trans; memcpy(psn, (char *)&m + 52, 8); memcpy(&trans, (char *)&m + 64, 4);
				NSData *nd = [NSData dataWithBytes: d->address length: MIN(d->size, 8192)]; NSArray *items = DockParseMinimizeAll(nd);
				mach_port_t client = clients[@(((uint64_t)psn[0] << 32) | psn[1])].unsignedIntValue;
				DockDebugLog([NSString stringWithFormat: @"dock: minimize request: %lu item(s), psn %u/%u, transaction %u, client port %u", (unsigned long)items.count, psn[0], psn[1], trans, client]);
				for (NSDictionary *it in items) {
					if (minimizeHandler) minimizeHandler([it[@"window"] unsignedIntValue], it[@"title"], [it[@"animate"] boolValue], client, ((uint64_t)psn[0] << 32) | psn[1]);
					if (client) sendTransactionComplete(client, [it[@"window"] unsignedIntValue], trans, DockTransactionMinimized);
				}
			}
			if (access("/tmp/dock-server.debug", F_OK) == 0 && body->msgh_descriptor_count >= 1 && d->type == MACH_MSG_OOL_DESCRIPTOR && d->address) {
				static int n; char path[96]; snprintf(path, sizeof path, "/tmp/dock-ool-%d-%d.bin", m.h.msgh_id, n++); FILE *f = fopen(path, "w"); if (f) { fwrite(d->address, 1, d->size, f); fclose(f); }
			}
		}
		BOOL wantsReply = (m.h.msgh_bits & 0xff) == MACH_MSG_TYPE_MOVE_SEND_ONCE && m.h.msgh_remote_port != MACH_PORT_NULL;
		if (wantsReply) { const char *v = getenv("DOCK_SERVER_VALUE"); reply(&m.h, 0, 1, v ? atoi(v) : 1); }       /* unknown request: success and the value 1 (guess, to be corrected against the real Dock) */
	});
	dispatch_resume(src);
	static NSMutableArray *keep; if (!keep) keep = [NSMutableArray array]; [keep addObject: (id)src];
}
