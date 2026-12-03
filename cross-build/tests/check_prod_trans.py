"""Execute archived Transfers (including its original runtime segment) and Pascal.
Segment veneers are linked exactly as the original THINK loader does; no module
logic is skipped. The rebuilt package must contain only its freshly compiled XTRN.
"""
from pathlib import Path
from struct import pack
import sys
ROOT=Path(__file__).resolve().parents[2]
sys.path[:0]=[str(ROOT/'cross-build/out/test-deps'),str(Path(__file__).parent)]
import check_modules as c
from unicorn.m68k_const import UC_M68K_REG_A4 as A4
SPECS=c.specifications()[0]|{0x3e8//4:('openfile',['string','integer','longint','pointer','integer'],'oserr'),0x270//4:('age',['longint'],'integer'),0xa4//4:('inputnumber',['string','string','longint','longint','boolean','boolean'],''),0x410//4:('startrepeating',[],''),0x3dc//4:('wordwrap',['pointer','longint','integer'],'pointer')}
ORIGINAL=c.read_fork(c.apple_double_fork(next((ROOT/'extracted/PA-BBSv1.0b4d6').rglob('Transfers.rsrc')).read_bytes()))
REBUILT=c.package(ROOT/'cross-build/out/trans/Trans.bin')[1]
class Host(c.Host):
 def __init__(self,compiled):
  original=ORIGINAL
  r=REBUILT if compiled else original
  super().__init__(r[b'XTRN',42].data,r,SPECS);self.compiled=compiled
  if not compiled:
   segment=0x60000;raw=original[b'XTRN',2].data;self.cpu.mem_write(segment,raw)
   table=0x182+int.from_bytes(raw[:2],'big');count=int.from_bytes(raw[2:4],'big')+1
   for i in range(count):
    pos=c.CODE+table+8*i;off=self.get(pos,2)
    self.cpu.mem_write(pos,pack('>HHI',2,0x4ef9,segment+4+off))
  else:assert [k for k in r if k[0]==b'XTRN']==[(b'XTRN',42)]
  self.put(c.GLOBALS,0x0100b002);self.users=[self.reserve(4096)for _ in range(2)]
  self.put(c.GLOBALS+30,self.handle(b''.join(pack('>I',self.handle_at(u))for u in self.users)))
  self.put(c.GLOBALS+166,1,2);self.put(c.GLOBALS+172,1,2);self.put(c.GLOBALS+76,7,2);self.put(c.GLOBALS+80,123)
  self.put(c.GLOBALS+176,2,2) # TCP avoids artificial serial-rate divide by zero.
  for u in self.users:
   self.put(u+856,self.handle(bytes(8)));self.put(u+524,80,2);self.put(u+526,25,2)
   self.put(u+290,2);self.put(u+510,20,2);self.put(u+504,2100000000)
   for off in (3718,3722,3726,3730):self.put(u+off,self.handle(bytes(600)))
  for slot in SPECS:self.put(c.GLOBALS+274+slot*4,c.CALLBACK+slot*2)
  self.answers={};self.memory=[];self.reentry={};self.protocols=[(b'ZModem',12,3,b'Z'),(b'Ascii',14,0,b'A')];self.tick=100
  self.event(1)
  for entry in (1,2):self.event(8,entry);assert self.sizes[self.private()]==544,(compiled,self.sizes[self.private()])
  self.put(c.GLOBALS+172,1,2);self.events=[];self.memory=[]
 def user(self):return self.users[self.get(c.GLOBALS+172,2)-1]
 def private(self):return self.get(self.get(self.get(self.user()+856)))
 def state(self):return self.get(self.private())
 def event(self,event=6,entry=1):self.put(c.GLOBALS+152,event,2);self.put(c.GLOBALS+172,entry,2);self.invoke()
 def setup(self,phase,text=b''):
  q=self.state();self.put(q,phase,2);self.string(self.user()+2110,text)
  folder=self.handle(bytes(350));f=self.get(folder);self.string(f,b'Fixture area')
  trans=self.handle(bytes(86));t=self.get(trans);self.put(t+56,folder);self.put(t+54,31,2);self.put(f+346,trans);self.put(q+10,trans)
  self.put(q+2,self.handle(pack('>I',folder)));self.put(q+6,1,2)
  desc=self.handle(bytes(138));self.string(self.get(desc),b'fixture.txt');self.put(self.get(desc)+78,2);self.put(q+14,desc)
  self.put(q+18,self.handle(b'Description\r'));self.put(q+276,12,2)
  self.put(q+22,self.make_protocols());self.put(q+26,len(self.protocols),2)
  self.put(q+34,self.get(self.user()+3718));self.put(q+38,1,2)
  self.put(q+50,0,1);self.put(q+8,1,2)
 def make_protocols(self):
  rows=[]
  for name,p,s,key in self.protocols:rows.append(bytes([len(name)])+name+bytes(255-len(name))+pack('>HHH',p,s,0)+key+b'\0')
  return self.handle(b''.join(rows))
 def callback(self,slot):
  name,types,result=SPECS[slot];sp=self.cpu.reg_read(c.SP);p=sp+4
  if name=='getprotos':self.put(self.get(p),len(self.protocols),2)
  super().callback(slot);ret=self.cpu.reg_read(c.SP)
  if name=='getprotos':self.put(ret,self.make_protocols())
  elif name=='getsecurity':self.put(ret,0)
  elif name in self.answers:self.put(ret,self.answers[name],1 if result=='boolean'else 2 if result in('integer','oserr')else 4)
  if name=='startrepeating':self.put(self.user()+2728,2,1);self.put(self.user()+3680,0,1)
  if name in self.reentry:self.reentry[name](self)
 def trap(self,op):
  if op==0xa86b:
   sp=self.cpu.reg_read(c.SP);self.put(sp+4,self.get(sp+2,2),2);self.cpu.reg_write(c.SP,sp+4);return
  if op==0xa9ee and self.get(self.cpu.reg_read(c.SP),2)==1:
   try:value=int(self.pstring(self.cpu.reg_read(c.A0)))
   except ValueError:value=0
   self.cpu.reg_write(c.D0,value&0xffffffff);self.cpu.reg_write(c.SP,self.cpu.reg_read(c.SP)+2);return
  if op in(0xa029,0xa02a,0xa023):self.memory.append((op,self.cpu.reg_read(c.A0)))
  if op==0xa975:self.put(self.cpu.reg_read(c.SP),self.tick);return
  if op==0xa9c8:
   sp=self.cpu.reg_read(c.SP);self.events.append(('beep',[self.get(sp,2)]));self.cpu.reg_write(c.SP,sp+2);return
  super().trap(op)
 def observed(self):
  states=[]
  for u in self.users:
   private=self.get(self.get(self.get(u+856)))
   states.append((bytes(self.cpu.mem_read(self.get(private),544)),bytes(self.cpu.mem_read(u,4096))))
  autos=[]
  for u in self.users:
   autos.append(tuple(bytes(self.cpu.mem_read(self.get(self.get(u+1710+i*4)),514))for i in range(self.get(u+1706,2))))
  return self.events,self.memory,states,autos

def pair(label,fn,host=Host):
 out=[]
 for compiled in(False,True):
  h=host(compiled)
  try:fn(h)
  except Exception:
   print('CASE',label,'compiled',compiled);raise
  out.append(h.observed())
 if out[0]!=out[1]:
  print('FAIL',label,'events',out[0][0],out[1][0]);print('memory',out[0][1],out[1][1])
  for i in range(2):
   for j in range(2):
    diffs=[(n,a,b)for n,(a,b)in enumerate(zip(out[0][2][i][j],out[1][2][i][j]))if a!=b]
    if diffs:print('bytes',i,j,diffs[:30])
  if out[0][3:]!=out[1][3:]:
   for i,(a,b)in enumerate(zip(out[0][3],out[1][3])):
    for j,(x,y)in enumerate(zip(a,b)):
     if x!=y:print('auto',i,j,[(n,v,w)for n,(v,w)in enumerate(zip(x,y))if v!=w][:20])
  raise AssertionError(label)

def run():
 count=0
 for phase in(1,2,3,4,6,7,8,10,11,13,14,15,17,18,19,20,21,23,25,26,27,29,30,31,32,34,35,36,37,38,39,40,41,42,43,44,45,46,47,48,49,50,51,52,53,54,55,56,57,58,59,60,61,62,63,64,65,66,67,68,69,70,71,500,501,502,600,6201,6202,2000,3000,3001):
  for text in(b'',b'Q',b'?',b'Y',b'N'):
   def action(h):h.setup(phase,text);assert h.get(h.state(),2)==phase;h.event()
   pair(str(phase)+'/'+repr(text),action);count+=1
 print('PASS',count,'Transfers original/rebuilt state comparisons')
if __name__=='__main__':run()
