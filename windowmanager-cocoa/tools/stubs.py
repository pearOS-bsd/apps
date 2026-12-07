#!/usr/bin/env python3
"""stubs.py IMAGE START STOP: disassemble a range and name the callees (through the stub + GOT of the dyld cache) for the extracted images we have"""
import os,sys,re,struct,subprocess,bisect,os
sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from macho import *
DSCF=os.path.expanduser('~/.pear/dsc/dyld_shared_cache_x86_64h')
hdr=open(DSCF,'rb').read(0x200)
mo,mc=struct.unpack_from('<II',hdr,0x10)
f=open(DSCF,'rb'); f.seek(mo); maps=[struct.unpack('<QQQII',f.read(32)) for _ in range(mc)]
def rd(a,n):
    for ad,sz,fo,mp,ip in maps:
        if ad<=a<ad+sz: f.seek(fo+a-ad); return f.read(n)
    return None
# symbols of the images we have
imgs=[os.path.expanduser('~/.pear/extracted/AppKit'),os.path.expanduser('~/.pear/extracted/sky/SkyLight'),os.path.expanduser('~/.pear/extracted/fnd/Foundation'),os.path.expanduser('~/.pear/extracted/fnd/libobjc.A.dylib'),os.path.expanduser('~/.pear/extracted/fnd/BaseBoard'),os.path.expanduser('~/.pear/extracted/bs/BoardServices'),os.path.expanduser('~/.pear/extracted/xpc/libxpc.dylib')]
syms=[]
cache='/tmp/wm-syms.cache'
if os.path.exists(cache):
    syms=[(int(a,16),n) for a,n in (l.split(' ',1) for l in open(cache).read().splitlines())]
else:
    for im in imgs:
        if not os.path.exists(im): continue
        out=subprocess.run(['llvm-nm','-n','--defined-only',im],capture_output=True,text=True).stdout
        for l in out.splitlines():
            p=l.split(' ',2)
            if len(p)==3 and p[1] in 'tTsS' and p[0].strip(): syms.append((int(p[0],16),p[2]))
    syms.sort(); open(cache,'w').write('\n'.join('%x %s'%s for s in syms))
addrs=[s[0] for s in syms]
def symof(a):
    i=bisect.bisect_right(addrs,a)-1
    if i>=0 and a-syms[i][0]<0x4000: return '%s+%d'%(syms[i][1],a-syms[i][0])
    return None
img,start,stop=sys.argv[1:4]
m=M(img)
out=subprocess.run(['llvm-objdump','-d','--no-show-raw-insn','--start-address='+start,'--stop-address='+stop,img],capture_output=True,text=True).stdout
sc={}
def stubtarget(a):
    if a in sc: return sc[a]
    r=None
    try:
        b=m.d[m.fo(a):m.fo(a)+6]
        if b[:2]==b'\xff\x25':
            rel=struct.unpack_from('<i',b,2)[0]; got=a+6+rel
            raw=rd(got,8)
            if raw:
                v=struct.unpack('<Q',raw)[0]; t=0x7ff800000000+(v&0xfffffffff); r=symof(t) or hex(t)
    except Exception as e: r=None
    sc[a]=r; return r
for l in out.splitlines():
    mm=re.search(r'callq\s+0x([0-9a-f]+)',l) or re.search(r'jmp\s+0x([0-9a-f]+)',l)
    if mm and '<' in l and '+0x' in l.split('<')[-1] and not l.strip().startswith('0000'):
        a=int(mm.group(1),16); t=stubtarget(a) or symof(a)
        if t: l=l.split('<')[0].rstrip()+'   ; '+t
    elif mm:
        a=int(mm.group(1),16); t=stubtarget(a) or symof(a)
        if t: l=l.split('<')[0].rstrip()+'   ; '+t
    mm=re.search(r'## 0x([0-9a-f]+)',l)
    if mm:
        a=int(mm.group(1),16)
        try:
            sel=dsc_str(m.ptr(a)); 
            if sel and all(32<=ord(c)<127 for c in sel) and len(sel)<100: l=l.split('##')[0].rstrip()+'   ; SEL '+sel
        except Exception: pass
    print(l[:180])
