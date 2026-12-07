/* Locations that are not folders: Recents, AirDrop, Network, Shared and the tag lists of the sidebar.  A Finder window shows them like a folder (the same views), the "path" is a name that no
 * file system has ("fc:Recents"), the entries are real files found by a scan (Recents: used in the last 30 days; a tag: files with that user tag). */
#import "FCCommon.h"
@class FCEntry;
extern NSString *const FCPathRecents, *const FCPathAirDrop, *const FCPathNetwork, *const FCPathShared;
BOOL FCIsVirtualPath(NSString *path);
NSString *FCVirtualTitle(NSString *path);                       /* the window title: "Recents", the tag's name ... (nil for a real path) */
NSString *FCTagPath(NSString *tag);                             /* "fc:Tag:Red" */
NSArray<FCEntry *> *FCVirtualEntries(NSString *path);
/* a search: the scope ("*" = This Mac: the home folder and /Applications, else a folder) and the text; the entries are the files and folders whose names contain it */
NSString *FCSearchPath(NSString *scope, NSString *query);
BOOL FCIsSearchPath(NSString *path);
void FCSearchParts(NSString *path, NSString **scope, NSString **query);
NSArray<NSString *> *FCSearchKinds(void);                         /* the kinds of the search suggestions: Folder, Image, Document, Text, PDF, Movie, Music, Application, Archive */
BOOL FCKindMatches(NSString *path, NSString *kind);
NSString *FCSavedSearchPath(NSString *file);                      /* "fc:Saved:/path/x.savedSearch": a window that shows a saved search */
BOOL FCIsSavedSearchPath(NSString *path);
NSString *FCWriteSavedSearch(NSString *name, NSString *scope, NSString *query, NSString *dir);     /* the .savedSearch file (Apple's property list), its path */
