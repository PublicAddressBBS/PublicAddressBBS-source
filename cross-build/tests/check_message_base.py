"""Execute original and Pascal Message Base code under the same changing host."""
from pathlib import Path
from struct import pack
from dataclasses import replace
import sys
ROOT=Path(__file__).resolve().parents[2]
sys.path[:0]=[str(ROOT/'cross-build/out/test-deps'),str(ROOT/'cross-build/tests')]
import check_modules as c
from unicorn.m68k_const import UC_M68K_REG_D2 as D2,UC_M68K_REG_A4 as A4

class MessageHost(c.Host):
    def __init__(self,compiled=False,mail=False):
        name='Message Base (MAIL)' if mail else 'Message Base'
        self.original=c.read_fork(c.apple_double_fork(next((ROOT/'extracted/PA-BBSv1.0b4d6').rglob(name+'.rsrc')).read_bytes()))
        unit='MessageBaseMail' if mail else 'MessageBase'
        resources=c.package(ROOT/'cross-build/out'/unit.lower()/(unit+'.bin'))[1] if compiled else self.original
        specs=c.specifications()[0].copy()
        specs[0xa4//4]=('inputnumber',['string','string','longint','longint','boolean','boolean'],'')
        for off,name,args,result in [(0x43c,'pushuserdirvars',[],''),(0x440,'popuserdirvars',[],''),
            (0x448,'substitution',['string'],''),(0x44c,'substitutebytes',['ptr','longint'],''),
            (0x450,'pushcondition',['ptr','longint','handle'],''),
            (0x454,'popcondition',['ptr','longint','handle'],'boolean'),
            (0x458,'numericcondition',['string','longint'],'boolean')]:specs[off//4]=(name,args,result)
        super().__init__(resources[b'XTRN',42].data,resources,specs)
        self.compiled=compiled;self.mail=mail
        self.users=[self.reserve(4096) for _ in range(2)]
        self.put(c.GLOBALS,0x0100b002);self.put(c.GLOBALS+28,2,2)
        self.put(c.GLOBALS+30,self.handle(b''.join(pack('>I',self.handle_at(p)) for p in self.users)))
        self.put(c.GLOBALS+42,self.handle(bytes(8)+pack('>I',self.handle_at(c.MODULE))))
        self.string(c.MODULE+4,name.encode());self.put(c.GLOBALS+166,3,2);self.put(c.GLOBALS+172,2,2)
        for user in self.users:
            self.put(user+856,self.handle(bytes(16)));self.put(user+290,23)
            self.put(user+3044,self.handle(b''));self.put(user+2718,c.CALLBACK+0x3fe)
            self.put(user+3744,100);self.put(user+3748,2,2)
        self.specs[0x1ff]=('forward',[],'')
        for slot in specs:self.put(c.GLOBALS+274+slot*4,c.CALLBACK+slot*2)
        self.put(c.GLOBALS+138,self.handle(bytes(400)))
        self.folder=self.handle(bytes(400));self.conf=self.handle(bytes(512));self.title=self.handle(bytes(400))
        self.put(self.get(self.folder)+326,int.from_bytes(b'MESG','big'));self.put(self.get(self.folder)+346,self.conf)
        self.put(self.get(self.conf)+124,self.title);self.string(self.get(self.title),b'Test conference')
        self.threaded=0;self.find_success=True;self.link_answer=0;self.access=True;self.fail_alloc=0
        self.index=[10,20,30];self.qscan=9;self.disposed=[];self.locked={};self.conditions=[]
        self.context_stacks={};self.numeric=True;self.filter_events=[];self.mutations={};self.allocations=[];self.lock_events=[]
        if not compiled:self.address=c.CODE+0x22ea;self.cpu.reg_write(D2,0x60000)
        self.cpu.reg_write(A4,0x70000)
    def user(self,entry=2):return self.users[entry-1]
    def slot(self,entry=2,module=3):return self.get(self.get(self.user(entry)+856))+4*(module-1)
    def state(self,entry=2,module=3):return self.get(self.get(self.slot(entry,module)))
    def context(self,entry=2,module=3):return self.get(self.get(self.state(entry,module)))
    def event(self,event,entry=None,module=None):
        if not self.compiled:self.cpu.reg_write(D2,0x60000)
        if entry is not None:self.put(c.GLOBALS+172,entry,2)
        if module is not None:self.put(c.GLOBALS+166,module,2)
        self.put(c.GLOBALS+152,event,2);self.invoke()
    def setstage(self,n,entry=2):self.put(self.state(entry)+8,n,2)
    def callback(self,slot):
        name=self.specs[slot][0];sp=self.cpu.reg_read(c.SP);p=sp+4
        if name=='pushuserdirvars':
            user=self.user(self.get(c.GLOBALS+172,2));self.context_stacks.setdefault(user,[]).append(self.get(user+3736))
        if name=='popuserdirvars':
            user=self.user(self.get(c.GLOBALS+172,2));self.put(user+3736,self.context_stacks[user].pop())
        if name=='findfolderinfo':self.put(self.get(p),self.folder)
        if name=='buildmsgnumindex':self.put(self.get(p),len(self.index));answer=self.handle(b''.join(pack('>I',n) for n in self.index))
        if name=='readmessagebynum':self.string(self.get(p),b'Subject');answer=self.handle(b'Body\r')
        if name=='inputnumber':self.string(self.user(self.get(c.GLOBALS+172,2))+1166,b'0123456789')
        if name=='substitutebytes':self.filter_events.append(bytes(self.cpu.mem_read(self.get(p+4),self.get(p))))
        if name=='pushcondition':self.conditions.append(self.get(self.get(p+8),1))
        if name=='popcondition':self.put(self.get(p+8),self.conditions.pop(),1)
        if name=='textsearch':
            key=self.pstring(self.get(p+14));data=bytes(self.cpu.mem_read(self.get(p+10),self.get(p+6)))
            found=data.find(key);self.put(self.get(p+2),max(found,0))
        super().callback(slot)
        ret=self.cpu.reg_read(c.SP)
        if name=='findfolderinfo':self.put(ret,int(self.find_success),1)
        if name in ('buildmsgnumindex','readmessagebynum'):self.put(ret,answer)
        if name=='loadmsgqscan':self.put(ret,self.qscan)
        if name=='linkbykeyword':self.put(ret,self.link_answer,2)
        if name=='hasaccess':self.put(ret,int(self.access),1)
        if name=='numericcondition':self.put(ret,int(self.numeric),1)
        if name=='textsearch':self.put(ret,int(found>=0),1)
        if name in self.mutations:self.mutations[name](self)
    def trap(self,op):
        sp=self.cpu.reg_read(c.SP);a0=self.cpu.reg_read(c.A0);d0=self.cpu.reg_read(c.D0)
        if op in (0xa029,0xa02a):self.locked[a0]=(op==0xa029);self.lock_events.append((op,a0))
        if op==0xa069:self.cpu.reg_write(c.D0,128 if self.locked.get(a0) else 0);return
        if op==0xa858:self.put(sp+8,self.get(sp)&self.get(sp+4));self.cpu.reg_write(c.SP,sp+8);return
        if op==0xa023:self.disposed.append(a0)
        if op in (0xa122,0xa322):
            self.allocations.append(d0)
            if d0==self.fail_alloc:self.cpu.reg_write(c.A0,0);self.cpu.reg_write(c.D0,0xffffff94);return
        if op==0xa9ee and self.get(sp,2)==1:
            try:val=int(self.pstring(a0))
            except ValueError:val=0
            self.cpu.reg_write(c.D0,val&0xffffffff);self.cpu.reg_write(c.SP,sp+2);return
        super().trap(op)
    def setup(self,entry=2):self.event(1);self.event(8,entry)
    def snapshot(self,entry=2):
        s=self.state(entry);ctx=self.context(entry)
        return (self.events,self.get(s+8,2),self.get(s+14),self.get(s+18),self.get(s+24),
            tuple(self.get(ctx+o,4) for o in (0,588,596,600,604,618)),
            tuple(self.get(ctx+o,1) for o in (608,609,610)),
            bool(self.get(ctx+294)),bool(self.get(ctx+592)))
    def invoke_filter(self,key,entry=2):
        self.put(c.GLOBALS+172,entry,2);self.string(self.user(entry)+2788,key)
        addr=self.get(self.state(entry)+4) if self.compiled else c.CODE+0x190c
        self.put(c.STACK-4,c.RETURN);self.cpu.reg_write(c.SP,c.STACK-4)
        self.cpu.emu_start(addr,c.RETURN,count=250000)
        assert self.cpu.reg_read(c.PC)==c.RETURN and self.cpu.reg_read(c.SP)==c.STACK
    def invoke_rebuild(self,entry=2):
        self.put(c.GLOBALS+172,entry,2)
        addr=self.get(self.context(entry)+614) if self.compiled else c.CODE+0x2224
        self.put(c.STACK-8,c.RETURN);self.put(c.STACK-4,c.GLOBALS)
        self.cpu.reg_write(c.SP,c.STACK-8);self.cpu.emu_start(addr,c.RETURN,count=250000)
        assert self.cpu.reg_read(c.PC)==c.RETURN and self.cpu.reg_read(c.SP)==c.STACK

def compare(action,mail=False):
    values=[]
    for compiled in (False,True):
        h=MessageHost(compiled,mail);h.setup();action(h);values.append(h.snapshot())
    assert values[0]==values[1],values

def validate():
    count=0
    for mail in (False,True):
        compare(lambda h:None,mail)
        for threaded in (0,1):
            def run(h):
                h.put(h.get(h.conf)+39,threaded,1)
                for _ in range(4):h.event(6)
            compare(run,mail)
        for found,kind in [(False,b'MESG'),(True,b'FILE'),(True,b'MAIL')]:
            def run(h):
                h.find_success=found;h.put(h.get(h.folder)+326,int.from_bytes(kind,'big'))
                h.event(6);h.event(6)
            compare(run,mail);count+=1
        for thread in (0,1,128,255):
            for answer in (0,-1):
                def run(h):
                    h.put(h.get(h.conf)+39,thread,1);h.link_answer=answer
                    h.event(6);h.event(6)
                    if thread and not answer:h.put(h.context()+618,42)
                    for _ in range(3):h.event(6)
                compare(run,mail);count+=1
        for number in (b'',b'0',b'-1',b'1',b'3',b'4',b'abc',b'2147483647'):
            def run(h):
                for _ in range(4):h.event(6)
                h.string(h.user()+2110,number);h.event(6);h.event(6)
            compare(run,mail);count+=1
        for command in range(1,15 if mail else 16):
            for result in (0,-1):
                def run(h):
                    for _ in range(4):h.event(6)
                    h.put(h.user()+1708,command,2);h.link_answer=result;h.event(6)
                compare(run,mail);count+=1
        for flags in range(8):
            def run(h):
                h.event(6);h.event(6);ctx=h.context()
                h.put(ctx+600,20);h.put(ctx+596,2);h.put(ctx+608,flags&1,1)
                h.put(ctx+609,(flags>>1)&1,1);h.put(ctx+610,(flags>>2)&1,1)
                h.put(ctx+294,h.handle(b'Old body'));h.event(6)
            compare(run,mail);count+=1
    for key in (b'MESSAGEBASE',b'THREAD',b'NUMMESSAGES',b'#',b'NUMBER',b'SUBJECT',
        b'FROM',b'FROMNUM',b'TO',b'TONUM',b'MESSAGE',b'DATE',b'other',b'IF THREAD',
        b'IF THREADING',b'IF !THREAD',b'IF !THREADING',b'IF NOT THREAD',b'IF NOT THREADING',
        b'IF NUMMESSAGES > 0',b'IF TONUM = 1',b'IF FROMNUM = 2',b'IF NUM = 3',b'IF # = 3',b'IF OTHER'):
        for threaded in (0,1):
            values=[]
            for compiled in (False,True):
                h=MessageHost(compiled);h.setup();h.event(6);ctx=h.context()
                h.put(h.get(h.conf)+39,threaded,1);h.string(ctx+622,b'Thread name')
                h.string(ctx+8,b'Subject');h.string(ctx+64,b'From');h.string(ctx+136,b'To')
                h.put(ctx+60,123);h.put(ctx+132,456);h.put(ctx+604,5);h.put(ctx,3)
                h.put(ctx+294,h.handle(b'Body\r'));h.events=[]
                h.invoke_filter(key)
                values.append((h.events,h.filter_events,h.get(h.user()+2769,1),h.conditions))
            assert values[0]==values[1],(key,values)
            count+=1
    for compiled in (False,True):
        # Parent state must stay private even when children become current.
        h=MessageHost(compiled);h.setup();h.event(8,entry=1)
        assert h.state(1)!=h.state(2) and h.context(1)!=h.context(2)
        for entry in (1,2):
            h.event(6,entry);h.event(6);h.event(6);h.event(6)
        h.string(h.user(1)+2110,b'1');h.event(6,1)
        h.string(h.user(2)+2110,b'3');h.event(6,2)
        assert (h.get(h.context(1)+600),h.get(h.context(2)+600))==(10,30)
        for entry in (1,2):
            h.put(h.context(entry)+610,0,1)
        h.event(4)
        assert all(h.get(h.context(entry)+610,1)==1 for entry in (1,2))
        # Message-child context during the text hook is deliberately different.
        h.put(c.GLOBALS+166,4,2);h.events=[];h.invoke_filter(b'#',1)
        assert h.events==[('substitution',[b'1'])]
        h.events=[];h.invoke_filter(b'#',2)
        assert h.events==[('substitution',[b'3'])]
        for size in (38,882):
            h=MessageHost(compiled);h.event(1);h.fail_alloc=size;h.event(8)
            assert h.get(h.slot())==0
            before=len(h.events);h.event(6);h.event(10);assert len(h.events)==before
        h=MessageHost(compiled);h.put(c.GLOBALS,12)
        for event in range(1,17):h.event(event)
        assert not h.events
        h=MessageHost(compiled);h.setup();h.event(6)
        for locks in ((False,False),(True,False),(False,True),(True,True)):
            outer=h.get(h.slot());inner=h.get(h.state())
            h.locked[outer],h.locked[inner]=locks;h.events=[]
            h.invoke_filter(b'numMESSAGES')
            assert (h.locked[outer],h.locked[inner])==locks
        h=MessageHost(compiled);h.setup();h.event(6);h.events=[]
        h.put(h.user()+2769,1,1);h.invoke_filter(b'SUBJECT')
        assert h.events==[('forward',[])]
    for compiled in (False,True):
        # The enclosing directory context is caller-local and survives exit.
        h=MessageHost(compiled);h.setup();h.event(8,1)
        for entry in (1,2):
            h.put(h.user(entry)+3736,0x123400+entry);h.event(6,entry)
            assert h.get(h.user(entry)+3736)==h.get(h.state(entry))
        for entry in (1,2):
            h.setstage(100,entry);h.event(6,entry)
            assert h.get(h.user(entry)+3736)==0x123400+entry
            assert h.get(h.user(entry)+2718)==c.CALLBACK+0x3fe
            assert h.context_stacks[h.user(entry)]==[]
        # Disconnect frees the exact original ownership set, leaving text alone.
        h=MessageHost(compiled);h.setup();outer=h.get(h.slot());inner=h.get(h.state())
        index=h.handle(bytes(4));scratch=h.handle(bytes(4));body=h.handle(b'Body')
        h.put(h.context()+592,index);h.put(h.context()+294,body);h.put(h.state()+28,scratch)
        h.disposed=[];h.event(10)
        assert h.disposed==[index,scratch,inner,outer] and h.get(h.slot())==outer
    for selected in (0,10,20,99):
        def reindex(h):
            h.event(6);h.event(6);ctx=h.context();h.put(ctx+600,selected)
            h.event(6)
        compare(reindex);count+=1
        values=[]
        for compiled in (False,True):
            h=MessageHost(compiled);h.setup();h.event(6);h.event(6)
            h.put(h.context()+600,selected);h.put(c.GLOBALS+166,4,2)
            h.invoke_rebuild();values.append(h.snapshot())
        assert values[0]==values[1],values
        count+=1
    for answer in (0,1,128,255):
        values=[]
        for compiled in (False,True):
            h=MessageHost(compiled);h.setup();h.event(6);h.numeric=answer;h.events=[]
            h.invoke_filter(b'IF # > 2');values.append((h.events,h.conditions))
        assert values[0]==values[1],(answer,values)
        count+=1
    for key in (b'IF NUMMESSAGES = 2',b'IF TONUM = 2',b'IF FROMNUM = 2',b'IF NUM = 2',b'IF # = 2'):
        values=[]
        for compiled in (False,True):
            h=MessageHost(compiled);h.setup();h.event(6);h.numeric=False;h.events=[]
            h.invoke_filter(key);values.append((h.events,h.conditions,h.get(h.user()+2769,1)))
        assert values[0]==values[1],(key,values);count+=1
    for compiled in (False,True):
        h=MessageHost(compiled);h.setup()
        for _ in range(4):h.event(6)
        h.put(h.user()+1708,1,2)
        alternate=h.handle(bytes(38));h.put(h.slot(module=4),alternate)
        h.mutations['linkbykeyword']=lambda h:h.put(c.GLOBALS+166,4,2)
        h.event(6)
        assert h.lock_events[-1]==(0xa02a,alternate),'Final unlock must re-read current module ID'
    for answer in (0,-1):
        def relink(h):
            for _ in range(4):h.event(6)
            h.put(h.user()+1708,1,2);h.link_answer=answer
            h.mutations['linkbykeyword']=lambda h:h.put(h.user()+1708,2,2)
            h.event(6)
        compare(relink);count+=1
    # Signed word displacement wraps independently for each command field.
    # Provide distinct bytes before/after the resource so widening the address
    # cannot accidentally pass because both destinations contain zeros.
    for n in (62,63,64):
        values=[]
        for compiled in (False,True):
            h=MessageHost(compiled)
            original=h.resources[b'MPRF',0]
            data=bytearray(280+n*518);data[:280]=original.data[:280]
            h.resources=dict(h.resources);h.resources[b'MPRF',0]=replace(original,data=bytes(data))
            h.setup();base=h.get(h.resource_handles[b'MPRF',0])
            for i in range(1,n+1):
                for field in (0,1,258,514,515,516):
                    offset=(280+(i-1)*518+field+32768)%65536-32768
                    if field==258:h.string(base+offset,b'QUIT')
                    elif field==514:h.put(base+offset,1,1)
            for _ in range(4):h.event(6)
            h.put(h.user()+1708,n,2);h.event(6)
            values.append(h.snapshot())
        assert values[0]==values[1],('word-displacement',n,values)
        count+=1
    for unit,name in [('MessageBase','Message Base'),('MessageBaseMail','Message Base (MAIL)')]:
        original=c.read_fork(c.apple_double_fork(next((ROOT/'extracted/PA-BBSv1.0b4d6').rglob(name+'.rsrc')).read_bytes()))
        built=c.package(ROOT/'cross-build/out'/unit.lower()/(unit+'.bin'))[1]
        assert {k:v for k,v in original.items() if k!=(b'XTRN',42)}=={k:v for k,v in built.items() if k!=(b'XTRN',42)}
    print(f'MessageBase {count} runtime/filter original/rebuilt comparisons pass')
    print('Allocation failures, two callers, nested parent callbacks, maintenance, existing locks, invalid-host dispatch and exact non-code resources pass')

if __name__=='__main__':validate()
