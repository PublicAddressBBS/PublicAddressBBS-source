"""Compare both compiled IfANSI variants with their archived 68K routines.

Uses a deterministic host, including failure returns and dialog callbacks.
The original THINK callback bodies are entered directly; its loader-created
trampolines are not emulated. Compiled callbacks use registered entry points.
"""
from pathlib import Path
import sys
root=Path(__file__).resolve().parents[2]
sys.path[:0]=[str(root/'cross-build/out/test-deps'),str(root/'cross-build/tests')]
import check_modules as c
from unicorn.m68k_const import UC_M68K_REG_D2,UC_M68K_REG_A4
from struct import pack
spec=c.specifications()[0]
class IfHost(c.Host):
    def __init__(self,code,ansi,results,good=True,archived=False,entry=1,module=1):
        super().__init__(code,{},spec)
        self.answers=iter(results)
        self.put(c.GLOBALS,0x0100b002 if good else 12)
        self.put(c.GLOBALS+30,self.handle(bytes(4*(entry-1))+pack('>I',self.handle_at(c.USER))))
        self.put(c.GLOBALS+172,entry,2)
        self.put(c.GLOBALS+166,module,2)
        self.put(c.GLOBALS+42,self.handle(bytes(4*(module-1))+pack('>I',self.handle_at(c.MODULE))))
        self.string(c.MODULE+4,b'IfANSI - CHAT')
        self.put(c.USER+523,ansi,1)
        for slot in spec:self.put(c.GLOBALS+274+4*slot,c.CALLBACK+2*slot)
        if archived:
            self.address=c.CODE+0x32a
            self.cpu.reg_write(UC_M68K_REG_D2,0x60000)
        self.cpu.reg_write(UC_M68K_REG_A4,0x70000)
        self.keywords={1:b'CHAT',2:b'ANSICHAT'}
        self.fields={}
        self.errors={}
        self.windows=[]
    def callback(self,slot):
        name=spec[slot][0]
        pos=self.cpu.reg_read(c.SP)+4
        if name=='getkeyres':self.string(self.get(pos),self.keywords[self.get(pos+4,2)])
        if name=='seteb':self.fields[self.get(pos+4,2)]=self.pstring(self.get(pos))
        if name=='geteb':self.string(self.get(pos),self.fields[self.get(pos+4,2)])
        if name=='setkeyres' and not self.errors.get((name,self.get(pos+4,2)),0):
            self.keywords[self.get(pos+4,2)]=self.pstring(self.get(pos))
        if name=='bbsdialog':self.close=self.get(pos+6);self.dispose=self.get(pos+2)
        super().callback(slot)
        if name=='link':self.put(self.cpu.reg_read(c.SP),next(self.answers),2)
        if name in ('getkeyres','setkeyres'):
            self.put(self.cpu.reg_read(c.SP),self.errors.get((name,self.get(pos+4,2)),0),2)
    def trap(self,op):
        pos=self.cpu.reg_read(c.SP)
        if op in (0xa97c,0xa91a,0xa915,0xa91f,0xa983):self.windows.append(op)
        if op==0xa97c: self.put(pos+10,0x65000);self.cpu.reg_write(c.SP,pos+10)
        elif op==0xa900:self.put(self.get(pos),3,2);self.cpu.reg_write(c.SP,pos+8)
        elif op==0xa91a:self.cpu.reg_write(c.SP,pos+8)
        elif op in (0xa915,0xa91f,0xa983): self.cpu.reg_write(c.SP,pos+4)
        else:super().trap(op)
    def event(self,what):
        self.put(c.GLOBALS+152,what,2)
        self.invoke()
    def dialog_callback(self,address):
        self.put(c.STACK-8,c.RETURN);self.put(c.STACK-4,0x65000)
        self.cpu.reg_write(c.SP,c.STACK-8)
        self.cpu.emu_start(address,c.RETURN,count=150000)
        assert self.cpu.reg_read(c.PC)==c.RETURN and self.cpu.reg_read(c.SP)==c.STACK
def validate(name,unit):
    source=next((root/'extracted/PA-BBSv1.0b4d6').rglob(name+'.rsrc'))
    archived=c.read_fork(c.apple_double_fork(source.read_bytes()))
    built=c.package(root/'cross-build/out'/unit.lower()/(unit+'.bin'))[1]
    assert {k:v.data for k,v in archived.items() if k!=(b'XTRN',42)} == {
        k:v.data for k,v in built.items() if k!=(b'XTRN',42)}, 'Non-code resources changed'
    programs=((archived[b'XTRN',42].data,True),(built[b'XTRN',42].data,False))
    count=0
    # Noncanonical true bytes and non-first user/module slots catch accidental
    # Boolean equality tests and hard-coded table indexing.
    for entry,module in ((1,1),(3,7)):
        for ansi in (0,1,128,255):
            for results in (([0],[-1]) if ansi==0 else ([0],[-1,0],[-1,-1])):
                traces=[]
                for code,is_original in programs:
                    h=IfHost(code,ansi,results,archived=is_original,entry=entry,module=module)
                    h.event(1);h.event(6);traces.append(h.events)
                assert traces[0]==traces[1],traces
                links=[args[1] for op,args in traces[0] if op=='link']
                assert links==([1] if not ansi else ([2] if results[0]==0 else [2,1]))
                assert (traces[0][-1][0]=='popmodule')==(results[-1]!=0)
                count+=1
    for code,is_original in programs:
        h=IfHost(code,1,[],False,archived=is_original)
        for event in range(1,13):h.event(event)
        assert not h.events and not h.windows
        h=IfHost(code,0,[],archived=is_original);h.event(1)
        for event in (2,3,4,7,8,9,10,11,12):h.event(event)
        assert not h.events and not h.windows
    # Exercise successful reads, missing keyword resources and each independent
    # write error. Compare semantic callbacks, not pointer addresses in frames.
    for missing in ((),(1,),(2,),(1,2)):
        for failed_write in (0,1,2):
            traces=[]
            for code,is_original in programs:
                h=IfHost(code,0,[],archived=is_original,entry=3,module=7)
                h.errors={('getkeyres',key):-192 for key in missing}
                if failed_write:h.errors['setkeyres',failed_write]=-54
                h.event(1);h.event(5);h.event(5)
                assert h.fields=={3:b'' if 1 in missing else b'CHAT',4:b'' if 2 in missing else b'ANSICHAT'}
                assert h.windows.count(0xa97c)==1 and h.windows.count(0xa91f)==1
                h.fields={3:b'',4:b'COLOR'}
                h.dialog_callback(c.CODE+0x24c if is_original else h.close)
                h.dialog_callback(c.CODE+0x20e if is_original else h.dispose)
                assert h.keywords=={1:b'CHAT' if failed_write==1 else b'',2:b'ANSICHAT' if failed_write==2 else b'COLOR'}
                assert h.events[-1][0]=='unlockmodule'
                traces.append((h.events[:],h.windows[:]))
                h.event(5)
                assert h.windows.count(0xa97c)==2, 'Dispose must permit reopening'
            assert traces[0]==traces[1],traces
    print(f'{name}: {count} routing comparisons, 12 preferences/error comparisons, invalid-host/no-op dispatch and reopen passed; resources preserved.')

if __name__=='__main__':
    validate('IfANSI','IfANSI')
    validate('IfANSI - CHAT','IfANSIChat')
