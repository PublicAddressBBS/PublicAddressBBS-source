"""Original/Pascal navigation comparison, executing the original reader rebuild.

The container callback is real archived 68K code ($2224), not a skipped stub.
Host index creation/search/save and module-stack transitions are controlled at
their ABI boundary, including failed searches that advance the VAR ordinal.
"""
from pathlib import Path
from struct import pack
import sys

ROOT = Path(__file__).resolve().parents[2]
sys.path[:0] = [str(ROOT/'cross-build/out/test-deps'), str(Path(__file__).parent)]
import check_modules as c

def original(name):
    return c.read_fork(c.apple_double_fork(next(
        (ROOT/'extracted/PA-BBSv1.0b4d6').rglob(name+'.rsrc')).read_bytes()))

READER = original('Message Base')[b'XTRN',42].data
REBUILD = 0x30000 + 0x2224
NAMES = ('NextMsg','PrevMsg','NextNewMsg')

class NavigationHost(c.Host):
    def __init__(self, name, compiled):
        fork = (c.package(ROOT/'cross-build/out'/name.lower()/(name+'.bin'))[1]
                if compiled else original(name))
        super().__init__(fork[b'XTRN',42].data, fork, c.specifications()[0])
        self.name = name
        self.cpu.mem_write(0x30000,READER)
        self.users = [self.reserve(4096) for _ in range(2)]
        self.put(c.GLOBALS,0x0100b002)
        self.put(c.GLOBALS+30,self.handle(b''.join(pack('>I',self.handle_at(u)) for u in self.users)))
        self.put(c.GLOBALS+166,9,2);self.put(c.GLOBALS+172,1,2)
        for slot in self.specs:self.put(c.GLOBALS+274+4*slot,c.CALLBACK+2*slot)
        self.contexts=[];self.handles=[]
        self.conf=self.handle(bytes(256))
        for i,u in enumerate(self.users):
            h=self.handle(bytes([0xA5])*882);p=self.get(h)
            self.handles.append(h);self.contexts.append(p)
            self.put(u+3736,h);self.put(u+290,101+i)
            self.put(p+4,self.conf);self.put(p+614,REBUILD)
            self.put(p+588,1000+i);self.put(p+618,-2-i)
            self.put(p+610,0,1);self.put(p+611,0,1);self.put(p+612,0,1)
            self.put(p+608,0,1);self.put(p+609,0,1)
            self.selection(i,1,3,20)
            self.index(i,[20,40,60])
        self.alternate=self.handle(bytes([0x5A])*882)
        self.rebuild_index=[20,40,60]
        self.search_answer=1;self.search_physical=40;self.save_answer=1
        self.search_mutation=None;self.pop_mutation=None;self.build_mutation=None
        self.memory=[];self.calls=[];self.rebuild_entries=[];self.pops=0

    def selection(self,caller,selected,count,physical):
        p=self.contexts[caller]
        for off,val in ((0,selected),(596,selected),(604,count),(600,physical)):
            self.put(p+off,val)

    def index(self,caller,values):
        # Deliberately valid sentinels before the array expose the original's
        # unchecked PrevMsg path at selected=0 without hiding the read.
        data=self.reserve(16+4*len(values)+16)
        self.put(data+8,0x12345678);self.put(data+12,0x23456789)
        for i,n in enumerate(values):self.put(data+16+4*i,n)
        h=self.handle_at(data+16);self.sizes[h]=len(values)*4
        self.put(self.contexts[caller]+592,h)

    def instruction(self,cpu,address,size,unused):
        if address==REBUILD:
            assert self.get(cpu.reg_read(c.SP)+4)==c.GLOBALS
            self.rebuild_entries.append(self.get(c.GLOBALS+172,2))
        super().instruction(cpu,address,size,unused)

    def trap(self,op):
        if op in (0xa029,0xa02a,0xa023):
            self.memory.append((op,self.cpu.reg_read(c.A0)))
        super().trap(op)

    def callback(self,slot):
        name=self.specs[slot][0];p=self.cpu.reg_read(c.SP)+4
        if name=='buildmsgnumindex':
            self.calls.append((name,self.get(p+6),self.get(p+4,2)))
            self.put(self.get(p),len(self.rebuild_index))
            # Host $24872 returns nil for an empty index, not a nonnil handle
            # with zero bytes. The real reader callback must see that result.
            result=self.handle(b''.join(pack('>I',v) for v in self.rebuild_index)) if self.rebuild_index else 0
        if name=='hasnextnewmsg':
            field=self.get(p+4)
            self.calls.append((name,self.get(p+10),self.get(p+8,2),field,self.get(field),self.get(p)))
            assert field in [ctx+600 for ctx in self.contexts]
            self.put(field,self.search_physical)
            if self.search_mutation:self.search_mutation(self)
        if name=='savemsgqscan':
            self.calls.append((name,self.get(p+10),self.get(p+6),self.get(p+4,2),self.get(p)))
        super().callback(slot)
        result_address=self.cpu.reg_read(c.SP)
        if name=='buildmsgnumindex':
            self.put(result_address,result)
            if self.build_mutation:self.build_mutation(self)
        if name=='hasnextnewmsg':self.put(result_address,self.search_answer,1)
        if name=='savemsgqscan':self.put(result_address,self.save_answer,1)
        if name=='popmodule':
            self.pops+=1
            if self.pop_mutation:self.pop_mutation(self)

    def event(self,event=6,caller=0):
        self.put(c.GLOBALS+152,event,2);self.put(c.GLOBALS+172,caller+1,2)
        self.invoke()

    def observed(self):
        return (self.events,self.calls,self.memory,self.rebuild_entries,self.pops,
                [bytes(self.cpu.mem_read(p,882)) for p in self.contexts],
                [bytes(self.cpu.mem_read(u,4096)) for u in self.users],
                self.get(c.GLOBALS+172,2),self.get(c.GLOBALS+166,2),
                bytes(self.cpu.mem_read(self.get(self.alternate),882)),
                [bytes(self.cpu.mem_read(self.get(self.get(p+592)),self.sizes[self.get(p+592)]))
                 if self.get(p+592) else None for p in self.contexts])

def compare(name,action):
    results=[]
    for compiled in (False,True):
        h=NavigationHost(name,compiled);action(h);results.append(h.observed())
    assert results[0]==results[1],(name,results[0][:5],results[1][:5],
        [(i,a[:5],b[:5]) for i,(a,b) in enumerate(zip(results[0][5],results[1][5])) if a!=b])

def notice(text):return ('sendansistring',[b'\r\n\n'+text+b'\r\n',1])

def validate():
    cases=0
    for name in NAMES:
        archived=original(name);built=c.package(ROOT/'cross-build/out'/name.lower()/(name+'.bin'))[1]
        assert {k:v for k,v in archived.items() if k!=(b'XTRN',42)}=={
            k:v for k,v in built.items() if k!=(b'XTRN',42)}
        assert archived[b'XTRN',42].data!=built[b'XTRN',42].data
        for event in list(range(0,6))+list(range(7,18))+[65535]:
            def inactive(h):
                before=h.observed();h.event(event)
                assert h.observed()==before
            compare(name,inactive);cases+=1
        def wrong_host(h):
            h.put(c.GLOBALS,12);before=h.observed();h.event();assert h.observed()==before
        compare(name,wrong_host);cases+=1
        for caller in (0,1):
            for selected,count,physical in [(0,0,0),(1,1,20),(1,3,20),(2,3,40),
                                            (3,3,60),(4,3,80),(0,3,0),(-1,3,0),
                                            (1,-1,20)]:
                for scan in (0,1,128,255):
                    def movement(h):
                        h.selection(caller,selected,count,physical)
                        p=h.contexts[caller];h.put(p+611,scan,1)
                        h.event(caller=caller)
                        assert h.rebuild_entries==[caller+1]
                        assert h.memory[0]==(0xa029,h.handles[caller])
                        assert h.memory[-1]==(0xa02a,h.handles[caller])
                        if name=='PrevMsg':
                            assert h.pops==1
                            if count==0:assert notice(b'There are no messages here.') in h.events
                            elif selected==1:assert notice(b'There are no previous messages.') in h.events
                            else:assert h.get(p+596)==(selected-1)&0xffffffff
                        elif selected>=count:
                            assert h.pops==(2 if scan else 1)
                            if scan:assert h.get(p+612,1)==1
                            else:assert notice(b'There are no messages here.' if count==0 else b'There are no more messages.') in h.events
                    compare(name,movement);cases+=1
        # Execute the archived owner's real rebuild callback with stale index,
        # preserved selection, disappearing selection, duplicate IDs and empty base.
        for index in ([20,40,60],[60,40,20],[20,20,40],[],[80,90]):
            for physical in (0,20,40,99):
                def rebuild(h):
                    h.selection(0,2,3,physical);h.rebuild_index=index
                    h.put(h.contexts[0]+610,128,1);h.event()
                    assert h.get(h.contexts[0]+610,1)==0
                    assert h.get(h.contexts[0]+604)==len(index)
                    assert bool(h.get(h.contexts[0]+592))==bool(index)
                    assert any(n=='buildmsgnumindex' for n,args in h.events)
                    assert any(op==0xa023 for op,handle in h.memory)
                compare(name,rebuild);cases+=1
        def two_callers(h):
            for caller in (0,1,0,1):
                other=1-caller;before=bytes(h.cpu.mem_read(h.contexts[other],882))
                h.event(caller=caller)
                assert bytes(h.cpu.mem_read(h.contexts[other],882))==before
            assert h.rebuild_entries==[1,2,1,2]
        compare(name,two_callers);cases+=1
        def pop_changes_owner(h):
            def pop(host):
                host.put(c.GLOBALS+172,2,2);host.put(c.GLOBALS+166,42,2)
                host.put(host.users[0]+3736,host.alternate)
            h.pop_mutation=pop;h.event()
            assert h.memory[-1]==(0xa02a,h.alternate)
        compare(name,pop_changes_owner);cases+=1
    for name in ('NextMsg','NextNewMsg'):
        for saved in (0,1,128,255):
            def scan_return(h):
                p=h.contexts[0];h.selection(0,3,3,60);h.put(p+611,128,1)
                h.save_answer=saved
                def pop(host):
                    host.put(c.GLOBALS+172,2,2)
                    if host.pops==2:host.put(host.users[0]+3736,host.alternate)
                h.pop_mutation=pop;h.event()
                assert h.pops==2 and h.get(p+612,1)==1
                assert h.calls==[('savemsgqscan',h.conf,101,65534,1000)]
                assert h.memory[-1]==(0xa02a,h.alternate)
            compare(name,scan_return);cases+=1
    for answer in (0,1,128,255):
        for returned in (0,20,40,60,99):
            for scan in (0,1,128):
                def search(h):
                    p=h.contexts[0];h.search_answer=answer;h.search_physical=returned
                    h.put(p+611,scan,1);h.event()
                    assert h.calls[0]==('hasnextnewmsg',h.conf,65534,p+600,20,1000)
                    if answer:
                        position={20:1,40:2,60:3}.get(returned,0)
                        assert h.get(p+596)==position
                        assert h.get(p+600)==(returned if position else 0)
                        assert h.get(p+608,1)==h.get(p+609,1)==1
                    else:
                        assert h.get(p+600)==returned
                        assert h.pops==(2 if scan else 1)
                        if not scan:assert notice(b'There are no more new messages.') in h.events
                compare('NextNewMsg',search);cases+=1
    def search_changes_context(h):
        p=h.contexts[0]
        def mutate(host):
            host.put(c.GLOBALS+172,2,2);host.put(host.users[0]+3736,host.alternate)
            host.index(0,[60,40,20]);host.put(p+604,3)
        h.search_mutation=mutate;h.event()
        assert h.get(p+596)==2 and h.memory[-1]==(0xa02a,h.alternate)
    compare('NextNewMsg',search_changes_context);cases+=1
    print(f'PASS: {cases} original/rebuilt navigation scenarios; real archived MBRebuild, byte output/state, ABI, two callers and non-code resources')

if __name__=='__main__':validate()
