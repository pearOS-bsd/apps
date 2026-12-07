#!/usr/bin/env python3
# diff2.py DIR [DIR2...] : region table of pear shots (DIR/m-{ap}-{v}.png) against the Mac captures; prints one table per DIR (mean abs diff, 0..255)
import sys, os
import numpy as np
from PIL import Image
H=os.path.expanduser('~/.pear/glass/pixel')
def load(p): return np.asarray(Image.open(p).convert('RGB')).astype(np.int16)
COMMON={
 'window edge band (outer 12px of window)':'edge',
 'shadow (30px outside, bottom/left/right)':'shadow',
 'sidebar glass panel':(188,72,380,576),
 'sidebar traffic lights':(190,76,290,106),
 'sidebar text (x232-340, Favorites)':(232,116,340,340),
 'sidebar glyphs (x200-230)':(200,116,230,340),
 'toolbar nav + title (380-700)':(380,66,700,114),
 'toolbar right (700-1100)':(700,66,1100,114),
 'status bar strip (y556-584)':(380,556,1100,584),
}
PERVIEW={
 0:{'icon grid (icons+labels)':(380,116,1100,400),'icon view empty area':(380,400,1100,556)},
 1:{'list header row':(380,116,1100,146),'list rows (7 files)':(380,146,1100,288),'list empty stripes':(380,288,1100,556)},
 2:{'column 1':(380,116,622,556),'column 2':(622,116,867,556),'column 3 (empty/preview)':(867,116,1100,556)},
 3:{'gallery preview box':(380,116,860,500),'gallery thumbnail strip':(380,500,860,556),'info pane (860-1100)':(860,116,1100,556)},
}
def regions(a,b,v):
    d=np.abs(a-b).mean(axis=2); r={}
    m=np.zeros(d.shape,bool); m[64:584,180:1100]=True; m[76:572,192:1088]=False; r['window edge band (outer 12px of window)']=d[m].mean()
    m=np.zeros(d.shape,bool); m[584:614,180:1100]=True; m[64:614,150:180]=True; m[64:614,1100:1130]=True; m[64:584,150:1130]&=False; 
    m2=np.zeros(d.shape,bool); m2[584:614,150:1130]=True; m2[64:584,150:180]=True; m2[64:584,1100:1130]=True; r['shadow (30px outside, bottom/left/right)']=d[m2].mean()
    for k,reg in list(COMMON.items())+list(PERVIEW[v].items()):
        if isinstance(reg,tuple): x0,y0,x1,y1=reg; r[k]=d[y0:y1,x0:x1].mean()
    r['WHOLE WINDOW']=d[64:584,180:1100].mean()
    return r
def table(dirs):
    names=[]; 
    for d in dirs:
        res={}
        for ap in ['light','dark']:
            for v in range(4):
                pp=f'{d}/m-{ap}-{v}.png'; mp=f'{H}/mac/{ap}-sbon-{v}.png'
                if os.path.exists(pp): res[(ap,v)]=regions(load(pp),load(mp),v)
        yield d,res
if __name__=='__main__':
    for d,res in table(sys.argv[1:]):
        print('==',d)
        keys=[(ap,v) for ap in ['light','dark'] for v in range(4) if (ap,v) in res]
        hdr=['%s-%s'%(ap[0].upper(),['icon','list','col','gal'][v]) for ap,v in keys]
        print('%-42s'%'region',' '.join('%7s'%h for h in hdr),'   mean')
        allr=[]
        for k in list(COMMON)+['window edge band (outer 12px of window)','shadow (30px outside, bottom/left/right)']+[x for v in range(4) for x in PERVIEW[v]]+['WHOLE WINDOW']:
            if k in allr: continue
            allr.append(k)
            vals=[res[kk].get(k) for kk in keys]
            if all(x is None for x in vals): continue
            m=np.mean([x for x in vals if x is not None])
            print('%-42s'%k,' '.join('%7s'%('%.2f'%x if x is not None else '-') for x in vals),' %6.2f'%m)
