"""Execute Prod GetDirID itself to establish VAR volume ownership and gates."""
from pathlib import Path
from struct import pack
import sys
sys.path.insert(0,str(Path(__file__).parent))
from check_user_path_setters import PathHost,c
raw=(Path(__file__).resolve().parents[2]/'cross-build/out/host-terminal/host.raw').read_bytes()
class ResolveHost(PathHost):
 def __init__(self):
  super().__init__('SetUserDirectory',False)
  self.cpu.mem_write(0x1640c,raw[0x1640c:0x16544]);self.cpu.ctl_remove_cache(0x1640c,0x16544)
  self.volume_lookups=[];self.catalog=[];self.catalog_error=0;self.directory=True
 def instruction(self,cpu,address,size,data):
  sp=self.cpu.reg_read(c.SP)
  if address==0x17d90: # production FindChar's documented stack ABI
   value=self.pstring(self.get(sp+4));character=self.get(sp+12,2)
   i=value.find(bytes([character]));self.put(self.get(sp+8),i+1,2)
   self.put(sp+14,0x100 if i>=0 else 0,2);self.cpu.reg_write(c.SP,sp+14);self.cpu.reg_write(c.PC,self.get(sp));return
  if address==0x16648: # volume lookup delegates to the Mac Volume Manager
   volume=self.get(sp+6);name=self.pstring(self.get(sp+10));self.volume_lookups.append(name)
   self.put(volume,7,2);self.put(sp+14,0,2);self.cpu.reg_write(c.SP,sp+14);self.cpu.reg_write(c.PC,self.get(sp));return
  super().instruction(cpu,address,size,data)
 def trap(self,op):
  sp=self.cpu.reg_read(c.SP)
  if op==0xa260:
   pb=self.cpu.reg_read(c.A0)
   assert self.cpu.reg_read(c.D0)==9
   self.catalog.append((self.pstring(self.get(pb+18)),self.get(pb+22,2),self.get(pb+48)))
   self.put(pb+48,999);self.put(pb+30,0x10 if self.directory else 0,1)
   self.cpu.reg_write(c.D0,self.catalog_error&0xffffffff);return
  if op==0xa85d:
   bit=self.get(sp);ptr=self.get(sp+4);answer=(self.get(ptr+bit//8,1)&(0x80>>(bit%8)))!=0
   self.put(sp+8,0x100 if answer else 0,2);self.cpu.reg_write(c.SP,sp+8);return
  super().trap(op)
 def resolve(self,path,volume,parent=0):
  s=self.reserve(256);self.string(s,path);v=self.reserve(2);self.put(v,volume,2);d=self.reserve(4);self.put(d,12345)
  frame=pack('>IIIIIH',c.RETURN,d,parent,v,s,0)
  self.cpu.mem_write(c.STACK-len(frame),frame);self.cpu.reg_write(c.SP,c.STACK-len(frame))
  self.cpu.emu_start(0x1640c,c.RETURN,count=10000)
  assert self.cpu.reg_read(c.PC)==c.RETURN and self.cpu.reg_read(c.SP)==c.STACK-2
  return self.get(c.STACK-2,2),self.get(v,2),self.get(d)
def run():
 count=0
 for volume in (0,7,0xffff):
  for error in (0,-43):
   for directory in (False,True):
    h=ResolveHost();h.catalog_error=error;h.directory=directory
    result=h.resolve(b'Disk:Folder:',volume)
    expect_error=error if error else (0 if directory else -37)
    assert result==(expect_error&65535,volume or 7,999 if expect_error==0 else 12345),(volume,result)
    assert h.volume_lookups==([b'Disk'] if volume==0 else [])
    assert h.catalog==[(b'Disk:Folder:',volume or 7,0)]
    count+=1
 h=ResolveHost();assert h.resolve(b'',23)==(65536-43,23,12345) and not h.catalog;count+=1
 print('PASS',count,'actual Prod GetDirID executions; VAR volume and stale-nonzero behavior confirmed')
if __name__=='__main__':run()
