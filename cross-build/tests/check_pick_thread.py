"""Execute original and rebuilt PickThread under identical production ABI contexts."""
from pathlib import Path
from struct import pack
import sys
ROOT=Path(__file__).resolve().parents[2]
sys.path[:0]=[str(ROOT/'cross-build/out/test-deps'),str(Path(__file__).parent)]
import check_modules as c

class ThreadHost(c.Host):
 def __init__(self,compiled=False,name='PickThread'):
  self.original=c.read_fork(c.apple_double_fork(next((ROOT/'extracted/PA-BBSv1.0b4d6').rglob(name+'.rsrc')).read_bytes()))
  fork=c.package(ROOT/'cross-build/out'/name.lower()/(name+'.bin'))[1] if compiled else self.original
  specs=c.specifications()[0]|{0xa4//4:('inputnumber',['string','string','longint','longint','boolean','boolean'],''),0x410//4:('startrepeating',[],''),0x1fe:('rebuild',['pointer'],'')}
  super().__init__(fork[b'XTRN',42].data,fork,specs)
  assert {k:v for k,v in fork.items() if k!=(b'XTRN',42)}=={k:v for k,v in self.original.items() if k!=(b'XTRN',42)}
  self.name=name;self.users=[self.reserve(10000) for _ in range(2)]
  self.put(c.GLOBALS,0x0100b002);self.put(c.GLOBALS+166,3,2);self.put(c.GLOBALS+172,1,2)
  self.put(c.GLOBALS+30,self.handle(b''.join(pack('>I',self.handle_at(u)) for u in self.users)))
  self.conf=self.handle(bytes(512));self.put(self.get(self.conf)+66,99)
  self.contexts=[];self.rebuild_index=[11,22,33]
  for u in self.users:
   self.put(u+856,self.handle(bytes(32)));self.put(u+290,23);self.put(u+510,100,2)
   ctx=self.handle(bytes(882));self.put(u+3736,ctx);p=self.get(ctx);self.contexts.append(p)
   self.put(p+4,self.conf);self.put(p+592,self.handle(pack('>3I',11,22,33)))
   self.put(p+596,2);self.put(p+600,22);self.put(p+604,3);self.put(p+60,23)
   self.put(p+614,c.CALLBACK+0x1fe*2)
  for slot in specs:self.put(c.GLOBALS+274+4*slot,c.CALLBACK+2*slot)
  self.memory=[];self.allocations=[];self.fail=False;self.rows=[(7,b'General',0),(8,b'Protected',1)]
  self.answer=1;self.mutations={};self.thread_calls=[]
 @property
 def user(self):return self.users[self.get(c.GLOBALS+172,2)-1]
 @property
 def slot(self):return self.get(self.get(self.user+856))+4*(self.get(c.GLOBALS+166,2)-1)
 @property
 def state(self):return self.get(self.get(self.slot))
 @property
 def context(self):return self.get(self.get(self.user+3736))
 def event(self,n=6):self.put(c.GLOBALS+152,n,2);self.invoke()
 def input(self,s):self.string(self.user+2110,s)
 def phase(self,n):self.put(self.state,n,2)
 def callback(self,slot):
  name=self.specs[slot][0];p=self.cpu.reg_read(c.SP)+4;answer=self.answer
  if name=='indexthreadinfo':
   b=bytearray()
   for id,title,flag in self.rows:
    r=bytearray(96);r[:2]=pack('>H',id);r[2]=len(title);r[3:3+len(title)]=title;r[94]=flag;b+=r
   answer=self.handle(b) if b else 0;self.put(self.get(p),len(self.rows),2)
  if name=='buildmsgnumindex':
   self.put(self.get(p),len(self.rebuild_index));answer=self.handle(b''.join(pack('>I',v) for v in self.rebuild_index)) if self.rebuild_index else 0
  if name=='newthread':
   r=self.get(p);self.thread_calls.append(('new',self.pstring(r+2),self.get(r+94,1)))
   self.put(r,19,2);self.put(r+82,0);self.put(r+86,0);self.put(r+90,3000000000)
  super().callback(slot)
  if name in ('indexthreadinfo','buildmsgnumindex','newthread','togglenopurgethread','toggledeletemsg'):
   self.put(self.cpu.reg_read(c.SP),answer,4 if name in ('indexthreadinfo','buildmsgnumindex') else 1)
  if name in self.mutations:self.mutations[name](self)
 def trap(self,op):
  sp=self.cpu.reg_read(c.SP);a0=self.cpu.reg_read(c.A0);d0=self.cpu.reg_read(c.D0)
  if op in (0xa023,0xa029,0xa02a):self.memory.append((op,a0))
  if op==0xa322:
   self.allocations.append(d0)
   if self.fail:self.cpu.reg_write(c.A0,0);self.cpu.reg_write(c.D0,0xffffff94);return
  if op in (0xa858,0xa85b):
   x,y=self.get(sp),self.get(sp+4);self.put(sp+8,x&y if op==0xa858 else x|y);self.cpu.reg_write(c.SP,sp+8);return
  if op==0xa86b:
   self.put(sp+4,self.get(sp)&65535,2);self.cpu.reg_write(c.SP,sp+4);return
  if op==0xa85c:
   shift=self.get(sp,2);shift=shift-65536 if shift>32767 else shift;x=self.get(sp+2)
   self.put(sp+6,x<<shift if shift>=0 else x>>-shift);self.cpu.reg_write(c.SP,sp+6);return
  if op==0xa9ee and self.get(sp,2)==1:
   self.cpu.reg_write(c.D0,int(self.pstring(a0) or b'0')&0xffffffff);self.cpu.reg_write(c.SP,sp+2);return
  super().trap(op)
 def observed(self):
  states=[]
  for u in self.users:
   slots=self.get(self.get(u+856));ss=bytes(self.cpu.mem_read(slots,32));ctx=self.get(self.get(u+3736))
   states.append((ss,bytes(self.cpu.mem_read(ctx,882)),bytes(self.cpu.mem_read(self.get(self.get(slots+8)),10)) if self.name=='PickThread' and self.get(slots+8) else None))
  return self.events,self.memory,self.allocations,self.thread_calls,states,[bytes(self.cpu.mem_read(p,882)) for p in self.contexts]

def pair(action,name='PickThread'):
 results=[]
 for compiled in (False,True):
  h=ThreadHost(compiled,name);action(h);results.append(h.observed())
 assert results[0]==results[1],next(((i,a,b) for i,(a,b) in enumerate(zip(*results)) if a!=b),results)
 return results[0]

def run():
 count=0
 def start(h):h.event(8);h.event();h.event()
 for phase in list(range(13))+[6666,13,65535]:
  for inp in [b'',b'Q',b'L',b'A',b'D',b'N',b'Y',b'1',b'2']:
   if phase in (4,9,12) and inp not in (b'',b'Q',b'L',b'A',b'D',b'N',b'1',b'2'):continue
   if phase in (9,12) and inp not in (b'',b'Q',b'1',b'2'):continue
   def case(h):
    start(h);h.phase(phase);h.input(inp);h.event()

   try:pair(case)
   except Exception as e:raise RuntimeError((phase,inp)) from e
   count+=1
 for owner in (23,99):
  for sysop in (0,1,2,128,255):
   for nopurge in (0,1,2,128,255):
    for phase in (2,3):
     def flags(h):
      h.rows=[(7,b'Long name'*8,nopurge)];h.put(h.get(h.conf)+66,owner);h.put(h.user+522,sysop,1)
      start(h);h.phase(phase);h.event()
     pair(flags);count+=1
 for sec in (0,100,101,65535):
  for flag in (0,1,8,9,80):
   for bits in (0,255):
    for empty in (False,True):
     def acl(h):
      if empty:h.rows=[]
      h.put(h.get(h.conf)+80,sec,2);h.put(h.get(h.conf)+82,flag,2)
      h.cpu.mem_write(h.user+512,bytes([bits])*10)
      h.event(8);h.event();h.event()
      if not empty:h.phase(3);h.event()
     pair(acl);count+=1
 for success in (0,1,2,255):
  def create(h):start(h);h.phase(7);h.input(b'Thread title');h.answer=success;h.event();h.event()
  pair(create);count+=1
 for abort in (0,1,128,255):
  def listing(h):start(h);h.put(h.user+3680,abort,1);h.event();h.event();h.event()
  pair(listing);count+=1
 for scan in (1,128,255):
  def scanned(h):h.event(8);h.put(h.context+611,scan,1);h.event()
  pair(scanned);count+=1
 def lifecycle(h):start(h);h.event(10)
 pair(lifecycle);count+=1
 def no_state(h):h.event();h.event(10)
 pair(no_state);count+=1
 def allocfail(h):h.fail=True;h.event(8);h.event();h.event(10)
 pair(allocfail);count+=1
 def no_context(h):h.event(8);h.put(h.user+3736,0);h.event();h.event(10)
 pair(no_context);count+=1
 def noop(h):
  for n in set(range(1,33))-{6,8,10}:h.event(n)
  h.put(c.GLOBALS,12)
  for n in (6,8,10):h.event(n)
 pair(noop);count+=1
 def callers(h):
  start(h);h.event();h.put(c.GLOBALS+172,2,2);start(h);h.phase(7);h.input(b'Caller two');h.event()
  h.put(c.GLOBALS+172,1,2);h.event();h.event()
 pair(callers);count+=1
 def reentry(h):
  start(h);h.phase(6666);other=h.handle(bytes(10));h.put(h.slot+4,other)
  h.mutations['popmodule']=lambda x:(x.put(c.GLOBALS+166,4,2),x.put(c.GLOBALS+172,2,2));h.event()
 pair(reentry);count+=1
 for command in (b'1',b'A',b'D',b'N',b'Q'):
  def journey(h):
   start(h);h.event();h.event();h.event();assert h.get(h.state,2)==4
   h.input(command);h.event()
   if command==b'1':
    assert h.get(h.context+618)==7 and h.pstring(h.context+622)==b'General'
   if command==b'A':
    h.event();h.input(b'Created thread');h.event();assert h.get(h.context+618)==19
   if command in (b'D',b'N'):
    h.event();h.input(b'2');h.event()
    if command==b'D':h.input(b'Y');h.event()
    expected='deletethread' if command==b'D' else 'togglenopurgethread'
    assert (expected,[True,8]) in h.events
   h.event()
  pair(journey);count+=1
 print('PickThread:',count,'original/rebuilt cases passed')
if __name__=='__main__':run()
