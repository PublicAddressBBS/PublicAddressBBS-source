"""Prod SendMail original/rebuilt comparisons, including terminal SMTP callbacks."""
import sys
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parent))
from check_prod_mail_news import *
NAMES['SendMail']='SendMail';ENTRIES['SendMail']=0x800
class SendHost(MailHost):
 def __init__(self,compiled):
  super().__init__('SendMail',compiled)
  self.specs[0x2bc//4]=('gethostaddress',['pointer'],'')
  self.specs[0x3d0//4]=('newtcpterminal',['string','integer','boolean','boolean','boolean','boolean'],'boolean')
  for slot in self.specs:self.put(c.GLOBALS+274+slot*4,c.CALLBACK+slot*2)
  self.put(c.GLOBALS+4,self.handle(bytes(512)))
  self.terminals=[self.handle(bytes(128)) for _ in range(2)]
  self.put(c.GLOBALS+16,self.handle(b''.join(pack('>I',t) for t in self.terminals)));self.put(c.GLOBALS+14,2,2)
  self.sent=[];self.tick=100;self.chooser=False;self.protocols=[];self.permission=0;self.queued=[]
  self.event(1)
  for entry in (1,2):
   self.event(8,entry)
   assert self.sizes[self.get(self.private_slot())]==654,(compiled,self.sizes[self.get(self.private_slot())])
   self.put(self.user()+2738,self.handle(b'Body\r\n'));self.put(self.user()+854,0,1)
   self.put(self.user()+3722,self.handle(bytes(512)))
   self.put(self.get(self.terminals[entry-1])+98,self.get(self.private_slot()))
   self.put(self.state()+386,entry)
  self.events=[];self.locks=[];self.disposed=[]
 def callback(self,slot):
  name=self.specs[slot][0];p=self.cpu.reg_read(c.SP)+4
  if name=='gethostaddress':self.string(self.get(p),b'host.example')
  built=None
  if name=='getprotos':self.put(self.get(p),len(self.protocols),2);built=self.handle(b''.join(self.protocols))
  if name in ('finduser','finduserbynum'):
   target=self.get(p);self.cpu.mem_write(target,bytes(554));self.put(target,88);self.string(target+4,b'Other Person')
  if name=='senddatahandle':self.sent.append(bytes(self.cpu.mem_read(self.get(self.get(p+6)),self.get(p+4,2))))
  if name=='addfiletoque':self.queued.append(bytes(self.cpu.mem_read(self.get(p+6),86)))
  super().callback(slot)
  if name=='getsecurity':
   security=self.get(self.cpu.reg_read(c.SP));data=self.get(security)
   for offset in (3,47,48):self.put(data+offset,self.permission,1)
  if name=='getprotos':self.put(self.cpu.reg_read(c.SP),built)
 def outcome(self):
  prompts=[]
  for u in self.users:
   accepts=[]
   for i in range(self.get(u+1706,2)):
    h=self.get(u+1710+4*i);accepts.append(bytes(self.cpu.mem_read(self.get(h),514)))
   prompts.append((bytes(self.cpu.mem_read(u+908,1458)),accepts))
  pref=self.resource_handles.get((b'PREF',0),0)
  prefs=bytes(self.cpu.mem_read(self.get(pref),self.sizes[pref])) if pref else None
  return super().outcome(),self.sent,[bytes(self.cpu.mem_read(self.get(t),128)) for t in self.terminals],bytes(self.cpu.mem_read(self.get(self.get(c.GLOBALS+4)),512)),prompts,self.queued,prefs
 def trap(self,op):
  if op==0xa055:return
  if op==0xa880:
   sp=self.cpu.reg_read(c.SP);self.put(self.get(sp+4),self.get(sp,2),2);self.put(self.get(sp+4)+2,self.get(sp+2,2),2);self.cpu.reg_write(c.SP,sp+8);return
  if op==0xa975:self.put(self.cpu.reg_read(c.SP),self.tick);return
  if op==0xa9ea:
   sp=self.cpu.reg_read(c.SP);assert self.get(sp,2)==2
   reply=self.get(sp+2);self.put(reply,int(self.chooser),1);self.string(reply+10,b'Attachment')
   self.put(0x214,7,2);self.put(0x398,8765);self.cpu.reg_write(c.SP,sp+28);return
  if op==0xa86b:
   sp=self.cpu.reg_read(c.SP);self.put(sp+4,self.get(sp+2,2),2);self.cpu.reg_write(c.SP,sp+4);return
  if op==0xa9ab:
   sp=self.cpu.reg_read(c.SP);key=bytes(self.cpu.mem_read(sp+6,4)),self.get(sp+4,2)
   self.resource_handles[key]=self.get(sp+10);self.cpu.reg_write(c.SP,sp+14);return
  super().trap(op)

COUNT=0
def compare(label,scenario):
 global COUNT
 out=[]
 for compiled in (False,True):
  h=SendHost(compiled);scenario(h);out.append(h.outcome())
 if out[0]!=out[1]:
  for i,(a,b) in enumerate(zip(*out)):
   if a!=b:print('DIFF',label,i,str(a)[:800],str(b)[:800])
  raise AssertionError(label)
 COUNT+=1

def main():
 for phase in (1,2,3,4,5,6,7,8,10,11,12,13,14,15,16,20,21,22,1000):
  def scenario(h):
   for entry in (1,2):
    h.put(c.GLOBALS+172,entry,2);h.put(h.state(),phase,2);h.event(6,entry)
  compare(phase,scenario)
 for phase in range(13):
  for reply in (b'',b'220 hi\r\n',b'250 ok\r\n',b'354 ready\r\n',b'500 no\r\n'):
   def scenario(h):
    for entry in (1,2):
     h.put(c.GLOBALS+172,entry,2);h.put(h.state()+384,phase,2)
     term=h.get(h.terminals[entry-1]);h.put(term+4,len(reply));h.put(term+8,h.handle(reply));h.put(term+12,0)
     h.event(14,entry)
   compare(('smtp',phase,reply),scenario)
 for phase in (2,3,4,5,6,7,8,12,15,16,20,22):
  for kind in (0,1,2):
   for answer in (0,1):
    def scenario(h):
     h.answers.update(finduser=answer,finduserbynum=answer,writemsg=answer)
     for entry in (1,2):
      h.put(c.GLOBALS+172,entry,2);h.put(h.state(),phase,2);h.put(h.state()+382,kind,1)
      h.string(h.user()+2110,b'user@example.com' if kind==2 else b'Other Person')
      h.event(6,entry)
    compare(('fields',phase,kind,answer),scenario)
 for kind in (0,1,2):
  for name in (b'',b'Other Person',b'user@example.com',b'Sysop,1:2/3'):
   for title in (b'',b'Topic'):
    def scenario(h):
     h.answers.update(finduser=1,finduserbynum=1)
     for entry in (1,2):
      h.put(c.GLOBALS+172,entry,2)
      packet=h.reserve(130);h.cpu.mem_write(packet,b'\x4b'*130)
      h.put(packet,0);h.string(packet+4,name);h.put(packet+66,0,1);h.string(packet+68,title)
      h.put(packet+120,kind,1);h.put(packet+122,1,2);h.put(packet+124,2,2);h.put(packet+126,3,2);h.put(packet+128,0,2)
      h.put(c.GLOBALS+154,packet);h.put(c.GLOBALS+162,int.from_bytes(b'SEND','big'));h.event(12,entry)
    compare(('send',kind,name,title),scenario)
 for server in (b'',b'relay.example'):
  for recipient in (b'user@x',b'user@xx',b'user@example.com',b'user'):
   for success in (0,1):
    def scenario(h):
     h.answers['newtcpterminal']=success
     h.string(h.get(h.resource_handles[b'PREF',0]),server)
     for entry in (1,2):
      h.put(c.GLOBALS+172,entry,2);h.put(c.GLOBALS+14,entry,2)
      h.put(h.state(),21,2);h.string(h.state()+130,recipient);h.event(6,entry)
      assert h.get(h.state(),2)==22
    compare(('connect',server,recipient,success),scenario)
 for answer in (False,True):
  def scenario(h):
   h.chooser=answer
   for entry in (1,2):
    h.put(c.GLOBALS+172,entry,2);h.put(h.user()+854,1,1);h.put(h.state(),10,2);h.event(6,entry)
   assert sum(n=='getdrive' for n,a in h.events)==2*int(answer)
  compare(('chooser',answer),scenario)
 for body in (b'',b'x',b'..\r\n',b'.\r\nhello.\r\n',b'body without newline',b'\xff\x80\r\n'):
  def scenario(h):
   for entry in (1,2):
    h.put(c.GLOBALS+172,entry,2);h.put(h.user()+2738,h.handle(body));h.put(h.state()+384,9,2);h.event(14,entry)
   assert len(h.sent)==2
  compare(('framing',body),scenario)
 for response in (b'2',b'22',b'22x\n',b'250-ok\r\nnext\r\n',b'2'*260):
  for tick in (100,8000):
   def scenario(h):
    h.tick=tick
    for entry in (1,2):
     h.put(c.GLOBALS+172,entry,2);h.put(h.state()+384,0,2)
     term=h.get(h.terminals[entry-1]);h.put(term+4,len(response));h.put(term+8,h.handle(response));h.event(14,entry);h.event(14,entry)
     h.event(15,entry);assert h.get(h.state()+383,1)==0
   compare(('stream',response,tick),scenario)
 for phase in (3,5,7):
  for permission in (0,1,255):
   for kind in (0,1,2):
    def scenario(h):
     h.permission=permission
     for entry in (1,2):
      h.put(c.GLOBALS+172,entry,2);h.put(h.state(),phase,2);h.put(h.state()+380,1,1);h.put(h.state()+381,1,1);h.put(h.state()+382,kind,1);h.event(6,entry)
    compare(('permission',phase,permission,kind),scenario)
 for selectors,key in ((b'',b'?'),(b'Z',b'Z'),(b'ZZ',b'Z'),(b'AZB',b'X')):
  def scenario(h):
   for i,ch in enumerate(selectors):
    r=bytearray(264);r[:5]=b'\x04Test';r[256:260]=pack('>HH',20+i,30+i);r[262]=ch;h.protocols.append(bytes(r))
   for entry in (1,2):
    h.put(c.GLOBALS+172,entry,2);h.put(h.state(),12,2);h.string(h.user()+2110,b'file.dat');h.event(6,entry)
    assert h.get(h.state(),2)==14
    h.event(6,entry);assert h.get(h.state(),2)==15
    h.string(h.user()+2110,key);h.event(6,entry)
  compare(('protocols',selectors,key),scenario)
 def session(h):
  h.answers['newtcpterminal']=1;h.string(h.get(h.resource_handles[b'PREF',0]),b'relay.example')
  for entry in (1,2):
   h.put(c.GLOBALS+172,entry,2);h.put(c.GLOBALS+14,entry,2);h.put(h.state(),21,2)
   h.string(h.state()+130,b'target@example.com');h.event(6,entry);assert h.get(h.state()+383,1)==1
  for expected,response in ((1,b'220 ready\r\n'),(2,b''),(3,b'250 hello\r\n'),(4,b''),(5,b'250 sender\r\n'),(6,b''),(7,b'250 recipient\r\n'),(8,b''),(9,b'354 continue\r\n'),(10,b''),(11,b'250 accepted\r\n'),(12,b''),(12,b'221 goodbye\r\n')):
   for entry in (1,2):
    t=h.get(h.terminals[entry-1]);h.put(t+4,len(response));h.put(t+8,h.handle(response));h.put(t+12,0)
    h.event(14,entry);assert h.get(h.state()+384,2)==expected
  strings=[a[0] for n,a in h.events if n=='sendstring']
  assert strings.count(b'HELO host.example is me.  I\'m a Public Address host.\r\n')==2
  assert b'MAIL FROM: <10@host.example>\r\n' in strings and b'MAIL FROM: <11@host.example>\r\n' in strings
  assert strings.count(b'RCPT TO: <target@example.com>\r\n')==2 and strings.count(b'DATA\r\n')==2 and strings.count(b'QUIT\r\n')==2
  assert len(h.sent)==2
  for entry in (1,2):
   h.event(15,entry);assert h.get(h.state()+394,1)==1 and h.get(h.state()+383,1)==0
   h.event(6,entry);assert h.get(h.state(),2)==1000
   h.event(6,entry);h.event(10,entry)
  h.event(2)
 compare('two concurrent complete SMTP exchanges',session)
 for flag in (0,1,2,255):
  def scenario(h):
   for entry in (1,2):
    h.put(c.GLOBALS+172,entry,2);h.put(h.get(h.get(h.user()+3722))+152,flag,1);h.put(h.state(),16,2);h.event(6,entry)
   output=b''.join(a[0] for n,a in h.events if n=='sendansistring')
   assert (b'Upload aborted!' in output)==bool(flag)
  compare(('upload outcome',flag),scenario)
 def missing_prefs(h):
  h.event(2);h.resources.pop((b'PREF',0),None);h.resource_handles.pop((b'PREF',0),None);h.event(1)
  pref=h.resource_handles[b'PREF',0];assert h.sizes[pref]==256 and bytes(h.cpu.mem_read(h.get(pref),256))==bytes(256)
  h.event(2)
 compare('create missing relay preference',missing_prefs)
 print('PASS',COUNT,'SendMail original/rebuilt comparisons')
if __name__=='__main__':main()
