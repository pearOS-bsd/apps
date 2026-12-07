#!/usr/bin/env python3
# mk-final.py SHOTSDIR : ours | Mac | heat (x4) of every view into ~/.pear/glass/pixel/final/
import sys,os
import numpy as np
from PIL import Image
H=os.path.expanduser('~/.pear/glass/pixel'); d=sys.argv[1]
for ap in ['light','dark']:
  for v in range(4):
    p=f'{d}/m-{ap}-{v}.png'
    if not os.path.exists(p): continue
    a=Image.open(p).convert('RGB').crop((150,40,1130,620)); b=Image.open(f'{H}/mac/{ap}-sbon-{v}.png').convert('RGB').crop((150,40,1130,620))
    h=np.abs(np.asarray(a).astype(int)-np.asarray(b).astype(int)).mean(2); hm=Image.fromarray(np.clip(h*4,0,255).astype(np.uint8)).convert('RGB')
    w=Image.new('RGB',(980*3,580)); [w.paste(im,(980*i,0)) for i,im in enumerate([a,b,hm])]; w.save(f'{H}/final/cmp-{ap}-{["icon","list","column","gallery"][v]}.png')
    a.save(f'{H}/final/pearos-{ap}-{["icon","list","column","gallery"][v]}.png'); b.save(f'{H}/final/mac-{ap}-{["icon","list","column","gallery"][v]}.png')
