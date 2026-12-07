#!/usr/bin/env python3
"""ann.py IMAGE START STOP : disassemble [START,STOP) of a cache-extracted image and annotate selector refs, cfstrings and calls with names"""
import os,sys,re,subprocess
sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from macho import *
img,start,stop=sys.argv[1:4]
m=M(img)
out=subprocess.run(['llvm-objdump','-d','--no-show-raw-insn','--start-address='+start,'--stop-address='+stop,img],capture_output=True,text=True).stdout
cache={}
def name(a):
    if a in cache: return cache[a]
    r=None
    try:
        sel=dsc_str(m.ptr(a))
        if sel and all(32<=ord(c)<127 for c in sel) and len(sel)<120: r='SEL '+sel
    except Exception: pass
    if r is None:
        try:
            s=m.cstr(m.ptr(a+16)); 
            if m.u64(a+24)<400 and all(32<=ord(c)<127 for c in s[:60]): r='CFSTR '+repr(s)
        except Exception: pass
    cache[a]=r; return r
compact='-c' in sys.argv
for l in out.splitlines():
    mm=re.search(r'## 0x([0-9a-f]+)',l)
    if mm:
        n=name(int(mm.group(1),16))
        if n: l=l.split('##')[0].rstrip()+'   ; '+n
    if compact and not (re.match(r'^0000',l) or '; ' in l or 'callq\t0x' in l or 'jmp' in l and '<' in l and '+0x' not in l): continue
    print(l[:170])
