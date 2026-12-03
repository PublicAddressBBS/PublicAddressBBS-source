"""Differential executable DeleteMsg checks including callback-mutated selection."""
import sys
from pathlib import Path
sys.path.insert(0,str(Path(__file__).parent))
from check_pick_thread import ThreadHost,pair,c

def run():
 count=0
 for phase in (0,1,2,0xffffffff):
  for physical in (0,11,0xffffffff):
   for sender in (23,77):
    for owner in (23,99):
     for sysop in (0,1,128,255):
      for inp in (b'',b'Y',b'N',b'YES',b'y'):
       def case(h):
        h.put(h.slot,phase);h.put(h.context+600,physical);h.put(h.context+60,sender)
        h.put(h.get(h.conf)+66,owner);h.put(h.user+522,sysop,1);h.input(inp);h.event()
       pair(case,'DeleteMsg');count+=1
 for answer in (0,1,2,255):
  for selected in (1,2,3):
   def confirmation(h):
    h.event();assert h.get(h.slot)==1;h.answer=answer;h.input(b'Y');h.put(h.context+596,selected);h.event()
    assert h.get(h.slot)==0 and h.get(h.context+596)==selected-1
    assert h.get(h.context+600)==[0,11,22][selected-1]
    assert h.get(h.context+609,1)==1
   pair(confirmation,'DeleteMsg');count+=1
 for physical in (0,33):
  def stale(h):
   h.event();h.input(b'Y')
   def rebuild(x):x.put(x.context+600,physical);x.put(x.context+596,3)
   h.mutations['rebuild']=rebuild;h.event()
   assert sum(n=='toggledeletemsg' for n,_ in h.events)==int(physical>0)
  pair(stale,'DeleteMsg');count+=1
 def reentry(h):
  first=h.user;replacement=h.handle(bytes(882))
  def popped(x):x.put(first+3736,replacement);x.put(c.GLOBALS+172,2,2)
  h.put(h.context+600,0);h.mutations['popmodule']=popped;h.event()
  assert h.memory[-1]==(0xa02a,replacement)
 pair(reentry,'DeleteMsg');count+=1
 def callerchange(h):
  oldctx=h.context;olduser=h.user
  def rebuilt(x):x.put(c.GLOBALS+172,2,2);x.put(oldctx+600,0)
  h.mutations['rebuild']=rebuilt;h.event()
  assert h.memory[-1]==(0xa02a,h.get(olduser+3736))
 pair(callerchange,'DeleteMsg');count+=1
 def concurrent(h):
  h.event();h.put(c.GLOBALS+172,2,2);h.event();h.input(b'N');h.event()
  h.put(c.GLOBALS+172,1,2);assert h.get(h.slot)==1;h.input(b'Y');h.event()
 pair(concurrent,'DeleteMsg');count+=1
 def noop(h):
  for n in set(range(1,33))-{6}:h.event(n)
  h.put(c.GLOBALS,12);h.event()
  assert not h.events and not h.memory
 pair(noop,'DeleteMsg');count+=1
 from check_message_navigation import READER,REBUILD
 for index in ([11,22,33],[11,33],[],[33]):
  for phase in (0,1):
   for physical in (22,33):
    def real_rebuild(h):
     h.cpu.mem_write(0x30000,READER);h.put(h.context+614,REBUILD)
     h.rebuild_index=index;h.put(h.context+610,128,1);h.put(h.context+600,physical)
     h.put(h.slot,phase);h.input(b'Y');h.event()
     assert h.get(h.context+610,1)==0
     assert any(n=='buildmsgnumindex' for n,_ in h.events)
    pair(real_rebuild,'DeleteMsg');count+=1
 print('DeleteMsg:',count,'original/rebuilt cases passed')
if __name__=='__main__':run()
