"""Prod navigation native callback parity using shared Toolbox model."""
from pathlib import Path
import sys
sys.path.insert(0,str(Path(__file__).parent))
import check_prod_display as d
import check_prod_display_prefs as dp
from check_prod_navigation import c,pack,ROOT
from unicorn.m68k_const import UC_M68K_REG_D2 as D2,UC_M68K_REG_A4 as A4

d.NAMES.update(LogInChain='LoginChain',ModulePrefs=' Module Prefs')
class PrefHost(dp.PrefHost):
 def __init__(self,unit,compiled):
  super().__init__(unit,compiled);self.compiled=compiled
  self.keys=[b'NEWS',b'SHOWSTATS',b'WHOSON'];self.final=b'MAIN';self.key_events=[]
  self.controls={2:1,9:1};self.menu=[];self.put(c.GLOBALS+40,6,2)
  for i in range(6):
   table=self.get(self.get(c.GLOBALS+42));mod=self.get(self.get(table+4*i))
   specs=self.handle(bytes(42));self.put(mod,specs);self.put(self.get(specs),int.from_bytes(b'TEST','big'));self.string(self.get(specs)+24,b'TEST')
  if not compiled:self.address=c.CODE+({'LogInChain':0xdbe,'ModulePrefs':0x548}[unit])
 def event(self,event):
  if not self.compiled:self.cpu.reg_write(D2,c.CODE)
  super().event(event)
 def callback(self,slot):
  name=self.specs[slot][0];p=self.cpu.reg_read(c.SP)+4
  if name=='gettotalresindex':self.answer[name]=len(self.keys)
  elif name=='getkeyres':
   index=self.get(p+4,2);res=self.get(p+6,2)
   self.string(self.get(p),self.final if res==1 else self.keys[index-1] if 1<=index<=len(self.keys) else b'')
  elif name=='setkeyres':
   value=self.pstring(self.get(p));index=self.get(p+4,2);res=self.get(p+6,2)
   if res==1:self.final=value
   else:
    if index>len(self.keys):self.keys.extend([b'']*(index-len(self.keys)))
    self.keys[index-1]=value
   self.key_events.append((res,index,value))
  elif name=='deleteresindexentry':
   index=self.get(p,2);self.keys.pop(index-1)
  elif name=='setctlval':self.controls[self.get(p+2,2)]=self.get(p,2)
  elif name=='getctlval':self.answer[name]=self.controls.get(self.get(p,2),0)
  elif name=='getebval':self.repeat=int(self.fields.get(self.get(p,2),b'0') or b'0');self.answer[name]=self.repeat
  elif name=='setebval':self.fields[self.get(p+4,2)]=str(self.get(p)).encode()
  super().callback(slot)
 def trap(self,op):
  sp=self.cpu.reg_read(c.SP)
  if op==0xa9bf:
   self.put(sp+2,self.handle(bytes(16)),4);self.cpu.reg_write(c.SP,sp+2);return
  if op==0xa950:self.put(sp+4,len(self.menu),2);self.cpu.reg_write(c.SP,sp+4);return
  if op==0xa933:self.menu.append(self.pstring(self.get(sp)));self.cpu.reg_write(c.SP,sp+8);return
  if op==0xa947:self.menu[self.get(sp+4,2)-1]=self.pstring(self.get(sp));self.cpu.reg_write(c.SP,sp+10);return
  if op==0xa952:self.menu.pop(self.get(sp,2)-1);self.cpu.reg_write(c.SP,sp+6);return
  super().trap(op)
 def list_trap(self,sp):
  selector=self.get(sp,2);p=sp+2
  if selector==0x58:
   h=self.get(p);row=self.get(p+4,2);length=self.get(p+8,2);data=self.get(p+10)
   self.lists[h]['cells'][row]=bytes(self.cpu.mem_read(data,length));self.cpu.reg_write(c.SP,p+14);return
  if selector==0x24:
   h=self.get(p);row=self.get(p+4,2);count=self.get(p+6,2)
   del self.lists[h]['cells'][row:row+count];self.cpu.reg_write(c.SP,p+8);return
  super().list_trap(sp)
 def observed(self):
  table=self.get(self.get(c.GLOBALS+42));metadata=[]
  for i in range(6):
   mod=self.get(self.get(table+i*4));metadata.append(bytes(self.cpu.mem_read(self.get(self.get(mod)),42)))
  return self.fields,self.controls,self.keys,self.final,self.key_events,self.menu,metadata,tuple((v['cells'],v['selection'])for v in self.lists.values())

def pair(unit,action):
 out=[]
 for compiled in (False,True):
  h=PrefHost(unit,compiled);h.event(1);action(h);out.append(h.observed())
 assert out[0]==out[1],(unit,out)

def run():
 n=0
 for value in (b'',b'CUSTOM'):
  def add(h):h.event(5);h.fields[5]=value;h.hit(4);assert h.keys[-1]==(value or b'<undefined>');h.close()
  pair('LogInChain',add);n+=1
 def module(h):h.event(5);h.fields.update({4:b'CHANGED',6:b'AB',8:b'20'});h.close()
 pair('ModulePrefs',module);n+=1
 for selected in (0,1,2):
  def edit(h):
   h.event(5);h.selected=selected;h.hit(3);h.fields[5]=b'EDITED';h.selected=None;h.hit(3)
   assert h.keys[selected]==b'EDITED'
   h.close()
  pair('LogInChain',edit);n+=1
 for selected in (0,1,2):
  def delete(h):
   h.event(5);h.selected=selected;h.hit(3);h.hit(6);assert len(h.keys)==2;h.close()
  pair('LogInChain',delete);n+=1
 print('PASS',n,'navigation preference callback scenarios')
if __name__=='__main__':run()
