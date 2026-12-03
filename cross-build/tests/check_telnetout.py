"""Compare original and rebuilt TelnetOut machine code with real context changes."""
from pathlib import Path
from struct import pack
import sys

ROOT=Path(__file__).resolve().parents[2]
sys.path[:0]=[str(ROOT/'cross-build/out/test-deps'),str(ROOT/'cross-build/tests')]
import check_modules as c

ORIGINAL=c.read_fork(c.apple_double_fork((ROOT/'extracted/PA-BBSv1.0b4d6/PA-BBSv1.0b4d6/Modules/TelnetOut.rsrc').read_bytes()))
KEY=b'XTRN',42
G=c.GLOBALS

class Telnet(c.Host):
    def __init__(self,compiled=False):
        specs=c.specifications()[0].copy()
        specs[0xa4//4]=('inputnumber',['string','string','longint','longint','boolean','boolean'],'')
        specs[0x3d0//4]=('newtcpterminal',['string','integer','boolean','boolean','boolean','boolean'],'byte')
        resources=c.package(ROOT/'cross-build/out/telnetout/TelnetOut.bin')[1] if compiled else ORIGINAL
        super().__init__(resources[KEY].data,resources,specs)
        self.put(G,0x0100b002);self.put(G+166,3,2);self.put(G+170,1,1);self.put(G+172,2,2)
        self.users=[self.reserve(4096) for _ in range(2)]
        self.terminals=[self.handle(bytes(128)) for _ in range(3)]
        self.put(G+30,self.handle(b''.join(pack('>I',self.handle_at(p)) for p in self.users)))
        self.put(G+16,self.handle(b''.join(pack('>I',p) for p in self.terminals)));self.put(G+14,3,2)
        for user in self.users:self.put(user+856,self.handle(bytes(16)))
        for i,h in enumerate(self.terminals,1):self.put(self.get(h)+38,i,2)
        for slot in specs:self.put(G+274+4*slot,c.CALLBACK+2*slot)
        self.answer=1;self.fail_alloc=False;self.disposed=[];self.locks=[];self.context=[];self.byte_calls=[]
        self.pop_module_id=None;self.ended_backlinks=[]
        self.mutations={}

    def user(self,entry=2):return self.users[entry-1]
    def state(self,entry=2,module=3):return self.get(self.get(self.get(self.user(entry)+856))+4*(module-1))
    def event(self,event,entry=None,mode=None):
        self.put(G+152,event,2)
        if entry is not None:self.put(G+172,entry,2)
        if mode is not None:self.put(G+170,mode,1)
        self.invoke()
    def text(self,text,entry=2):self.string(self.user(entry)+2110,text)
    def callback(self,slot):
        name=self.specs[slot][0];sp=self.cpu.reg_read(c.SP);p=sp+4
        if name=='pushmode':self.context.append((self.get(G+170,1),self.get(G+172,2),self.get(G+166,2)))
        if name=='switchtoentry':self.put(G+172,self.get(p,2),2)
        if name=='popmode':
            mode,entry,module=self.context.pop();self.put(G+170,mode,1);self.put(G+172,entry,2);self.put(G+166,module,2)
        if name=='popmodule' and self.pop_module_id is not None:self.put(G+166,self.pop_module_id,2)
        if name=='endterminal':self.ended_backlinks.append(self.get(self.get(self.get(p+2))+98))
        if name in ('sendtextptr','sendansiptr'):
            off=8 if name=='sendtextptr' else 6
            pointer=self.get(p+off);length=self.get(p+off-4,2)
            self.byte_calls.append((name,self.get(G+170,1),self.get(G+172,2),bytes(self.cpu.mem_read(pointer,length))))
        super().callback(slot)
        if name=='newtcpterminal':self.put(self.cpu.reg_read(c.SP),self.answer,1)
        if name in self.mutations:self.mutations[name](self)
    def trap(self,op):
        sp=self.cpu.reg_read(c.SP);a0=self.cpu.reg_read(c.A0)
        if op==0xa322 and self.fail_alloc:self.cpu.reg_write(c.A0,0);self.cpu.reg_write(c.D0,0xffffff94);return
        if op in (0xa029,0xa02a):self.locks.append((op,a0))
        if op==0xa023:self.disposed.append(a0)
        if op==0xa9ee and self.get(sp,2)==1:
            self.cpu.reg_write(c.D0,int(self.pstring(a0))&0xffffffff);self.cpu.reg_write(c.SP,sp+2);return
        super().trap(op)
    def snapshot(self):
        return self.events,self.byte_calls,[(op,bool(h)) for op,h in self.locks],self.get(G+170,1),self.get(G+172,2),self.get(G+166,2)

def compare(run):
    results=[run(Telnet(old)) for old in (False,True)]
    assert results[0]==results[1],results

def lifecycle(h):
    h.event(8);state=h.state();assert h.sizes[state]==264;assert bytes(h.cpu.mem_read(h.get(state),264))==bytes(264)
    h.event(6);assert h.get(h.get(state)+2,2)==1
    h.text(b'example.test');h.event(6);assert h.get(h.get(state)+2,2)==2
    h.text(b'');h.event(6);data=h.get(state);term=h.get(h.terminals[-1])
    assert h.get(data,2)==2 and h.get(data+2,2)==3 and h.get(data+4)==h.terminals[-1] and h.get(term+98)==state
    payload=b'caller\x00\xff\r\n';h.put(h.user()+860,h.handle(payload));h.put(h.user()+864,len(payload));h.event(6)
    assert h.get(h.user()+868)==len(payload)
    payload=b'peer\x1b[31m\xff';h.put(term+8,h.handle(payload));h.put(term+4,len(payload));h.event(14,3,2)
    assert h.get(term+12)==len(payload)
    h.event(15);assert h.get(data+2,2)==0 and h.get(data+4)==0 and h.get(term+98)==state
    h.event(10,2,1);assert h.disposed==[state] and h.state()==state
    return h.snapshot()

def main():
    built=c.package(ROOT/'cross-build/out/telnetout/TelnetOut.bin')[1]
    assert {k:v for k,v in ORIGINAL.items() if k!=KEY}=={k:v for k,v in built.items() if k!=KEY}
    compare(lifecycle)
    for socket in (b'',b'0',b'23',b'32766',b'65535'):
        for answer in (0,1,128,255):
            def opening(h):
                h.event(8);h.event(6);h.text(b'host');h.event(6);h.text(socket);h.answer=answer;h.event(6)
                data=h.get(h.state());return h.snapshot(),h.get(data+2,2),h.pstring(data+8),bool(h.get(data+4))
            compare(opening)
    for phase,count,busy,has_terminal in ((3,4,0,True),(3,4,1,True),(3,4,128,True),(3,0,0,True),(3,-1,0,True),(3,4,0,False),(4,4,0,True)):
        def forwarding(h):
            h.event(8);data=h.get(h.state());h.put(data+2,phase,2);h.put(data+4,h.terminals[-1] if has_terminal else 0)
            h.put(h.get(h.terminals[-1])+43,busy,1);h.put(h.user()+860,h.handle(b'DATA'));h.put(h.user()+864,count)
            h.event(6);return h.snapshot(),h.get(h.user()+868)
        compare(forwarding)
    for event in (1,2,3,4,5,7,9,11,12,13,16):compare(lambda h,e=event:(h.event(e),h.snapshot()))
    for event in (6,10):compare(lambda h,e=event:(h.event(e),h.snapshot()))
    def failed(h):h.fail_alloc=True;h.event(8);h.event(6);h.event(10);return h.snapshot(),h.state()
    compare(failed)
    def empty(h):h.event(8);h.event(6);h.text(b'');h.event(6);return h.snapshot(),h.get(h.get(h.state())+2,2)
    compare(empty)
    def cleanup(h):
        h.event(8);state=h.state();h.put(h.get(state)+4,h.terminals[-1]);h.put(h.get(h.terminals[-1])+98,state)
        h.event(10);assert h.ended_backlinks==[0];return h.snapshot(),len(h.disposed)
    compare(cleanup)
    def invalid(h):h.put(G,0);h.event(8);return h.snapshot(),h.state()
    compare(invalid)
    for event,count,backlink in ((14,0,True),(14,-1,True),(15,0,False)):
        def idle_terminal(h):
            term=h.get(h.terminals[-1]);h.put(term+4,count);h.event(event,3,2);return h.snapshot()
        compare(idle_terminal)
    for length in (1,60,127,128,255):
        def address_tail(h):
            h.event(8);state=h.get(h.state());h.cpu.mem_write(state+8,b'\xa5'*256)
            h.put(state+2,1,2);h.text(b'X'*length);h.event(6)
            stored=bytes(h.cpu.mem_read(state+8,256));assert stored==bytes([length])+b'X'*length+b'\xa5'*(255-length)
            return h.snapshot(),stored
        compare(address_tail)
    for count in (32768,65536,65539):
        for event in (6,14):
            def truncation(h):
                h.event(8);state=h.state();data=h.get(state);term=h.get(h.terminals[-1]);h.put(data,2,2);h.put(data+2,3,2);h.put(data+4,h.terminals[-1]);h.put(term+98,state)
                if event==6:
                    h.put(h.user()+860,h.handle(b'x'*(count&65535)));h.put(h.user()+864,count);h.event(6);assert h.get(h.user()+868)==count
                else:
                    h.put(term+8,h.handle(b'x'*(count&65535)));h.put(term+4,count);h.event(14,3,2);assert h.get(term+12)==count
                return h.snapshot()
            compare(truncation)
    def contexts(h):
        h.event(8);state=h.state();other=h.handle(bytes(264));slot=h.get(h.get(h.user()+856))+12;h.put(slot,other)
        h.put(h.get(state)+2,1,2);h.text(b'');h.pop_module_id=4;h.event(6)
        assert h.locks[-1]==(0xa02a,other),'Active return did not re-resolve current module slot'
        h.put(G+166,3,2);h.put(h.get(state)+4,h.terminals[-1]);h.put(h.get(h.terminals[-1])+98,state)
        h.mutations['endterminal']=lambda host:host.put(G+166,4,2)
        h.event(10);assert h.disposed==[other],'Disconnect did not re-resolve current module slot'
        return h.snapshot()
    compare(contexts)
    for event in (14,15):
        def backlink(h):
            h.event(8);state=h.state();other=h.handle(bytes(264));term=h.get(h.terminals[-1]);h.put(h.get(state),2,2);h.put(term+98,state)
            h.put(term+8,h.handle(b'OK'));h.put(term+4,2)
            h.mutations['popmode']=lambda host:host.put(term+98,other)
            h.event(event,3,2);assert h.locks[-1]==(0xa02a,other),'Terminal return did not re-read backlink'
            return h.snapshot()
        compare(backlink)
    def open_context(h):
        h.event(8);state=h.state();other=h.handle(bytes(264));h.put(h.get(h.get(h.user()+856))+12,other);h.put(h.get(state)+2,2,2)
        h.mutations['sendansistring']=lambda host:host.put(G+166,4,2)
        h.event(6);assert h.get(h.get(h.terminals[-1])+98)==other;assert h.locks[-1]==(0xa02a,other)
        return h.snapshot()
    compare(open_context)
    def two_callers(h):
        states=[]
        for entry,terminal_index in ((1,2),(2,3)):
            h.put(G+14,terminal_index,2);h.event(8,entry,1);h.event(6);h.text(b'peer'+str(entry).encode(),entry);h.event(6);h.text(b'',entry);h.event(6)
            states.append(h.state(entry));assert h.get(h.get(h.terminals[terminal_index-1])+98)==states[-1]
        for entry,terminal_index in ((2,3),(1,2)):
            term=h.get(h.terminals[terminal_index-1]);h.put(term+8,h.handle(b'peer'+str(entry).encode()));h.put(term+4,5);h.event(14,terminal_index,2)
            assert h.byte_calls[-1][1:3]==(1,entry)
        h.event(15,2,2);assert h.get(h.get(states[0])+2,2)==0;assert h.get(h.get(states[1])+2,2)==3
        return h.snapshot()
    compare(two_callers)
    print('TelnetOut original/rebuilt lifecycle, 20 open/socket results, 7 forwarding gates, abort/allocation/cleanup/dispatch and resource comparisons passed.')
    print('TelnetOut original/rebuilt two-caller routing, long-count truncation, poisoned address storage and changing module/backlink context comparisons passed.')

if __name__=='__main__':main()
