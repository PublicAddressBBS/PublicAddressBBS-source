"""Run original and Pascal MsgNewScan with the production shared reader ABI.

Every invocation runs machine code; the host boundary supplies folders, quick
scan cursors and thread indexes. Reader continuations are explicitly driven so
both the continue and stop paths can be inspected without hiding stack effects.
"""
from pathlib import Path
from struct import pack
import itertools,json,sys
ROOT=Path(__file__).resolve().parents[2]
sys.path[:0]=[str(ROOT/'cross-build/out/test-deps'),str(Path(__file__).parent)]
import check_modules as c
SPECS=c.specifications()[0]

def original():
    return c.read_fork(c.apple_double_fork(next((ROOT/'extracted/PA-BBSv1.0b4d6').rglob('MsgNewScan.rsrc')).read_bytes()))

class ScanHost(c.Host):
    def __init__(self,compiled):
        fork=c.package(ROOT/'cross-build/out/msgnewscan/MsgNewScan.bin')[1] if compiled else original()
        specs=SPECS.copy()
        specs[0x43c//4]=('pushreadercontext',[],'')
        specs[0x440//4]=('popreadercontext',[],'')
        super().__init__(fork[b'XTRN',42].data,fork,specs)
        self.put(c.GLOBALS,0x0100b002);self.put(c.GLOBALS+166,9,2)
        self.put(c.GLOBALS+172,1,2)
        for slot in specs:self.put(c.GLOBALS+274+slot*4,c.CALLBACK+2*slot)
        self.users=[self.reserve(4096) for _ in range(2)]
        self.put(c.GLOBALS+30,self.handle(b''.join(pack('>I',self.handle_at(u)) for u in self.users)))
        self.states=[];self.contexts=[];self.privates=[];self.outers=[];self.inners=[]
        self.conf=self.handle(bytes(256));self.folder=self.handle(bytes(360))
        self.put(self.get(self.folder)+346,self.conf)
        self.put(c.GLOBALS+138,self.folder)
        self.threads=self.handle(bytes(96*3))
        for index,(num,name) in enumerate(((7,b'General'),(-2,b'Hidden'),(20,b'Long thread'))):
            self.put(self.get(self.threads)+96*index,num,2)
            self.string(self.get(self.threads)+96*index+2,name)
        for index,u in enumerate(self.users):
            ph=self.handle(bytes(40));self.put(u+856,ph);self.privates.append(self.get(ph))
            ch=self.handle(bytes([0xa5])*882);self.inners.append(ch);self.contexts.append(self.get(ch))
            sh=self.handle(bytes(38));self.outers.append(sh);s=self.get(sh);self.states.append(s)
            self.put(s,ch);self.put(s+4,0x234560+index*4);self.put(s+18,4)
            self.put(self.get(ph)+12,sh);self.put(self.get(ph)+32,sh)
            self.put(u+290,101+index);self.put(u+510,10,2);self.put(u+2718,0x123450+index*4)
            self.put(u+3736,0x765430+index*4)
            self.put(self.get(ch)+4,self.conf);self.put(self.get(ch)+618,7)
        self.keyword_result=4;self.folder_found=True;self.qscan=201
        self.new_found=True;self.physical=43;self.thread_count=3;self.thread_result=self.threads
        self.memory=[];self.details=[];self.push_mutation=None;self.pop_mutation=None
        self.saved_context={0:[],1:[]}

    def callback(self,slot):
        name=self.specs[slot][0];p=self.cpu.reg_read(c.SP)+4
        entry=self.get(c.GLOBALS+172,2)-1;u=self.users[entry]
        self.details.append((name,entry))
        if name=='findfolderinfobytype':
            self.details.append(('folder-input',self.get(self.get(p)),self.get(p+4)))
            if self.folder_found:self.put(self.get(p),self.folder)
        elif name=='loadmsgqscan':
            self.details.append(('qscan-input',self.get(p+6),self.get(p+2),self.get(p,2)))
        elif name=='hasnextnewmsg':
            self.details.append(('search-input',self.get(p+10),self.get(p+8,2),self.get(self.get(p+4)),self.get(p)))
            self.put(self.get(p+4),self.physical)
        elif name=='indexthreadinfo':self.put(self.get(p),self.thread_count,2)
        elif name=='pushreadercontext':self.saved_context[entry].append(self.get(u+3736))
        elif name=='popreadercontext':
            if self.saved_context[entry]:self.put(u+3736,self.saved_context[entry].pop())
        super().callback(slot)
        result=self.cpu.reg_read(c.SP)
        if name=='getmodulebykeyword':self.put(result,self.keyword_result,2)
        elif name=='findfolderinfobytype':self.put(result,self.folder_found,1)
        elif name=='loadmsgqscan':self.put(result,self.qscan)
        elif name=='hasnextnewmsg':self.put(result,self.new_found,1)
        elif name=='indexthreadinfo':self.put(result,self.thread_result)
        if name=='pushmodule' and self.push_mutation:self.push_mutation(self)
        if name=='popmodule' and self.pop_mutation:self.pop_mutation(self)

    def trap(self,op):
        if op==0xa85c:
            sp=self.cpu.reg_read(c.SP);shift=self.get(sp,2)
            if shift>=32768:shift-=65536
            value=self.get(sp+2)
            self.put(sp+6,value<<shift if shift>=0 else value>>-shift)
            self.cpu.reg_write(c.SP,sp+6);return
        if op==0xa858:
            sp=self.cpu.reg_read(c.SP)
            self.put(sp+8,self.get(sp)&self.get(sp+4));self.cpu.reg_write(c.SP,sp+8);return
        if op in (0xa029,0xa02a,0xa023):self.memory.append((op,self.cpu.reg_read(c.A0)))
        if op==0xa9ba:
            sp=self.cpu.reg_read(c.SP);num=self.get(sp,2)
            h=self.handle(self.resources[b'STR ',num].data)
            self.put(sp+2,h);self.cpu.reg_write(c.SP,sp+2)
        else:super().trap(op)

    def run(self,event=6):
        self.put(c.GLOBALS+152,event,2);self.invoke()

    def snapshot(self):
        return dict(events=self.events,details=self.details,memory=self.memory,
            users=[bytes(self.cpu.mem_read(u,4096)).hex() for u in self.users],
            states=[bytes(self.cpu.mem_read(s,38)).hex() for s in self.states],
            contexts=[bytes(self.cpu.mem_read(p,882)).hex() for p in self.contexts],
            privates=[bytes(self.cpu.mem_read(p,40)).hex() for p in self.privates],
            saved_context=self.saved_context)

def pair(label,setup,exercise=lambda h:h.run(),expect=None):
    results=[]
    for compiled in (False,True):
        h=ScanHost(compiled);setup(h);exercise(h)
        if expect:expect(h)
        results.append(h.snapshot())
    if results[0]!=results[1]:
        for key in results[0]:
            if results[0][key]!=results[1][key]:
                raise AssertionError((label,key,results[0][key],results[1][key]))
    return label

def main():
    passed=[]
    for event in range(0,20):
        if event in (6,12):continue
        passed.append(pair('ignored-event-'+str(event),lambda h:None,lambda h:h.run(event)))
    passed.append(pair('wrong-signature',lambda h:h.put(c.GLOBALS,12)))
    for msg in (b'NEWM',b'NEWF',b'xxxx'):
        for mutate in (False,True):
            def setup(h):
                h.put(c.GLOBALS+162,int.from_bytes(msg,'big'))
                if mutate:h.push_mutation=lambda h:(h.put(c.GLOBALS+172,2,2),h.put(c.GLOBALS+166,8,2))
            passed.append(pair('message-'+msg.decode()+'-'+str(mutate),setup,lambda h:h.run(12)))
    for found,exists in itertools.product((0,4),(False,True)):
        def setup(h):
            h.put(h.privates[0]+32,0);h.keyword_result=found
            if not exists:h.put(h.privates[0]+12,0)
        passed.append(pair(f'attach-{found}-{exists}',setup))
    for phase in (0,1,2,3,100,101,666,999,4,32767,-1):
        for caller in (0,1):
            def setup(h):
                h.put(c.GLOBALS+172,caller+1,2);h.put(h.states[caller]+22,phase,2)
                if phase==101:
                    h.put(h.states[caller]+28,h.threads)
                    h.put(h.states[caller]+32,3,2);h.put(h.states[caller]+34,1,2)
            passed.append(pair(f'phase-{phase}-caller-{caller}',setup))
    for found,flag,level,allowed,threaded,had_new in itertools.product((False,True),(0,1,8,9,32),(9,10,11),(False,True),(0,1,2),(0,1,2)):
        def setup(h):
            h.put(h.states[0]+22,1,2);h.put(h.states[0]+36,had_new,1)
            h.folder_found=found;f=h.get(h.folder)
            h.put(f+334,flag,2);h.put(f+336,level,2);h.put(f+338,0x876540)
            if flag and allowed:h.put(h.users[0]+512+(flag-1)//8,1<<((flag-1)%8),1)
            h.put(h.get(h.conf)+39,threaded,1)
        passed.append(pair(f'folder-{found}-{flag}-{level}-{allowed}-{threaded}-{had_new}',setup))
    for phase,present in itertools.product((1,666,999),(False,True)):
        for advance in (0,1,2):
            def setup(h):
                h.put(h.states[0]+22,phase,2);h.put(h.states[0]+28,h.threads if present else 0)
                h.put(h.contexts[0]+612,advance,1)
            passed.append(pair(f'exit-{phase}-{present}-{advance}',setup))
    for count,present in itertools.product((-1,0,1,3),(False,True)):
        def setup(h):
            h.put(h.states[0]+22,100,2);h.thread_count=count;h.thread_result=h.threads if present else 0
        passed.append(pair(f'thread-index-{count}-{present}',setup))
    for count,index in itertools.product((0,1,3),(1,2,3,4)):
        def setup(h):
            h.put(h.states[0]+22,101,2);h.put(h.states[0]+28,h.threads)
            h.put(h.states[0]+32,count,2);h.put(h.states[0]+34,index,2)
        passed.append(pair(f'thread-{count}-{index}',setup))
    for found,physical,mutate in itertools.product((False,True),(0,1,43,0xffffffff),(False,True)):
        def setup(h):
            h.put(h.states[0]+22,3,2);h.new_found=found;h.physical=physical
            if mutate:h.push_mutation=lambda h:(h.put(c.GLOBALS+172,2,2),h.put(c.GLOBALS+166,8,2))
        passed.append(pair(f'new-message-{found}-{physical}-{mutate}',setup))
    for threaded,stop in itertools.product((False,True),(False,True)):
        def setup(h):h.put(h.get(h.conf)+39,threaded,1)
        def exercise(h):
            h.run()                         # save caller context; begin scan
            for i in range(2 if not threaded else 3):
                h.run()                     # find next area or advance thread
                if threaded and i==0:h.run() # load thread snapshot
                if threaded:h.run()         # choose a thread from snapshot
                h.run()                     # load per-user/thread cursor
                h.run()                     # find a new message, push reader
                assert h.get(h.states[0]+22,2)==666
                h.put(h.contexts[0]+612,0 if stop else 1,1)
                h.run()                     # reader returns
                if stop:break
            if not stop:
                if threaded:h.run();h.run()  # consume/dispose exhausted snapshot
                h.folder_found=False;h.run();h.run()
                assert h.get(h.states[0]+22,2)==0
                assert h.get(h.users[0]+3736)==0x765430
                assert h.get(h.users[0]+2718)==0x123450
            assert not any(h.saved_context.values()) or stop
        passed.append(pair(f'complete-flow-{threaded}-{stop}',setup,exercise))
    def alternating(h):
        for caller in (0,1,0,1):
            h.put(c.GLOBALS+172,caller+1,2);h.run()
        assert [h.get(s+22,2) for s in h.states]==[2,2]
    passed.append(pair('alternating-callers',lambda h:None,alternating))
    def alternating_exit(h):
        for caller in (0,1):
            h.put(c.GLOBALS+172,caller+1,2);h.run()
        h.folder_found=False
        for caller in (0,1,0,1):
            h.put(c.GLOBALS+172,caller+1,2);h.run()
        for caller in (0,1):
            assert h.get(h.states[caller]+22,2)==0
            assert h.get(h.users[caller]+3736)==0x765430+caller*4
            assert h.get(h.users[caller]+2718)==0x123450+caller*4
        assert not any(h.saved_context.values())
    passed.append(pair('alternating-callers-complete-exit',lambda h:None,alternating_exit))
    for flag,allowed in itertools.product((-1,-32768,32767,32768,65535),(False,True)):
        def setup(h):
            h.put(h.states[0]+22,1,2);h.put(h.get(h.folder)+334,flag,2)
            bit=(flag-1)&65535
            h.put(h.users[0]+512+bit//8,(1<<(bit%8)) if allowed else 0,1)
        passed.append(pair(f'raw-flag-{flag}-{allowed}',setup))
    out=ROOT/'cross-build/out/msgnewscan';out.mkdir(exist_ok=True)
    (out/'comparison.json').write_text(json.dumps({'pass':True,'cases':passed},indent=2))
    print(f'PASS: {len(passed)} original/Pascal MsgNewScan comparisons')

if __name__=='__main__':main()
