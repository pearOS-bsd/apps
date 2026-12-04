import re,sys
f=sys.argv[1]; pid=sys.argv[2]
state={}
for ln in open(f,errors='replace'):
    if 'Finder[%s]'%pid not in ln: continue
    m=re.search(r'kev (change|event): filter (-?\d+) ident (0x[0-9a-f]+) flags (0x[0-9a-f]+) fflags (0x[0-9a-f]+)(?: data (0x[0-9a-f]+|0))? udata (0x[0-9a-f]+)',ln)
    if not m: continue
    kind,flt,ident,flags,ff,data,ud=m.groups(); flags=int(flags,16)
    tid=re.search(r'tid (\d+)',ln).group(1)
    if kind=='change':
        if flags&2: state[(flt,ident,ud)]='deleted'
        elif flags&1: state[(flt,ident,ud)]='added'
        print('CHG tid',tid,'f',flt,'id',ident,'fl',hex(flags),'ud',ud, '(DELETE)' if flags&2 else '(ADD)' if flags&1 else '')
    else:
        st=state.get((flt,ident,ud),'unknown')
        print('EVT tid',tid,'f',flt,'id',ident,'fl',hex(flags),'ff',ff,'ud',ud,'state:',st)
