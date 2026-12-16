#import <Foundation/Foundation.h>
/* The delivered notifications, read from usernoted's store in Apple's format (<dir>/db2/db, SQLite; the schema and record.data are in
 * docs/development/USERNOTED-OBSERVED.md).  Read only: usernoted owns the file.  Newest first; each item has uid ("bundle|id"), bundle,
 * appName, title, subtitle, body, date.  dir nil: ~/Library/Group Containers/group.com.apple.usernoted (the place on a Mac). */
NSArray *NCStoredDelivered(NSString *dir);
