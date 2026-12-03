"""Independent Transfers queue side effects and original host prompt consumer."""
from pathlib import Path
from struct import pack
import sys
sys.path.insert(0,str(Path(__file__).parent))
import check_prod_trans_queues as q
t=q.t.t
c=t.c
class Host(q.Host):
 def __init__(self,compiled):
  super().__init__(compiled);self.queue_records=[];self.consumed=[]
 def callback(self,slot):
  name=self.specs[slot][0];p=self.cpu.reg_read(c.SP)+4
  if name=='addfiletoque':
   # Host $3459E: Boolean DontDup, handle, VAR FilesRec, Pascal stack order.
   h=self.get(p+2);record=bytes(self.cpu.mem_read(self.get(p+6),86))
   assert self.get(p,1)==0
   count=self.get(self.get(h)+284,2)+1
   old=bytes(self.cpu.mem_read(self.get(h),self.sizes[h]));size=410+86*count
   data=self.reserve(size);self.cpu.mem_write(data,old[:size]);self.put(h,data);self.sizes[h]=size
   self.put(data+284,count,2);self.cpu.mem_write(data+320+86*(count-1),record)
   self.queue_records.append(record)
  super().callback(slot)
  if name=='clearprotoinfo':
   # Host $3463C clears all410 bytes, restores config and current-file cursor.
   h=self.get(p);data=self.reserve(410);self.put(h,data);self.sizes[h]=410
   self.cpu.mem_write(data,bytes(self.cpu.mem_read(self.get(self.config)+164,38)))
   self.put(data+38,self.get(self.get(self.config)+150,2)*1024);self.put(data+282,1,2)
 def observed(self):
  queues=[(self.sizes[h],bytes(self.cpu.mem_read(self.get(h),self.sizes[h])))
          for u in self.users for off in (3718,3722,3726,3730) for h in [self.get(u+off)]]
  return super().observed()+(queues,self.queue_records,self.consumed)
 def consume(self,key,entry):
  raw=(t.ROOT/'cross-build/out/host-terminal/host.raw').read_bytes()
  self.cpu.mem_write(0x315c4,raw[0x315c4:0x31710]);self.cpu.ctl_remove_cache(0x315c4,0x31710)
  self.put(0x50000+0x18a8,self.get(c.GLOBALS+30));self.put(0x50000+0x1936,entry,2)
  text=self.reserve(256);frame=pack('>IIHH',c.RETURN,text,key,0)
  self.cpu.mem_write(c.STACK-len(frame),frame);self.cpu.reg_write(c.SP,c.STACK-len(frame))
  self.cpu.emu_start(0x315c4,c.RETURN,count=100000)
  assert self.cpu.reg_read(c.PC)==c.RETURN and self.get(c.STACK-2,1)==1
  assert self.pstring(self.user()+2110)==bytes([key])
  self.consumed.append((self.pstring(text),self.pstring(self.user()+2110),self.get(self.user()+1708,2)))

def run():
 count=0
 for stage in (14,26,67,70):
  for entry in (1,2):
   def go(h):
    h.put(c.GLOBALS+172,entry,2);h.setup(stage);h.event(entry=entry)
    assert h.get(h.user()+1706,2)==(5 if stage in(14,26)else 4)
    for key in b'Q?ZA':h.consume(key,entry)
   t.pair(f'host prompt {stage}/{entry}',go,Host);count+=1
 for stage in (15,16,27,28):
  for entry in (1,2):
   def go(h):
    h.put(c.GLOBALS+172,entry,2);h.setup(stage,b'Z');h.event(entry=entry)
    assert len(h.queue_records)==1
    if stage in(15,16):assert h.queue_records[0][:12]==b'\x0bfixture.txt'
   t.pair(f'queue insert {stage}/{entry}',go,Host);count+=1
 for upload in (False,True):
  for success in (0,1):
   def go(h):
    h.setup_queue(upload,(success,),0,0,0);h.put(h.get(h.config)+150,8,2);h.event()
    assert len(h.queue_snapshots)==1
    queue=h.get(h.user()+(3722 if upload else 3718))
    # setup_queue uses private curTransfer (download handle) for both branches.
    queue=h.get(h.state()+34)
    assert h.sizes[queue]==410 and h.get(h.get(queue)+282,2)==1
    assert h.get(h.get(queue)+38)==8192
   t.pair(f'queue clear {upload}/{success}',go,Host);count+=1
 import check_prod_trans_local as local
 class CreditHost(local.Host):
  def __init__(self,compiled):
   super().__init__(compiled);self.security=self.handle(bytes(64))
  def callback(self,slot):
   super().callback(slot)
   if self.specs[slot][0]=='getsecurity':self.put(self.cpu.reg_read(c.SP),self.security)
 for volume,alert in ((8,1),(7,4),(8,3),(7,3)):
  for error in (0,-43):
   def go(h):
    h.setup(24);h.put(h.user()+854,1,1);state=h.state();trans=h.get(h.get(state+10))
    h.put(trans,123);h.put(trans+4,7,2);h.put(c.GLOBALS+66,77,2)
    h.volume=volume;h.directory=456;h.alert=alert;h.answers['duplicatefile']=error
    h.event();copied=(volume,alert)in((8,1),(7,4))
    assert any(name=='duplicatefile'for name,args in h.events)==copied
    assert bool(h.saved)==(not copied or error==0)
    resources=[args[0]for name,args in h.events if name=='resource-file']
    assert resources and all(resources[i:i+2]==[77,10]for i in range(0,len(resources),2))
   t.pair(f'local copy/error {volume}/{alert}/{error}',go,local.Host);count+=1
 for enabled in (0,1,2,255):
  for credits in (-3,0,7):
   def go(h):
    h.setup(24);h.put(h.user()+854,1,1);state=h.state();trans=h.get(h.get(state+10))
    h.put(trans,123);h.put(trans+4,7,2);h.put(h.get(h.security)+36,enabled,1);h.put(h.get(h.security)+38,credits,2)
    h.event();calls=[args for name,args in h.events if name=='givecredits']
    assert calls==([[credits&0xffffffff,2]]if enabled else[]),calls
   t.pair(f'local credit {enabled}/{credits}',go,CreditHost);count+=1
 print('PASS',count,'independent Transfers queue/host consumer/local comparisons')
if __name__=='__main__':run()
