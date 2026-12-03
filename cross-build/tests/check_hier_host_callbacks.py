"""Execute archived host string conditions and Finder type/creator callbacks."""
from pathlib import Path
from struct import pack
import sys
sys.path.insert(0,str(Path(__file__).parent))
from check_user_path_setters import PathHost,c
from resources import read_fork,apple_double_fork
ROOT=Path(__file__).resolve().parents[2]
raw=(ROOT/'cross-build/out/host-terminal/host.raw').read_bytes()
class HostCallbacks(PathHost):
 def __init__(self):
  super().__init__('TextFile',False)
  self.cpu.mem_write(0,raw);self.base=0x280000;self.cpu.reg_write(c.A5,self.base)
  r=read_fork(apple_double_fork(next((ROOT/'extracted/PA-BBSv1.0b4d6').rglob('Public Address (FAT).rsrc')).read_bytes()))
  data=self.reserve(len(r[b'DATA',0].data));self.cpu.mem_write(data,r[b'DATA',0].data)
  self.cpu.mem_write(c.STACK-12,pack('>III',c.RETURN,data+4,self.base));self.cpu.reg_write(c.SP,c.STACK-12)
  self.cpu.emu_start(0x13a,c.RETURN,count=1000000)
  assert self.cpu.reg_read(c.PC)==c.RETURN
  self.put(self.base+0xeda,self.users[0]);self.file_error=0;self.probes=[]
 def trap(self,op):
  if op==0xa20c:
   pb=self.cpu.reg_read(c.A0);self.probes.append((self.pstring(self.get(pb+18)),self.get(pb+22,2),self.get(pb+48)))
   self.put(pb+32,int.from_bytes(b'TEXT','big'));self.put(pb+36,int.from_bytes(b'ttxt','big'))
   self.cpu.reg_write(c.D0,self.file_error&0xffffffff);return
  super().trap(op)
 def string_condition(self,expression,value):
  s=self.reserve(256);self.string(s,expression);v=self.reserve(256);self.string(v,value)
  frame=pack('>IIIH',c.RETURN,v,s,0);self.cpu.mem_write(c.STACK-len(frame),frame);self.cpu.reg_write(c.SP,c.STACK-len(frame))
  self.cpu.emu_start(0x547d4,c.RETURN,count=500000)
  assert self.cpu.reg_read(c.PC)==c.RETURN and self.cpu.reg_read(c.SP)==c.STACK-2
  return self.get(c.STACK-2,1),self.get(self.users[0]+2769,1)
 def file_type(self):
  s=self.reserve(256);self.string(s,b'Disk:File');kind=self.reserve(4);creator=self.reserve(4)
  frame=pack('>IIIIHI',c.RETURN,creator,kind,77,7,s)
  self.cpu.mem_write(c.STACK-len(frame),frame);self.cpu.reg_write(c.SP,c.STACK-len(frame))
  self.cpu.emu_start(0x174fa,c.RETURN,count=10000)
  assert self.cpu.reg_read(c.PC)==c.RETURN and self.cpu.reg_read(c.SP)==c.STACK
  return bytes(self.cpu.mem_read(kind,4)),bytes(self.cpu.mem_read(creator,4))
def run():
 cases=[]
 for operator in (b'=',b'!=',b'<>'):
  for quote in (b'',b'"',b"'"):
   for value in (b'Folder',b'Other'):
    h=HostCallbacks();expr=b'DIRECTORY'+operator+quote+b'Folder'+quote
    result=h.string_condition(expr,value)
    skip=(value!=b'Folder') if operator==b'=' else (value==b'Folder')
    assert result==(1,int(skip)),(expr,value,result)
    cases.append((expr.decode(),value.decode(),result))
 h=HostCallbacks();assert h.string_condition(b'DIRECTORY?',b'Folder')==(0,0);cases.append(('unknown','',(0,0)))
 for error in (0,-43,-37):
  h=HostCallbacks();h.file_error=error;result=h.file_type()
  assert result==((b'TEXT',b'ttxt') if not error else (b'    ',b'    ')),(error,result)
  assert h.probes==[(b'Disk:File',7,77)]
  cases.append(('filetype',error,result))
 print('PASS',len(cases),'actual Prod string-condition and Finder type/creator executions')
if __name__=='__main__':run()
