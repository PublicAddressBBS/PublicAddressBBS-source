"""Independent dimension-prompt records and archived host autoaccept consumer."""
from pathlib import Path
import sys
from struct import pack
sys.path.insert(0,str(Path(__file__).parent))
from check_prod_navigation import Host,ROOT,c
def snapshot(name,phase,compiled,caller):
 h=Host(name,compiled);h.stage(phase,True,caller);h.event(caller=caller)
 u=h.users[caller];handle=h.get(u+1710);data=h.get(handle)
 record=bytes(h.cpu.mem_read(data,h.sizes[handle]))
 assert record[:2]==b'\0\r' and record[5]==8 and record[261]==152
 prompt=bytearray(h.cpu.mem_read(u+908,1810));prompt[802:806]=bytes(4)
 raw=(ROOT/'cross-build/out/host-terminal/host.raw').read_bytes()
 h.cpu.mem_write(0x315c4,raw[0x315c4:0x31710]);h.cpu.ctl_remove_cache(0x315c4,0x31710)
 h.put(0x50000+0x18a8,h.get(c.GLOBALS+30));h.put(0x50000+0x1936,caller+1,2)
 text=h.reserve(256);frame=pack('>IIHH',c.RETURN,text,13,0)
 h.cpu.mem_write(c.STACK-len(frame),frame);h.cpu.reg_write(c.SP,c.STACK-len(frame))
 h.cpu.emu_start(0x315c4,c.RETURN,count=100000)
 assert h.cpu.reg_read(c.PC)==c.RETURN and h.cpu.reg_read(c.SP)==c.STACK-2
 expected=b'80' if phase in (5,23) else b'24'
 assert h.get(c.STACK-2,1)==1 and h.pstring(text)==expected and h.pstring(u+2110)==expected
 return bytes(prompt),record,h.pstring(text),h.pstring(u+2110),h.get(u+1708,2)
def run():
 n=0
 for name,phase in [('Defaults',5),('Defaults',7),('NewUser',23),('NewUser',25)]:
  for caller in (0,1):
   assert snapshot(name,phase,False,caller)==snapshot(name,phase,True,caller),(name,phase,caller)
   n+=1
 print('PASS',n,'dimension record and real host autoaccept comparisons')
if __name__=='__main__':run()
