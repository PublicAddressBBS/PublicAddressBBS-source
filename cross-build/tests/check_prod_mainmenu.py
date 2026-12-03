"""Production Main Menu/Prompt: execute archived and Pascal code under one ABI."""
from pathlib import Path
import sys
sys.path.insert(0,str(Path(__file__).parent))
from check_prod_display_prefs import *
NAMES['MainMenu']='Main Menu'
class MenuHost(PrefHost):
 def __init__(self,compiled):
  super().__init__('MainMenu',compiled)
  self.answer.update(hasaccess=1);self.access={};self.search_calls=[]
  self.switch_on_prompt=False
  self.dialogs={};self.control_values={};self.dialog_fields={};self.dialog_count=0
  self.persisted={k:v.data for k,v in self.resources.items()};self.draw_callbacks={}
  self.host_accept=[]
 def trap(self,op):
  if op==0xa064:return
  sp=self.cpu.reg_read(c.SP)
  if op==0xa9ee and self.get(sp,2)==1:
   try:value=int(self.pstring(self.cpu.reg_read(c.A0)))
   except ValueError:value=0
   self.cpu.reg_write(c.D0,value&0xffffffff);self.cpu.reg_write(c.SP,sp+2);return
  if op==0xa97c:
   self.dialog_count+=1;self.dialog=0x65000+0x400*self.dialog_count
   self.put(sp+10,self.dialog);self.cpu.reg_write(c.SP,sp+10)
   self.dialog_fields[self.dialog]={};self.control_values[self.dialog]={};return
  if op==0xa98e:
   self.draw_callbacks[self.get(sp+14),self.get(sp+12,2)]=self.get(sp+4)
  if op==0xa98d:
   d=self.get(sp+14);item=self.get(sp+12,2);h=0x70000+(d-0x65000)//0x400*0x100+item*4
   self.put(self.get(sp+8),4,2);self.put(self.get(sp+4),h)
   self.cpu.mem_write(self.get(sp),pack('>hhhh',10,10,60,200))
   self.cpu.reg_write(c.SP,sp+18);return
  if op in (0xa960,0xa963):
   if op==0xa960:
    handle=self.get(sp);self.put(sp+4,self.control_values.get(handle,0),2);self.cpu.reg_write(c.SP,sp+4)
   else:
    self.control_values[self.get(sp+2)]=self.get(sp,2);self.cpu.reg_write(c.SP,sp+6)
   return
  if op==0xa9b0:
   handle=self.get(sp);key=self.key_for(handle)
   self.persisted[key]=bytes(self.cpu.mem_read(self.get(handle),self.sizes[handle]))
  if op==0xa9a3:
   handle=self.get(sp);key=self.key_for(handle)
   if key is not None:
    self.resources[key]=Resource(*key,self.persisted[key]);del self.resource_handles[key]
  super().trap(op)
 def list_trap(self,sp):
  selector=self.get(sp,2);p=sp+2
  if selector in (0x58,0x30,0x24):
   h=self.get(p);cells=self.lists[h]['cells'];row=self.get(p+4,2)
   if selector==0x58:
    length=self.get(p+8,2);cells[row]=bytes(self.cpu.mem_read(self.get(p+10),length));n=14
   elif selector==0x24:
    count=self.get(p+6,2);del cells[row:row+count];n=8
   else:n=8
   self.cpu.reg_write(c.SP,p+n);return
  super().list_trap(sp)
 def callback(self,slot):
  name,types,result=SPECS[slot];sp=self.cpu.reg_read(c.SP);p=sp+4
  if name=='bbsdialog':
   d=self.get(p+14);self.dialogs[d]={'event':self.get(p+10),'close':self.get(p+6),'dispose':self.get(p+2)}
  if name in ('seteb','geteb','setebval','getebval','setctlval','getctlval','setctl','getctl'):
   d=self.get(p+(6 if name in ('seteb','geteb','setebval') else 4 if name in ('setctl','setctlval') else 2))
   self.fields=self.dialog_fields.setdefault(d,{})
   if name=='setebval':self.fields[self.get(p+4,2)]=str(self.get(p)).encode()
   if name=='getebval':
    try:self.repeat=int(self.fields.get(self.get(p,2),b'0'))
    except ValueError:self.repeat=0
   if name in ('setctlval','setctl'):
    item=self.get(p+2,2);v=self.get(p,1 if name=='setctl' else 2)
    handle=0x70000+(d-0x65000)//0x400*0x100+item*4;self.control_values[handle]=v
   if name in ('getctlval','getctl'):
    item=self.get(p,2);handle=0x70000+(d-0x65000)//0x400*0x100+item*4
    self.answer[name]=self.control_values.get(handle,0)
  if name=='hasaccess':self.answer[name]=self.access.get(self.pstring(self.get(p)),1)
  if name=='textsearch':
   match=self.get(p,1);offset=self.get(p+2);size=self.get(p+6);data=self.get(p+10);needle=self.pstring(self.get(p+14))
   text=bytes(self.cpu.mem_read(data,size))
   ix=text.find(needle) if match else text.upper().find(needle.upper())
   self.answer[name]=int(ix>=0)
   self.put(offset,ix if ix>=0 else 0)
   self.search_calls.append((needle,text,match))
  super().callback(slot)
  if name=='promptuser' and self.switch_on_prompt:
   self.put(c.GLOBALS+172,3,2);self.put(c.GLOBALS+166,3,2)
 def hit(self,item,d=None):
  if d is None:d=self.dialog
  self.call(self.dialogs[d]['event'],pack('>IIH',d,self.event_pointer,item))
 def close_dialog(self,d=None):
  if d is None:d=self.dialog
  self.call(self.dialogs[d]['close'],pack('>I',d));self.call(self.dialogs[d]['dispose'],pack('>I',d))
 def real_autoaccept(self,key):
  raw=(ROOT/'cross-build/out/host-terminal/host.raw').read_bytes()
  self.cpu.mem_write(0x315c4,raw[0x315c4:0x31710]);self.cpu.ctl_remove_cache(0x315c4,0x31710)
  self.put(0x50000+0x18a8,self.get(c.GLOBALS+30));self.put(0x50000+0x1936,self.get(c.GLOBALS+172,2),2)
  text=self.reserve(256);frame=pack('>IIHH',c.RETURN,text,key,0)
  self.cpu.mem_write(c.STACK-len(frame),frame);self.cpu.reg_write(c.SP,c.STACK-len(frame))
  self.cpu.emu_start(0x315c4,c.RETURN,count=100000)
  assert self.cpu.reg_read(c.PC)==c.RETURN and self.cpu.reg_read(c.SP)==c.STACK-2
  result=self.get(c.STACK-2,1);self.host_accept.append((result,self.pstring(text),self.pstring(self.user+2110),self.get(self.user+1708,2)))
 def real_clearprompt(self):
  raw=(ROOT/'cross-build/out/host-terminal/host.raw').read_bytes()
  for start,end in [(0x303c4,0x30520),(0x58a06,0x58aa0),(0x6b042,0x6b05c),(0x56c,0x5e0)]:
   self.cpu.mem_write(start,raw[start:end]);self.cpu.ctl_remove_cache(start,end)
  self.put(0x28e,64,1);self.put(0x31a,0xffffffff)
  self.put(0x50000+0x18a8,self.get(c.GLOBALS+30));self.put(0x50000+0x1936,self.get(c.GLOBALS+172,2),2)
  self.cpu.mem_write(c.STACK-4,pack('>I',c.RETURN));self.cpu.reg_write(c.SP,c.STACK-4)
  self.cpu.emu_start(0x30478,c.RETURN,count=100000)
  assert self.cpu.reg_read(c.PC)==c.RETURN and self.cpu.reg_read(c.SP)==c.STACK
 def observed(self):
  # Host function events render strings, not compiler-specific pointers.
  events=[e for e in self.events if e[0] not in ('textsearch',)]
  users=[bytearray(self.cpu.mem_read(u,4096)) for u in self.users]
  prompt=self.resource_handles.get((b'PMPT',0))
  if prompt:
   base=self.get(prompt)
   for u in users:
    n=int.from_bytes(u[1706:1708],'big',signed=True)
    for i in range(max(0,n)):
     at=1710+4*i;value=int.from_bytes(u[at:at+4],'big')
     u[at:at+4]=pack('>i',value-base)
  state={k:bytes(self.cpu.mem_read(self.get(v),self.sizes[v])) for k,v in self.resource_handles.items() if k[0] in (b'LNKS',b'PMPT')}
  return events,tuple(bytes(u) for u in users),tuple(bytes(self.cpu.mem_read(self.get(self.get(u+856)),32)) for u in self.users),state,self.search_calls,self.dialog_fields,self.dialog_calls,tuple(v['cells'] for v in self.lists.values()),self.host_accept
def pair(action):
 results=[]
 for built in (False,True):
  h=MenuHost(built);action(h);results.append(h.observed())
 if results[0]!=results[1]:
  for n,(a,b) in enumerate(zip(*results)):
   if a!=b:
    if n==1:
     print('user differences', [[(i,x,y) for i,(x,y) in enumerate(zip(v,w)) if x!=y][:30] for v,w in zip(a,b)])
    else:print('difference',n,repr(a)[:3000],repr(b)[:3000])
  raise AssertionError('MainMenu original/rebuilt mismatch')
 return results[0]
def set_rules(h,operator,pattern,case=0,push=0):
 data=bytearray(100);data[:2]=pack('>h',operator);data[2]=case
 data[4:5+len(pattern)]=bytes([len(pattern)])+pattern
 data[86:91]=b'\x04TEST';data[98]=push
 h.resources[b'LNKS',0]=Resource(b'LNKS',0,bytes(data))
def run():
 count=0
 pair(lambda h:(h.event(1),h.event(2)));count+=1
 for switch in (False,True):
  def prompt(h):
   h.event(1);h.switch_on_prompt=switch;h.event(6)
  pair(prompt);count+=1
 for operator in range(1,14):
  for text,pattern in [(b'10',b'20'),(b'20',b'20'),(b'30',b'20'),(b'abCD',b'cd'),(b'abCD',b'bC'),(b'',b''),(b'X',b'XX')]:
   for case in (0,1,2):
    def compare(h):
     set_rules(h,operator,pattern,case,1);h.event(1);h.put(h.slot,1);h.string(h.user+2110,text);h.event(6)
    pair(compare);count+=1
 for denied in (False,True):
  for error in (0,-1):
   def link(h):
    set_rules(h,13,b'',0,0);h.event(1);h.put(h.slot,1)
    h.access[b'TEST']=int(not denied);h.answer['linkbykeyword']=error;h.event(6)
   pair(link);count+=1
 for key in (b'LNKS',b'PMPT'):
  for fail in (False,True):
   def missing(h):
    del h.resources[key,0];h.fail_alloc=fail;h.event(1);h.event(6);h.event(2)
   pair(missing);count+=1
 for key in (ord('G'),ord('?'),0,ord('Z')):
  def actual_host(h):
   h.event(1);h.event(6);h.real_autoaccept(key);h.real_clearprompt()
  pair(actual_host);count+=1
 for event in (0,3,4,7,8,9,10,11,12,17):
  pair(lambda h,e=event:(h.event(1),h.event(e)));count+=1
 def two_callers(h):
  h.event(1);h.event(6);h.put(c.GLOBALS+172,3,2);h.event(6)
  h.string(h.user+2110,b'G');h.event(6);h.put(c.GLOBALS+172,1,2)
  h.string(h.user+2110,b'?');h.event(6)
 pair(two_callers);count+=1
 print('PASS',count,'MainMenu runtime comparisons')
if __name__=='__main__':run()
