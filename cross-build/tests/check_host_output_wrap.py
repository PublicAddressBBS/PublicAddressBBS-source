"""Trace original DoFilter caller3735 through actual ANSI/ASCII filters."""
import sys
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parent))
from check_prod_mail_email import *
raw=(ROOT/'cross-build/out/host-terminal/host.raw').read_bytes()
for ansi in (0,1):
 for flag in (0,1,2):
  h=EmailHost(False)
  for a,b in ((0x1541a,0x15626),(0x62bc4,0x66a00)):
   h.cpu.mem_write(a,raw[a:b]);h.cpu.ctl_remove_cache(a,b)
  h.put(0x50000+0x18a8,h.get(c.GLOBALS+30));h.put(0x50000+0x1936,1,2)
  u=h.user();h.put(u+523,ansi,1);h.put(u+524,10,2);h.put(u+526,24,2);h.put(u+3735,flag,1);h.put(u+3694,h.handle(bytes(100)))
  payload=b'one two three four five';buf=h.reserve(len(payload));h.cpu.mem_write(buf,payload);length=h.reserve(4)
  frame=pack('>IIIII',c.RETURN,length,len(payload),buf,0);h.cpu.mem_write(c.STACK-len(frame),frame);h.cpu.reg_write(c.SP,c.STACK-len(frame))
  h.cpu.emu_start(0x1541a,c.RETURN,count=100000)
  assert h.cpu.reg_read(c.PC)==c.RETURN and h.cpu.reg_read(c.SP)==c.STACK-4
  result=h.get(c.STACK-4);output=bytes(h.cpu.mem_read(result,h.get(length)))
  print(ansi,flag,repr(output))
  assert output==(b'one two\r\nthree\r\nfour five' if flag else payload)
print('PASS 6 archived host output word-wrap cases')
