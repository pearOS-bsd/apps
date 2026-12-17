// SPDX-License-Identifier: BSD-2-Clause
#import <Cocoa/Cocoa.h>
#import "SSUI.h"
/* A pane is a view for the detail side; SSPaneBuilder returns nil for a pane that is not written yet (the detail side then stays empty). */
@class SSController;
@protocol SSNavigator <NSObject>
- (void)openPane:(NSString *)identifier;           /* the extension identifier of the pane, as in x-apple.systempreferences: */
@end
NSView *SSBuildPane(NSString *identifier, id<SSNavigator> nav);
NSString *SSPaneTitle(NSString *identifier);       /* title of a pane that hosts under another (About is shown under General) */
