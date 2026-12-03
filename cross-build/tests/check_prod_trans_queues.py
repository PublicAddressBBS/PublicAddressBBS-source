"""Successful/failed transfer queue completion and byte accounting."""
from pathlib import Path
import sys
sys.path.insert(0,str(Path(__file__).parent))
import check_prod_trans_positive as t
c=t.c
class Host(t.Host):
 def __init__(self,compiled):
  super().__init__(compiled)
  self.config=self.handle(bytes(256));self.put(c.GLOBALS+4,self.config)
  self.queue_snapshots=[];self.saved_descriptions=[]
 def callback(self,slot):
  name=self.specs[slot][0];p=self.cpu.reg_read(c.SP)+4
  if name=='savedescbyindex':
   self.saved_descriptions.append(bytes(self.cpu.mem_read(self.get(p+10),138)))
  if name=='clearprotoinfo':
   h=self.get(p);self.queue_snapshots.append(bytes(self.cpu.mem_read(self.get(h),self.sizes[h])))
   self.put(self.get(h)+282,0,2);self.put(self.get(h)+284,0,2)
  super().callback(slot)
 def observed(self):return super().observed()+(bytes(self.cpu.mem_read(self.get(self.config),256)),self.queue_snapshots,self.saved_descriptions)
 def setup_queue(self,upload,good,free,failed,disconnect):
  self.setup(600 if upload else 500)
  q=self.state();info=self.get(self.get(q+34));self.put(info+282,len(good),2);self.put(info+284,len(good),2);self.put(info+152,failed,1)
  self.put(q+534,disconnect,1)
  trans=self.get(q+10);self.put(self.get(trans)+50,free,1)
  for i,success in enumerate(good):
   f=info+320+86*i;self.string(f,('file%d.txt'%i).encode());self.put(f+74,2047);self.put(f+84,success,1)
   if upload:
    desc=self.handle(bytes(146));d=self.get(desc);self.put(d,trans);self.put(d+4+70,2047);self.put(d+142,0)
    self.put(f+80,desc)
   else:self.put(f+80,trans)

def run():
 count=0
 for upload in (False,True):
  for good in ((1,),(0,),(1,0),(0,1)):
   for free in (0,1):
    for failed in (0,1):
     def action(h):
      h.setup_queue(upload,good,free,failed,1);h.event()
      assert len(h.queue_snapshots)==1
     t.t.pair(f'queue {upload}/{good}/{free}/{failed}',action,Host);count+=1
 for success in(0,1):
  for free in(0,1):
   def action(h):
    h.setup_queue(False,(1,0,1),free,0,0)
    h.loaded=h.handle(bytes(138));d=h.get(h.loaded);h.string(d,b'existing.txt');h.put(d+82,4,2)
    h.answers['savedescbyindex']=success
    h.event()
    assert h.get(h.get(h.config)+92,2)==2
    assert len(h.saved_descriptions)==2
    assert len([e for e in h.events if e[0]=='logerrorstring'])==(0 if success else 2)
   t.t.pair(f'download save {success}/{free}',action,Host);count+=1
 print('PASS',count,'Transfers queue comparisons')
if __name__=='__main__':run()
