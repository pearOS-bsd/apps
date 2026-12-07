import os
import os,struct,sys
class M:
    def __init__(s,p):
        s.d=open(p,'rb').read(); d=s.d
        assert struct.unpack_from('<I',d,0)[0]==0xfeedfacf
        ncmds=struct.unpack_from('<I',d,16)[0]; off=32; s.segs=[]
        for _ in range(ncmds):
            cmd,sz=struct.unpack_from('<II',d,off)
            if cmd==0x19:
                name=d[off+8:off+24].rstrip(b'\0').decode(); vm,vs,fo,fs=struct.unpack_from('<QQQQ',d,off+24)
                s.segs.append((name,vm,vs,fo,fs))
            off+=sz
    def fo(s,a):
        for n,vm,vs,fo,fs in s.segs:
            if vm<=a<vm+vs and n!='__LINKEDIT' : return fo+a-vm
        raise KeyError(hex(a))
    def u64(s,a): return struct.unpack_from('<Q',s.d,s.fo(a))[0]
    def ptr(s,a): return 0x7ff800000000+(s.u64(a)&0xFFFFFFFFF)
    def cstr(s,a):
        o=s.fo(a); e=s.d.index(b'\0',o); return s.d[o:e].decode(errors='replace')
    def sel(s,ref): return s.cstr(s.u64(ref))
    def cfs(s,a): # cfstring struct: isa, flags, ptr, len
        return s.cstr(s.u64(a+16))
if __name__=='__main__':
    m=M(sys.argv[1])
    for a in sys.argv[2:]:
        a=int(a,16)
        try: print(hex(a),'sel',m.sel(a))
        except Exception as e:
            try: print(hex(a),'cfstr',m.cfs(a))
            except Exception as e2: print(hex(a),'?',e,e2)

DSC=open(os.path.expanduser('~/.pear/dsc/dyld_shared_cache_x86_64h'),'rb')
def dsc_str(a):
    DSC.seek(a-0x7ff800000000); b=DSC.read(200); return b.split(b'\0')[0].decode(errors='replace')

def dsc_read(a,n):
    DSC.seek(a-0x7ff800000000); return DSC.read(n)
