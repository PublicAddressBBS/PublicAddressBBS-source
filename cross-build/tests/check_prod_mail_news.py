"""Prod original/rebuilt mail/news tests. Real ABI, two callers, reentry and ownership."""
from pathlib import Path
from struct import pack
import sys
ROOT=Path(__file__).resolve().parents[2]
sys.path[:0]=[str(ROOT/'cross-build/out/test-deps'),str(ROOT/'cross-build/tests')]
import check_modules as c
from unicorn.m68k_const import UC_M68K_REG_A4 as A4, UC_M68K_REG_D2 as D2

NAMES={'CheckEMail':'Check EMail','SystemNews':'System News','WriteNews':'Write News'}
ENTRIES={'CheckEMail':0x64,'SystemNews':0x6e,'WriteNews':0x9c}
class MailHost(c.Host):
 def __init__(self,unit,compiled):
  original=c.read_fork(c.apple_double_fork(next((ROOT/'extracted/PA-BBSv1.0b4d6').rglob(NAMES[unit]+'.rsrc')).read_bytes()))
  r=c.package(ROOT/'cross-build/out'/unit.lower()/(unit+'.bin'))[1] if compiled else original
  specs=c.specifications()[0].copy();specs[0x36c//4]=('getdirid',['string','pointer','longint','pointer'],'oserr')
  super().__init__(r[b'XTRN',42].data,r,specs)
  self.unit=unit;self.compiled=compiled;self.users=[self.reserve(6000) for _ in range(2)]
  self.put(c.GLOBALS,0x0100b002);self.put(c.GLOBALS+30,self.handle(b''.join(pack('>I',self.handle_at(u)) for u in self.users)))
  self.module=self.reserve(64);self.put(c.GLOBALS+42,self.handle(pack('>I',self.handle_at(self.module))))
  self.put(c.GLOBALS+166,1,2);self.put(c.GLOBALS+172,1,2);self.put(c.GLOBALS+76,7,2);self.put(c.GLOBALS+80,123);self.put(c.GLOBALS+96,234)
  for i,u in enumerate(self.users):
   self.put(u+856,self.handle(bytes(8)));self.put(u+290,i+10);self.string(u+294,[b'Caller A',b'Caller B'][i])
  for slot in specs:self.put(c.GLOBALS+274+slot*4,c.CALLBACK+slot*2)
  self.answers={};self.locks=[];self.disposed=[];self.writes=[];self.reentry={};self.confs=[];self.snapshots=[]
  self.cpu.reg_write(A4,0x70000)
  if not compiled:self.address=c.CODE+ENTRIES[unit]
 def user(self):return self.users[self.get(c.GLOBALS+172,2)-1]
 def private_slot(self):return self.get(self.get(self.user()+856))
 def state(self):return self.get(self.get(self.private_slot()))
 def event(self,event=6,entry=1):
  self.put(c.GLOBALS+152,event,2);self.put(c.GLOBALS+172,entry,2)
  self.cpu.mem_write(c.STACK-12000,b'\x5a'*11992)
  self.invoke()
 def callback(self,slot):
  name=self.specs[slot][0];sp=self.cpu.reg_read(c.SP);p=sp+4
  # Pascal VAR arguments below refer to caller storage, never synthetic shortcuts.
  if name=='getdirid':
   self.put(self.get(p),777);self.put(self.get(p+8),9,2)
  if name=='writemsg':
   self.writes.append((bytes(self.cpu.mem_read(self.get(p),286)),bytes(self.cpu.mem_read(self.get(self.get(p+4)),self.sizes[self.get(p+4)]))))
  if name in ('hasnextmsgto','hasnextnewmsgto','hasnextnewmsg'):
   offset=4 if name!='hasnextmsgto' else 0
   self.put(self.get(p+offset),33)
  if name=='readnextnewmsghead':
   header=self.get(p);self.cpu.mem_write(header,bytes(286));self.put(header+202,3000000000);self.put(self.get(p+8),33)
  super().callback(slot);ret=self.cpu.reg_read(c.SP)
  if name=='loadconf':
   h=self.get(self.get(p));self.confs.append(h);self.cpu.mem_write(self.get(h),b'\xa5'*512)
  if name=='readmessagebynum':self.put(ret,self.handle(b'Body\rSecond line'))
  elif name in self.answers:
   value=self.answers[name]
   if isinstance(value,list):value=value.pop(0)
   result=self.specs[slot][2];width=1 if result=='boolean' else 2 if result in ('integer','oserr') else 4
   self.put(ret,value,width)
  if name in self.reentry:self.reentry[name](self)
 def trap(self,op):
  if op in (0xa029,0xa02a):self.locks.append((op,self.cpu.reg_read(c.A0)))
  if op==0xa023:self.disposed.append(self.cpu.reg_read(c.A0))
  super().trap(op)
 def outcome(self):
  users=[]
  for u in self.users:
   private=self.get(self.get(self.get(u+856)));editor=self.get(u+2738)
   state=bytes(self.cpu.mem_read(self.get(private),self.sizes[private])) if private in self.sizes else private
   users.append((state,editor))
  return self.events,users,self.locks,self.disposed,self.writes,[bytes(self.cpu.mem_read(self.get(h),512)) for h in self.confs],self.get(self.module+40),self.get(c.GLOBALS+76,2)

def pair(unit,scenario):
 out=[]
 for compiled in (False,True):
  h=MailHost(unit,compiled);scenario(h);out.append(h.outcome())
 if out[0]!=out[1]:
  for i,(a,b) in enumerate(zip(*out)):
   if a!=b:print('DIFF',unit,i,a,b)
  raise AssertionError(unit+' original/rebuilt mismatch')

def main():
 count=0
 for reply in (b'Y',b'N',b'y',b'YY',b''):
  for link in (0,-1):
   def s(h):
    h.answers.update(hasnextmsgto=1,hasnextnewmsgto=1,loadmsgqscan=12,link=link)
    h.event();h.string(h.user()+2110,reply);h.event();h.event()
   pair('CheckEMail',s);count+=1
 for anymail in (0,1):
  for newmail in (0,1):
   def s(h):
    h.answers.update(hasnextmsgto=anymail,hasnextnewmsgto=newmail,loadmsgqscan=12)
    h.event(entry=1);h.event(entry=2)
   pair('CheckEMail',s);count+=1
 for err in (0,-43):
  for body in (False,True):
   for existing in (0,1):
    for written in (0,1):
     def s(h):
      h.answers.update(getdirid=err,loadconf=existing,writemsg=written)
      for entry in (1,2):
       h.event(8,entry);assert h.get(h.private_slot())!=0;h.event(6,entry)
       if body:h.put(h.user()+2738,h.handle(b'New news\r'))
       h.event(6,entry);h.event(6,entry);h.event(10,entry)
      names=[e[0] for e in h.events]
      assert names.count('entereditor')==2
      assert names.count('writemsg')==(2 if err==0 and body else 0),(h.compiled,err,body,existing,written,names)
      assert len(h.disposed)==2+(2 if err==0 and body else 0)
     pair('WriteNews',s);count+=1
 for directory in (0,-43):
  for existing in (0,1):
   for messages in (0,1):
    def s(h):
     h.answers.update(getdirid=directory,loadconf=existing,loadmsgqscan=4,hasnextnewmsg=messages,readnextnewmsghead=[1,0,1,0],savemsgqscan=1)
     h.event(1)
     for entry in (1,2):
      h.event(8,entry);assert h.get(h.private_slot())!=0
      for _ in range(9 if directory==0 and messages else 3):h.event(6,entry)
      h.event(10,entry)
     names=[e[0] for e in h.events]
     assert names.count('listtexthandle')==(2 if directory==0 and messages else 0)
     assert names.count('savemsgqscan')==(2 if directory==0 and messages else 0)
     assert len(h.disposed)==2+(2 if directory==0 and messages else 0),(h.compiled,directory,existing,messages,h.disposed,h.events)
    pair('SystemNews',s);count+=1
 print('PASS',count,'original/rebuilt Prod mail/news scenarios')
if __name__=='__main__':main()
