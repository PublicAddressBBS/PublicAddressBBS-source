"""Independent Email callback/error/ownership comparisons."""
import sys
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parent))
from check_prod_mail_email import *
class ReviewHost(EmailHost):
 def __init__(self,compiled):
  self.nil_body=False;self.security=0;self.drive_error=0;self.drive_volume=7;self.delete_error=0;self.deletes=[]
  super().__init__(compiled)
 def callback(self,slot):
  name=self.specs[slot][0];sp=self.cpu.reg_read(c.SP);p=sp+4
  if name=='getdrive':self.put(self.get(p+2),self.drive_volume,2)
  super().callback(slot)
  ret=self.cpu.reg_read(c.SP)
  if name=='getdrive':self.put(ret,self.drive_error&65535,2)
  if name=='getsecurity':
   h=self.get(ret)
   if self.security<0:self.put(ret,0)
   else:self.put(self.get(h)+2,self.security,1)
  if name=='readmessagebynum' and self.nil_body:self.put(ret,0)
 def trap(self,op):
  if op in (0xa009,0xa209):
   pb=self.cpu.reg_read(c.A0);self.deletes.append((self.get(pb+22,2),self.get(pb+48),self.pstring(self.get(pb+18))))
   self.put(pb+16,self.delete_error&65535,2);self.cpu.reg_write(c.D0,self.delete_error&0xffffffff);return
  super().trap(op)
 def outcome(self):
  return super().outcome(),self.snapshots,self.deletes,[(self.get(u+2742,2),bytes(self.cpu.mem_read(self.get(self.get(u+2738)),self.sizes[self.get(u+2738)])) if self.get(u+2738) else None) for u in self.users]
def check(label,fn):
 out=[]
 for compiled in (False,True):
  h=ReviewHost(compiled);fn(h);out.append(h.outcome())
 assert out[0]==out[1],label
count=0
for security in (-1,0,1,2):
 for phase in (12,17):
  def run(h):
   h.security=security;h.header[196]=1;h.cpu.mem_write(h.state()+22,bytes(h.header));h.put(h.state(),phase,2);h.event()
   assert any(n=='getsecurity' for n,a in h.events)
  check(('security',phase,security),run);count+=1
for nil in (False,True):
 def run(h):
  h.nil_body=nil;h.header[210]=1;h.put(h.state(),16,2);h.event()
  assert h.get(h.state(),2)==17 and (h.get(h.user()+2738)==0)==nil
  assert any(n=='notifyuser' for n,a in h.events)
 check(('body',nil),run);count+=1
for phase in (25,2112):
 for empty in (False,True):
  def run(h):
   h.index=[] if empty else [11,22];h.answers['toggledeletemsg']=1;h.put(h.state(),phase,2);h.string(h.user()+2110,b'Y');h.event()
   assert any(n=='buildmsgtonumindex' for n,a in h.events)
  check(('reindex',phase,empty),run);count+=1
for flag in (0,1,2,255):
 def run(h):
  h.put(h.get(h.get(h.user()+3722))+152,flag,1);h.put(h.state(),304,2);h.event()
  texts=[a[0] for n,a in h.events if n=='sendansistring'];assert any((b'aborted' if flag else b'successful') in s for s in texts)
 check(('transferfailed',flag),run);count+=1
for logged in (0,1,2):
 def run(h):
  h.put(c.GLOBALS+28,2,2)
  for u in h.users:h.put(u+898,logged,1)
  h.event(4);assert sum(n=='buildmsgtonumindex' for n,a in h.events)==(2 if logged else 0)
 check(('maintenance',logged),run);count+=1
for phase in (25,2112):
 for error in (0,-35):
  for volume in (7,8):
   def run(h):
    h.drive_error=error;h.drive_volume=volume;h.put(c.GLOBALS+116,987)
    h.header[216:221]=b'\x04file';h.header[248:252]=pack('>I',987)
    h.cpu.mem_write(h.state()+22,bytes(h.header));h.put(h.state(),phase,2);h.string(h.user()+2110,b'Y');h.event()
    assert any(n=='getdrive' for n,a in h.events)
    assert len(h.deletes)==int(error==0 and volume==7)
   check(('attachment',phase,error,volume),run);count+=1
for loaded in (0,1):
 def run(h):
  h.answers.update(loadconf=loaded,hasnextmsgto=0);h.put(c.GLOBALS+154,h.user()+290);h.event(17)
  assert sum(n=='hasnextmsgto' for n,a in h.events)==loaded
 check(('newaccount-load',loaded),run);count+=1
for showing in (0,1):
 def run(h):
  h.put(h.state()+598,showing,1);h.put(h.state()+612,1,1);h.put(h.state()+608,h.handle(b'quote'));h.put(h.state()+614,h.handle(bytes(264)))
  before=len(h.disposed);h.event(10);assert len(h.disposed)-before==4
  h.event(2)
 check(('disconnect-shutdown',showing),run);count+=1
for phase,callback in ((26,'sendtomodulebyid'),(265,'sendtomodulebyid'),(302,'promptuser'),(302,'clearprompt'),(303,'clearprotoinfo'),(1000,'popmodule')):
 def run(h):
  for u in h.users:
   table=h.get(h.get(u+856));h.put(table+4,h.handle(bytes(706)))
  h.put(h.state(),phase,2)
  if phase==265:h.put(h.state()+608,h.handle(b'quote'));h.put(h.state()+612,1,1)
  if phase==303:
   rec=bytearray(264);rec[262]=ord('Z');h.put(h.state()+614,h.handle(bytes(rec)));h.put(h.state()+618,1,2);h.string(h.user()+2110,b'Z')
  original_state=h.state();original_user=h.user()
  def switch(host):host.put(c.GLOBALS+172,2,2);host.put(c.GLOBALS+166,2,2)
  h.reentry[callback]=switch;h.event()
  assert h.get(c.GLOBALS+172,2)==2 and h.get(c.GLOBALS+166,2)==2
  assert any(n==callback for n,a in h.events)
  h.snapshots.append(bytes(h.cpu.mem_read(original_state,706)))
  h.snapshots.extend(bytes(h.cpu.mem_read(u+908,1810)) for u in h.users)
 check(('reentry',phase,callback),run);count+=1
for protocols in (0,1,3):
 values=[]
 for compiled in (False,True):
  h=ReviewHost(compiled);records=[]
  for i in range(protocols):
   rec=bytearray(264);rec[:6]=b'\x05Proto';rec[262]=ord('A')+i;records.append(bytes(rec))
  h.put(h.state()+614,h.handle(b''.join(records)));h.put(h.state()+618,protocols,2);h.put(h.state(),302,2);h.event()
  data=bytearray(h.cpu.mem_read(h.user()+908,1810));autos=[]
  for i in range(h.get(h.user()+1706,2)):
   ah=h.get(h.user()+1710+4*i);autos.append(bytes(h.cpu.mem_read(h.get(ah),514)));data[802+i*4:806+i*4]=bytes(4)
  assert len(autos)==protocols+2
  consumed=[]
  raw=(ROOT/'cross-build/out/host-terminal/host.raw').read_bytes()
  h.cpu.mem_write(0x315c4,raw[0x315c4:0x31710]);h.cpu.ctl_remove_cache(0x315c4,0x31710)
  h.put(0x50000+0x18a8,h.get(c.GLOBALS+30));h.put(0x50000+0x1936,1,2)
  for key in [ord('Q'),ord('?')]+[ord('A')+i for i in range(protocols)]:
   text=h.reserve(256);frame=pack('>IIHH',c.RETURN,text,key,0)
   h.cpu.mem_write(c.STACK-len(frame),frame);h.cpu.reg_write(c.SP,c.STACK-len(frame))
   h.cpu.emu_start(0x315c4,c.RETURN,count=100000)
   assert h.cpu.reg_read(c.PC)==c.RETURN and h.cpu.reg_read(c.SP)==c.STACK-2
   expected={ord('Q'):b'Quit',ord('?'):b'List'}.get(key,b'Proto')
   assert h.get(c.STACK-2,1)==1 and h.pstring(text)==expected and h.pstring(h.user()+2110)==bytes([key])
   consumed.append((h.pstring(text),h.pstring(h.user()+2110),h.get(h.user()+1708,2)))
  values.append((bytes(data),autos,consumed))
 if values[0]!=values[1]:
  print('promptdiff',[(i,a,b) for i,(a,b) in enumerate(zip(values[0][0],values[1][0])) if a!=b])
  for j,(a,b) in enumerate(zip(values[0][1],values[1][1])):print('autodiff',j,[(i,x,y) for i,(x,y) in enumerate(zip(a,b)) if x!=y])
 assert values[0]==values[1],('prompt/autoaccept',protocols)
 count+=1
print('PASS',count,'independent Email comparisons')
