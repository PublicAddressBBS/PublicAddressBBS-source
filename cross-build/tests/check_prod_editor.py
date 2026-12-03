"""Original/rebuilt Prod Editor execution, including upload and import continuations."""
from pathlib import Path
import sys
sys.path.insert(0,str(Path(__file__).parent))
import check_prod_navigation as n
c=n.c
n.MAP['Editor']='Editor'
class Host(n.Host):
 def __init__(self,compiled):
  super().__init__('Editor',compiled)
  self.specs[0x350//4]=('getcurrentansi',['ptr'],'ansichar')
  self.specs[0x358//4]=('ansidiftostring',['ansichar','ansichar','stringptr','ptr'],'')
  self.specs[0x35c//4]=('fixcolor',['ansichar','string','ptr'],'ansichar')
  self.specs[0x3dc//4]=('wordwrap',['pointer','longint','integer'],'pointer')
  self.specs[0x3e8//4]=('openfile',['string','integer','longint','pointer','integer'],'oserr')
  for u in self.users:self.put(u+3694,self.reserve(512))
  self.file_data=b"uploaded one\r\nuploaded two\r\n";self.file_errors={};self.protocols=[(b"Zmodem",10,1,b"Z"),(b"Xmodem",20,2,b"X")];self.local_good=True;self.wrap_nil=False;self.pointer_failure=False;self.freed=[];self.switch_at=None;self.locks=[];self.queue=[];self.transfer_aborted=False
  self.event(1)
  for caller in (0,1):self.event(8,caller)
  self.events=[]
 def callback(self,slot):
  name=self.specs[slot][0];p=self.cpu.reg_read(c.SP)+4
  u=self.users[self.get(c.GLOBALS+172,2)-1]
  if name in ('inputstring','clearprompt'):
   self.string(u+2110,b'')
   for i in range(self.get(u+1706,2)):self.disposals.append(bool(self.get(u+1710+i*4)))
   self.put(u+1706,0,2)
  if name=='clearprotoinfo':
   self.queue.clear();self.put(self.get(self.get(p))+152,0,1)
  if name=='addfiletoque':self.queue.append(bytes(self.cpu.mem_read(self.get(p+6),86)))
  if name=='entertransfer':self.put(self.get(self.get(u+3722))+152,int(self.transfer_aborted),1)
  if name=='setprompttype':self.put(self.users[self.get(c.GLOBALS+172,2)-1]+1682,self.get(p,2),2)
  if name=='ansidiftostring':self.string(self.get(p+4),b'')
  if name=='countchars':
   data=bytes(self.cpu.mem_read(self.get(p+8)+self.get(p+6,2),self.get(p+4,2)));self.put(self.get(p),int(b'\r' in data or b'\n' in data),1);self.answers[name]=len(data)
  if name=='getprotos':
   data=b''.join(bytes([len(label)])+label+bytes(255-len(label))+n.pack('>hhh',pid,sid,0)+sel+b'\0' for label,pid,sid,sel in self.protocols)
   self.put(self.get(p),len(self.protocols),2);self.answers[name]=self.handle(data)
  if name=='getdrive':
   self.string(self.get(p+6),b'Fixture');self.answers[name]=self.file_errors.get('drive',0)
  if name=='openfile':
   self.put(self.get(p+2),42,2);self.answers[name]=self.file_errors.get('open',0)
  if name=='wordwrap':
   data=bytes(self.cpu.mem_read(self.get(p+6),self.get(p+2)));result=self.reserve(len(data));self.sizes[result]=len(data);self.cpu.mem_write(result,data);self.answers[name]=0 if self.wrap_nil else result
  if name=='getcurrentansi':self.answers[name]=7
  if name=='fixcolor':self.answers[name]=7
  super().callback(slot)
  if name in ('getcurrentansi','fixcolor'):self.put(self.cpu.reg_read(c.SP),7,2)
  if name==self.switch_at:
   self.put(c.GLOBALS+172,2,2);self.put(c.GLOBALS+166,3,2);self.switch_at=None
 def trap(self,op):
  sp=self.cpu.reg_read(c.SP);a0=self.cpu.reg_read(c.A0)
  if op in (0xa029,0xa02a):
   self.locks.append((op,next((i for i,slot in enumerate(self.private)if self.get(slot)==a0),2 if self.get(self.private[0]+4)==a0 else -1)))
  if op in (0xa023,0xa01f):self.freed.append((op,self.sizes.get(a0),bool(a0)))
  if op==0xa9ea and self.get(sp,2)==2:
   reply=self.get(sp+2);self.put(reply,int(self.local_good),1);self.string(reply+10,b'Local text');self.put(0x398,99);self.put(0x214,3,2);self.cpu.reg_write(c.SP,sp+28);return
  if op==0xa880:
   dest=self.get(sp+4);self.put(dest,self.get(sp,2),2);self.put(dest+2,self.get(sp+2,2),2);self.cpu.reg_write(c.SP,sp+8);return
  if op in (0xa011,0xa002,0xa001):
   if op==0xa011:self.put(a0+28,len(self.file_data))
   if op==0xa002:
    size=min(self.get(a0+36),len(self.file_data));self.cpu.mem_write(self.get(a0+32),self.file_data[:size]);self.put(a0+40,size)
   kind={0xa011:'eof',0xa002:'read',0xa001:'close'}[op];error=self.file_errors.get(kind,0)
   self.events.append((kind,[error]));self.put(a0+16,error,2);self.cpu.reg_write(c.D0,error&0xffffffff);return
  if op==0xa021:self.cpu.reg_write(c.D0,self.sizes[a0]);return
  if (op&0xf0ff)==0xa01e:
   size=self.cpu.reg_read(c.D0)
   if self.pointer_failure:self.cpu.reg_write(c.A0,0);self.cpu.reg_write(c.D0,0xffffff94);self.put(0x220,-108,2);return
   super().trap(op);self.sizes[self.cpu.reg_read(c.A0)]=size;return
  super().trap(op)
 def setup(self,stage,lines=(),caller=0):
  v=self.get(self.get(self.private[caller]));self.put(v,stage,2);self.put(v+4,len(lines)+1)
  data=b''.join(bytes([len(s)])+s+bytes(161-len(s))for s in lines)
  self.put(v+16,1);self.put(v+12,self.handle(data));self.put(v+20,self.handle(b'\0\7'*len(lines)))
  return v
 def observed(self):
  users=[]
  for u,slot in zip(self.users,self.private):
   v=self.get(self.get(slot));assert self.sizes[self.get(slot)]==414,self.sizes[self.get(slot)]
   def handle(h):return bytes(self.cpu.mem_read(self.get(h),self.sizes[h]))if h in self.sizes else None
   users.append((bytes(self.cpu.mem_read(v,12)),self.get(v+16),handle(self.get(v+12)),handle(self.get(v+20)),bytes(self.cpu.mem_read(u+890,2)),self.pstring(u+2110),self.pstring(u+2366),bytes(self.cpu.mem_read(u+2622,19)),handle(self.get(u+2738)),self.get(u+2742,2),bytes(self.cpu.mem_read(v+24,298)),bytes(self.cpu.mem_read(v+326,88)),(self.pstring(u+908),self.get(u+1164,2),self.pstring(u+1166),self.get(u+1682,2),self.get(u+1684,1),self.get(u+1706,2)),tuple(bytes(self.cpu.mem_read(self.get(self.get(u+1710+i*4)),514))for i in range(self.get(u+1706,2)))))
  return self.events,users,self.disposals,self.freed,self.locks,self.queue

def compare(action):
 out=[]
 for compiled in (False,True):
  h=Host(compiled);action(h);out.append(h.observed())
 assert out[0]==out[1],(out[0][0],out[1][0],[(i,a if not isinstance(a,bytes) else a.hex(),b if not isinstance(b,bytes) else b.hex())for i,(a,b)in enumerate(zip(out[0][1][0],out[1][1][0]))if a!=b])

def run():
 count=0
 for stage in (() if '--upload-only' in sys.argv else (4,10,20,30,40,50,60,70,80,90,91,100,110,200,201,202,203,204,222,999)):
  for text in (b'',b'hello',b'/S',b'/U',b'/R1',b'/D2',b'Y',b'N'):
   def go(h):
    h.setup(stage,(b'first',b'second'));h.string(h.users[0]+2110,text);h.event()
   try:compare(go)
   except Exception as e:raise AssertionError((stage,text,str(e)))from e
   count+=1
 for phase in (1,205,206,207,208,209,210):
  for caller in (0,1):
   def more(h):
    v=h.setup(phase,(b'first',b'second'),caller);h.string(v+26,b'import.txt');h.put(v+286,3,2)
    h.put(v+24,1,1);h.put(h.users[caller]+3722,h.handle(bytes(200)))
    if phase in (206,207,208):
     h.put(v,205,2);h.event(caller=caller);h.put(v,phase,2)
    if phase==208:h.string(h.users[caller]+2110,b'Z')
    h.event(caller=caller)
   compare(more);count+=1
 for append in (0,1,2):
  for wrap in (0,1):
   for error in ('','drive','open','eof','read'):
    def importing(h):
     v=h.setup(210,(b'first',b'second'));h.put(v+24,append,1);h.put(v+412,wrap,1);h.file_errors[error]=-36;h.event()
     assert h.get(v,2)==999
     assert any(name=='openfile' for name,args in h.events)==(error!='drive')
     assert any(name=='closefile' for name,args in h.events)==(error not in ('drive','open'))
    compare(importing);count+=1
 for good in (False,True):
  def chooser(h):
   h.local_good=good;h.setup(203);h.put(h.users[0]+854,1,1);h.event()
  compare(chooser);count+=1
 for caller in (0,1):
  for seed in (b'',b'old line\r\ntrailer',b'one\rtwo\nthree\r'):
   def entry(h):
    if seed:h.put(h.users[caller]+2738,h.handle(seed));h.put(h.users[caller]+2742,len(seed),2)
    h.event(caller=caller);v=h.get(h.get(h.private[caller]));assert h.get(v,2)==4
   compare(entry);count+=1
  for abort in (False,True):
   def session(h):
    u=h.users[caller];h.event(caller=caller);v=h.get(h.get(h.private[caller]))
    for line in (b'first typed line',b'second typed line'):
     h.string(u+2110,line);h.event(caller=caller)
    for command in (b'/LN',b'/R1'):
     h.string(u+2110,command);h.event(caller=caller);h.event(caller=caller);h.event(caller=caller)
    h.string(u+2110,b'replacement');h.event(caller=caller)
    h.string(u+2110,b'/U');h.event(caller=caller);h.event(caller=caller);h.event(caller=caller)
    h.string(u+2110,b'Y');h.event(caller=caller);h.event(caller=caller)
    h.string(u+2110,b'Y');h.event(caller=caller)
    for _ in range(4):h.event(caller=caller)
    assert h.get(v,2)==208
    h.put(u+3722,h.handle(bytes(200)));h.transfer_aborted=abort
    h.string(u+2110,b'Z');h.event(caller=caller);h.event(caller=caller);h.event(caller=caller)
    if abort:assert h.get(v,2)==4
    else:
     assert h.get(v,2)==999;h.answers['donesending']=1;h.event(caller=caller);assert h.get(v,2)==1
   compare(session);count+=1
 for command in (b'/C:hello',b'/C:two\rlines',b'/HELP',b'/?',b'/ANSI',b'/ABT',b'/ABORT',b'/CLS',b'/CLEAR',b'/LI',b'/RL',b'/R0',b'/D99',b'/',b'/Z',b'/upload'):
  def command_path(h):
   h.setup(10,(b'one',b'two'));h.string(h.users[0]+2110,command);h.event();h.event()
  compare(command_path);count+=1
 for failure in ('pointer','wrapnil'):
  def allocation(h):
   v=h.setup(210,(b'first',));h.put(v+24,1,1);h.put(v+412,1,1)
   h.pointer_failure=failure=='pointer';h.wrap_nil=failure=='wrapnil';h.event()
   assert h.get(v,2)==999;assert h.get(h.users[0]+2738)==0
  compare(allocation);count+=1
 for phase,callback in ((1,'sendansistring'),(4,'reprintprompt'),(222,'inputstring'),(999,'popmodule')):
  def mutate(h):
   h.setup(phase,(b'one',));h.put(h.private[0]+4,h.handle(bytes(414)));h.switch_at=callback;h.answers['donesending']=1;h.event()
   assert h.get(c.GLOBALS+172,2)==2;assert h.locks[-1]==(0xa02a,2)
  compare(mutate);count+=1
 for text in (b'',b'Q',b'?',b'x',b'X',b'Z',b'!'):
  for duplicate in (False,True):
   def protocol(h):
    if duplicate:h.protocols.append((b'Last Z',99,8,b'Z'))
    v=h.setup(205);h.put(h.users[0]+3722,h.handle(bytes(200)));h.event();h.put(v,208,2);h.string(h.users[0]+2110,text);h.event()
    expected=207 if text in (b'',b'x',b'!') else 222 if text==b'Q' else 206 if text==b'?' else 209
    assert h.get(v,2)==expected
    if expected==209:
     assert len(h.queue)==1
     if duplicate and text==b'Z':assert ('entertransfer',[1,0,99,8])in h.events
   compare(protocol);count+=1
 for event in (0,2,3,4,5,7,9,11,12,65535):
  compare(lambda h,e=event:h.event(e));count+=1
 print('PASS',count,'Editor original/rebuilt cases')
if __name__=='__main__':run()
