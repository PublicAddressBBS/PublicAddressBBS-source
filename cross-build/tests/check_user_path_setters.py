"""Execute archived/rebuilt path setters and Text File with the Prod ABI.

Uninitialized original locals are tested separately as original defects; they
are not normalized into a made-up successful directory selection.
"""
from pathlib import Path
from struct import pack
import sys,re
sys.path.insert(0,str(Path(__file__).parent))
import check_prod_display as d
import check_prod_display_prefs as p
from unicorn.m68k_const import UC_M68K_REG_A6 as A6
from resources import Resource
c=d.c
d.NAMES.update(TextFile='Text File',SetUserDirectory='SetUserDirectory',SetUserFile='SetUserFile')
d.SPECS[0x36c//4]=('resolvedirectory',['string','pointer','longint','pointer'],'oserr')

class PathHost(p.PrefHost):
 def __init__(self,unit,compiled,**kw):
  super().__init__(unit,compiled,**kw)
  self.resolve_error=0;self.resolve_volume=7;self.resolve_dir=123
  self.switch_at=None;self.switch_entry=None;self.switch_module=None
  self.native_calls=[];self.dirchoose=False
  self.compiled=compiled;self.residue=None;self.input_volumes=[]
  if compiled and unit!='TextFile':
   mapping=(d.ROOT/'cross-build/out'/unit.lower()/(unit+'.map')).read_text()
   self.main_offset=int(re.search(r'^MAIN\s+Main\s+\$1,\$([A-Fa-f0-9]+)',mapping,re.M)[1],16)
   self.event_offset=int(re.search(r'^PREFERENCEEVENT\s+Main\s+\$1,\$([A-Fa-f0-9]+)',mapping,re.M)[1],16)
   if unit=='SetUserDirectory':
    code=bytes(self.cpu.mem_read(c.CODE,self.code_size))
    self.active_offset=code.index(bytes.fromhex('426efefe'),self.main_offset)
  for u in self.users:
   self.put(u+3744,321);self.put(u+3748,3,2);self.string(u+3750,b'Old disk')
   self.string(u+3786,b'File name')
 def instruction(self,cpu,address,size,data):
  if self.residue is not None:
   fp=cpu.reg_read(A6)
   if self.unit=='SetUserDirectory' and address==c.CODE+(self.active_offset if self.compiled else 0x7de):
    # Supply equal INPUT to the original undefined path test, before it runs.
    assert self.get(address,2)==0x426e
    self.string(fp+(-256 if self.compiled else -276),self.residue)
   elif self.unit=='SetUserFile' and address==c.CODE+(self.main_offset+4 if self.compiled else 0x696):
    self.put(fp+(-258 if self.compiled else -278),self.residue,2)
   elif self.unit=='SetUserDirectory' and address==c.CODE+(self.event_offset+4 if self.compiled else 0x5a2):
    self.put(fp+(-274 if self.compiled else -74),self.residue,2)
  super().instruction(cpu,address,size,data)
 def callback(self,slot):
  name,types,result=d.SPECS[slot];sp=self.cpu.reg_read(c.SP);q=sp+4;args=[]
  for typ in reversed(types):
   w=2 if typ in ('integer','oserr','boolean','byte','char','wraptype','ansichar','mytimerec','traptype') else 4
   value=self.get(q,w)
   if typ in ('boolean','byte','char'):value>>=8
   args.insert(0,value);q+=w
  if name=='resolvedirectory':
   if self.residue is not None:self.input_volumes.append(self.get(args[1],2))
   self.native_calls.append((name,self.pstring(args[0]),args[2]))
   self.put(args[1],self.resolve_volume,2);self.put(args[3],self.resolve_dir)
   self.put(q,self.resolve_error,2);self.cpu.reg_write(c.SP,q)
   self.cpu.reg_write(c.PC,self.get(sp))
  elif name=='getdrive':
   self.native_calls.append((name,self.get(args[1],2),args[2]))
   self.string(args[0],b'Test disk');self.put(q,0,2)
   self.cpu.reg_write(c.SP,q);self.cpu.reg_write(c.PC,self.get(sp))
  elif name=='selectdirectory':
   self.native_calls.append((name,self.pstring(args[0]),self.get(args[1]),self.get(args[1]+4,2),*args[2:]))
   self.put(args[1],456);self.put(args[1]+4,9,2)
   self.put(q,0x100 if self.dirchoose else 0,2);self.cpu.reg_write(c.SP,q);self.cpu.reg_write(c.PC,self.get(sp))
  else:super().callback(slot)
  if name==self.switch_at:
   if self.switch_entry:self.put(c.GLOBALS+172,self.switch_entry,2)
   if self.switch_module:self.put(c.GLOBALS+166,self.switch_module,2)
 def observed(self):
  # Machine addresses passed as VAR arguments are not outputs. Their returned
  # values and every caller byte are checked through the resulting state.
  return super().observed(),self.native_calls,self.input_volumes

def pair(unit,action,**kw):
 out=[]
 for compiled in (False,True):
  h=PathHost(unit,compiled,**kw);h.event(1);action(h);out.append(h.observed())
 if out[0]!=out[1]:
  def diff(a,b,path=''):
   if a==b:return []
   if isinstance(a,(tuple,list)) and isinstance(b,type(a)) and len(a)==len(b):
    return sum((diff(x,y,path+'/'+str(i)) for i,(x,y) in enumerate(zip(a,b))),[])
   if isinstance(a,bytes) and isinstance(b,bytes):return [(path,[(i,x,y) for i,(x,y) in enumerate(zip(a,b)) if x!=y][:20],len(a),len(b))]
   return [(path,a,b)]
  raise AssertionError((unit,diff(*out)))
 return out[0]

def preference(h,s):
 h.resources[b'STR ',0]=Resource(b'STR ',0,bytes([len(s)])+s)

def run():
 count=0
 for unit in ('TextFile','SetUserDirectory','SetUserFile'):
  for e in (0,2,3,4,7,8,9,10,11,12,13,99):
   pair(unit,lambda h,e=e:h.event(e));count+=1
  pair(unit,lambda h:(h.put(c.GLOBALS,0),h.event(6)));count+=1
 for entry in (1,3):
  for phase in (0,1,2,0xffffffff):
   for flag in (0,1,2,255):
    def action(h):h.put(h.slot,phase);h.put(h.user+2773,flag,1);h.event(6)
    pair('TextFile',action,entry=entry);count+=1
  for callback in ('docr','listtextfile','pauseprompt'):
   for module in (1,3):
    def reentry(h):
     h.put(h.slot,1 if callback=='pauseprompt' else 0)
     h.switch_at=callback;h.switch_entry=2;h.switch_module=module;h.event(6)
    pair('TextFile',reentry,entry=entry);count+=1
  for unit in ('SetUserDirectory','SetUserFile'):
   for s in (b'Disk:BBS:Folder:File',b':Folder:File',b'Disk:File',b'',b'A'*40,b'Disk:'+b'A'*65,b'Disk:Folder:'):
    for error in (0,-43,-37):
     def active(h):preference(h,s);h.resolve_error=error;h.event(6)
     pair(unit,active,entry=entry);count+=1
 for unit in ('SetUserDirectory','SetUserFile'):
  for s in (b'Disk:BBS:Folder:File',b':Folder:File',b'Other:File',b'disk:BBS:File',b''):
   def save(h):h.event(5);h.event(5);h.fields[2]=s;h.close()
   pair(unit,save);count+=1
  for accepted in (False,True):
   for error in (0,-43):
    def choose(h):
     h.event(5);h.fields[2]=b':Folder:';h.chooser=accepted;h.dirchoose=accepted;h.resolve_error=error;h.hit(3);h.close()
    pair(unit,choose);count+=1
  for item in (0,1,2,4,9):
   pair(unit,lambda h,i=item:(h.event(5),h.hit(i),h.close()));count+=1
 # This does NOT compare arbitrary compiler stack garbage. Equal residue is
 # supplied before the instructions that read it; the resulting VAR volume
 # argument is compared without substitution and checked against the original.
 for residue in (b'',b':old',b'Disk:old'):
  def stale_path(h):
   h.residue=residue;preference(h,b'Disk:Folder:');h.event(6)
   assert h.input_volumes==([7] if residue.startswith(b':') else [0])
  pair('SetUserDirectory',stale_path);count+=1
 for residue in (0,7,65535):
  def stale_file(h):
   h.residue=residue;preference(h,b'Disk:Folder:File');h.event(6)
   assert h.input_volumes==[residue]
  pair('SetUserFile',stale_file);count+=1
 print('PASS',count,'original/rebuilt user-path and Text File cases')
if __name__=='__main__':run()
