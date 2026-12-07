#!/usr/bin/env python3
# zoom.py AP V x0 y0 x1 y1 [scale] [pear dir] -> /tmp scratch png: pear | mac | heat
import sys,os
import numpy as np
from PIL import Image
H=os.path.expanduser('~/.pear/glass/pixel')
ap,v,x0,y0,x1,y1=sys.argv[1],int(sys.argv[2]),*map(int,sys.argv[3:7])
s=int(sys.argv[7]) if len(sys.argv)>7 else 2
pear=sys.argv[8] if len(sys.argv)>8 else os.path.expanduser('~/.pear/glass/pixel/shots/p6')
a=Image.open(f'{pear}/m-{ap}-{v}.png').convert('RGB').crop((x0,y0,x1,y1)); b=Image.open(f'{H}/mac/{ap}-sbon-{v}.png').convert('RGB').crop((x0,y0,x1,y1))
d=np.abs(np.asarray(a).astype(int)-np.asarray(b).astype(int)).mean(2); h=Image.fromarray(np.clip(d*4,0,255).astype(np.uint8)).convert('RGB')
w=Image.new('RGB',((x1-x0)*s,(y1-y0)*s*3+8))
for i,im in enumerate([a,b,h]): w.paste(im.resize(((x1-x0)*s,(y1-y0)*s),Image.NEAREST),(0,i*((y1-y0)*s+4)))
o='/tmp/claude-1000/-home-alxb421/bac49224-1fe3-45ba-86ce-b341133eb6dd/scratchpad/z.png'; w.save(o); print(o, 'mean',d.mean())
