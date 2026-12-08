#!/usr/bin/env python3
import sys,os
import numpy as np
sys.path.insert(0,os.path.dirname(__file__))
from diff2 import table, COMMON, PERVIEW
after=sys.argv[1]; before=os.path.expanduser('~/.pear/glass/merger/out')
(_,rb),(_,ra)=list(table([before,after]))
names=list(COMMON)+['window edge band (outer 12px of window)','shadow (30px outside, bottom/left/right)']+[x for v in range(4) for x in PERVIEW[v]]+['WHOLE WINDOW']
def mean(res,k,views=None):
    vs=[r[k] for (ap,v),r in res.items() if k in r and (views is None or v in views)]
    return np.mean(vs) if vs else None
rows=[]
for k in names:
    views=None
    for v in range(4):
        if k in PERVIEW[v]: views=[v]
    if k.startswith('shadow'):  # gallery before was a different window width: use views 0-2 for the before value
        b=mean(rb,k,[0,1,2]); a=mean(ra,k,[0,1,2])
    else:
        b=mean(rb,k,views); a=mean(ra,k,views)
    if a is None: continue
    rows.append((a,k,b))
print('| region | before | after | what differs now |'); print('|---|---|---|---|')
for a,k,b in sorted(rows,reverse=True): print('| %s | %s | %.2f | |'%(k,'%.2f'%b if b is not None else '-',a))
