"""Execute original Prod and rebuilt navigation/login entries under equal host state."""
from pathlib import Path
import sys
from struct import pack
from datetime import datetime,timedelta
ROOT=Path(__file__).resolve().parents[2]
sys.path[:0]=[str(ROOT/'cross-build/out/test-deps'),str(Path(__file__).parent)]
import check_modules as c
MAP={'Quit':'Quit','Disconnect':'Disconnect','Defaults':'Defaults','NewUser':'New User','Login':'Login','LogInChain':'LoginChain','ModulePrefs':' Module Prefs'}
class Host(c.Host):
 def __init__(self,name,compiled):
  source=next((ROOT/'extracted/PA-BBSv1.0b4d6').rglob(MAP[name]+'.rsrc'))
  fork=c.package(ROOT/'cross-build/out'/name.lower()/(name+'.bin'))[1] if compiled else c.read_fork(c.apple_double_fork(source.read_bytes()))
  specs=c.specifications()[0].copy()
  specs[0xA4//4]=('inputnumber',['string','string','longint','longint','boolean','boolean'],'')
  specs[0x414//4]=('findmodulebytype',['ostype','pointer'],'boolean')
  super().__init__(fork[b'XTRN',42].data,fork,specs)
  self.put(c.GLOBALS,0x0100b002)
  self.users=[self.reserve(4096) for _ in range(2)]
  self.put(c.GLOBALS+30,self.handle(b''.join(pack('>I',self.handle_at(u))for u in self.users)))
  self.put(c.GLOBALS+166,2,2);self.put(c.GLOBALS+172,1,2)
  self.put(c.GLOBALS+4,self.handle(bytes(2048)))
  self.put(c.GLOBALS+76,3,2);self.put(c.GLOBALS+80,456)
  for slot in self.specs:self.put(c.GLOBALS+274+slot*4,c.CALLBACK+slot*2)
  self.private=[]
  for u in self.users:
   h=self.handle(bytes(16));self.put(u+856,h);self.private.append(self.get(h)+4)
   self.put(u+524,80,2);self.put(u+526,24,2)
  self.disposals=[];self.answers={};self.memory=[];self.destination=True;self.keys=[b"NEWS",b"WHOSON"];self.reentry={};self.relay=False
 def trap(self,op):
  sp=self.cpu.reg_read(c.SP);a0=self.cpu.reg_read(c.A0)
  if op==0xa9ee and self.get(sp,2)==1:
   try:value=int(self.pstring(a0))
   except ValueError:value=0
   self.cpu.reg_write(c.D0,value&0xffffffff);self.cpu.reg_write(c.SP,sp+2);return
  if op==0xa9c7:
   year,month,day,hour,minute,second=[self.get(a0+i*2,2) for i in range(6)]
   assert year>=1 and 1<=month<=12 and 1<=day<=31,(year,month,day)
   value=int(((datetime(year,month,1)+timedelta(days=day-1,hours=hour,minutes=minute,seconds=second))-datetime(1904,1,1)).total_seconds())
   self.cpu.reg_write(c.D0,value&0xffffffff);return
  if op==0xa86b:
   self.put(sp+4,self.get(sp+2,2),2);self.cpu.reg_write(c.SP,sp+4);return
  if op==0xa858:
   self.put(sp+8,self.get(sp)&self.get(sp+4));self.cpu.reg_write(c.SP,sp+8);return
  if op==0xa85c:
   n=self.get(sp,2);value=self.get(sp+2);n=n if n<32768 else n-65536
   self.put(sp+6,value<<n if n>=0 else value>>(-n));self.cpu.reg_write(c.SP,sp+6);return
  if op in (0xa029,0xa02a):self.memory.append((op,self.cpu.reg_read(c.A0)))
  if op==0xa023:self.disposals.append(bool(self.cpu.reg_read(c.A0)))
  super().trap(op)
 def callback(self,slot):
  if slot==0x414//4:
   sp=self.cpu.reg_read(c.SP);p=sp+4
   self.events.append(('findmodulebytype',[self.get(p+4)]))
   if self.destination:self.put(self.get(p),7,2)
   self.put(p+8,int(self.destination)<<8,2);self.cpu.reg_write(c.SP,p+8);self.cpu.reg_write(c.PC,self.get(sp));return
  if self.specs[slot][0]=='sendtomodulebyid' and self.get(self.cpu.reg_read(c.SP)+14)==int.from_bytes(b'SEND','big'):
   p=self.cpu.reg_read(c.SP)+4;packet=self.get(p+6)
   defined=(self.get(packet),self.pstring(packet+4),self.get(packet+66,1),self.pstring(packet+68),self.get(packet+120,1),self.get(packet+128,1),self.get(packet+129,1))
   super().callback(slot);self.events[-1][1][1]=defined;return
  name=self.specs[slot][0];p=self.cpu.reg_read(c.SP)+4
  if name=='gettotalresindex':self.answers[name]=len(self.keys)
  if name=='getkeyres':
   index=self.get(p+4,2);self.string(self.get(p),self.keys[index-1] if 1<=index<=len(self.keys) else b'')
  if name=='finduser' and self.answers.get(name,0):
   target=self.get(p);self.cpu.mem_write(target,bytes(554));self.put(target,222)
   self.string(target+4,b'Found User');self.string(target+88,b'password')
  super().callback(slot)
  if name in self.answers:
   value=self.answers[name];kind=self.specs[slot][2];ret=self.cpu.reg_read(c.SP)
   self.put(ret,value,1 if kind=='boolean' else 2 if kind in ('integer','oserr') else 4)
  if name in self.reentry:self.reentry[name](self)
 def event(self,event=6,caller=0):
  self.put(c.GLOBALS+152,event,2);self.put(c.GLOBALS+172,caller+1,2);self.invoke()
 def stage(self,stage,handle=False,caller=0):
  if handle:self.put(self.private[caller],self.handle(pack('>h',stage)+bytes(30)))
  else:self.put(self.private[caller],stage)
 def observed(self):
  states=[]
  for u,slot in zip(self.users,self.private):
   v=self.get(slot);states.append((bytes(self.cpu.mem_read(u+290,554)),self.pstring(u+2110),bytes(self.cpu.mem_read(self.get(v),self.sizes[v]))if v in self.sizes else v))
  return self.events,states,self.disposals,self.memory,tuple(bytes(self.cpu.mem_read(u+844,64)) for u in self.users),tuple(bytes(self.cpu.mem_read(self.get(self.get(u+856)),16)) for u in self.users)

def compare(name,action):
 outputs=[]
 for compiled in (False,True):
  h=Host(name,compiled);action(h);outputs.append(h.observed())
 assert outputs[0]==outputs[1],(name,outputs[0][0],outputs[1][0],[(i,a,b) for i,(a,b) in enumerate(zip(outputs[0][1][0][0],outputs[1][1][0][0])) if a!=b],outputs[0][1][0][2],outputs[1][1][0][2])

def validate():
 count=0
 for name in ('Quit','Disconnect','Defaults','NewUser','Login'):
  for event in (0,1,2,3,4,5,7,9,11,12,65535):
   compare(name,lambda h,e=event:h.event(e));count+=1
 for caller in (0,1):
  compare('Quit',lambda h,c=caller:h.event(caller=c));count+=1
  for phase in (0,1,2,3):
   for text in (b'',b'Y',b'N',b'y',b'YES'):
    def go(h):
     h.stage(phase,caller=caller);h.string(h.users[caller]+2110,text);h.event(caller=caller)
    compare('Disconnect',go);count+=1
 for phase in (5,6,7,8,9,10,11,12):
  for text in (b'',b'NEW',b'new',b'x'):
   def go(h):
    h.stage(phase,True);h.string(h.users[0]+2110,text);h.event()
   compare('Login',go);count+=1
 for name,phases in (('Defaults',(1,3,5,6,7,8,20,21,30,31,40,41,42,43,44,45,46,1000)),('NewUser',tuple(range(0,41))+(50,51))):
  for phase in phases:
   for text in (b'',b'Y',b'N',b'Q',b'12',b'ab',b'password'):
    def go(h):
     h.stage(phase,True);h.string(h.users[0]+2110,text)
     if name=='NewUser':
      state=h.get(h.get(h.private[0]));h.cpu.mem_write(state+4,pack('>7h',2000,1,1,0,0,0,1))
     h.event()
    if name=='NewUser' and phase in (27,29,31) and text not in (b'',b'12'):continue
    compare(name,go);count+=1
 for caller in (0,1):
  for phase in (7,9):
   for allow in (0,1,2,255):
    for security,required,flag,bits in ((0,0,0,0),(10,20,0,0),(20,10,1,0),(20,10,1,1),(20,10,8,128),(20,10,8,1)):
     def go(h):
      h.stage(phase,True,caller);u=h.users[caller];h.string(u+2110,b'NEW')
      prefs=h.handle(bytes(1400));p=h.get(prefs);h.put(p+264,required,2);h.put(p+266,flag,2);h.put(p+268,allow,1)
      port=h.handle(bytes(64));h.put(h.get(port)+6,prefs);h.put(u+3818,port)
      h.put(u+510,security,2);h.put(u+512,bits,1);h.event(caller=caller)
     compare('Login',go);count+=1
 for name in ('Defaults','NewUser','Login'):
  def life(h):
   for caller in (0,1):
    h.event(8,caller);assert h.get(h.private[caller]) in h.sizes
    h.event(6,caller);h.event(10,caller)
   assert len(h.disposals)==2
  compare(name,life);count+=1
 for found in (0,1):
  for link in (0,-1):
   def credentials(h):
    h.answers.update(finduser=found,link=link)
    h.event(8);h.event();assert h.get(h.get(h.get(h.private[0])),2)==6
    h.event();h.string(h.users[0]+2110,b'Found User');h.event()
    if found:
     assert h.get(h.get(h.get(h.private[0])),2)==8
     h.string(h.users[0]+2110,b'password');h.event();h.event()
     assert ('link',[1,0]) in h.events
   compare('Login',credentials);count+=1
 for found in (False,True):
  def send(h):
   h.destination=found;h.stage(38,True);h.event()
   assert any(n=='sendtomodulebyid' for n,a in h.events)==found
   assert h.get(h.get(h.get(h.private[0])),2)==40
  compare('NewUser',send);count+=1
 for caller in (0,1):
  for access in (0,1):
   for link in (0,-1):
    for final in (0,-1):
     def chain(h):
      h.answers.update(hasaccess=access,linkbykeyword=link,link=final)
      for _ in range(5):h.event(caller=caller)
      assert any(n=='linkbykeyword' for n,a in h.events)==bool(access)
      assert any(n=='disconnect' for n,a in h.events)==bool(final)
     compare('LogInChain',chain);count+=1
 for caller in (0,1):
  for kind in (b'HEY!',b'NOPE'):
   def relay(h):
    u=h.users[caller];h.put(u+902,2,2)
    h.put(c.GLOBALS+162,int.from_bytes(kind,'big'));h.put(c.GLOBALS+154,123);h.put(c.GLOBALS+158,456)
    h.reentry['popmodule']=lambda q:q.put(u+902,5,2)
    h.event(12,caller)
    if kind==b'HEY!':
     assert h.events==[('popmodule',[]),('pushmodule',[]),('sendtomodulebyid',[int.from_bytes(kind,'big'),123,456,5])],h.events
     assert h.get(u+902,2)==2
    else:assert not h.events
   compare('LogInChain',relay);count+=1
 for name,phase in (('Login',10),('NewUser',40),('Defaults',1000)):
  for target in (1,3):
   def mutate(h):
    h.stage(phase,True);h.reentry['popmodule']=lambda q:q.put(c.GLOBALS+166,target,2)
    h.reentry['disconnect']=lambda q:q.put(c.GLOBALS+166,target,2)
    h.event()
   compare(name,mutate);count+=1
 print('PASS',count,'original/rebuilt runtime cases')
if __name__=='__main__':validate()
