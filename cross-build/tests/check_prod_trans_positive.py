"""Positive file-list/autoaccept comparisons; execute both archived and built code."""
from pathlib import Path
import sys
sys.path.insert(0,str(Path(__file__).parent))
import check_prod_trans as t
c=t.c
t.SPECS[0x3e8//4]=('openfile',['string','integer','longint','pointer','integer'],'oserr')
class Host(t.Host):
 def __init__(self,compiled):
  super().__init__(compiled)
  self.template=b'File: \x14F | \x14k bytes\r\n'
  self.file_errors={};self.loaded=None;self.return_scan=123;self.output=[];self.folders=[]
 def callback(self,slot):
  name,types,result=self.specs[slot];p=self.cpu.reg_read(c.SP)+4
  if name=='findfolderinfobytype':
   current=self.get(self.get(p));self.answers[name]=int(current in self.folders)
  if name.startswith('loadnext'):
   self.answers[name]=self.loaded or 0
   if name=='loadnextnewdesc':self.put(self.get(p),self.return_scan)
  if name=='openfile':
   self.put(self.get(p+2),42,2);self.answers[name]=self.file_errors.get('open',0)
  if name=='wordwrap':
   size=self.get(p+2);result=self.reserve(size);self.sizes[result]=size
   self.cpu.mem_write(result,bytes(self.cpu.mem_read(self.get(p+6),size)));self.answers[name]=result
  if name=='sendansihandle':
   h=self.get(p+6);off=self.get(p+4,2);size=self.get(p+2,2)
   self.output.append((bytes(self.cpu.mem_read(self.get(h)+off,size)),self.get(self.user()+3735,1)))
  super().callback(slot)
 def trap(self,op):
  a0=self.cpu.reg_read(c.A0)
  if op in(0xa011,0xa002,0xa044):
   if op==0xa011:self.put(a0+28,len(self.template))
   if op==0xa002:
    size=min(self.get(a0+36),len(self.template));self.cpu.mem_write(self.get(a0+32),self.template[:size]);self.put(a0+40,size)
   err=self.file_errors.get({0xa011:'eof',0xa002:'read',0xa044:'seek'}[op],0)
   self.events.append(('filetrap',[op,err]));self.put(a0+16,err,2);self.cpu.reg_write(c.D0,err&0xffffffff);return
  if op==0xa021:self.cpu.reg_write(c.D0,self.sizes[a0]);return
  super().trap(op)
 def setup_list(self,phase,validated,sysop):
  self.setup(phase)
  self.loaded=self.handle(bytes(138)+b'Description\r')
  d=self.get(self.loaded);self.string(d,b'fixture.txt');self.put(d+70,1234);self.put(d+78,2);self.put(d+88,validated,1);self.put(d+136,12,2)
  self.put(self.user()+522,sysop,1)
 def observed(self):return super().observed()+(self.output,)

def run():
 count=0
 for phase in(12,40,45,48,51,53,3001):
  for validated,sysop in((0,0),(1,0),(0,1)):
   def action(h):
    h.setup_list(phase,validated,sysop);h.event()
    assert any(e[0].startswith('loadnext')for e in h.events)
    assert bool(h.output)==bool(validated or sysop),(phase,h.events)
    if h.output:assert h.output==[(b'File: fixture.txt | 1,234 bytes\r\n',1)],h.output
   t.pair(f'list {phase}/{validated}/{sysop}',action,Host);count+=1
 for template in(b'\x14K kb',b'\x14F10|\x14Y|\x14C|\x14W',b'\x14U|\x14L',b'Desc: \x14D',b'no tokens',b'\x14F\x14?'):
  for width in(79,300):
   def action(h):
    h.setup_list(12,1,0);h.template=template;h.put(h.user()+524,width+1,2);h.event();assert h.output
   t.pair(f'template {template!r}/{width}',action,Host);count+=1
 for access,minimum_age,age in((0,0,47),(30,0,47),(20,48,47),(20,47,47)):
  def action(h):
   h.setup(1);q=h.state();trans=h.get(q+10);folder=h.get(h.get(trans)+56)
   h.put(h.get(folder)+336,access,2);h.put(h.get(trans)+52,minimum_age,2)
   h.put(c.GLOBALS+138,folder);h.folders=[folder];h.answers['age']=age
   h.event()
   accepted=access<=20 and minimum_age<=age
   assert h.get(q+6,2)==int(accepted)
   if accepted:
    h.event();h.event();h.string(h.user()+2110,b'1');h.event();assert h.get(q,2)==6
  t.pair(f'directory {access}/{minimum_age}/{age}',action,Host);count+=1
 for phase,hook in((12,'sendansihandle'),(14,'clearprompt'),(14,'docr'),(1,'age'),(3001,'sendansistring')):
  def action(h):
   h.setup_list(phase,1,0)
   if phase==1:
    trans=h.get(h.state()+10);folder=h.get(h.get(trans)+56);h.put(c.GLOBALS+138,folder);h.folders=[folder];h.answers['age']=47
   seen=[]
   def mutate(host):
    seen.append(hook);host.put(c.GLOBALS+172,2,2)
   h.reentry[hook]=mutate;h.event();assert seen
  t.pair(f'captured caller {phase}/{hook}',action,Host);count+=1
 for flag in(1,8,9,24,48):
  for enabled in(0,1):
   def action(h):
    h.setup(1);q=h.state();trans=h.get(q+10);folder=h.get(h.get(trans)+56)
    h.put(h.get(folder)+334,flag,2);h.put(c.GLOBALS+138,folder);h.folders=[folder];h.answers['age']=47
    if enabled:h.put(h.user()+512+(flag-1)//8,1<<((flag-1)%8),1)
    h.event();assert h.get(q+6,2)==enabled
   t.pair(f'access flag {flag}/{enabled}',action,Host);count+=1
 print('PASS',count,'positive Transfers comparisons')
if __name__=='__main__':run()
