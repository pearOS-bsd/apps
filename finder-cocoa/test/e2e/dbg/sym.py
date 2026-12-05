#!/usr/bin/env python3
# sym.py "Image+hexoff Image+hexoff ..." : symbolize stackprobe frames (image-relative) with ipsw a2s over the cache + cache.map
import sys, re, os, subprocess
m = os.path.expanduser('~/.pear/qlvm/cache.map'); base = {}; cur = None
for l in open(m):
    if l.startswith('/'): cur = l.strip()
    elif cur and '__TEXT' in l:
        a = re.findall(r'0x([0-9A-F]+)', l); base.setdefault(os.path.basename(cur), int(a[0], 16))
cache = os.path.expanduser('~/.pear/dsc/dyld_shared_cache_x86_64h'); ac = os.path.expanduser('~/.pear/a2s.cache')
for f in sys.argv[1:]:
    if '+' not in f or f.startswith('?'): print(f); continue
    n, o = f.rsplit('+', 1)
    if n not in base: print(f, '(not in cache)'); continue
    a = base[n] + int(o, 16)
    r = subprocess.run([os.path.expanduser('~/.pear/bin/ipsw'), 'dyld', 'a2s', cache, hex(a), '--cache', ac], capture_output=True, text=True)
    print(f, '=', (r.stdout.strip().splitlines() or ['?'])[-1])
