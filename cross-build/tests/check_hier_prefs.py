"""Execute original/rebuilt Hier preference callbacks through their real ABI."""
from pathlib import Path
from struct import pack
import re,sys
ROOT=Path(__file__).resolve().parents[2]
sys.path[:0]=[str(ROOT/'cross-build/tests'),str(ROOT/'cross-build/out/test-deps')]
import check_chatroom_prefs as ui
import check_modules as c
from resources import read_fork,apple_double_fork
from unicorn.m68k_const import UC_M68K_REG_A4 as A4
ORIGINAL=read_fork(apple_double_fork(next((ROOT/'extracted/PA-BBSv1.0b4d6').rglob('Hier.rsrc')).read_bytes()))

class Preferences(ui.Preferences):
 def __init__(self,compiled=False):
  super().__init__(False);self.compiled=compiled
  fork=c.package(ROOT/'cross-build/out/hier/Hier.bin')[1] if compiled else ORIGINAL
  self.cpu.mem_write(c.CODE,bytes(60000));self.cpu.mem_write(c.CODE,fork[b'XTRN',42].data)
  self.cpu.ctl_remove_cache(c.CODE,c.CODE+60000);self.address=c.CODE
  self.resources=dict(ORIGINAL);self.resource_handles={};self.disk=dict(ORIGINAL)
  self.names={k:v.name or b'' for k,v in ORIGINAL.items()};self.dialogs={};self.fields={};self.controls={};self.events=[]
  self.put(c.GLOBALS+42,self.handle(pack('>I',self.handle_at(c.MODULE))))
  self.file_details=[];self.get_info_error=0;self.set_info_error=0
  self.string(c.MODULE+4,b'Hier');self.event(1);self.events.clear();self.graphics=[]
 def trap(self,op):
  if op in (0xa346,0xa746):
   self.cpu.reg_write(c.A0,0x70000+(self.cpu.reg_read(c.D0)&65535)*4);return
  if op==0xa090:
   address=self.cpu.reg_read(c.A0)
   self.cpu.mem_write(address,bytes(16));self.put(address,1,2);self.put(address+4,0x0904,2)
   self.cpu.reg_write(c.D0,0);return
  if op in (0xa208,0xa20c,0xa20d):
   pb=self.cpu.reg_read(c.A0)
   fields=[op,self.pstring(self.get(pb+18)),self.get(pb+22,2),self.get(pb+48)]
   if op in (0xa20c,0xa20d):fields.append(self.get(pb+28,2))
   if op==0xa20d:fields.extend([self.get(pb+32),self.get(pb+36)])
   self.file_details.append(fields)
   super().trap(op)
   if op==0xa20c:self.cpu.reg_write(c.D0,self.get_info_error&0xffffffff)
   if op==0xa20d:self.cpu.reg_write(c.D0,self.set_info_error&0xffffffff)
   return
  super().trap(op)
 def symbol(self,name):
  text=(ROOT/'cross-build/out/hier/Hier.map').read_text()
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
 def open(self):self.event(5);return self.window(128)
 def data(self):
  key=(b'KEYS',0);h=self.resource_handles[key]
  return bytes(self.cpu.mem_read(self.get(h),self.sizes[h]))
 def listing(self):
  d=self.open();self.click(d,14);return self.window(133)
 def edit(self,index):
  d=self.window(133);self.selected=index;self.click(d,4);self.click(d,6)
  return self.window(132)
 def snapshot(self):return self.data(),self.fields,self.controls,[v['cells'] for v in self.lists.values()],self.written,self.closed,self.graphics

def compare(action,label):
 a,b=(action(Preferences(compiled)) for compiled in (False,True))
 if a!=b:
  print('FAIL',label)
  for i,(x,y) in enumerate(zip(a,b)):
   if x!=y:print(i,repr(x)[:1600],repr(y)[:1600])
  raise AssertionError(label)

def run():
 count=0
 def main(h):
  d=h.open();h.event(5)
  for item,value in [(2,b':Files:one'),(6,b':Files:two'),(10,b':Files:three'),(15,b'NEXT')]:h.fields[d,item]=value
  h.call(h.dialogs[d]['close'],pack('>I',d));return h.snapshot()
 compare(main,'main save');count+=1
 for item in (3,7,11):
  for accepted in (False,True):
   def chooser(h):
    d=h.open();prior=h.fields[d,item-1];h.save_reply=accepted;h.click(d,item)
    assert h.chooser_calls==[(1,b'TEXT')]
    assert h.fields[d,item-1]==(b':Actions.txt' if accepted else prior)
    return h.snapshot(),h.chooser_calls
   compare(chooser,('chooser',item,accepted));count+=1
 for item in (4,8,12):
  for label in ('empty','existing','new','create-fails','get-info-fails','set-info-fails'):
   def file_edit(h):
    d=h.open();h.fields[d,item-2]=b'' if label=='empty' else b':Info'
    h.file_exists=label=='existing';h.create_error=-48 if label=='create-fails' else 0
    h.get_info_error=-43 if label=='get-info-fails' else 0
    h.set_info_error=-54 if label=='set-info-fails' else 0
    h.click(d,item)
    edits=[args for name,args in h.events if name=='editfile']
    if label in ('existing','new'):assert edits==[[b'untitled:PublicAddress:Prod:Info',0,0]],edits
    else:assert not edits and h.file_calls[-1]==('beep',5)
    return h.snapshot(),h.file_calls,h.file_details,edits
   compare(file_edit,('edit file',item,label));count+=1
 for accept in (False,True):
  def addition(h):
   d=h.listing();h.click(d,5);child=h.window(132)
   h.fields[child,7]=b'Description';h.fields[child,9]=b'NEXT'
   h.click(child,1 if accept else 2);h.click(d,1);return h.snapshot()
  compare(addition,('add',accept));count+=1
 for row in (0,1):
  for accept in (False,True):
   def edit(h):
    d=h.listing();child=h.edit(row)
    h.fields[child,5]=b'';h.fields[child,7]=b'new';h.fields[child,9]=b'xyz';h.click(child,10)
    h.click(child,1);h.click(d,1 if accept else 2);return h.snapshot()
   compare(edit,('edit',row,accept));count+=1
   def delete(h):
    d=h.listing();h.selected=row;h.click(d,4);h.click(d,7);h.click(d,1 if accept else 2);return h.snapshot()
   compare(delete,('delete',row,accept));count+=1
 for source,after in ((1,2),(2,0),(2,1)):
  def move(h):
   h.listing();target=h.symbol('MoveAfter') if h.compiled else c.CODE+0xc10
   h.call(target,pack('>hh',after,source));return h.snapshot()
  compare(move,('move',source,after));count+=1
 for label,source,points,scroll in [('down',0,[(47,20)],0),('up',1,[(22,20)],0),('outside',0,[(300,20)],0),('stationary',1,[(23,20)],0),('scroll-down',0,[(248,20)]*8,0),('scroll-up',1,[(11,20)]*8,3)]:
  def drag(h):
   d=h.listing();handle=next(iter(h.lists));data=h.get(handle)
   h.current_port=d;h.scroll_value=scroll;h.tick=100
   h.cpu.mem_write(data+0x30,pack('>hh',11+source*12,20));h.mouse_points=points[:]
   h.drive_click_loop=True;h.click(d,4,point=(11+source*12,20),modifiers=0x100)
   return h.snapshot(),h.scroll_events
  compare(drag,('registered drag',label));count+=1
 print('PASS',count,'Hier preference comparisons')
if __name__=='__main__':run()
