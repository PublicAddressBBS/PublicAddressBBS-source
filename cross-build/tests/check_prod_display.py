"""Execute original production display modules and the compiled Pascal equivalents."""
from pathlib import Path
from struct import pack
import sys
ROOT=Path(__file__).resolve().parents[2]
sys.path[:0]=[str(ROOT/'cross-build/out/test-deps'),str(Path(__file__).parent)]
import check_modules as c
NAMES={'Pause':'Pause','TodayLog':'Show Today Log','YesterdayLog':'Show Yesterday Log',
 'ShowStats':'ShowStats','Notices':'Notices','UsersOnline':'OnlineUsers',
 'SysOpChat':'SysOpChat','PageSysop':'PageSysop','ShowFile':'ShowText'}
SPECS=c.specifications()[0]|{
 0x270//4:('age',['longint'],'integer'),0x410//4:('startrepeating',[],''),0x368//4:('defaultansi',['pointer'],''),
 0x408//4:('exitsysopchat',[],''),0x40c//4:('edittextfile',['string','integer','longint'],'')}
class DisplayHost(c.Host):
 def __init__(self,unit,compiled,entry=1):
  path=next((ROOT/'extracted/PA-BBSv1.0b4d6').rglob(NAMES[unit]+'.rsrc'))
  original=c.read_fork(c.apple_double_fork(path.read_bytes()))
  fork=c.package(ROOT/'cross-build/out'/unit.lower()/(unit+'.bin'))[1] if compiled else original
  super().__init__(fork[b'XTRN',42].data,fork,SPECS)
  self.unit=unit;self.users=[self.reserve(4096) for _ in range(3)]
  self.put(c.GLOBALS,0x0100b002);self.put(c.GLOBALS+30,self.handle(b''.join(pack('>I',self.handle_at(u)) for u in self.users)))
  self.put(c.GLOBALS+28,3,2);self.put(c.GLOBALS+172,entry,2);self.put(c.GLOBALS+166,2,2)
  self.put(c.GLOBALS+4,self.handle(bytes(256)));self.put(c.GLOBALS+76,7,2)
  self.put(c.GLOBALS+88,1234);self.put(c.GLOBALS+100,123)
  modules=[]
  for i in range(6):
   p=self.reserve(256);self.string(p+4,('Module%d'%i).encode());modules.append(self.handle_at(p))
  self.put(c.GLOBALS+42,self.handle(b''.join(pack('>I',h) for h in modules)))
  self.put(c.GLOBALS+46,self.handle(b''.join(bytes([3])+b'Mod'+bytes(28) for _ in range(6))))
  self.put(c.GLOBALS+146,self.handle(b''.join(bytes([4])+b'Flag'+bytes(251) for _ in range(48))))
  for i,u in enumerate(self.users):
   self.put(u+856,self.handle(bytes(32)));self.put(u+290,i+1);self.string(u+294,('Caller%d'%i).encode())
   self.put(u+902,2,2);self.put(u+898,1,1);self.put(u+524,80,2);self.put(u+526,24,2)
   self.put(u+3694,0x65000+i*256);self.put(u+508,1,1)
  for slot in SPECS:self.put(c.GLOBALS+274+slot*4,c.CALLBACK+slot*2)
  self.answer={};self.notices=[];self.memory=[];self.fail_alloc=False;self.route=False
  self.context_change=None;self.paths={};self.pathroot=b'Disk:BBS:'
 @property
 def user(self):return self.users[self.get(c.GLOBALS+172,2)-1]
 @property
 def slot(self):return self.get(self.get(self.user+856))+4*(self.get(c.GLOBALS+166,2)-1)
 def event(self,event):self.put(c.GLOBALS+152,event,2);self.invoke()
 def trap(self,op):
  if op==0xa322 and self.fail_alloc:self.cpu.reg_write(c.A0,0);self.cpu.reg_write(c.D0,0xffffff94);return
  if op in (0xa023,0xa029,0xa02a):self.memory.append((op,self.cpu.reg_read(c.A0)))
  if op==0xa9c8:
   sp=self.cpu.reg_read(c.SP);self.events.append(('beep',[self.get(sp,2)]));self.cpu.reg_write(c.SP,sp+2);return
  if op==0xa9ed and self.get(self.cpu.reg_read(c.SP),2)==0:
   sp=self.cpu.reg_read(c.SP);self.events.append(('date',[self.get(sp+8)]))
  super().trap(op)
 def callback(self,slot):
  name,types,result=SPECS[slot];sp=self.cpu.reg_read(c.SP);p=sp+4;args=[]
  for typ in reversed(types):
   w=2 if typ in ('integer','oserr','boolean','byte','char','wraptype','ansichar','mytimerec','traptype') else 4
   args.insert(0,self.get(p,w));p+=w
  if name=='readnextnotice':
   answer=bool(self.notices)
   if answer:self.string(args[2],self.notices.pop(0));self.put(args[1],self.get(args[1])+1)
  else:answer=self.answer.get(name,0)
  if name=='pathNameFromDirID'.lower():self.string(args[2],self.pathroot)
  if name=='maketimestring':self.string(args[2],str(args[0]).encode()+b' ticks')
  super().callback(slot)
  if result:self.put(p,int(answer)<<(8 if result=='boolean' else 0),2 if result in ('boolean','integer','oserr') else 4)
  if name=='startrepeating':
   self.put(self.user+2728,2,1);self.put(self.user+3678,self.get(self.user+528,1),1)
   self.put(self.user+3680,0,1);self.put(self.user+3679,1,1)
  if name=='exitsysopchat':self.put(self.user+2727,0,1)
  if name=='popmodule' and self.route:self.put(self.user+902,4,2)
  if name=='popmodule' and self.context_change:self.put(c.GLOBALS+166,self.context_change,2)
 def observed(self):
  self.private_state=tuple((h,bytes(self.cpu.mem_read(self.get(h),self.sizes[h]))) for u in self.users for h in [self.get(self.get(self.get(u+856))+4)] if h in self.sizes)
  return self.events,self.memory,tuple(bytes(self.cpu.mem_read(u,4096)) for u in self.users),tuple(bytes(self.cpu.mem_read(self.get(self.get(u+856)),32)) for u in self.users),self.private_state
def pair(unit,action,**kw):
 out=[]
 for compiled in (False,True):
  h=DisplayHost(unit,compiled,**kw);action(h);out.append(h.observed())
 assert out[0]==out[1],(unit,out[0][:2],out[1][:2],[(i,a[:20],b[:20]) for i,(a,b) in enumerate(zip(out[0][2],out[1][2])) if a!=b])
 return out[0]
def run():
 count=0
 for unit in NAMES:
  if not (ROOT/'cross-build/out'/unit.lower()/(unit+'.bin')).exists():continue
  for event in (0,2,3,4,7,9,13):pair(unit,lambda h,e=event:h.event(e));count+=1
 for entry in (1,3):
  for value in (-1,0,1,25):
   pair('Pause',lambda h,v=value:(h.put(h.user+3686,v,2),h.event(6)),entry=entry);count+=1
  for unit in ('TodayLog','YesterdayLog'):
   for exists in (0,1):
    pair(unit,lambda h,e=exists:(h.answer.update(fileexists=e),h.event(6)),entry=entry);count+=1
  for phase in (0,1,2,3):
   def chat(h):
    h.put(h.slot,phase);h.put(h.user+1699,0x7f,1);h.string(h.user+2366,b'continuation');h.event(6)
   pair('SysOpChat',chat,entry=entry);count+=1
  for flag in (0,1,255):
   pair('SysOpChat',lambda h,v=flag:(h.put(h.user+2727,v,1),h.event(11)),entry=entry);count+=1
  for kind in (b'HEY!',b'NOPE'):
   for unit in ('UsersOnline','ShowFile'):
    def relay(h):
     h.route=True;h.put(c.GLOBALS+162,int.from_bytes(kind,'big'));h.put(c.GLOBALS+154,123);h.put(c.GLOBALS+158,456);h.event(12)
    pair(unit,relay,entry=entry);count+=1
  for width in (40,70,80,132):
   pair('UsersOnline',lambda h,w=width:(h.put(h.user+524,w,2),h.answer.update(age=47),h.event(6)),entry=entry);count+=1
  for tail in (b'X',b'Z'):
   def short_tail(h):
    h.cpu.mem_write(h.user+2110,tail*256);h.cpu.mem_write(h.user+2366,b'Y'*256)
    h.string(h.user+2110,b'priorlonginput');h.string(h.user+2366,b'short')
    h.put(h.slot,2);h.event(6)
    assert h.pstring(h.user+2110)==b'short'
    assert h.get(h.user+2116,1)==ord('l')
   pair('SysOpChat',short_tail,entry=entry);count+=1
  for calls in (0,1,23):
   def stats(h):h.put(h.user+564,calls,2);h.put(h.user+584,12345);h.put(h.user+512,0x81,1);h.event(6)
   pair('ShowStats',stats,entry=entry);count+=1
  for notices in ([],[b'First'],[b'First',b'Second']):
   def notice(h):
    h.event(8);h.notices=list(notices);h.event(6)
    for _ in range(len(notices)+1):h.event(6)
    h.event(10)
   pair('Notices',notice,entry=entry);count+=1
 for entry in (1,3):
  for alloc in (False,True):
   def allocation(h):h.fail_alloc=alloc;h.event(8);h.event(6);h.event(10)
   pair('Notices',allocation,entry=entry);count+=1
  for abort in (0,1,128,255):
   for phase in (0,1,2):
    def aborting(h):
     h.event(8);h.put(h.get(h.get(h.slot)),phase,2);h.put(h.user+3680,abort,1);h.event(6)
    pair('Notices',aborting,entry=entry);count+=1
  for phase in (0,1,2,3):
   for paging in (0,1,128):
    for available in (0,1):
     for text in (b'',b'Please help'):
      def page(h):
       h.put(h.slot,phase);h.put(h.user+899,paging,1)
       h.put(h.get(h.get(c.GLOBALS+4))+152,available,1)
       h.string(h.user+2110,text);h.event(6)
      pair('PageSysop',page,entry=entry);count+=1
 for unit in ('Notices','SysOpChat','PageSysop','ShowStats','UsersOnline'):
  def multicaller(h):
   if unit=='Notices':
    h.event(8);h.event(6);h.put(c.GLOBALS+172,3,2);h.event(8);h.event(6)
    h.notices=[b'Other'];h.event(6);h.put(c.GLOBALS+172,1,2);h.event(6)
   else:
    h.event(6);h.put(c.GLOBALS+172,3,2);h.event(6);h.put(c.GLOBALS+172,1,2);h.event(6)
  pair(unit,multicaller);count+=1
 def changing_module(h):
  h.event(8);h.event(6);h.context_change=3;h.event(6)
 pair('Notices',changing_module);count+=1
 for unit in NAMES:
  pair(unit,lambda h:(h.put(c.GLOBALS,12),h.event(6)));count+=1
 print('PASS',count,'production display comparisons')
if __name__=='__main__':run()
