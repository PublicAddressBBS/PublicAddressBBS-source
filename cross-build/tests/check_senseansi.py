"""Execute archived and rebuilt SenseANSI against the same production host ABI.

The terminal report parser belongs to the BBS, not the module. These fixtures
control its returned coordinates and observe all three real callback calls;
native terminal parsing is covered separately by live acceptance.
"""
from pathlib import Path
from struct import pack
import sys

ROOT = Path(__file__).resolve().parents[2]
sys.path[:0] = [str(ROOT/'cross-build/out/test-deps'), str(Path(__file__).parent)]
import check_modules as c

ORIGINAL = c.read_fork(c.apple_double_fork(next(
    (ROOT/'extracted/PA-BBSv1.0b4d6').rglob('SenseANSI.rsrc')).read_bytes()))
SPECS = c.specifications()[0] | {
    0x2a4//4: ('feedreport', ['pointer','longint','pointer'], ''),
    0x2a8//4: ('resetreport', ['pointer'], ''),
    0x2ac//4: ('reportposition', ['pointer','pointer','pointer'], ''),
}
STOCK_PROBE = b'\x0cAuto-sensing ANSI...   \x1b[6n\b\b\b   \b\b\b'
REDUX_PROBE = STOCK_PROBE + b'\r\n'


class SenseHost(c.Host):
    def __init__(self, compiled, *, entry=1, module=1, signature=0x0100b002):
        fork = c.package(ROOT/'cross-build/out/senseansi/SenseANSI.bin')[1] if compiled else ORIGINAL
        super().__init__(fork[b'XTRN',42].data, fork, SPECS)
        self.expected_probe = REDUX_PROBE if compiled else STOCK_PROBE
        self.put(c.GLOBALS,signature)
        users = [self.reserve(4096) for _ in range(3)]
        self.put(c.GLOBALS+30,self.handle(b''.join(pack('>I',self.handle_at(u)) for u in users)))
        self.users = users
        self.put(c.GLOBALS+172,entry,2);self.put(c.GLOBALS+166,module,2)
        for i,u in enumerate(users):
            self.put(u+856,self.handle(bytes(40)))
            self.put(u+3694,0x65000+i*256)
            self.put(u+523,128,1)
            self.put(u+860,self.handle(b'\x1b[24;80R'))
        for slot in SPECS:self.put(c.GLOBALS+274+4*slot,c.CALLBACK+2*slot)
        self.tick=1000;self.coords=(-1,-1);self.fail=False
        self.memory=[];self.feed=[];self.after_feed_count=None;self.pop_changes_module=None

    @property
    def user(self):return self.users[self.get(c.GLOBALS+172,2)-1]

    @property
    def slot(self):return self.get(self.get(self.user+856))+4*(self.get(c.GLOBALS+166,2)-1)

    @property
    def state(self):return self.get(self.get(self.slot))

    def event(self, number):
        self.put(c.GLOBALS+152,number,2);self.invoke()

    def trap(self, op):
        if op==0xa322 and self.fail:
            self.cpu.reg_write(c.A0,0);self.cpu.reg_write(c.D0,0xffffff94);return
        if op==0xa975:
            self.put(self.cpu.reg_read(c.SP),self.tick);return
        if op in (0xa023,0xa029,0xa02a):
            self.memory.append((op,self.cpu.reg_read(c.A0)))
        super().trap(op)

    def callback(self, slot):
        name=SPECS[slot][0];p=self.cpu.reg_read(c.SP)+4
        if name=='feedreport':
            terminal,count,buffer=self.get(p),self.get(p+4),self.get(p+8)
            self.feed.append((terminal,bytes(self.cpu.mem_read(buffer,count))))
            if self.after_feed_count is not None:self.put(self.user+864,self.after_feed_count)
        if name=='reportposition':
            self.put(self.get(p+4),self.coords[0],2)
            self.put(self.get(p),self.coords[1],2)
        super().callback(slot)
        if name=='popmodule' and self.pop_changes_module is not None:
            self.put(c.GLOBALS+166,self.pop_changes_module,2)

    def observed(self):
        handle=self.get(self.slot)
        return (self.events,self.memory,self.feed,self.get(self.user+523,1),
                self.get(self.user+868),bytes(self.cpu.mem_read(self.get(handle),6)) if handle else None)


def pair(action, **kwargs):
    result=[]
    for compiled in (False,True):
        h=SenseHost(compiled,**kwargs);action(h);result.append(h.observed())
    # The stock probe leaves the cursor after the status text. Redux starts
    # the welcome on the following line; every other callback and state match.
    stock_events, *stock_state = result[0]
    stock_probe_event = ('sendansistring', [STOCK_PROBE, 1])
    redux_probe_event = ('sendansistring', [REDUX_PROBE, 1])
    expected_events = [redux_probe_event if event == stock_probe_event else event
                       for event in stock_events]
    assert result[1] == (expected_events, *stock_state), result
    return result[0]


def run():
    built=c.package(ROOT/'cross-build/out/senseansi/SenseANSI.bin')[1]
    assert {k:v for k,v in ORIGINAL.items() if k!=(b'XTRN',42)}=={
        k:v for k,v in built.items() if k!=(b'XTRN',42)}
    count=0
    for entry,module in ((1,1),(3,7)):
        for local in (0,1,128,255):
            def start(h):
                h.put(h.user+854,local,1);h.event(8)
                assert h.sizes[h.get(h.slot)]==6 and bytes(h.cpu.mem_read(h.state,6))==bytes(6)
                h.events.clear();h.memory.clear();h.event(6)
                if local:
                    assert h.events==[('popmodule',[])]
                    assert bytes(h.cpu.mem_read(h.state,6))==bytes(6)
                else:
                    assert h.events==[('sendansistring',[h.expected_probe,1]),('resetreport',[True])]
                    assert h.get(h.state,2)==1 and h.get(h.state+2)==1000
                handle=h.get(h.slot);h.event(10)
                assert h.get(h.slot)==handle,'Original does not clear the disconnected slot'
                assert h.memory[-1]==(0xa023,handle)
            pair(start,entry=entry,module=module);count+=1
    for received in (-1,0,1,8):
        for tick in (1299,1300,1301,0x7fffffff,0x80000000,0xffffffff,0):
            for coordinates in ((-1,-1),(1,-1),(-1,80),(0,0),(24,80)):
                def waiting(h):
                    h.event(8);h.event(6);h.events.clear();h.memory.clear()
                    h.put(h.user+864,received);h.put(h.user+868,0x12345678)
                    h.tick=tick;h.coords=coordinates;h.event(6)
                    expired=((tick-300)&0xffffffff)
                    if expired>=0x80000000:expired-=0x100000000
                    pops=int(received<=0 and expired>1000)+int(-1 not in coordinates)
                    assert sum(n=='popmodule' for n,_ in h.events)==pops
                    assert h.get(h.user+523,1)==(0 if received<=0 and expired>1000 else 128)
                    assert h.get(h.user+868)==(received if received>0 else 0x12345678)
                    assert len(h.feed)==int(received>0)
                pair(waiting,entry=3,module=7);count+=1
    for started in (0,299,0x7fffffff,0x80000000,0xffffff00,0xffffffff):
        for elapsed in (299,300,301):
            def wrapped_start(h):
                h.tick=started;h.event(8);h.event(6);h.events.clear()
                h.tick=(started+elapsed)&0xffffffff;h.event(6)
                signed=lambda n: n-0x100000000 if n>=0x80000000 else n
                expired=signed((h.tick-300)&0xffffffff)>signed(started)
                assert sum(n=='popmodule' for n,_ in h.events)==int(expired)
            pair(wrapped_start);count+=1
    for phase in (2,32767,65535):
        def unknown(h):
            h.event(8);h.put(h.state,phase,2);h.events.clear();h.memory.clear();h.event(6)
            assert not h.events
            assert [op for op,_ in h.memory]==[0xa029,0xa02a]
        pair(unknown);count+=1
    def failed(h):
        h.fail=True;h.event(8)
        assert h.events==[('logerrorstring',[b'memory allocation failed',b'SenseANSI'])]
        h.event(6);h.event(10)
        assert h.events[-1]==('popmodule',[]) and not h.memory
    pair(failed);count+=1
    def no_state(h):
        h.event(6);h.event(10)
        assert h.events==[('popmodule',[])] and not h.memory
    pair(no_state);count+=1
    def bad_host(h):
        for event in range(1,33):h.event(event)
        assert not h.events and not h.memory and h.get(h.slot)==0
    pair(bad_host,signature=12);count+=1
    def noops(h):
        for event in set(range(1,33))-{6,8,10}:h.event(event)
        assert not h.events and not h.memory and h.get(h.slot)==0
    pair(noops);count+=1
    def count_reentry(h):
        h.event(8);h.event(6);h.put(h.user+864,8);h.after_feed_count=3
        h.event(6);assert h.get(h.user+868)==3
    pair(count_reentry);count+=1
    def module_reentry(h):
        h.event(8);h.put(h.user+854,1,1)
        alternate=h.handle(bytes(6));h.put(h.slot+4,alternate)
        h.pop_changes_module=2;h.event(6)
        assert h.memory[-1]==(0xa02a,alternate),'Unlock must re-read current module slot'
    pair(module_reentry);count+=1
    def concurrent(h):
        first=h.user;h.event(8);h.event(6);first_state=h.state
        h.put(c.GLOBALS+172,2,2);h.tick=2000;h.event(8);h.event(6)
        assert h.state!=first_state and h.get(first_state+2)==1000 and h.get(h.state+2)==2000
        h.tick=1301;h.put(c.GLOBALS+172,1,2);h.event(6)
        assert h.get(first+523,1)==0 and h.get(h.users[1]+523,1)==128
    pair(concurrent);count+=1
    print(f'SenseANSI: {count} original/rebuilt cases passed, including signed timeout boundaries, full probe bytes, input consumption, lifecycle/failure paths and separate callers.')
    print('Original resource metadata preserved; every invocation returns with host stack and A5 intact.')


if __name__=='__main__':run()
