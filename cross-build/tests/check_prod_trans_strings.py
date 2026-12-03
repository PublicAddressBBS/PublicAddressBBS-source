"""Defined destination-tail preservation in search masks and upload keywords."""
from pathlib import Path
import sys
sys.path.insert(0,str(Path(__file__).parent))
import check_prod_trans_positive as t
c=t.c
def run():
 count=0
 for phase in (11,32,44,47,50,22):
  for length in (0,1,44,45,46,255):
   for entry in (1,2):
    def go(h):
     h.put(c.GLOBALS+172,entry,2);h.setup(phase);q=h.state()
     offset,size=(230,46)if phase==22 else(278,256)
     h.cpu.mem_write(q+offset,b'\xaa'*size)
     h.cpu.mem_write(h.user()+2110,b'\xcc'*256);h.string(h.user()+2110,b'X'*length)
     h.event(entry=entry)
     actual=bytes(h.cpu.mem_read(q+offset,size))
     copied=min(length,size-1)
     expected=(bytes([copied])+b'X'*copied+b'\xaa'*(size-copied-1))if(length or phase==22)else b'\xaa'*size
     assert actual==expected,(phase,length,entry,actual.hex(),expected.hex())
    t.t.pair(f'string tails {phase}/{length}/{entry}',go,t.Host);count+=1
 print('PASS',count,'Transfers bounded search/keyword comparisons')
if __name__=='__main__':run()
