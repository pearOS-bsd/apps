"""build-bsd-foundation.py DIR: the typing fixes that the open Foundation headers (ravynOS', MIT, a copy made by build-bsd-prep.sh) need so that code written for Apple's Foundation compiles.

The open headers declare the accessors of the collections without a type (`- objectAtIndex:(NSUInteger)index;` answers `id`), so `array.firstObject.title`, `NSScreen.screens.firstObject.frame`
or `dict[key].length` (dot syntax through the generic parameter) is refused; Apple's headers answer ObjectType / KeyType.  Apple's selectors and their meaning are unchanged: this only gives the
declarations their types.  It edits the copy in the build directory, never the tree of dyld/tools/sdk."""
import re, sys, os

root = sys.argv[1]

def patch(name, pairs):
    p = os.path.join(root, name)
    s = open(p, errors="replace").read()
    for a, b in pairs:
        if a not in s:
            print("build-bsd-foundation.py: %s: %r not found" % (name, a), file=sys.stderr)
            continue
        s = s.replace(a, b, 1)
    open(p, "w").write(s)

patch("NSArray.h", [
    ("- objectAtIndex:(NSUInteger)index;", "- (ObjectType)objectAtIndex:(NSUInteger)index;\n- (ObjectType)objectAtIndexedSubscript:(NSUInteger)idx;"),
    ("- firstObject;", "@property (readonly) ObjectType firstObject;"),
    ("- lastObject;", "@property (readonly) ObjectType lastObject;"),
])
patch("NSDictionary.h", [
    ("- objectForKey:key;", "- (ObjectType)objectForKey:(KeyType)key;\n- (ObjectType)objectForKeyedSubscript:(KeyType)key;"),
    ("- (NSArray *)allKeys;", "@property (readonly, copy) NSArray<KeyType> *allKeys;"),
    ("- (NSArray *)allValues;", "@property (readonly, copy) NSArray<ObjectType> *allValues;"),
])
patch("NSSet.h", [("- anyObject;", "- (ObjectType)anyObject;")])
patch("NSEnumerator.h", [("- nextObject;", "- (ObjectType)nextObject;")])
patch("NSLocale.h", [("+ currentLocale;", "+ (NSLocale *)currentLocale;")])

# the open headers declare the class factories without a return type (`+ date;`, `+ arrayWithObject:object;`): they answer id, so `NSDate.date.timeIntervalSince1970` is refused;
# Apple's answer instancetype
import glob
for f in glob.glob(os.path.join(root, "*.h")):
    t = open(f, errors="replace").read()
    u = re.sub(r"^\+ ((?!alloc\b)[A-Za-z_]\w*)(\s*[:;])", r"+ (instancetype)\1\2", t, flags=re.M)
    if u != t: open(f, "w").write(u)
for f in glob.glob(os.path.join(root, "*.h")):
    t = open(f, errors="replace").read()
    u = re.sub(r"^- ((?:dateBy|stringBy|arrayBy|dictionaryBy|setBy|earlierDate|laterDate)[A-Za-z_]*)(\s*[:;])", r"- (instancetype)\1\2", t, flags=re.M)
    if u != t: open(f, "w").write(u)
