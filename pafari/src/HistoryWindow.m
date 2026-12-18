/* History > Show All History: the visits recorded in History.db, newest first.  Double click opens the page in a new tab.  Written for pearOS, BSD-2-Clause. */
#import "Pafari.h"

@interface PHistoryWindow () <NSTableViewDataSource, NSTableViewDelegate>
@end
@implementation PHistoryWindow {
	NSWindow *_win; NSTableView *_table; NSArray<NSDictionary *> *_rows;
}
+ (void)show {
	static PHistoryWindow *w; if (!w) w = [PHistoryWindow new]; [w present];
}
- (void)present {
	_rows = [PHistory.shared recent: 1000];
	if (!_win) {
		_win = [[NSWindow alloc] initWithContentRect: NSMakeRect(0, 0, 760, 460) styleMask: NSWindowStyleMaskTitled | NSWindowStyleMaskClosable | NSWindowStyleMaskResizable | NSWindowStyleMaskMiniaturizable backing: NSBackingStoreBuffered defer: NO];
		_win.title = @"History"; _win.releasedWhenClosed = NO; [_win center];
		NSScrollView *sv = [[NSScrollView alloc] initWithFrame: [_win.contentView bounds]]; sv.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable; sv.hasVerticalScroller = YES;
		_table = [[NSTableView alloc] initWithFrame: sv.bounds]; _table.dataSource = self; _table.delegate = self; _table.usesAlternatingRowBackgroundColors = YES; _table.target = self; _table.doubleAction = @selector(openRow:);
		for (NSArray *c in @[@[@"title", @"Title", @300], @[@"url", @"Address", @300], @[@"time", @"Last Visited", @140]]) { NSTableColumn *col = [[NSTableColumn alloc] initWithIdentifier: c[0]]; col.title = c[1]; col.width = [c[2] doubleValue]; [_table addTableColumn: col]; }
		sv.documentView = _table; _win.contentView = sv;
	}
	[_table reloadData]; [_win makeKeyAndOrderFront: nil];
}
- (NSInteger)numberOfRowsInTableView: (NSTableView *)t { return (NSInteger)_rows.count; }
- (id)tableView: (NSTableView *)t objectValueForTableColumn: (NSTableColumn *)c row: (NSInteger)r {
	NSDictionary *d = _rows[r]; if ([c.identifier isEqual: @"time"]) return [NSDateFormatter localizedStringFromDate: d[@"time"] dateStyle: NSDateFormatterMediumStyle timeStyle: NSDateFormatterShortStyle];
	return d[c.identifier];
}
- (void)openRow: (id)s {
	NSInteger r = _table.clickedRow; if (r < 0) return; NSURL *u = [NSURL URLWithString: _rows[r][@"url"]]; PBrowser *b = PBrowser.active;
	if (b) [b newTab: u select: YES]; else { b = [[PBrowser alloc] initPrivate: NO]; [b newTab: u select: YES]; [b.window makeKeyAndOrderFront: nil]; }
}
@end
