"""Production local-upload chooser, storage decisions and description preview."""
from pathlib import Path
import sys
sys.path.insert(0,str(Path(__file__).parent))
import check_prod_trans_positive as t
c=t.c
class Host(t.Host):
 def __init__(self,compiled):
  super().__init__(compiled);self.config=self.handle(bytes(256));self.put(c.GLOBALS+4,self.config)
  self.put(c.GLOBALS+66,23,2);self.current_resource=10
  self.local_good=True;self.volume=7;self.directory=123;self.alert=2;self.saved=[]
 def callback(self,slot):
  name=self.specs[slot][0];p=self.cpu.reg_read(c.SP)+4
  if name=='savenewdesc':
   desc=self.get(p+8);self.put(desc+70,2047);self.saved.append(bytes(self.cpu.mem_read(desc,138)))
  super().callback(slot)
 def trap(self,op):
  sp=self.cpu.reg_read(c.SP)
  if op==0xa260:
   pb=self.cpu.reg_read(c.A0);assert self.cpu.reg_read(c.D0)==5
   self.events.append(('movefile',[self.pstring(self.get(pb+18)),self.get(pb+22,2),self.get(pb+36),self.get(pb+48)]));self.put(pb+16,0,2);self.cpu.reg_write(c.D0,0);return
  if op==0xa994:self.put(sp,self.current_resource,2);return
  if op==0xa998:
   self.current_resource=self.get(sp,2);self.events.append(('resource-file',[self.current_resource]));self.cpu.reg_write(c.SP,sp+2);return
  if op==0xa9ea and self.get(sp,2)==2:
   reply=self.get(sp+2);self.put(reply,int(self.local_good),1);self.string(reply+10,b'Local upload');self.put(0x398,self.directory);self.put(0x214,-self.volume,2);self.cpu.reg_write(c.SP,sp+28);return
  if op==0xa985:
   assert self.current_resource==self.get(c.GLOBALS+66,2) and self.get(sp)==0
   self.events.append(('alert',[self.get(sp+4,2),self.alert]));self.put(sp+6,self.alert,2);self.cpu.reg_write(c.SP,sp+6);return
  if op==0xa880:
   dest=self.get(sp+4);self.put(dest,self.get(sp,2),2);self.put(dest+2,self.get(sp+2,2),2);self.cpu.reg_write(c.SP,sp+8);return
  super().trap(op)
 def observed(self):return super().observed()+(self.saved,bytes(self.cpu.mem_read(self.get(self.config),256)))

def run():
 count=0
 for good in(0,1):
  for directory,volume,alert in((123,7,2),(456,7,2),(123,8,2),(123,8,1),(456,7,4),(456,7,1)):
   for save in(0,1):
    def go(h):
     h.setup(24);h.put(h.user()+854,1,1);q=h.state();trans=h.get(h.get(q+10));h.put(trans,123);h.put(trans+4,7,2)
     h.local_good=good;h.directory=directory;h.volume=volume;h.alert=alert;h.answers['savenewdesc']=save
     h.event();assert h.get(q,2)==6;assert bool(h.saved)==bool(good)
     expected=[] if not good or(directory==123 and volume==7)else([135,133]if volume!=7 and alert==1 else[135]if volume!=7 else[134])
     assert [a[0]for n,a in h.events if n=='alert']==expected
     assert [a[0]for n,a in h.events if n=='resource-file']==[v for _ in expected for v in(23,10)]
     assert h.current_resource==10
     assert sum(n=='movefile'for n,a in h.events)==int(good and volume==7 and directory!=123 and alert==1)
     assert sum(n=='duplicatefile'for n,a in h.events)==int(good and((volume!=7 and alert==1)or(volume==7 and directory!=123 and alert==4)))
     assert sum(n=='deletefile'for n,a in h.events)==int(good and volume!=7 and alert==1)
    t.t.pair(f'localupload {good}/{directory}/{volume}/{alert}/{save}',go,Host);count+=1
 for text in(b'',b'keywords',b'A'*50):
  def go(h):
   h.setup(22,text);h.string(h.state()+140,b'uploaded.txt');h.event();assert len(h.output)==2
  t.t.pair(f'preview {text!r}',go,Host);count+=1
 print('PASS',count,'Transfers local upload comparisons')
if __name__=='__main__':run()
