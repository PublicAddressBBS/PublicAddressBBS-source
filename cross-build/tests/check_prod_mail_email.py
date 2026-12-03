"""Original/rebuilt Prod Email state, callback and output comparisons."""
import sys
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parent))
from check_prod_mail_news import *
NAMES['Email']='EMail';ENTRIES['Email']=0x510
class EmailHost(MailHost):
 def __init__(self,compiled):
  super().__init__('Email',compiled)
  self.specs[0x410//4]=('startrepeating',[],'')
  self.specs[0x414//4]=('findmodulebytype',['ostype','pointer'],'boolean')
  self.specs[0xa4//4]=('inputnumber',['string','string','longint','longint','boolean','boolean'],'')
  for slot in self.specs:self.put(c.GLOBALS+274+slot*4,c.CALLBACK+slot*2)
  self.index=[11,22,33];self.destination=True;self.packets=[];self.actions=[];self.protocols=[]
  self.header=bytearray(286);self.header[0:6]=b'\x05Topic';self.header[52:56]=pack('>I',77);self.header[56:63]=b'\x06Author';self.header[202:206]=pack('>I',3000000000)
  for u in self.users:
   self.put(u+508,80,2);self.put(u+510,20,2);self.put(u+523,1,1)
   self.put(u+3718,self.handle(bytes(512)));self.put(u+3722,self.handle(bytes(512)))
  self.event(1)
  for entry in (1,2):
   self.event(8,entry);assert self.sizes[self.get(self.private_slot())]==706
   ctx=self.state();self.cpu.mem_write(ctx+22,bytes(self.header));self.cpu.mem_write(ctx+308,bytes(self.header))
   self.put(ctx+2,1);self.put(ctx+6,11);self.put(ctx+10,3);self.put(ctx+14,self.handle(b''.join(pack('>I',v) for v in self.index)));self.put(ctx+18,12)
   conf=self.handle(bytes(512));self.put(ctx+600,conf);self.put(self.user()+2738,self.handle(b'Original message\r'));self.put(self.user()+2742,17,2)
  self.put(c.GLOBALS+172,1,2);self.events=[];self.locks=[];self.disposed=[]
 def event(self,event=6,entry=1):
  if not self.compiled:self.cpu.reg_write(D2,c.CODE)
  super().event(event,entry)
 def callback(self,slot):
  name=self.specs[slot][0];sp=self.cpu.reg_read(c.SP);p=sp+4;built=None
  if name=='findmodulebytype' and self.destination:self.put(self.get(p),7,2)
  if name=='sendtomodulebyid':
   kind=self.get(p+10);ptr=self.get(p+6);self.packets.append((kind,bytes(self.cpu.mem_read(ptr,294 if kind==int.from_bytes(b'QUOT','big') else 130))))
  if name in ('readmessagebynum','readnextmsgheadto'):
   self.cpu.mem_write(self.get(p),bytes(self.header))
   self.put(self.get(p+4),33)
  if name=='buildmsgtonumindex':
   self.put(self.get(p),len(self.index));built=self.handle(b''.join(pack('>I',v) for v in self.index)) if self.index else 0
  if name in ('finduser','finduserbynum'):
   target=self.get(p);self.cpu.mem_write(target,bytes(554));self.put(target,88);self.string(target+4,b'Other Person')
  if name=='startrepeating':self.actions.append(('start',self.get(c.GLOBALS+172,2)))
  if name=='popaction':self.actions.append(('pop',self.get(c.GLOBALS+172,2)))
  if name=='getprotos':
   self.put(self.get(p),len(self.protocols),2);built=self.handle(b''.join(self.protocols))
  super().callback(slot)
  if name in ('buildmsgtonumindex','getprotos'):self.put(self.cpu.reg_read(c.SP),built)
  if name=='findmodulebytype':self.put(self.cpu.reg_read(c.SP),int(self.destination),1)
  if name=='sendtomodulebyid':self.events[-1][1][1]=self.packets[-1][1]
 def trap(self,op):
  sp=self.cpu.reg_read(c.SP)
  if op==0xa9ee and self.get(sp,2)==1:
   txt=self.pstring(self.cpu.reg_read(c.A0));self.cpu.reg_write(c.D0,int(txt) if txt.lstrip(b'+-').isdigit() else 0);self.cpu.reg_write(c.SP,sp+2);return
  if op==0xa86b:
   self.put(sp+4,self.get(sp+2,2),2);self.cpu.reg_write(c.SP,sp+4);return
  super().trap(op)
 def outcome(self):return super().outcome(),self.actions,self.packets

def compare(label,scenario):
 results=[]
 for compiled in (False,True):
  h=EmailHost(compiled);scenario(h);results.append(h.outcome())
 if results[0]!=results[1]:
  for i,(a,b) in enumerate(zip(*results)):
   if a!=b:print('DIFF',label,i,str(a)[:1200],str(b)[:1200])
  raise AssertionError(label)

def main():
 count=0
 for phase in (1,2,11,12,14,15,16,17,1799,18,19,20,21,2111,2112,24,25,26,265,27,100,200,201,202,300,301,302,303,304,999,1000):
  choices=(b'',b'Y',b'Q',b'L',b'1',b'?',b'A',b'F',b'R',b'D',b'-',b'+',b'=') if phase in (15,19,2111,25,201,303) else (b'',)
  for choice in choices:
   for answer in (0,1):
    def scenario(h):
     h.answers.update(readnextmsgheadto=answer,toggledeletemsg=answer,finduser=answer,finduserbynum=answer)
     h.destination=bool(answer)
     for entry in (1,2):
      h.put(c.GLOBALS+172,entry,2);h.put(h.state(),phase,2);h.string(h.user()+2110,choice)
      if phase==265:
       h.put(h.state()+608,h.handle(b'Quoted source'));h.put(h.state()+612,1,1)
      h.event(6,entry)
    compare(str((phase,choice,answer)),scenario);count+=1

 for phase in (12,16,17,18,21,24,26,265,300,301,302,303,304):
  for flags in (0,1,2,3):
   def scenario(h):
    h.header[196]=flags&1;h.header[118]=(flags>>1)&1;h.header[210]=1
    h.header[216:221]=b'\x04file';h.header[248:252]=pack('>I',987)
    for entry in (1,2):
     h.put(c.GLOBALS+172,entry,2);ctx=h.state();h.put(ctx,phase,2)
     h.cpu.mem_write(ctx+22,bytes(h.header));h.cpu.mem_write(ctx+308,bytes(h.header))
     prot=bytearray(264);prot[0:6]=b'\x05Zmodm';prot[256:260]=pack('>HH',4,5);prot[262]=ord('Z')
     h.put(ctx+614,h.handle(bytes(prot)));h.put(ctx+618,1,2)
     h.string(h.user()+2110,b'Z');h.put(h.user()+854,flags&1,1)
     h.event(6,entry)
   compare(str(('fields',phase,flags)),scenario);count+=1
 for answer in (0,1):
  def scenario(h):
   h.answers.update(readnextmsgheadto=[1,0,1,0],finduserbynum=1,savemsgqscan=1)
   for entry in (1,2):
    h.put(c.GLOBALS+172,entry,2);h.put(h.state(),1,2)
    # Load, start list, read one header, print it, reach end, choose first.
    for _ in range(6):h.event(6,entry)
    assert h.get(h.state(),2)==15
    h.string(h.user()+2110,b'1');h.event(6,entry);h.event(6,entry)
    assert h.get(h.state(),2)==17
    h.event(6,entry);h.event(6,entry);h.event(6,entry)
    assert h.get(h.state(),2)==19
    h.string(h.user()+2110,b'R');h.event(6,entry);h.event(6,entry)
    h.string(h.user()+2110,b'N');h.event(6,entry);h.event(6,entry)
    assert h.get(h.state(),2)==265
    # Model quoter return: host editor context now owns a fresh reply handle.
    h.put(h.user()+2738,h.handle(b'Quoted reply'));h.event(6,entry)
    assert h.get(h.state(),2)==27
    h.event(6,entry);h.put(h.state(),1000,2);h.event(6,entry);h.event(10,entry)
   names=[n for n,args in h.events]
   assert names.count('listtexthandle')==2 and names.count('sendtomodulebyid')==4
  compare(str(('session',answer)),scenario);count+=1
 for selectors,key in ((b'ZZ',b'Z'),(b'AZB',b'Z'),(b'AZB',b'X'),(b'',b'Z')):
  def scenario(h):
   records=[]
   for i,ch in enumerate(selectors):
    rec=bytearray(264);rec[0:5]=b'\x04Test';rec[256:260]=pack('>HH',i+20,i+30);rec[262]=ch;records.append(bytes(rec))
   for entry in (1,2):
    h.put(c.GLOBALS+172,entry,2);h.put(h.state(),303,2)
    h.put(h.state()+614,h.handle(b''.join(records)) if records else 0);h.put(h.state()+618,len(records),2)
    h.string(h.user()+2110,key);h.event(6,entry)
   transfers=[a for n,a in h.events if n=='entertransfer']
   assert len(transfers)==(2 if key[0] in selectors else 0)
   if transfers:assert transfers[0][2:4]==[selectors.rindex(key)+20,selectors.rindex(key)+30]
  compare(str(('selectors',selectors,key)),scenario);count+=1
 for mails in (0,1,3):
  def scenario(h):
   h.answers['loadconf']=1
   h.answers['hasnextmsgto']=[1]*mails+[0]
   h.put(c.GLOBALS+154,h.user()+290);h.event(17)
   assert sum(n=='toggledeletemsg' for n,a in h.events)==mails
  compare(str(('new-account',mails)),scenario);count+=1
 print('PASS',count,'Email state/session comparisons')
if __name__=='__main__':main()
