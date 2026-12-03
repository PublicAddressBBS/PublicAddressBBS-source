"""Execute archived/rebuilt UseModem against a modeled serial-terminal host.

The module's boundary is NewTerminal and the host's terminal event dispatcher,
not a physical UART. Byte streams, port ownership, asynchronous disconnection
and context restoration are observable here; electrical modem behavior is not.
"""
from pathlib import Path
from struct import pack
import hashlib,json,sys
ROOT=Path(__file__).resolve().parents[2]
sys.path[:0]=[str(ROOT/'cross-build/out/test-deps'),str(Path(__file__).parent)]
import check_modules as c
from unicorn.m68k_const import UC_M68K_REG_A4 as A4
ORIGINAL=c.read_fork(c.apple_double_fork(next((ROOT/'extracted/PA-BBSv1.0b4d6').rglob('UseModem.rsrc')).read_bytes()))
KEY=b'XTRN',42
G=c.GLOBALS

class ModemHost(c.Host):
    def __init__(self,compiled=False,port_text=b'1',missing_resource=False):
        self.compiled=compiled
        resources=dict(c.package(ROOT/'cross-build/out/usemodem/UseModem.bin')[1] if compiled else ORIGINAL)
        from resources import Resource
        if missing_resource:resources.pop((b'STR ',0),None)
        else:resources[b'STR ',0]=Resource(b'STR ',0,bytes([len(port_text)])+port_text)
        super().__init__(resources[KEY].data,resources,c.specifications()[0])
        self.put(G,0x0100b002);self.put(G+166,3,2);self.put(G+170,1,1);self.put(G+172,2,2)
        self.users=[self.reserve(4096) for _ in range(3)]
        self.put(G+30,self.handle(b''.join(pack('>I',self.handle_at(u)) for u in self.users)))
        for u in self.users:self.put(u+856,self.handle(bytes(32)))
        self.ports=[]
        for i in range(3):
            h=self.handle(bytes(128));conf=self.handle(bytes(512));self.put(self.get(h)+6,conf)
            self.put(self.get(conf)+256,1,1);self.put(self.get(h)+23,6,1);self.ports.append(h)
        self.put(G+8,len(self.ports),2);self.put(G+10,self.handle(b''.join(pack('>I',h) for h in self.ports)))
        self.terminals=[];self.terminal_table=self.handle(bytes(64));self.put(G+16,self.terminal_table);self.put(G+14,0,2)
        modules=[]
        for name in (b'First',b'Other',b'UseModem',b'Parent'):
            h=self.handle(bytes(128));self.string(self.get(h)+4,name);modules.append(h)
        self.put(G+42,self.handle(b''.join(pack('>I',h) for h in modules)))
        for slot in self.specs:self.put(G+274+slot*4,c.CALLBACK+slot*2)
        self.answer=1;self.fail_alloc=False;self.context=[];self.wire=[];self.disposed=[];self.locks=[]
        self.opened=[];self.ended=[];self.mutations={};self.pop_module_id=None
        self.fields={};self.dialog=0x65000;self.dialog_calls=[];self.registered={};self.resource_calls=[]
        self.terminal_ports={};self.driver_terminal_string=b'AT\r';self.initializations=[];self.reentered=[]
        self.event(1);self.clear()

    def clear(self):self.events=[];self.wire=[];self.opened=[];self.ended=[];self.disposed=[];self.locks=[]
    def user(self,entry=2):return self.users[entry-1]
    def state(self,entry=2,module=3):return self.get(self.get(self.get(self.user(entry)+856))+4*(module-1))
    def event(self,event,entry=None,mode=None):
        self.put(G+152,event,2)
        if entry is not None:self.put(G+172,entry,2)
        if mode is not None:self.put(G+170,mode,1)
        self.invoke()
    def serial_type(self,index,value):self.put(self.get(self.get(self.get(self.ports[index-1])+6))+256,value,1)
    def port_stage(self,index,value):self.put(self.get(self.ports[index-1])+23,value,1)
    def add_terminal(self):
        h=self.handle(bytes(128));self.terminals.append(h);index=len(self.terminals)
        self.put(self.get(self.terminal_table)+(index-1)*4,h);self.put(G+14,index,2);self.put(self.get(h)+38,index,2)
        return h
    def callback(self,slot):
        name=self.specs[slot][0];p=self.cpu.reg_read(c.SP)+4
        if name=='newterminal':
            port=self.get(p+6);self.opened.append((self.ports.index(port)+1,tuple(self.get(p+i,1) for i in (4,2,0))))
            if self.answer==1:
                terminal=self.add_terminal();self.terminal_ports[terminal]=port
                self.put(self.get(port)+23,8,1)
                # Legacy NewTerminal requests the driver's Terminal init string.
                # The host script engine/serial driver is beyond module ABI;
                # record that request rather than pretend to test a real UART.
                self.initializations.append((self.ports.index(port)+1,self.driver_terminal_string))
        elif name=='pushmode':self.context.append(tuple(self.get(G+offset,width) for offset,width in ((170,1),(172,2),(166,2))))
        elif name=='switchtoentry':self.put(G+172,self.get(p,2),2)
        elif name=='popmode':
            mode,entry,module=self.context.pop();self.put(G+170,mode,1);self.put(G+172,entry,2);self.put(G+166,module,2)
        elif name=='popmodule' and self.pop_module_id is not None:self.put(G+166,self.pop_module_id,2)
        elif name=='endterminal':
            h=self.get(p+2);self.ended.append((self.terminals.index(h)+1,self.get(self.get(h)+98),self.get(p,1)))
            self.put(self.get(h)+42,self.get(p,1),1);self.put(self.get(h)+36,1,1)
            self.reenter_terminal_disconnected(h)
        elif name=='bbsdialog':
            self.registered={'event':self.get(p+10),'close':self.get(p+6),'dispose':self.get(p+2)}
        elif name=='seteb':self.fields[self.get(p+4,2)]=self.pstring(self.get(p))
        elif name=='geteb':self.string(self.get(p),self.fields.get(self.get(p+4,2),b''))
        if name in ('sendtextptr','sendansiptr'):
            offset=8 if name=='sendtextptr' else 6
            pointer=self.get(p+offset);length=self.get(p+offset-4,2)
            self.wire.append((name,self.get(G+170,1),self.get(G+172,2),bytes(self.cpu.mem_read(pointer,length))))
        super().callback(slot)
        if name=='newterminal':self.put(self.cpu.reg_read(c.SP),self.answer,1)
        if name in self.mutations:self.mutations[name](self)
    def reenter_terminal_disconnected(self,terminal):
        """Invoke the real module callback on a separate host stack, not a stub."""
        context=self.cpu.context_save();saved=bytes(self.cpu.mem_read(G+152,22))
        nested_stack=c.STACK-0x10000
        self.put(G+152,15,2);self.put(G+170,2,1);self.put(G+172,self.terminals.index(terminal)+1,2)
        self.put(nested_stack-8,c.RETURN);self.put(nested_stack-4,G);self.cpu.reg_write(c.SP,nested_stack-8)
        self.reentered.append((15,self.get(self.get(terminal)+98)))
        try:
            self.cpu.emu_start(self.address,c.RETURN,count=400000)
            assert self.cpu.reg_read(c.PC)==c.RETURN and self.cpu.reg_read(c.SP)==nested_stack
        finally:
            self.cpu.mem_write(G+152,saved);self.cpu.context_restore(context)
    def trap(self,op):
        sp=self.cpu.reg_read(c.SP);a0=self.cpu.reg_read(c.A0);d0=self.cpu.reg_read(c.D0)
        if op in (0xa346,0xa746):self.cpu.reg_write(c.A0,0x70000+(d0&65535)*4);return
        if op==0xa322 and self.fail_alloc:self.cpu.reg_write(c.A0,0);self.cpu.reg_write(c.D0,0xffffff94);return
        if op in (0xa029,0xa02a):self.locks.append((op,bool(a0)))
        if op==0xa023:self.disposed.append(a0)
        if op==0xa9ee and self.get(sp,2)==1:
            try:number=int(self.pstring(a0))
            except ValueError:number=0
            self.cpu.reg_write(c.D0,number&0xffffffff);self.cpu.reg_write(c.SP,sp+2);return
        if op==0xa97c:self.put(sp+10,self.dialog);self.cpu.reg_write(c.SP,sp+10);return
        if op==0xa900:self.put(self.get(sp),3,2);self.cpu.reg_write(c.SP,sp+8);return
        if op==0xa91a:
            self.dialog_calls.append(('title',self.pstring(self.get(sp))));self.cpu.reg_write(c.SP,sp+8);return
        if op in (0xa91f,0xa915,0xa983,0xa981,0xa92a,0xa873):
            self.dialog_calls.append(('toolbox',op,self.get(sp)));self.cpu.reg_write(c.SP,sp+4);return
        if op==0xa9ab:
            from resources import Resource
            key=bytes(self.cpu.mem_read(sp+6,4)),self.get(sp+4,2)
            self.resources[key]=Resource(*key,b'');self.resource_calls.append(('add',key,self.pstring(self.get(sp))))
            super().trap(0xa9ad);return
        if op in (0xa9a3,0xa9aa,0xa9b0):
            handle=self.get(sp);key=next((k for k,h in self.resource_handles.items() if h==handle),None)
            self.resource_calls.append((op,key))
        super().trap(op)
    def call(self,address,args):
        frame=pack('>I',c.RETURN)+args;self.cpu.mem_write(c.STACK-len(frame),frame)
        self.cpu.reg_write(c.SP,c.STACK-len(frame));self.cpu.reg_write(A4,0x61000)
        self.cpu.emu_start(address,c.RETURN,count=400000)
        assert self.cpu.reg_read(c.PC)==c.RETURN and self.cpu.reg_read(c.SP)==c.STACK
        assert self.cpu.reg_read(c.A5)==0x50000
    def close_preferences(self):
        self.call(self.registered['close'],pack('>I',self.dialog))
        self.call(self.registered['dispose'],pack('>I',self.dialog))
    def snapshot(self):
        states=[]
        for entry in range(1,4):
            h=self.state(entry)
            if not h:states.append(None);continue
            ptr=self.get(h);terminal=self.get(ptr+4)
            states.append((h in self.disposed,self.sizes[h],self.get(ptr,2),self.get(ptr+2,2),
                           self.terminals.index(terminal)+1 if terminal else 0,bytes(self.cpu.mem_read(ptr+8,256))))
        disk={k:bytes(self.cpu.mem_read(self.get(h),self.sizes[h])) for k,h in self.resource_handles.items() if k[0]==b'STR '}
        return (self.events,self.wire,self.opened,self.ended,len(self.disposed),states,
                tuple(self.get(G+o,w) for o,w in ((170,1),(172,2),(166,2))),
                tuple(self.get(u+868) for u in self.users),
                tuple((self.get(self.get(h)+12),bool(self.get(self.get(h)+98))) for h in self.terminals),
                self.fields,self.dialog_calls,self.resource_calls,disk,self.initializations,self.reentered)

def pair(label,action,**kw):
    result=[]
    for compiled in (False,True):
        host=ModemHost(compiled,**kw);action(host);result.append(host.snapshot())
    assert result[0]==result[1],(label,result)
    return result[0]

def lifecycle(h):
    h.event(8);state=h.state();assert h.sizes[state]==264
    assert bytes(h.cpu.mem_read(h.get(state),264))==bytes(264)
    h.event(6);ptr=h.get(state);terminal=h.get(h.terminals[-1])
    assert h.get(ptr,2)==2 and h.get(ptr+2,2)==1 and h.get(terminal+98)==state
    payload=b'ATDT5550100\r\x00\xff';h.put(h.user()+860,h.handle(payload));h.put(h.user()+864,len(payload));h.event(6)
    assert h.get(h.user()+868)==len(payload)
    payload=b'CONNECT 14400\r\n\x1b[31m\x00\xff';h.put(terminal+8,h.handle(payload));h.put(terminal+4,len(payload));h.event(14,1,2)
    assert h.get(terminal+12)==len(payload)
    h.event(15);assert h.get(ptr+2,2)==0 and h.get(ptr+4)==0
    h.event(10,2,1);assert h.disposed==[state]

def contention(h):
    """A second caller cannot capture the terminal's already-owned port."""
    h.event(8,1,1);h.event(6)
    first=h.state(1);terminal=h.terminals[0]
    h.event(8,2,1);h.event(6)
    assert len(h.opened)==1 and len(h.terminals)==1
    assert h.get(h.get(first)+2,2)==1 and h.get(h.get(h.state(2))+2,2)==0
    assert h.get(h.get(terminal)+98)==first
    assert any(name=='popmodule' for name,args in h.events)
    h.event(10,2,1);assert not h.ended
    h.event(10,1,1)
    assert h.ended==[(1,0,0)] and h.reentered==[(15,0)]

def concurrent_callers(h):
    """Interleave two bridges; terminal indexes are not their caller indexes."""
    h.event(8,2,1);h.event(6)
    preference=h.resource_handles[(b'STR ',0)]
    h.string(h.get(preference),b'2')
    h.event(8,1,1);h.event(6)
    for owner,index in ((2,1),(1,2),(2,1),(1,2)):
        request=b'caller'+bytes([owner,0,255])
        u=h.user(owner);h.put(u+860,h.handle(request));h.put(u+864,len(request))
        h.event(6,owner,1)
        assert h.wire[-1]==('sendtextptr',2,index,request)
        assert (h.get(G+170,1),h.get(G+172,2))==(1,owner)
        response=b'terminal'+bytes([index,27,91,51,49,109])
        t=h.get(h.terminals[index-1]);h.put(t+8,h.handle(response));h.put(t+4,len(response))
        h.event(14,index,2)
        assert h.wire[-1]==('sendansiptr',1,owner,response)
        assert (h.get(G+170,1),h.get(G+172,2))==(2,index)
    h.event(10,2,1)
    assert h.get(h.get(h.state(1))+2,2)==1
    assert h.get(h.get(h.terminals[1])+98)==h.state(1)
    h.event(10,1,1)
    assert h.ended==[(1,0,0),(2,0,0)] and h.reentered==[(15,0),(15,0)]

def scripted_peer(h):
    """A deterministic peer supplies bytes, not a claimed modem implementation.

    Each step crosses the real module in both directions. Split replies cover
    event boundaries and every byte value covers unfiltered binary transport.
    Driver initialization and actual carrier handling have separate host probes.
    """
    h.event(8);h.event(6);terminal=h.get(h.terminals[0])
    script=((b'AT\r',(b'\r',b'\nOK\r\n')),
            (b'ATZ\r',(b'\r\nOK\r\n',)),
            (b'ATDT5550100\r',(b'CONNECT ',b'14400\r\n')),
            (bytes(range(256)),(bytes(range(128)),bytes(range(128,256)))))
    for request,replies in script:
        h.put(h.user()+860,h.handle(request));h.put(h.user()+864,len(request))
        h.event(6,2,1);assert h.wire[-1]==('sendtextptr',2,1,request)
        for reply in replies:
            h.put(terminal+8,h.handle(reply));h.put(terminal+4,len(reply))
            h.event(14,1,2);assert h.wire[-1]==('sendansiptr',1,2,reply)
            assert h.get(terminal+12)==len(reply)
    h.event(15)
    assert h.get(h.get(h.state())+2,2)==0 and h.get(h.get(h.state())+4)==0
    h.event(10,2,1)

def main():
    built=c.package(ROOT/'cross-build/out/usemodem/UseModem.bin')[1]
    assert {k:v for k,v in ORIGINAL.items() if k!=KEY}=={k:v for k,v in built.items() if k!=KEY}
    labels=[]
    def check(label,action,**kw):pair(label,action,**kw);labels.append(label)
    check('complete asynchronous serial bridge',lifecycle)
    check('two callers competing for one serial port',contention)
    check('two independent interleaved serial bridges',concurrent_callers)
    check('scripted peer commands fragmented replies and binary bytes',scripted_peer)
    for text in (b'',b'0',b'-1',b'1',b'2',b'3',b'4',b'32767',b'65535',b'2147483647',b'-2147483648',b'bad'):
        for count in (0,1,3):
            def configured(h,count=count):
                h.put(G+8,count,2);h.event(8);h.event(6)
            check('configured port %r count %d'%(text,count),configured,port_text=text)
    check('missing port preference',lambda h:(h.event(8),h.event(6)),missing_resource=True)
    for kind in (0,1,2,128,255):
        for stage in (0,1,5,6,7,8,128,255):
            for answer in (0,1,128,255):
                def gates(h,kind=kind,stage=stage,answer=answer):
                    h.serial_type(1,kind);h.port_stage(1,stage);h.answer=answer;h.event(8);h.event(6)
                    expected=kind==1 and stage==6
                    assert len(h.opened)==int(expected)
                    assert h.get(h.get(h.state())+2,2)==int(expected and answer==1)
                check('port gates %d/%d/%d'%(kind,stage,answer),gates)
    for event in range(-1,18):
        if event in (5,6,8,10,14,15):continue
        check('inert event %d'%event,lambda h,event=event:h.event(event))
    for event in (6,10):check('missing caller state %d'%event,lambda h,event=event:h.event(event))
    check('allocation failure',lambda h:(setattr(h,'fail_alloc',True),h.event(8),h.event(6),h.event(10)))
    check('bad host signature',lambda h:(h.put(G,0),h.event(8),h.event(6),h.event(10)))
    for phase in (-1,0,1,2,32767):
        for count in (-1,0,1,3,32768,65536,65539):
            for blocked in (0,1,128,255):
                def forward(h,phase=phase,count=count,blocked=blocked):
                    h.event(8);h.event(6);state=h.get(h.state());h.put(state+2,phase,2)
                    terminal=h.get(h.terminals[-1]);h.put(terminal+43,blocked,1)
                    h.put(h.user()+860,h.handle(b'X'*(count&65535)));h.put(h.user()+864,count)
                    h.clear();h.event(6)
                    if phase==1:assert bool(h.wire)==(count>0 and blocked==0)
                    if h.wire:assert h.get(h.user()+868)==count
                check('caller flow %d/%d/%d'%(phase,count,blocked),forward)
    for count in (-1,0,1,3,32768,65536,65539):
        def receive(h,count=count):
            h.event(8);h.event(6);terminal=h.get(h.terminals[-1])
            h.put(terminal+8,h.handle(b'Y'*(count&65535)));h.put(terminal+4,count)
            h.clear();h.event(14,1,2);assert bool(h.wire)==(count>0)
            if count>0:assert h.get(terminal+12)==count
        check('terminal flow %d'%count,receive)
    def disconnect(h):
        h.event(8);h.event(6);state=h.state();h.clear();h.event(10)
        assert h.ended==[(1,0,0)] and h.disposed==[state]
    check('caller disconnect detaches terminal first',disconnect)
    check('disconnected terminal without backlink',lambda h:(h.add_terminal(),h.event(15,1,2)))
    for size in (0,1,3,127,128,255):
        for missing in (False,True):
            def preferences(h,size=size):
                h.event(5);assert h.registered['event']==0;h.event(5)
                h.fields[2]=b'9'*size;h.close_preferences();h.event(5)
                assert h.fields[2]==b'9'*size;h.close_preferences()
            check('preference save length%d missing%s'%(size,missing),preferences,missing_resource=missing)
    report={'pass':True,'comparisons':len(labels),'cases':labels,
            'code_sha256':hashlib.sha256(built[KEY].data).hexdigest(),
            'scope':'Original/rebuilt executable comparison with modeled host serial terminal; no physical modem claim'}
    out=ROOT/'cross-build/out/usemodem';out.mkdir(exist_ok=True)
    (out/'comparison.json').write_text(json.dumps(report,indent=2))
    print('PASS UseModem:',len(labels),'original/rebuilt comparisons')

if __name__=='__main__':main()
