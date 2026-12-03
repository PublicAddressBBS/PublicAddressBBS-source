"""Run the original and rebuilt native dialog callbacks, including chooser/edit paths."""
import sys
from pathlib import Path
sys.path.insert(0,str(Path(__file__).parent))
from check_prod_display import *
from resources import Resource
from unicorn.m68k_const import UC_M68K_REG_A4 as A4
class PrefHost(DisplayHost):
 dialog=0x65000
 def __init__(self,unit,compiled,**kw):
  super().__init__(unit,compiled,**kw)
  self.fields={};self.dialog_calls=[];self.file_calls=[];self.chooser=False
  self.create_error=0;self.create_fail_stage=0;self.edit_events={};self.repeat=5
  self.selected=0;self.lists={};self.resource_names={}
  self.resources[b'snd ',1024]=Resource(b'snd ',1024,b'sound',b'Chime')
  self.resources[b'snd ',7]=Resource(b'snd ',7,b'other',b'Simple Beep')
  for k,v in self.resources.items():self.resource_names[k]=v.name or b''
  self.event_pointer=self.reserve(16)
 def resource(self,key):
  if key not in self.resources:return 0
  if key not in self.resource_handles:self.resource_handles[key]=self.handle(self.resources[key].data)
  return self.resource_handles[key]
 def key_for(self,h):return next((k for k,v in self.resource_handles.items() if v==h),None)
 def trap(self,op):
  sp=self.cpu.reg_read(c.SP)
  def pop(n):self.cpu.reg_write(c.SP,sp+n)
  if op==0xa97c:self.put(sp+10,self.dialog);pop(10)
  elif op in (0xa88a,0xa887):pop(2)
  elif op==0xa8d8:self.put(sp,self.reserve(32))
  elif op==0xa8df:pop(8)
  elif op in (0xa8d9,0xa8a1,0xa871):pop(4)
  elif op==0xa8a7:
   dest=self.get(sp+8);self.cpu.mem_write(dest,pack('>HHHH',self.get(sp+4,2),self.get(sp+6,2),self.get(sp,2),self.get(sp+2,2)));pop(12)
  elif op==0xa880:
   self.put(self.get(sp+4),self.get(sp,2),2);self.put(self.get(sp+4)+2,self.get(sp+2,2),2);pop(8)
  elif op==0xa900:self.put(self.get(sp),3,2);pop(8)
  elif op==0xa91a:self.dialog_calls.append(('title',self.pstring(self.get(sp))));pop(8)
  elif op in (0xa91f,0xa915,0xa983,0xa981,0xa92a,0xa928,0xa873,0xa8a3):
   self.dialog_calls.append(('toolbox',op));pop(4)
  elif op==0xa98d:
   self.put(self.get(sp+8),0,2);self.put(self.get(sp+4),0)
   self.cpu.mem_write(self.get(sp),pack('>hhhh',10,10,60,200));pop(18)
  elif op==0xa98e:self.draw_callback=self.get(sp+4);pop(18)
  elif op==0xa99c:
   kind=bytes(self.cpu.mem_read(sp,4));self.put(sp+4,len([k for k in self.resources if k[0]==kind]),2);pop(4)
  elif op==0xa99d:
   kind=bytes(self.cpu.mem_read(sp+2,4));i=self.get(sp,2);keys=[k for k in self.resources if k[0]==kind]
   self.put(sp+6,self.resource(keys[i-1]),4);pop(6)
  elif op==0xa9a1:
   kind=bytes(self.cpu.mem_read(sp+4,4));name=self.pstring(self.get(sp))
   key=next((k for k in self.resources if k[0]==kind and self.resource_names[k]==name),None)
   self.put(sp+8,self.resource(key) if key else 0);pop(8)
  elif op==0xa9a8:
   key=self.key_for(self.get(sp+12))
   self.put(self.get(sp+8),key[1] if key else 0,2)
   self.cpu.mem_write(self.get(sp+4),key[0] if key else bytes(4));self.string(self.get(sp),self.resource_names.get(key,b''));pop(16)
  elif op==0xa992:self.file_calls.append(('detach',self.key_for(self.get(sp))));pop(4)
  elif op==0xa9ab:
   h=self.get(sp+10);key=bytes(self.cpu.mem_read(sp+6,4)),self.get(sp+4,2)
   self.resource_handles[key]=h;self.resources[key]=Resource(*key,b'');pop(14)
  elif op==0xa9ea:
   assert self.get(sp,2)==2
   reply=self.get(sp+2);self.put(reply,int(self.chooser),1);self.string(reply+10,b'Chosen')
   self.file_calls.append(('choose',self.get(sp+14,2),bytes(self.cpu.mem_read(self.get(sp+10),4))))
   self.put(0x214,-7,2);self.put(0x398,123)
   pop(24)
  elif op in (0xa208,0xa20c,0xa20d):
   pb=self.cpu.reg_read(c.A0);self.file_calls.append((op,self.pstring(self.get(pb+18))))
   err=self.create_error if op==self.create_fail_stage else 0
   self.put(pb+16,err,2);self.cpu.reg_write(c.D0,err&0xffffffff)
  elif op==0xa9e7:self.list_trap(sp)
  else:super().trap(op)
 def list_trap(self,sp):
  selector=self.get(sp,2);p=sp+2
  def done(n,v=None,w=2):
   self.cpu.reg_write(c.SP,p+n)
   if v is not None:self.put(p+n,v,w)
  if selector==0x44:
   h=self.handle(bytes(96));self.lists[h]={'cells':[],'selection':None};done(26,h,4);return
  h=self.get(p);state=self.lists[h];cells=state['cells']
  if selector==8:
   at=self.get(p+4,2);count=self.get(p+6,2);cells[at:at]=[b'']*count;done(8,at)
  elif selector==0xc:
   row=self.get(p+4,2);n=self.get(p+8,2);ptr=self.get(p+10);cells[row]+=bytes(self.cpu.mem_read(ptr,n));done(14)
  elif selector==0x54:
   cell=self.get(p+4);n=self.get(p+12,2);value=bytes(self.cpu.mem_read(self.get(p+14),n))
   row=next((i for i,x in enumerate(cells) if x==value),None)
   if row is not None:self.put(cell,row,2);self.put(cell+2,0,2)
   done(18,int(row is not None)<<8)
  elif selector==0x5c:state['selection']=self.get(p+4,2) if self.get(p+8,1) else None;done(10)
  elif selector==0x3c:
   cell=self.get(p+4);row=state['selection']
   if row is not None:self.put(cell,row,2);self.put(cell+2,0,2)
   done(10,int(row is not None)<<8)
  elif selector==0x38:
   row=self.get(p+4,2);length=self.get(p+8);dest=self.get(p+12);value=cells[row]
   self.cpu.mem_write(dest,value);self.put(length,len(value),2);done(16)
  elif selector==0x18:state['selection']=self.selected;done(10,0)
  elif selector==0x64:done(8)
  elif selector==0x28:done(4)
  elif selector==0x2c:done(6)
  else:raise AssertionError(('list selector',hex(selector)))
 def callback(self,slot):
  name=SPECS[slot][0];p=self.cpu.reg_read(c.SP)+4
  if name=='bbsdialog':
   self.edit_events={'event':self.get(p+10),'close':self.get(p+6),'dispose':self.get(p+2)}
  if name=='seteb':self.fields[self.get(p+4,2)]=self.pstring(self.get(p))
  if name=='geteb':self.string(self.get(p),self.fields.get(self.get(p+4,2),b''))
  if name=='getebval':self.answer[name]=self.repeat
  super().callback(slot)
 def call(self,address,args):
  frame=pack('>I',c.RETURN)+args;self.cpu.mem_write(c.STACK-len(frame),frame)
  self.cpu.reg_write(c.SP,c.STACK-len(frame));self.cpu.reg_write(A4,0x61000)
  self.cpu.emu_start(address,c.RETURN,count=400000)
  assert self.cpu.reg_read(c.PC)==c.RETURN and self.cpu.reg_read(c.SP)==c.STACK
  assert self.cpu.reg_read(c.A5)==0x50000
 def hit(self,item):self.call(self.edit_events['event'],pack('>IIH',self.dialog,self.event_pointer,item))
 def close(self):self.call(self.edit_events['close'],pack('>I',self.dialog));self.call(self.edit_events['dispose'],pack('>I',self.dialog))
 def observed(self):
  disk={k:bytes(self.cpu.mem_read(self.get(v),self.sizes[v])) for k,v in self.resource_handles.items() if k[0] in (b'STR ',b'snd*')}
  return super().observed(),self.fields,self.file_calls,self.dialog_calls,disk,tuple((v['cells'],v['selection']) for v in self.lists.values())
def prefs_pair(unit,action):
 results=[]
 for compiled in (False,True):
  h=PrefHost(unit,compiled);h.event(1);action(h);results.append(h.observed())
 assert results[0]==results[1],(unit,[(i,a,b) for i,(a,b) in enumerate(zip(results[0],results[1])) if a!=b and i>0],results[0][0][:2],results[1][0][:2])
def run():
 count=0
 for ansi in (0,1):
  for ascii,an in ((b':Files:A',b':Files:B'),(b'Disk:Else:A',b''),(b'',b'')):
   def display(h):
    for i,s in enumerate((ascii,an)):h.resources[b'STR ',i]=Resource(b'STR ',i,bytes([len(s)])+s)
    h.put(h.user+523,ansi,1);h.event(6)
   prefs_pair('ShowFile',display);count+=1
 for a,b in ((b'Disk:BBS:Files:A',b'Disk:BBS:Files:B'),(b'disk:BBS:Other',b''),(b'Else:File',b':Files:Here')):
  def save(h):h.event(5);h.event(5);h.fields.update({2:a,6:b});h.close()
  prefs_pair('ShowFile',save);count+=1
 for item in (3,7):
  for good in (False,True):
   def choose(h):h.event(5);h.chooser=good;h.hit(item);h.close()
   prefs_pair('ShowFile',choose);count+=1
 for item in (4,8):
  for path in (b'',b':Files:New'):
   for exists in (0,1):
    for fail in (0,0xa208,0xa20c,0xa20d):
     def edit(h):
      h.event(5);h.fields[2 if item==4 else 6]=path;h.answer['fileexists']=exists
      h.create_fail_stage=fail;h.create_error=-37;h.hit(item);h.close()
     prefs_pair('ShowFile',edit);count+=1
 for repeat in (-1,1,5,99,100):
  def sound(h):h.event(5);h.event(5);h.repeat=repeat;h.hit(4);h.close()
  prefs_pair('PageSysop',sound);count+=1
 for selected in (0,1,None):
  def choose_sound(h):
   h.event(5)
   h.call(h.draw_callback,pack('>HI',1,h.dialog))
   if selected is not None:h.selected=selected;h.hit(1)
   else:next(iter(h.lists.values()))['selection']=None
   h.hit(4);h.close()
  prefs_pair('PageSysop',choose_sound);count+=1
 for beep in (0,1,255):
  for exists in (False,True):
   for result in (0,1,128,255):
    for times in (0,1,3):
     def page_sound(h):
      h.resources[b'snd*',0]=Resource(b'snd*',0,pack('>HHBB',1024,times,beep,0))
      if not exists:h.resources.pop((b'snd ',1024))
      h.answer['playasyncsound']=result;h.put(h.slot,2);h.string(h.user+2110,b'Help');h.event(6)
     prefs_pair('PageSysop',page_sound);count+=1
 print('PASS',count,'production display native callback comparisons')
if __name__=='__main__':run()
