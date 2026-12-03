"""Feedback runtime parity; preferences callbacks are exercised separately."""
import sys
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parent))
from check_prod_mail_news import *
from dataclasses import replace
NAMES['Feedback']='Feedback';ENTRIES['Feedback']=0xdb4
class FeedbackHost(MailHost):
 def __init__(self,compiled,count,total=4):
  super().__init__('Feedback',compiled)
  self.put(c.GLOBALS+20,total)
  users=bytearray(104*max(total,1))
  for i in range(max(total,1)):
   users[i*104:i*104+4]=pack('>I',i+1);name=('Account '+str(i+1)).encode();users[i*104+4:i*104+5+len(name)]=bytes([len(name)])+name
  self.put(c.GLOBALS+24,self.handle(users))
  data=b''
  for i in range(count):data+=pack('>I',i+2)+bytes([4])+b'Note'+bytes(37)
  self.resources[b'FDBK',0]=replace(self.resources[b'FDBK',0],data=data)
  self.specs[0x414//4]=('findmodulebytype',['ostype','pointer'],'boolean');self.put(c.GLOBALS+274+0x414,c.CALLBACK+0x414//2)
  self.destination=True;self.packets=[]
 def event(self,event=6,entry=1):
  if not self.compiled:self.cpu.reg_write(D2,c.CODE)
  super().event(event,entry)
 def callback(self,slot):
  name=self.specs[slot][0];sp=self.cpu.reg_read(c.SP);p=sp+4
  if name=='findmodulebytype' and self.destination:self.put(self.get(p),7,2)
  if name=='sendtomodulebyid':
   packet=self.get(p+6);self.packets.append(bytes(self.cpu.mem_read(packet,130)))
  super().callback(slot)
  if name=='findmodulebytype':self.put(self.cpu.reg_read(c.SP),int(self.destination),1)
  if name=='sendtomodulebyid':self.events[-1][1][1]=self.packets[-1]
 def trap(self,op):
  sp=self.cpu.reg_read(c.SP)
  if op==0xa9ee and self.get(sp,2)==1:
   txt=self.pstring(self.cpu.reg_read(c.A0));self.cpu.reg_write(c.D0,int(txt) if txt.lstrip(b'+-').isdigit() else 0);self.cpu.reg_write(c.SP,sp+2);return
  if op==0xa86b:
   self.put(sp+4,self.get(sp+2,2),2);self.cpu.reg_write(c.SP,sp+4);return
  super().trap(op)
 def outcome(self):
  base=super().outcome()
  prompts=[]
  for u in self.users:
   entries=[]
   for i in range(self.get(u+1706,2)):
    h=self.get(u+1710+i*4);p=self.get(h);entries.append((self.get(p,2),self.pstring(p+2),self.pstring(p+258)))
   prompts.append((self.pstring(u+908),self.get(u+1164,2),self.pstring(u+1166),self.get(u+1679,1),self.get(u+1684,1),self.get(u+1706,2),entries))
  return base,prompts

def main():
 count=0
 for records in (0,1,3,8,9):
  for total in (0,4):
   for choice in (b'',b'1',b'2',b'Q'):
    if records==0 and choice!=b'':continue
    for destination in (False,True):
     values=[]
     for compiled in (False,True):
      h=FeedbackHost(compiled,records,total);h.destination=destination;h.event(1)
      for entry in (1,2):
       h.event(8,entry);assert h.get(h.private_slot())!=0;h.event(6,entry);h.string(h.user()+2110,choice);h.event(6,entry);h.event(6,entry);h.event(10,entry)
      h.event(2);values.append(h.outcome())
     if values[0]!=values[1]:
      print('case',records,total,choice,destination)
      for i,(a,b) in enumerate(zip(*values)):
       if a!=b:print('DIFF',i,a,b)
      raise AssertionError('Feedback mismatch')
     count+=1
 print('PASS',count,'Feedback original/rebuilt runtime scenarios')
if __name__=='__main__':main()
