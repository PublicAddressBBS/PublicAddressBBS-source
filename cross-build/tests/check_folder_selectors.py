"""Execute the shared original/compiled selector with equivalent V1 host state."""
from pathlib import Path
from struct import pack
import sys
ROOT=Path(__file__).resolve().parents[2]
sys.path[:0]=[str(ROOT/'cross-build/out/test-deps'),str(ROOT/'cross-build/tests')]
import check_modules as c
from unicorn.m68k_const import UC_M68K_REG_D2,UC_M68K_REG_A4,UC_M68K_REG_A5
G=c.GLOBALS
KEY=b'XTRN',42

def check_host_resource_semantics():
    """Execute the real host's DATA decoder and GetMTypeRes, not its stub."""
    host_path=next((ROOT/'extracted/PA-BBSv1.0b4d6').rglob('Public Address (FAT).rsrc'))
    host_resources=c.read_fork(c.apple_double_fork(host_path.read_bytes()))
    for name,wanted in (('FlatMail',b'MAIL'),('FlatMessages',b'MESG'),('SelectFolderByType',bytes(4))):
        path=next((ROOT/'extracted/PA-BBSv1.0b4d6').rglob(name+'.rsrc'))
        resources=c.read_fork(c.apple_double_fork(path.read_bytes()))
        h=c.Host(host_resources[b'CODE',1].data,resources,{})
        h.cpu.reg_write(UC_M68K_REG_A5,0x200000)
        h.cpu.mem_write(0x100000,host_resources[b'DATA',0].data)
        sp=c.STACK-12
        h.cpu.mem_write(sp,pack('>III',c.RETURN,0x100004,0x200000))
        h.cpu.reg_write(c.SP,sp)
        h.cpu.emu_start(c.CODE+0x13a,c.RETURN,count=1000000)
        assert bytes(h.cpu.mem_read(0x200000-11788,4))==b'MTYP'
        assert bytes(h.cpu.mem_read(0x200000-11794,4))==b'MTY#'
        # Pascal result slot, ID, index and var OSType; host owns callee cleanup.
        sp=c.STACK-14;out=0x210000
        h.cpu.mem_write(sp,pack('>IIHHH',c.RETURN,out,0,0,65535))
        h.put(out,0x55555555);h.cpu.reg_write(c.SP,sp)
        h.cpu.emu_start(c.CODE+0x3b552,c.RETURN,count=10000)
        assert bytes(h.cpu.mem_read(out,4))==wanted and h.get(sp+12,2)==0
    print('Original host DATA decoding/GetMTypeRes: MAIL, MESG and zero MTYP confirmed')

class Selector(c.Host):
    def __init__(self,compiled=False,name='FlatMessages'):
        self.original=c.read_fork(c.apple_double_fork(next((ROOT/'extracted/PA-BBSv1.0b4d6').rglob(name+'.rsrc')).read_bytes()))
        resources=c.package(ROOT/'cross-build/out'/name.lower()/(name+'.bin'))[1] if compiled else self.original
        specs=c.specifications()[0].copy()
        specs[0x410//4]=('startrepeating',[],'')
        specs[0x428//4]=('findhiermodulebytype',['ostype','ptr','boolean'],'byte')
        specs[0xa4//4]=('inputnumber',['string','string','longint','longint','boolean','boolean'],'')
        super().__init__(resources[KEY].data,resources,specs)
        self.compiled=compiled
        if not compiled:
            self.address=c.CODE+0x40c
            self.cpu.reg_write(UC_M68K_REG_D2,0x60000)
        self.cpu.reg_write(UC_M68K_REG_A4,0x70000)
        self.put(G,0x0100b002);self.put(G+166,3,2);self.put(G+172,2,2)
        self.users=[self.reserve(9000) for _ in range(2)]
        self.put(G+30,self.handle(b''.join(pack('>I',self.handle_at(u)) for u in self.users)))
        self.modules=[self.reserve(64) for _ in range(4)]
        self.put(G+42,self.handle(b''.join(pack('>I',self.handle_at(m)) for m in self.modules)))
        for i,m in enumerate(self.modules):self.string(m+4,('Module '+str(i+1)).encode())
        for u in self.users:
            self.put(u+856,self.handle(bytes(20)));self.put(u+510,10,2)
            self.cpu.mem_write(u+3744,bytes(range(38)))
        for slot in specs:self.put(G+274+4*slot,c.CALLBACK+2*slot)
        self.kind=self.original[b'MTYP',0].data;self.target=4;self.find_answer=1
        self.fields={};self.windows=[];self.disposed=[];self.locks=[]
        self.fail_outer=False;self.fail_choices=False;self.read_error=0;self.write_error=0
        self.move_on_lock=False
        self.mutations={}
        self.event(1)
    def user(self):return self.users[self.get(G+172,2)-1]
    def state_handle(self):return self.get(self.get(self.get(self.user()+856))+4*(self.get(G+166,2)-1))
    def state(self):return self.get(self.state_handle())
    def event(self,event,entry=None):
        if entry:self.put(G+172,entry,2)
        if not self.compiled:self.cpu.reg_write(UC_M68K_REG_D2,0x60000)
        self.put(G+152,event,2);self.invoke()
    def folders(self,definitions):
        handles=[]
        for i,(kind,name,security,flag) in enumerate(definitions):
            h=self.handle(bytes(354));p=self.get(h);handles.append(h)
            self.string(p,name);self.cpu.mem_write(p+288,bytes([i+80])*38)
            self.cpu.mem_write(p+326,kind);self.put(p+334,flag,2);self.put(p+336,security,2)
        for a,b in zip(handles,handles[1:]):self.put(self.get(a)+338,b)
        self.put(G+138,handles[0] if handles else 0)
        return handles
    def callback(self,slot):
        name=self.specs[slot][0];p=self.cpu.reg_read(c.SP)+4
        answer=None
        if name=='getmtyperes':
            # Host CODE1 $3B566 clears the output even when Get1Resource fails.
            self.cpu.mem_write(self.get(p),bytes(4) if self.read_error else self.kind)
            answer=self.read_error
        if name=='setmtyperes':
            if not self.write_error:self.kind=bytes(self.cpu.mem_read(p,4))
            answer=self.write_error
        if name=='findhiermodulebytype':
            if self.find_answer:self.put(self.get(p+2),self.target,2)
            answer=self.find_answer
        if name=='findfolderinfobytype':
            ptr=self.get(p);kind=bytes(self.cpu.mem_read(p+4,4));h=self.get(ptr)
            while h and bytes(self.cpu.mem_read(self.get(h)+326,4))!=kind:h=self.get(self.get(h)+338)
            if h:self.put(ptr,h)
            answer=bool(h)
        if name=='startrepeating':self.put(self.user()+3680,0,1)
        if name=='seteb':self.fields[self.get(p+4,2)]=self.pstring(self.get(p))
        if name=='geteb':self.string(self.get(p),self.fields[self.get(p+4,2)])
        if name=='bbsdialog':self.close=self.get(p+6);self.dispose=self.get(p+2)
        super().callback(slot)
        if answer is not None:
            if name in ('findhiermodulebytype','findfolderinfobytype'):self.put(self.cpu.reg_read(c.SP),int(answer),1)
            else:self.put(self.cpu.reg_read(c.SP),answer,2)
        if name in self.mutations:self.mutations[name](self)
    def trap(self,op):
        p=self.cpu.reg_read(c.SP);a0=self.cpu.reg_read(c.A0)
        if op==0xa85c:
            shift=self.get(p,2);shift=shift-65536 if shift>=32768 else shift
            value=self.get(p+2)
            self.put(p+6,value<<shift if shift>=0 else value>>-shift)
            self.cpu.reg_write(c.SP,p+6);return
        if op==0xa858:
            self.put(p+8,self.get(p)&self.get(p+4));self.cpu.reg_write(c.SP,p+8);return
        if op==0xa322 and self.fail_outer:
            self.cpu.reg_write(c.A0,0);self.cpu.reg_write(c.D0,0xffffff94);return
        if op==0xa122 and self.fail_choices:
            self.cpu.reg_write(c.A0,0);self.cpu.reg_write(c.D0,0xffffff94);return
        if op==0xa023:self.disposed.append(a0)
        if op in (0xa029,0xa02a,0xa064):self.locks.append((op,a0))
        if op==0xa064 and self.move_on_lock:
            old=self.get(a0);n=self.sizes[a0];new=self.reserve(n)
            self.cpu.mem_write(new,bytes(self.cpu.mem_read(old,n)))
            self.cpu.mem_write(old,b'\xa5'*n);self.put(a0,new)
        if op==0xa9ee and self.get(p,2)==1:
            self.cpu.reg_write(c.D0,int(self.pstring(a0))&0xffffffff);self.cpu.reg_write(c.SP,p+2);return
        if op in (0xa97c,0xa91a,0xa915,0xa91f,0xa983,0xa981,0xa92a):self.windows.append(op)
        if op==0xa97c:self.put(p+10,0x65000);self.cpu.reg_write(c.SP,p+10)
        elif op==0xa900:self.put(self.get(p),3,2);self.cpu.reg_write(c.SP,p+8)
        elif op==0xa91a:self.cpu.reg_write(c.SP,p+8)
        elif op in (0xa915,0xa91f,0xa983,0xa981,0xa92a):self.cpu.reg_write(c.SP,p+4)
        else:super().trap(op)
    def call_dialog(self,offset,pointer):
        self.put(c.STACK-8,c.RETURN);self.put(c.STACK-4,0x65000)
        self.cpu.reg_write(c.SP,c.STACK-8)
        self.cpu.emu_start(pointer if self.compiled else c.CODE+offset,c.RETURN,count=150000)
        assert self.cpu.reg_read(c.PC)==c.RETURN and self.cpu.reg_read(c.SP)==c.STACK
    def snapshot(self):
        h=self.state_handle();p=self.get(h) if h else 0
        state=(self.get(p,2),self.get(p+6,2),self.pstring(p+8),self.get(p+40,2),self.get(p+42,2),bytes(self.cpu.mem_read(p+48,38))) if p else None
        return self.events,self.windows,state,bytes(self.cpu.mem_read(self.user()+3744,38)),self.get(self.user()+902,2),[(op,bool(h)) for op,h in self.locks],len(self.disposed)

def compare(run,name='FlatMessages'):
    a=run(Selector(False,name));b=run(Selector(True,name));assert a==b,(a,b)

def normal(h):
    h.folders([(b'MESG',b'First',0,0),(b'FILE',b'Wrong type',0,0),(b'MESG',b'Hidden',11,0),(b'MESG',b'Flagged',0,2),(b'MESG',b'Last',0,0)])
    h.event(8);assert h.sizes[h.state_handle()]==86;h.event(6)
    assert h.get(h.state()+6,2)==2
    h.event(6);h.event(6);h.event(6)
    h.string(h.user()+2110,b'2');h.event(6)
    assert bytes(h.cpu.mem_read(h.user()+3744,38))==bytes([84])*38
    assert h.get(h.user()+902,2)==4
    h.event(6);assert bytes(h.cpu.mem_read(h.user()+3744,38))==bytes(range(38))
    h.event(10);assert len(h.disposed)==2
    return h.snapshot()

def main():
    check_host_resource_semantics()
    count=0
    for name in ('FlatMail','FlatMessages','SelectFolderByType'):
        original=c.read_fork(c.apple_double_fork(next((ROOT/'extracted/PA-BBSv1.0b4d6').rglob(name+'.rsrc')).read_bytes()))
        built=c.package(ROOT/'cross-build/out'/name.lower()/(name+'.bin'))[1]
        assert {k:v for k,v in original.items() if k!=KEY}=={k:v for k,v in built.items() if k!=KEY}
        for found in (0,1,128,255):
            def type_lookup(h):
                h.find_answer=found;h.folders([(h.kind,b'One',0,0)])
                h.event(8);h.event(6);h.event(6);h.event(6)
                h.string(h.user()+2110,b'1');h.event(6)
                if found:h.event(6)
                return h.snapshot()
            compare(type_lookup,name);count+=1
    compare(normal)
    for event in (2,3,4,7,9,11,12,13,14,15,16):
        compare(lambda h,e=event:(h.event(e),h.snapshot()));count+=1
    for event in range(1,17):
        def invalid(h):h.put(G,0);h.event(event);return h.snapshot()
        compare(invalid);count+=1
    for event in (6,10):compare(lambda h,e=event:(h.event(e),h.snapshot()));count+=1
    for outer,choices in ((True,False),(False,True)):
        def allocation(h):
            h.fail_outer=outer;h.fail_choices=choices;h.event(8)
            if outer:h.event(6)
            h.event(10);return h.snapshot()
        compare(allocation);count+=1
    for security in (-1,0,10,11,32767):
        for flag in (0,1,2,8,9,32,64):
            for enabled in (False,True):
                def access(h):
                    h.folders([(b'MESG',b'Access',security,flag)])
                    if flag and enabled:h.put(h.user()+512+(flag-1)//8,1<<((flag-1)%8),1)
                    h.event(8);h.event(6)
                    expected=security<=10 and (not flag or enabled)
                    assert h.get(h.state()+6,2)==int(expected)
                    return h.snapshot()
                compare(access);count+=1
    for text in (b'',b'L',b'Q',b'1',b'2'):
        for abort in (0,1,128,255):
            def commands(h):
                h.folders([(b'MESG',b'One',0,0),(b'MESG',b'Two',0,0)])
                h.event(8);h.event(6);h.put(h.user()+3680,abort,1)
                while h.get(h.state(),2)==2:h.event(6)
                h.event(6);h.string(h.user()+2110,text);h.event(6)
                return h.snapshot()
            compare(commands);count+=1
    for phase in (0,6,32767,65535):
        def other_phase(h):h.event(8);h.put(h.state(),phase,2);h.event(6);return h.snapshot()
        compare(other_phase);count+=1
    def moving(h):h.move_on_lock=True;return normal(h)
    compare(moving);count+=1
    def two_callers(h):
        h.folders([(b'MESG',b'Public',0,0),(b'MESG',b'Private',0,1)])
        h.event(8,1);first=h.state_handle();h.put(h.user()+512,1,1);h.event(6)
        h.event(8,2);second=h.state_handle();h.event(6)
        assert first!=second and h.get(h.get(first)+6,2)==2 and h.get(h.get(second)+6,2)==1
        h.event(6,1);h.event(6,2);h.event(6,1)
        return h.events,[bytes(h.cpu.mem_read(h.get(x),2)) for x in (first,second)]
    compare(two_callers);count+=1
    def module_changes(h):
        h.event(8);original=h.state_handle()
        h.put(G+166,2,2);h.event(8);other=h.state_handle();h.put(G+166,3,2)
        h.mutations['popmodule']=lambda host:host.put(G+166,2,2)
        h.folders([]);h.event(6)
        assert h.locks[-1]==(0xa02a,other)
        return h.events,[(op,'original' if handle==original else 'other') for op,handle in h.locks]
    compare(module_changes);count+=1
    for text in (b'',b'X',b'ab',b'ABC',b'MAIL',b'LONGER',b'X'*128,b'Z'*255):
        for error in (0,-54):
            def preferences(h):
                h.event(5);h.event(5);assert h.fields[2]==b'MESG'
                assert h.windows.count(0xa97c)==1 and h.windows.count(0xa91f)==1
                h.fields[2]=text;h.write_error=error
                h.call_dialog(0x31e,h.close);h.call_dialog(0x2e0,h.dispose)
                assert h.kind==(b'MESG' if error else (text+b'    ')[:4])
                h.event(5);assert h.windows.count(0xa97c)==2
                return h.events,h.windows,h.kind,h.fields
            compare(preferences);count+=1
    def missing_type(h):
        h.read_error=-192;h.event(5);assert h.fields[2]==bytes(4)
        return h.events,h.windows,h.fields
    compare(missing_type);count+=1
    def missing_active_type(h):
        h.read_error=-192;h.find_answer=0
        h.folders([(b'MESG',b'Wrong',0,0),(bytes(4),b'Zero type',0,0)])
        h.event(8);h.event(6)
        assert h.get(h.state()+6,2)==1
        return h.snapshot()
    compare(missing_active_type);count+=1
    for length in (0,1,31):
        def name_tail(h):
            h.string(h.modules[3]+4,b'N'*length)
            h.cpu.mem_write(h.modules[3]+5+length,b'\x5a'*(31-length))
            h.event(8);h.cpu.mem_write(h.state()+8,b'\xa5'*32)
            h.folders([]);h.event(6)
            stored=bytes(h.cpu.mem_read(h.state()+8,32))
            assert stored==bytes([length])+b'N'*length+b'\xa5'*(31-length),stored
            return h.snapshot(),stored
        compare(name_tail);count+=1
    for length in (0,31,127,128,250,255):
        def folder_name(h):
            h.folders([(b'MESG',b'F'*length,0,0)]);h.event(8);h.event(6);h.event(6)
            return h.snapshot()
        compare(folder_name);count+=1
    print(f'Folder selectors: {count+1} original/rebuilt lifecycle, folder access, type routing, listing/abort, commands, two-caller, moving handles, callback context and preferences comparisons passed; all three resource sets preserved.')

if __name__=='__main__':main()
