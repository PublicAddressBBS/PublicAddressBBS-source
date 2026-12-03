"""Feedback native preference callbacks, original vs rebuilt executable."""
import sys
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parent))
from check_prod_mail_feedback import *
from check_prod_display_prefs import PrefHost
class FeedbackPrefs(FeedbackHost):
 list_trap=PrefHost.list_trap
 def __init__(self,compiled,count,total=4):
  super().__init__(compiled,count,total)
  self.dialog=0x65000;self.lists={};self.selected=0;self.fields={7:b'Changed note'};self.value=3;self.callbacks={};self.written=[]
  self.event_pointer=self.reserve(16);self.dialogs=[]
  self.event(1);self.event(5);self.main_draw=self.draw_callback
 def callback(self,slot):
  name=self.specs[slot][0];p=self.cpu.reg_read(c.SP)+4
  if name=='bbsdialog':self.callbacks[self.get(p+14)]={'event':self.get(p+10),'close':self.get(p+6),'dispose':self.get(p+2)}
  if name=='seteb':self.fields[self.get(p+4,2)]=self.pstring(self.get(p))
  if name=='geteb':self.string(self.get(p),self.fields.get(self.get(p+4,2),b''))
  if name=='getebval':self.answers[name]=self.value
  super().callback(slot)
  if name=='bbsdialog':self.events[-1]=(name,['dialog',bool(self.callbacks),True])
 def trap(self,op):
  sp=self.cpu.reg_read(c.SP)
  def pop(n):self.cpu.reg_write(c.SP,sp+n)
  if op==0xa97c:
   self.dialog=0x65000+len(self.dialogs)*0x100;self.dialogs.append(self.dialog);self.put(sp+10,self.dialog);pop(10)
  elif op==0xa900:self.put(self.get(sp),3,2);pop(8)
  elif op==0xa91a:self.events.append(('title',[self.pstring(self.get(sp))]));pop(8)
  elif op==0xa98d:
   self.put(self.get(sp+8),0,2);self.put(self.get(sp+4),0);self.cpu.mem_write(self.get(sp),pack('>hhhh',10,10,60,200));pop(18)
  elif op==0xa98e:self.draw_callback=self.get(sp+4);pop(18)
  elif op==0xa8a7:
   self.cpu.mem_write(self.get(sp+8),pack('>HHHH',self.get(sp+4,2),self.get(sp+6,2),self.get(sp,2),self.get(sp+2,2)));pop(12)
  elif op==0xa880:self.put(self.get(sp+4),self.get(sp,2),2);self.put(self.get(sp+4)+2,self.get(sp+2,2),2);pop(8)
  elif op in (0xa915,0xa983,0xa91f,0xa871,0xa8a1,0xa8d9):pop(4)
  elif op==0xa8d8:self.put(sp,self.reserve(32))
  elif op==0xa8df:pop(8)
  elif op==0xa9c8:self.events.append(('beep',[self.get(sp,2)]));pop(2)
  elif op==0xa9e7:
   selector=self.get(sp,2);p=sp+2
   if selector==0x58:
    h=self.get(p);row=self.get(p+4,2);n=self.get(p+8,2);self.lists[h]['cells'][row]=bytes(self.cpu.mem_read(self.get(p+10),n));pop(16)
   elif selector==0x24:
    h=self.get(p);row=self.get(p+4,2);n=self.get(p+6,2);del self.lists[h]['cells'][row:row+n];pop(10)
   else:self.list_trap(sp)
  elif op==0xa9b0:
   h=self.get(sp);self.written.append(bytes(self.cpu.mem_read(self.get(h),self.sizes[h])));pop(4)
  else:super().trap(op)
 def call(self,address,args):
  frame=pack('>I',c.RETURN)+args;self.cpu.mem_write(c.STACK-len(frame),frame)
  self.cpu.reg_write(c.SP,c.STACK-len(frame));self.cpu.reg_write(D2,c.CODE)
  self.cpu.emu_start(address,c.RETURN,count=400000)
  assert self.cpu.reg_read(c.PC)==c.RETURN and self.cpu.reg_read(c.SP)==c.STACK
 def hit(self,item,dialog=None):
  dialog=dialog or self.dialog;self.call(self.callbacks[dialog]['event'],pack('>IIH',dialog,self.event_pointer,item))
 def observed(self):
  h=self.resource_handles[b'FDBK',0]
  def records(data):
   # Both originals store the whole local record, including uninitialized
   # string tails. Compare every defined byte and preserve record count;
   # compiler-specific stack garbage is not an archival field value.
   assert len(data)%46==0
   return [data[i:i+5+data[i+4]] for i in range(0,len(data),46)]
  return self.events,self.fields,[records(x) for x in self.written],records(bytes(self.cpu.mem_read(self.get(h),self.sizes[h]))),[x['cells'] for x in self.lists.values()]
def main():
 for count in (0,1,3,8):
  for action in ('none','repeat','draw','double-click','add-cancel','add-save','edit-cancel','edit-save','delete'):
   if count==0 and action.startswith(('edit','delete')):continue
   out=[]
   for compiled in (False,True):
    h=FeedbackPrefs(compiled,count)
    for state in h.lists.values():state['selection']=0 if count else None
    main=h.dialog
    if action=='repeat':h.event(5)
    if action=='draw':h.call(h.main_draw,pack('>HI',1,main))
    if action=='double-click':h.hit(1);h.hit(1)
    if action.startswith('add'):h.hit(2)
    if action.startswith('edit'):h.hit(3)
    if action=='delete':h.hit(4)
    if '-' in action and len(h.dialogs)>1:
     h.fields[7]=b'Edited note';h.hit(1 if action.endswith('save') else 2)
    h.call(h.callbacks[main]['close'],pack('>I',main));h.call(h.callbacks[main]['dispose'],pack('>I',main))
    names=[n for n,a in h.events]
    assert names.count('lockmodule')==1 and names.count('unlockmodule')==1
    expected_write=(action=='add-save' and count<8) or action in ('edit-save','delete')
    assert len(h.written)==int(expected_write),(count,action,h.written)
    if action.startswith('edit') or (action.startswith('add') and count<8) or (action=='double-click' and count>0):assert len(h.dialogs)==2
    out.append(h.observed())
   assert out[0]==out[1],(count,action,out)
 for value in (-1,0,4,5,255,256,300,500,501):
  out=[]
  for compiled in (False,True):
   h=FeedbackPrefs(compiled,1,500);h.value=value;h.hit(2);h.hit(1);assert len(h.written)==1;out.append(h.observed())
  assert out[0]==out[1],('user-number',value,out)
 print('PASS42 Feedback preference callback scenarios')
if __name__=='__main__':main()
