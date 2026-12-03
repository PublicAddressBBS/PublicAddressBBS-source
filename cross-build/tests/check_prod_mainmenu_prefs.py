"""MainMenu native preference callbacks and drag: archived/rebuilt execution."""
from pathlib import Path
from struct import pack
import sys,re
ROOT=Path(__file__).resolve().parents[2]
sys.path[:0]=[str(ROOT/'cross-build/tests'),str(ROOT/'cross-build/out/test-deps')]
import check_chatroom_prefs as ui
import check_modules as c
from resources import read_fork,apple_double_fork
from unicorn.m68k_const import UC_M68K_REG_A4 as A4
ORIGINAL=read_fork(apple_double_fork(next((ROOT/'extracted/PA-BBSv1.0b4d6').rglob('Main Menu.rsrc')).read_bytes()))
class Preferences(ui.Preferences):
 def __init__(self,compiled=False):
  super().__init__(False);self.compiled=compiled
  fork=c.package(ROOT/'cross-build/out/mainmenu/MainMenu.bin')[1] if compiled else ORIGINAL
  self.cpu.mem_write(c.CODE,bytes(40000));self.cpu.mem_write(c.CODE,fork[b'XTRN',42].data)
  self.cpu.ctl_remove_cache(c.CODE,c.CODE+40000);self.address=c.CODE
  self.resources=dict(ORIGINAL);self.resource_handles={};self.disk=dict(ORIGINAL)
  self.names={k:v.name or b'' for k,v in ORIGINAL.items()};self.dialogs={};self.fields={};self.controls={};self.events=[]
  self.put(c.GLOBALS+42,self.handle(pack('>I',self.handle_at(c.MODULE))))
  self.string(c.MODULE+4,b'Main Menu');self.event(1);self.events.clear();self.graphics=[]
 def symbol(self,name):
  text=(ROOT/'cross-build/out/mainmenu/MainMenu.map').read_text()
  m=re.search(r'^'+name.upper()+r'\s+Main\s+\$1,\$([0-9A-F]+)',text,re.M)
  assert m,name
  return c.CODE+int(m[1],16)
 def call(self,address,arguments=b'',cleanup=0):
  frame=pack('>I',c.RETURN)+arguments
  self.cpu.mem_write(c.STACK-len(frame),frame);self.cpu.reg_write(c.SP,c.STACK-len(frame))
  self.cpu.reg_write(A4,c.CODE if not self.compiled else 0x60000)
  self.cpu.emu_start(address,c.RETURN,count=1500000)
  assert self.cpu.reg_read(c.PC)==c.RETURN,hex(self.cpu.reg_read(c.PC))
  assert self.cpu.reg_read(c.SP)==c.STACK-cleanup
  assert self.cpu.reg_read(c.A5)==0x50000
 def open(self):self.event(5);return self.window(130)
 def data(self):
  return {k:bytes(self.cpu.mem_read(self.get(self.resource_handles[k]),self.sizes[self.resource_handles[k]])) for k in [(b'LNKS',0),(b'PMPT',0)]}
 def listing(self,rules):
  d=self.open();self.click(d,25 if rules else 2);return self.window(133)
 def edit(self,index,rules):
  d=self.window(133);self.selected=index;self.click(d,4);self.click(d,6)
  return self.window(131 if rules else 132)
 def snapshot(self):return self.data(),self.fields,self.controls,[v['cells'] for v in self.lists.values()],self.written,self.closed,self.graphics
def compare(action,label):
 a,b=(action(Preferences(compiled)) for compiled in (False,True))
 if a!=b:
  print('FAIL',label)
  for i,(x,y) in enumerate(zip(a,b)):
   if x!=y:print(i,repr(x)[:2000],repr(y)[:2000])
  raise AssertionError(label)
def run():
 count=0
 def main(h):
  d=h.open();h.event(5)
  for item in (13,18,19,20,21):h.click(d,item)
  for item,value in [(4,b'Prompt'),(6,b'abc'),(8,b'xyz'),(10,b'17'),(12,b'*'),(15,b'-10'),(17,b'123'),(23,b'6')]:h.fields[d,item]=value
  h.call(h.dialogs[d]['close'],pack('>I',d))
  return h.snapshot()
 compare(main,'main save');count+=1
 for rules in (False,True):
  for accept in (False,True):
   def addition(h):
    d=h.listing(rules);h.click(d,5);child=h.window(131 if rules else 132)
    h.fields[child,7]=b'Description';h.fields[child,9]=b'Replacement';h.fields[child,10]=b'NEXT'
    h.click(child,1 if accept else 2);h.click(d,1)
    return h.snapshot()
   compare(addition,('add',rules,accept));count+=1
  for row in (0,2,11):
   for accept in (False,True):
    def edit(h):
     d=h.listing(rules);child=h.edit(row,rules)
     h.fields[child,7]=b'new';h.fields[child,9]=b'xyz';h.fields[child,10]=b'NEXT'
     h.click(child,1);h.click(d,1 if accept else 2);return h.snapshot()
    compare(edit,('edit',rules,row,accept));count+=1
    def delete(h):
     d=h.listing(rules);h.selected=row;h.click(d,4);h.click(d,7);h.click(d,1 if accept else 2);return h.snapshot()
    compare(delete,('delete',rules,row,accept));count+=1
  for source,after in ((1,5),(5,0),(5,2),(1,11)):
   def move(h):
    h.listing(rules);target=h.symbol('MoveAfter') if h.compiled else c.CODE+0xdce
    h.call(target,pack('>hh',after,source));return h.snapshot()
   compare(move,('move',rules,source,after));count+=1
  for label,source,points,scroll in [('down',0,[(47,20)],0),('up',4,[(22,20)],0),('outside',0,[(300,20)],0),('stationary',2,[(35,20)],0),('scroll-down',0,[(248,20)]*8,0),('scroll-up',4,[(11,20)]*8,3)]:
   def drag(h):
    d=h.listing(rules);handle=next(iter(h.lists));data=h.get(handle)
    h.current_port=d;h.scroll_value=scroll;h.tick=100
    h.cpu.mem_write(data+0x30,pack('>hh',11+source*12,20));h.mouse_points=points[:]
    h.drive_click_loop=True;h.click(d,4,point=(11+source*12,20),modifiers=0x100)
    return h.snapshot(),h.scroll_events
   compare(drag,('registered drag',rules,label));count+=1
 print('PASS',count,'MainMenu preference comparisons')
if __name__=='__main__':run()
