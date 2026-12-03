"""Independent UseModem boundary probes; shared emulator, independent scenarios.
No physical serial-device or native BBS acceptance is implied.
"""
from pathlib import Path
import sys, json, hashlib
sys.path.insert(0,str(Path(__file__).resolve().parent))
import check_usemodem as m
c=m.c

class AuditHost(m.ModemHost):
    def __init__(self,*a,**kw):
        self.audit=[]
        super().__init__(*a,**kw)
    def trap(self,op):
        if op in (0xa029,0xa02a,0xa023):
            h=self.cpu.reg_read(c.A0)
            identity=next((('user',i+1,'module',j) for i in range(3) for j in range(1,9) if h and self.state(i+1,j)==h),('other',bool(h)))
            self.audit.append((op,identity))
        super().trap(op)
    def relocate(self,h):
        p=self.get(h);n=self.sizes[h];q=self.reserve(n)
        self.cpu.mem_write(q,bytes(self.cpu.mem_read(p,n)));self.cpu.mem_write(p,bytes([0xa5])*n);self.put(h,q)

def compare(label,action):
    result=[]
    for compiled in (False,True):
        h=AuditHost(compiled);action(h);result.append((h.snapshot(),h.audit))
    assert result[0]==result[1],(label,result)

def ready(h):h.event(8);h.event(6)

def gate(h,value):
    h.event(8);h.answer=value;h.event(6)
    assert bool(h.terminals)==(value==1)

def mode(h,value):
    ready(h);t=h.get(h.terminals[-1]);h.put(t+43,value,1)
    h.put(h.user()+860,h.handle(b'abc'));h.put(h.user()+864,3);h.event(6)
    assert bool(h.wire)==(value==0)

def counts(h,value,inbound):
    ready(h);t=h.get(h.terminals[-1]);p=t if inbound else h.user()
    h.put(p+(8 if inbound else 860),h.handle(bytes(range(256))*256))
    h.put(p+(4 if inbound else 864),value)
    h.event(14,1,2) if inbound else h.event(6)
    expected=0<value<0x80000000
    assert bool(h.wire)==expected
    if expected:
        assert len(h.wire[-1][-1])==value&65535
        assert h.get(p+(12 if inbound else 868))==value

def relocated(h):
    h.event(8);h.relocate(h.state());h.move_resource();h.event(6)
    h.relocate(h.state());t=h.get(h.terminals[-1]);payload=bytes(range(256))
    bh=h.handle(payload);h.put(h.user()+860,bh);h.put(h.user()+864,256);h.relocate(bh);h.event(6)
    h.put(t+8,bh);h.put(t+4,256);h.event(14,1,2);h.event(15);h.event(10,2,1)
    assert h.wire[0][-1]==payload and h.wire[1][-1]==payload

def changing_count(h,inbound):
    ready(h);t=h.get(h.terminals[-1]);p=t if inbound else h.user()
    h.put(p+(8 if inbound else 860),h.handle(b'abcdef'));h.put(p+(4 if inbound else 864),6)
    h.mutations['sendansiptr' if inbound else 'sendtextptr']=lambda x:x.put(p+(4 if inbound else 864),3)
    h.event(14,1,2) if inbound else h.event(6)
    assert h.wire[-1][-1]==b'abcdef' and h.get(p+(12 if inbound else 868))==3

def other_dialog(h):
    h.event(5)
    h.call(h.registered['dispose'],m.pack('>I',h.dialog+512))
    assert h.cpu.reg_read(m.A4)==0x61000
    assert not any(name=='unlockmodule' for name,args in h.events)
    h.event(5)
    assert sum(name=='bbsdialog' for name,args in h.events)==1
    h.close_preferences()
    assert h.cpu.reg_read(m.A4)==0x61000
    assert sum(name=='unlockmodule' for name,args in h.events)==1
    h.event(5)
    assert sum(name=='bbsdialog' for name,args in h.events)==2

def module_pop(h):
    h.event(8)
    parent=h.handle(bytes(264));h.put(h.get(h.get(h.user()+856))+12,parent)
    h.pop_module_id=4;h.port_stage(1,8);h.event(6)
    assert h.get(m.G+166,2)==4
    assert h.audit[-1]==(0xa02a,('user',2,'module',4))

def main():
    n=0
    for value in range(256):compare(f'constructor byte {value}',lambda h,v=value:gate(h,v));n+=1
    for value in range(256):compare(f'terminal mode {value}',lambda h,v=value:mode(h,v));n+=1
    for inbound in (False,True):
        for value in (0,1,255,256,32767,32768,65535,65536,65537,0x7fffffff,0x80000000,0xffffffff):
            compare(f'count {value} inbound {inbound}',lambda h,v=value,i=inbound:counts(h,v,i));n+=1
        compare(f'post-send count mutation inbound {inbound}',lambda h,i=inbound:changing_count(h,i));n+=1
    compare('resource, state, and buffer relocation',relocated);n+=1
    compare('disposal of a different dialog',other_dialog);n+=1
    compare('PopModule changes current module slot',module_pop);n+=1
    report={'pass':True,'comparisons':n,'compiled_code_sha256':hashlib.sha256(c.package(m.ROOT/'cross-build/out/usemodem/UseModem.bin')[1][m.KEY].data).hexdigest(),'scope':'Independent original/rebuilt boundary scenarios with modeled host; no physical modem claim'}
    (m.ROOT/'cross-build/out/usemodem/independent-comparison.json').write_text(json.dumps(report,indent=2))
    print(f'PASS {n} independent original/rebuilt UseModem boundary comparisons')

if __name__=='__main__':main()
