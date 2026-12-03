"""Protocol selection and cancellation/countdown original/rebuilt execution."""
from pathlib import Path
import sys
sys.path.insert(0,str(Path(__file__).parent))
import check_prod_trans as t

def run():
 count=0
 for stage in(14,26,67,70):
  for n in(0,1,2,3):
   for entry in(1,2):
    def go(h):
     h.put(t.c.GLOBALS+172,entry,2)
     h.protocols=[(b'ZModem',12,3,b'Z'),(b'Ascii',14,0,b'A'),(b'Duplicate',22,1,b'Z')][:n]
     h.setup(stage);h.event(entry=entry)
     assert any(e[0]=='promptuser'for e in h.events)
     assert h.get(h.user()+1706,2)==n+(3 if stage in(14,26)else 2)
    t.pair(f'protocol prompt {stage}/{n}/{entry}',go);count+=1
 for stage in(15,27,68,71):
  for text in(b'Z',b'A',b'?',b'Q',b'!',b'B',b'0'):
   def go(h):
    h.protocols=[(b'ZModem',12,3,b'Z'),(b'Ascii',14,0,b'A'),(b'Duplicate',22,1,b'Z')]
    h.setup(stage,text);h.event()
    calls=[e for e in h.events if e[0]=='entertransfer']
    if text in(b'Z',b'A'):
     assert len(calls)==1
     assert calls[0][1][-2:]==([22,1]if text==b'Z'else[14,0]),calls
    else:assert not calls
   t.pair(f'protocol select {stage}/{text!r}',go);count+=1
 for cancel in(0,1):
  for entry in(1,2):
   def go(h):
    h.put(t.c.GLOBALS+172,entry,2);h.setup(501);h.event(entry=entry)
    q=h.state();assert h.get(q,2)==502
    for second in range(1,11):
     h.tick=100+60*second
     if cancel and second==4:h.put(h.user()+864,1)
     h.event(entry=entry)
     if cancel and second==4:
      assert h.get(q,2)==6;break
    assert any(e[0]=='disconnect'for e in h.events)==(not cancel)
   t.pair(f'countdown {cancel}/{entry}',go);count+=1
 for phase in(15,16,27,28):
  def go(h):
   h.setup(phase,b'Z');q=h.state()
   h.cpu.mem_write(q+54,b'\xaa'*32)
   source=h.get(h.get(q+14))if phase in(15,16)else q+140
   h.cpu.mem_write(source,b'\xcc'*32);h.string(source,b'short.txt')
   h.event()
   assert h.pstring(q+54)==b'short.txt'
  t.pair(f'bounded filename {phase}',go);count+=1
 print('PASS',count,'Transfers protocol comparisons')
if __name__=='__main__':run()
