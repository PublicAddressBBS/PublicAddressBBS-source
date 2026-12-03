"""Original/rebuilt Post and Post Reply execution with per-caller host state."""
from pathlib import Path
from struct import pack
import sys, unicodedata
ROOT=Path(__file__).resolve().parents[2]
sys.path[:0]=[str(ROOT/'cross-build/out/test-deps'),str(ROOT/'cross-build/tests')]
import check_modules as c
from unicorn.m68k_const import UC_M68K_REG_D2 as D2,UC_M68K_REG_A4 as A4

class PostingHost(c.Host):
    def __init__(self,compiled=False,reply=False):
        name='Post Reply' if reply else 'Post';unit='PostReply' if reply else 'Post'
        original=c.read_fork(c.apple_double_fork(next((ROOT/'extracted/PA-BBSv1.0b4d6').rglob(name+'.rsrc')).read_bytes()))
        resources=c.package(ROOT/'cross-build/out'/unit.lower()/(unit+'.bin'))[1] if compiled else original
        specs=c.specifications()[0].copy();specs[0x1ff]=('rebuild',['ptr'],'')
        super().__init__(resources[b'XTRN',42].data,resources,specs)
        self.compiled=compiled;self.reply=reply;self.disposed=[];self.locks=[];self.released=[];self.writes=[];self.compare_calls=[]
        self.users=[self.reserve(10000) for _ in range(2)]
        self.put(c.GLOBALS,0x0100b002);self.put(c.GLOBALS+30,self.handle(b''.join(pack('>I',self.handle_at(u)) for u in self.users)))
        self.prefs=self.handle(bytes(256));self.put(c.GLOBALS+4,self.prefs)
        self.contexts=[];self.context_handles=[];self.confs=[]
        for i,u in enumerate(self.users):
            self.put(u+856,self.handle(bytes(24)));self.put(u+290,i+1);self.string(u+294,[b'First Caller',b'Second Caller'][i]);self.put(u+510,20,2)
            conf=self.handle(bytes(256));ctx=self.handle(bytes(882));self.context_handles.append(ctx);self.contexts.append(self.get(ctx));self.confs.append(conf)
            self.put(u+3736,ctx);self.put(self.get(ctx)+4,conf);self.put(self.get(ctx)+596,2);self.put(self.get(ctx)+604,3)
            self.put(self.get(ctx)+618,42);self.put(self.get(ctx)+614,c.CALLBACK+0x3fe)
            self.put(self.get(ctx)+0,2);self.string(self.get(ctx)+8,b'Original title');self.put(self.get(ctx)+60,77);self.string(self.get(ctx)+64,b'Original author')
        self.put(c.GLOBALS+166,3,2);self.put(c.GLOBALS+172,1,2)
        for slot in specs:self.put(c.GLOBALS+274+slot*4,c.CALLBACK+slot*2)
        self.security=self.handle(bytes(50));self.sec_answer=self.security
        self.found=True;self.found_name=b'Canonical';self.found_num=25;self.link_answer=0;self.write_answer=1
        self.mutations={};self.nextpc=None;self.rebuild_index=[11,22,33]
        self.cpu.reg_write(A4,0x70000)
        if not compiled:self.address=c.CODE+(0x290 if reply else 0x204)
    def user(self):return self.users[self.get(c.GLOBALS+172,2)-1]
    def ctx(self):return self.get(self.get(self.user()+3736))
    def stage(self,n=None,entry=None,module=3):
        u=self.users[entry-1] if entry else self.user();p=self.get(self.get(u+856))+4*(module-1)
        if n is not None:self.put(p,n)
        return self.get(p)
    def event(self,event=6,entry=1):
        self.put(c.GLOBALS+152,event,2);self.put(c.GLOBALS+172,entry,2)
        if not self.compiled:self.cpu.reg_write(D2,0x60000)
        self.invoke()
    def callback(self,slot):
        name=self.specs[slot][0];sp=self.cpu.reg_read(c.SP);p=sp+4
        if name in ('finduser','finduserbynum'):
            target=self.get(p)
            self.put(target,self.found_num);self.string(target+4,self.found_name)
        if name=='buildmsgnumindex':
            self.put(self.get(p),len(self.rebuild_index));built=self.handle(b''.join(pack('>I',v) for v in self.rebuild_index)) if self.rebuild_index else 0
        if name=='writemsg':
            self.writes.append((bytes(self.cpu.mem_read(self.get(p),286)),bytes(self.cpu.mem_read(self.get(self.get(p+4)),self.sizes[self.get(p+4)]))))
        if name=='rebuild':assert self.get(p)==c.GLOBALS
        super().callback(slot);ret=self.cpu.reg_read(c.SP)
        if name in ('finduser','finduserbynum'):self.put(ret,int(self.found),1)
        if name=='getsecurity':self.put(ret,self.sec_answer)
        if name=='buildmsgnumindex':self.put(ret,built)
        if name=='link':self.put(ret,self.link_answer,2)
        if name=='writemsg':self.put(ret,self.write_answer,1)
        if name=='givecredits':
            amount=self.get(p+4);number=self.get(p)
            for u in self.users:
                if self.get(u+290)==number:self.put(u+518,self.get(u+518)+amount)
        if name in self.mutations:self.mutations[name](self)
    def instruction(self,cpu,address,size,unused):
        self.nextpc=None
        super().instruction(cpu,address,size,unused)
        if self.nextpc is not None:cpu.reg_write(c.PC,self.nextpc)
    def trap(self,op):
        sp=self.cpu.reg_read(c.SP);a0=self.cpu.reg_read(c.A0)
        if op in (0xa858,0xa85b):
            x,y=self.get(sp),self.get(sp+4);self.put(sp+8,x&y if op==0xa858 else x|y);self.cpu.reg_write(c.SP,sp+8);return
        if op==0xa85c:
            shift=self.get(sp,2);shift=shift-65536 if shift>32767 else shift;x=self.get(sp+2)
            self.put(sp+6,x<<shift if shift>=0 else x>>-shift);self.cpu.reg_write(c.SP,sp+6);return
        if op in (0xa029,0xa02a):self.locks.append((op,a0))
        if op==0xa023:self.disposed.append(a0)
        if op==0xa9a3:self.released.append(self.get(sp))
        if op in (0xa9ed,0xaded):
            start=sp+(4 if op==0xaded else 0)
            if self.get(start,2)==10:
                nb=self.get(start+2,2);na=self.get(start+4,2);pb=self.get(start+6);pa=self.get(start+10)
                a=bytes(self.cpu.mem_read(pa,na));b=bytes(self.cpu.mem_read(pb,nb));self.compare_calls.append((a,b))
                # Roman international comparison models case and accent folding;
                # both binaries must issue identical pointer/length calls.
                def fold(x):return ''.join(z for z in unicodedata.normalize('NFD',x.decode('mac_roman').casefold()) if not unicodedata.combining(z))
                result=(fold(a)>fold(b))-(fold(a)<fold(b));self.put(start+14,result,2)
                self.cpu.reg_write(c.SP,start+14)
                if op==0xaded:self.nextpc=self.get(sp)
                return
        super().trap(op)
    def snapshot(self):
        ctx=[]
        for u in self.users:
            p=self.get(self.get(u+3736));data=bytearray(self.cpu.mem_read(p,882));
            ctx.append((bytes(data),bytes(self.cpu.mem_read(self.get(self.get(u+856)),24)),self.pstring(u+2110),self.get(u+2738),self.get(u+518)))
        return self.events,ctx,self.writes,self.get(self.get(self.prefs)+86,2),self.disposed,self.locks,self.released,self.compare_calls,[bytes(self.cpu.mem_read(p,882)) for p in self.contexts]

def compare(label,action,reply=False):
    vals=[]
    for compiled in (False,True):
        h=PostingHost(compiled,reply);action(h);vals.append(h.snapshot())
    if vals[0]!=vals[1]:
        for i,(a,b) in enumerate(zip(*vals)):
            if a!=b:print(label,'DIFFERENCE',i,repr(a),repr(b))
        raise AssertionError(label)

def validate():
    total=0
    def run(label,action,reply=False):
        nonlocal total
        compare(label,action,reply);total+=1
    for reply in (False,True):
        for event in (0,1,2,3,4,5,7,8,9,10,11,12,100):run('noop'+str((reply,event)),lambda h:h.event(event),reply)
        def bad(h):h.put(c.GLOBALS,0);h.event()
        run('bad-signature',bad,reply)
    for sec in (0,20,21,32767):
        for flag in (0,1,8,48):
            for setbit in (0,1):
                def access(h):
                    p=h.get(h.confs[0]);h.put(p+70,sec,2);h.put(p+72,flag,2)
                    bit=(flag-1)&65535;h.put(h.user()+512+bit//8,setbit<<(bit%8),1);h.event()
                run('access'+str((sec,flag,setbit)),access)
    for target in (-1,0,1,25):
        for named in (False,True):
            for found in (False,True):
                def preset(h):
                    h.put(h.ctx()+422,target);h.found=found
                    if named:h.string(h.ctx()+426,b'Preset')
                    h.event()
                run('preset'+str((target,named,found)),preset)
    for inp in (b'',b'Canonical',b'canonical',b'Very Long Unknown Recipient',b'x'*40):
        for found in (False,True):
            for ansi in (0,1,128,255):
                def recipient(h):
                    h.stage(1);h.string(h.user()+2110,inp);h.found=found;h.put(h.user()+523,ansi,1);h.event()
                run('recipient'+str((inp,found,ansi)),recipient)
    for name in (b'A',b'Canonical',b'Very Long Canonical Name'):
        for inp in (b'A',b'AB',b'ABC',b'ABCD'):
            def correction(h):h.stage(1);h.found_name=name;h.string(h.user()+2110,inp);h.event()
            run('correction'+str((name,inp)),correction)
    for title in (b'',b'Title',b'x'*50,b'y'*100):
        def titleprompt(h):h.stage(2);h.string(h.ctx()+298,title);h.event()
        def titleanswer(h):h.stage(3);h.string(h.user()+2110,title);h.event()
        run('titleprompt'+str(title),titleprompt);run('titleanswer'+str(title),titleanswer)
    run('editor-enter',lambda h:(h.stage(4),h.event()))
    run('editor-abort',lambda h:(h.stage(5),h.event()))
    for hassec in (False,True):
        for credits in (0,1,128):
            for allow in (0,1,128):
                for echo in (0,1):
                    for personal in (0,1,128):
                        def finish(h):
                            h.stage(5);h.put(h.user()+2738,h.handle(b'body\r'));h.put(h.ctx(),2999999880)
                            h.sec_answer=h.security if hassec else 0;p=h.get(h.security)
                            h.put(p+42,credits,1);h.put(p+44,17,2);h.put(p+3,personal,1)
                            h.put(h.get(h.confs[0])+38,allow,1);h.put(h.get(h.confs[0])+128,echo,1);h.event()
                        run('editor-finish'+str((hassec,credits,allow,echo,personal)),finish)
    for elapsed in (0,59,60,61,120,3600,0x7fffffff):
        for rate in (-32768,-1,0,1,32767):
            def credit(h):
                h.stage(5);h.put(h.user()+2738,h.handle(b'body'));h.put(h.ctx(),3000000000-elapsed)
                h.put(h.get(h.security)+42,1,1);h.put(h.get(h.security)+44,rate,2);h.event()
            run('credits'+str((elapsed,rate)),credit)
    for answer in (b'',b'Y',b'y',b'N',b'YES'):
        for initial in (0,1,128):
            def anon(h):h.stage(6);h.string(h.user()+2110,answer);h.put(h.ctx()+494,initial,1);h.event()
            run('anonymous'+str((answer,initial)),anon)
    for result in (0,1,128):
        def write(h):
            h.stage(7);h.put(h.user()+2738,h.handle(b'Test body\r'));h.write_answer=result
            h.string(h.ctx()+298,b'Test subject');h.put(h.get(h.prefs)+86,32767,2);h.event();h.event()
        run('write'+str(result),write)
    def exitdraft(h):
        h.stage(8);h.cpu.mem_write(h.ctx()+298,b'\xa5'*286);h.event()
    run('clear-draft',exitdraft)
    for stage in (9,0xffffffff,0x10000):run('invalid-phase'+str(stage),lambda h:(h.stage(stage),h.event()))
    for selected in (-1,0,1,3,4):
        for link in (-1,0,1):
            def reply(h):h.put(h.ctx()+596,selected);h.link_answer=link;h.event()
            run('reply-valid'+str((selected,link)),reply,True)
    for title in (b'',b'R',b'RE',b'Re:',b're: topic',b'RE(topic)',b'Reply',b'rE: topic',b'R\x8e: topic',b'x'*50):
        for anonymous in (0,1,128,255):
            def prefix(h):h.string(h.ctx()+8,title);h.put(h.ctx()+204,anonymous,1);h.event()
            run('reply-prefix'+str((title,anonymous)),prefix,True)
    for reply in (False,True):
        def rebuild(h):
            h.mutations['rebuild']=lambda x:x.put(x.ctx()+596,0);h.event()
        if reply:run('rebuild-selection-change',rebuild,True)
        def contextswitch(h):
            h.stage(8);owner=h.user();old=h.get(owner+3736);new=h.handle(bytes(882))
            def switch(x):x.put(owner+3736,new);x.put(c.GLOBALS+172,2,2);x.put(c.GLOBALS+166,4,2)
            h.mutations['popmodule']=switch
            if reply:h.put(h.ctx()+596,0)
            h.event()
            assert h.locks[-1]==(0xa02a,new)
        run('pop-context-change',contextswitch,reply)
    def multiple(h):
        h.stage(1,entry=1);h.stage(3,entry=2);h.string(h.users[0]+2110,b'canonical');h.string(h.users[1]+2110,b'Second title')
        h.event(entry=1);h.event(entry=2);h.event(entry=1);h.event(entry=2)
    run('interleaved-callers',multiple)
    for anonymous in (False,True):
        def lifecycle(h):
            # Run both callers through the whole asynchronous editor round trip.
            for entry in (1,2):h.event(entry=entry)
            for entry in (2,1):
                h.string(h.users[entry-1]+2110,b'canonical');h.event(entry=entry)
                h.event(entry=entry);h.string(h.users[entry-1]+2110,b'Full cycle title');h.event(entry=entry)
                h.event(entry=entry)
                assert h.stage(entry=entry)==5
            h.put(h.get(h.security)+3,1,1);h.put(h.get(h.security)+42,1,1);h.put(h.get(h.security)+44,10,2)
            h.put(0x20c,3000000120)
            for entry in (1,2):
                h.put(h.get(h.confs[entry-1])+38,int(anonymous),1)
                h.put(h.users[entry-1]+2738,h.handle(b'Composed body '+str(entry).encode()+b'\r'))
                h.event(entry=entry)
                if anonymous:h.string(h.users[entry-1]+2110,b'Y');h.event(entry=entry)
                h.event(entry=entry);h.event(entry=entry)
                assert h.stage(entry=entry)==0 and h.get(h.users[entry-1]+2738)==0
            assert len(h.writes)==2 and len(h.disposed)==2 and h.get(h.get(h.prefs)+86,2)==2
        run('full-two-caller-cycle'+str(anonymous),lifecycle)
    for callback,phase in [('inputstring',0),('finduser',1),('entereditor',4),('writemsg',7)]:
        def reentry(h):
            h.stage(phase);h.string(h.user()+2110,b'canonical')
            if phase==7:h.put(h.user()+2738,h.handle(b'body'))
            h.mutations[callback]=lambda x:(x.put(c.GLOBALS+172,2,2),x.put(c.GLOBALS+166,4,2))
            h.event()
        run('host-context-reentry'+callback,reentry)
    from check_message_navigation import READER,REBUILD
    for index in ([11,22,33],[11,33],[],[33]):
        for physical in (22,33):
            def real_rebuild(h):
                h.cpu.mem_write(0x30000,READER);h.put(h.ctx()+614,REBUILD)
                h.put(h.ctx()+592,h.handle(pack('>3I',11,22,33)))
                h.rebuild_index=index;h.put(h.ctx()+610,128,1);h.put(h.ctx()+600,physical)
                h.event()
                assert h.get(h.ctx()+610,1)==0
                assert any(n=='buildmsgnumindex' for n,_ in h.events)
            run('actual-reader-rebuild'+str((index,physical)),real_rebuild,True)
    print('PASS Post/PostReply',total,'original/rebuilt scenarios')
if __name__=='__main__':validate()
