"""Independent complete prompt bytes and archived host autoaccept consumption."""
from pathlib import Path
from struct import pack
import sys
sys.path.insert(0,str(Path(__file__).parent))
import check_prod_editor as e
c=e.c
def run():
 count=0
 for n in (0,1,3):
  for entry in (0,1):
   results=[]
   for compiled in (False,True):
    h=e.Host(compiled);h.protocols=[(b'First',10,1,b'A'),(b'Second',20,2,b'B'),(b'Third',30,3,b'C')][:n]
    v=h.setup(205,caller=entry);h.event(6,entry);h.put(v,207,2);h.event(6,entry)
    u=h.users[entry];assert h.get(u+1706,2)==n+2
    prompt=bytes(h.cpu.mem_read(u+908,1810));consumed=[]
    raw=(Path(__file__).resolve().parents[2]/'cross-build/out/host-terminal/host.raw').read_bytes()
    h.cpu.mem_write(0x315c4,raw[0x315c4:0x31710]);h.cpu.ctl_remove_cache(0x315c4,0x31710)
    h.put(0x50000+0x18a8,h.get(c.GLOBALS+30));h.put(0x50000+0x1936,entry+1,2)
    for key in b'Q?'+b'ABC'[:n]:
     text=h.reserve(256);frame=pack('>IIHH',c.RETURN,text,key,0)
     h.cpu.mem_write(c.STACK-len(frame),frame);h.cpu.reg_write(c.SP,c.STACK-len(frame))
     h.cpu.emu_start(0x315c4,c.RETURN,count=100000)
     assert h.cpu.reg_read(c.PC)==c.RETURN and h.get(c.STACK-2,1)==1
     assert h.pstring(u+2110)==bytes([key])
     consumed.append((h.pstring(text),h.pstring(u+2110),h.get(u+1708,2)))
    results.append((prompt,h.observed(),consumed))
   if results[0]!=results[1]:
    print('prompt differences',[(i,a,b)for i,(a,b)in enumerate(zip(results[0][0],results[1][0]))if a!=b][:40])
   assert results[0]==results[1],(n,entry)
   count+=1
 for callback in ('clearprompt','setprompttype','promptuser','clearprotoinfo','addfiletoque','entertransfer'):
  results=[]
  for compiled in (False,True):
   h=e.Host(compiled);v=h.setup(205);h.put(h.users[0]+3722,h.handle(bytes(410)));h.event()
   h.put(h.private[0]+4,h.handle(bytes(414)))
   h.put(v,207 if callback in ('clearprompt','setprompttype','promptuser') else 208,2)
   h.string(h.users[0]+2110,b'Z');h.switch_at=callback;h.event()
   assert h.get(c.GLOBALS+172,2)==2 and h.get(c.GLOBALS+166,2)==3
   results.append((h.observed(),tuple(bytes(h.cpu.mem_read(u+908,1810))for u in h.users)))
  assert results[0]==results[1],callback
  count+=1
 print('PASS',count,'independent Editor full prompt/host consumer comparisons')
if __name__=='__main__':run()
