// SPDX-License-Identifier: BSD-2-Clause
/* Building blocks of the panes: the page (a scrolling column of headings and rounded groups, 20 pt side margins as in System Settings on macOS 26.7.2),
 * rows (title, optional subtitle, accessory at the right) and the preference helpers (CFPreferences, the same domains and keys as Apple). */
#import <Cocoa/Cocoa.h>

/* ---- preferences: cfprefsd through CFPreferences, current user; domain @"NSGlobalDomain" = kCFPreferencesAnyApplication ---- */
id SSPrefGet(NSString *domain, NSString *key);
void SSPrefSet(NSString *domain, NSString *key, id value);     /* nil removes the key */
BOOL SSPrefBool(NSString *domain, NSString *key, BOOL dflt);
NSInteger SSPrefInt(NSString *domain, NSString *key, NSInteger dflt);

/* ---- rows and groups ---- */
@interface SSRow : NSView
@property (nonatomic, readonly) NSTextField *titleField, *subtitleField;
@property (nonatomic, strong) NSView *accessory;               /* right aligned, centred vertically */
@property (nonatomic) BOOL showsChevron;                       /* a row that opens a pane */
@property (nonatomic, copy) void (^onClick)(void);
@property (nonatomic, strong) NSImage *icon;                   /* 20 pt tile before the title */
+ (instancetype)rowWithTitle:(NSString *)title subtitle:(NSString *)subtitle accessory:(NSView *)accessory;
@end

@interface SSGroup : NSView                                    /* rounded rectangle with the rows, a hairline between them */
+ (instancetype)groupWithRows:(NSArray<NSView *> *)rows;
@end

@interface SSPage : NSView                                     /* flipped; lays out its items top down at the width of the pane */
- (void)addHeading:(NSString *)text;
- (void)addGroup:(SSGroup *)g;
- (void)addView:(NSView *)v;                                   /* full width item (the header of a pane) */
- (void)clear;
@end

@interface SSFlip : NSView @end                                /* a view with the origin at the top left (the rows' content is laid out top down) */

NSImage *SSAsset(NSString *name);                              /* assets/NAME.png from the bundle's Resources, or nil */
NSTextField *SSLabel(NSString *s, CGFloat size, NSFontWeight w, NSColor *c);
NSSwitch *SSSwitch(BOOL on, id target, SEL action);
