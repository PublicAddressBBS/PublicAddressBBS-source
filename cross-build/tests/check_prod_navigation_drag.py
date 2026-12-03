"""Independent LoginChain preference/registered-drag executable comparisons."""
from pathlib import Path
import sys,re
from struct import pack
ROOT=Path(__file__).resolve().parents[2]
sys.path[:0]=[str(ROOT/'cross-build/tests'),str(ROOT/'cross-build/out/test-deps')]
import check_chatroom_prefs as ui
import check_modules as c
from resources import read_fork,apple_double_fork
from unicorn.m68k_const import UC_M68K_REG_A4 as A4
ORIGINAL=read_fork(apple_double_fork(next((ROOT/'extracted/PA-BBSv1.0b4d6').rglob('LoginChain.rsrc')).read_bytes()))
class Preferences(ui.Preferences):
 def __init__(self,compiled):
  super().__init__(False);self.compiled=compiled
  fork=c.package(ROOT/'cross-build/out/loginchain/LogInChain.bin')[1] if compiled else ORIGINAL
  self.cpu.mem_write(c.CODE,bytes(40000));self.cpu.mem_write(c.CODE,fork[b'XTRN',42].data);self.cpu.ctl_remove_cache(c.CODE,c.CODE+40000)
  self.address=c.CODE;self.resources=dict(ORIGINAL);self.resource_handles={};self.disk=dict(ORIGINAL)
  self.names={k:v.name or b'' for k,v in ORIGINAL.items()};self.dialogs={};self.fields={};self.controls={};self.events=[]
  self.put(c.GLOBALS+42,self.handle(pack('>I',self.handle_at(c.MODULE))));self.string(c.MODULE+4,b'LoginChain')
  self.keys=[b'NEWS',b'WHOSON',b'STATS',b'CHAT',b'FILES',b'MAIL'];self.final=b'MAIN';self.key_events=[]
  self.event(1)
 def call(self,address,arguments=b'',cleanup=0):
  frame=pack('>I',c.RETURN)+arguments
  self.cpu.mem_write(c.STACK-len(frame),frame);self.cpu.reg_write(c.SP,c.STACK-len(frame))
  self.cpu.reg_write(A4,c.CODE if not self.compiled else 0x60000)
  self.cpu.emu_start(address,c.RETURN,count=1500000)
  assert self.cpu.reg_read(c.PC)==c.RETURN and self.cpu.reg_read(c.SP)==c.STACK-cleanup
  assert self.cpu.reg_read(c.A5)==0x50000
 def callback(self,slot):
  name=self.specs[slot][0];p=self.cpu.reg_read(c.SP)+4;answer=None
  if name=='gettotalresindex':answer=len(self.keys)
  if name=='getkeyres':
   index=self.get(p+4,2);res=self.get(p+6,2)
   self.string(self.get(p),self.final if res==1 else self.keys[index-1]);answer=0
  if name=='setkeyres':
   value=self.pstring(self.get(p));index=self.get(p+4,2);res=self.get(p+6,2)
   if res==1:self.final=value
   else:
    if index>len(self.keys):self.keys.extend([b'']*(index-len(self.keys)))
    self.keys[index-1]=value
   self.key_events.append((res,index,value));answer=0
  if name=='deleteresindexentry':self.keys.pop(self.get(p,2)-1)
  super().callback(slot)
  if answer is not None:self.put(self.cpu.reg_read(c.SP),answer,2)
 def open(self):self.event(5);return self.window(128)
 def snapshot(self):return self.keys,self.final,self.key_events,self.fields,[v['cells'] for v in self.lists.values()],self.closed,self.scroll_events
def pair(action,label):
 a,b=(action(Preferences(built)) for built in (False,True))
 assert a==b,(label,a,b)
def run():
 n=0
 for label,source,points,scroll in [('down',0,[(47,20)],0),('up',4,[(22,20)],0),('outside',0,[(300,20)],0),('stationary',2,[(35,20)],0),('scroll-down',0,[(248,20)]*8,0),('scroll-up',4,[(11,20)]*8,3)]:
  def drag(h):
   d=h.open();handle=next(iter(h.lists));data=h.get(handle)
   h.current_port=d;h.scroll_value=scroll;h.tick=100
   h.cpu.mem_write(data+0x30,pack('>hh',11+source*12,20));h.mouse_points=points[:]
   h.drive_click_loop=True;h.click(d,3,point=(11+source*12,20),modifiers=0x100)
   return h.snapshot()
  pair(drag,label);n+=1
 for selected in (None,0,3,5):
  for text in (b'',b'NEW'):
   def add(h):
    d=h.open();h.selected=selected;h.click(d,3);h.fields[d,5]=text;h.click(d,4)
    h.fields[d,8]=b'FINAL';h.call(h.dialogs[d]['close'],pack('>I',d));return h.snapshot()
   pair(add,('add',selected,text));n+=1
 print('PASS',n,'independent LoginChain native preference/drag comparisons')
if __name__=='__main__':run()
