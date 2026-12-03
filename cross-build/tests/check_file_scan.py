"""Run original/rebuilt FileScan at its actual 68K host boundary."""
from pathlib import Path
import sys
ROOT=Path(__file__).resolve().parents[2]
sys.path[:0]=[str(ROOT/'cross-build/out/test-deps'),str(Path(__file__).parent)]
import check_modules as c
ORIGINAL=c.read_fork(c.apple_double_fork(next((ROOT/'extracted/PA-BBSv1.0b4d6').rglob('FileScan.rsrc')).read_bytes()))
SPECS=c.specifications()[0]|{0x414//4:('findmodulebytype',['ostype','pointer'],'boolean')}

class ScanHost(c.Host):
 def __init__(self,compiled,found,destination,event,signature):
  r=c.package(ROOT/'cross-build/out/filescan/FileScan.bin')[1] if compiled else ORIGINAL
  super().__init__(r[b'XTRN',42].data,r,SPECS)
  self.put(c.GLOBALS,signature); self.put(c.GLOBALS+152,event,2)
  for slot in SPECS:self.put(c.GLOBALS+274+slot*4,c.CALLBACK+slot*2)
  self.found=found;self.destination=destination;self.calls=[]
 def callback(self,slot):
  name=SPECS[slot][0];p=self.cpu.reg_read(c.SP)+4
  if name=='popmodule':
   self.calls.append((name,))
   # Pop changes active module and caller; the send must occur afterward.
   self.put(c.GLOBALS+166,19,2);self.put(c.GLOBALS+172,3,2)
  elif name=='findmodulebytype':
   assert self.calls==[('popmodule',)]
   self.calls.append((name,self.get(p+4)))
   if self.found:self.put(self.get(p),self.destination,2)
  elif name=='sendtomodulebyid':
   self.calls.append((name,self.get(p,2),self.get(p+2),self.get(p+6),self.get(p+10),self.get(c.GLOBALS+166,2),self.get(c.GLOBALS+172,2)))
  else:raise AssertionError(name)
  super().callback(slot)
  if name=='findmodulebytype':self.put(self.cpu.reg_read(c.SP),int(self.found),1)

def run():
 built=c.package(ROOT/'cross-build/out/filescan/FileScan.bin')[1]
 assert {k:v for k,v in ORIGINAL.items() if k[0]!=b'XTRN'}=={k:v for k,v in built.items() if k[0]!=b'XTRN'}
 count=0
 for event in range(-1,22):
  for found in (False,True):
   for destination in (1,37,32767,-1):
    for signature in (0x0100b002,0x0100b003,0):
     result=[]
     for compiled in (False,True):
      h=ScanHost(compiled,found,destination,event,signature);h.invoke();result.append(h.calls)
     assert result[0]==result[1],(event,found,destination,signature,result)
     expected=[]
     if signature==0x0100b002 and event==6:
      expected=[('popmodule',),('findmodulebytype',int.from_bytes(b'TRNS','big'))]
      if found:expected.append(('sendtomodulebyid',destination&65535,0,0,int.from_bytes(b'NEWF','big'),19,3))
     assert result[0]==expected,(result,expected)
     count+=1
 print(f'PASS FileScan: {count} original/rebuilt executions; passive resources identical')
if __name__=='__main__':run()
