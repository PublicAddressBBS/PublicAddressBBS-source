"""Execute the archived and Pascal hierarchy state machines, HFS and filters."""
from pathlib import Path
from struct import pack
import sys,re,json,itertools
ROOT=Path(__file__).resolve().parents[2]
sys.path[:0]=[str(ROOT/'cross-build/out/test-deps'),str(Path(__file__).parent)]
import check_modules as c
from unicorn.m68k_const import UC_M68K_REG_A4 as A4
ORIGINAL=c.read_fork(c.apple_double_fork(next((ROOT/'extracted/PA-BBSv1.0b4d6').rglob('Hier.rsrc')).read_bytes()))
SPECS=c.specifications()[0]|{
 0xa4//4:('inputnumber',['string','string','longint','longint','boolean','boolean'],''),
 0x36c//4:('getdirid',['string','pointer','longint','pointer'],'oserr'),
 0x3e8//4:('openfile',['string','integer','longint','pointer','integer'],'oserr'),
 0x410//4:('startrepeating',[],''),
 0x41c//4:('filetype',['string','integer','longint','pointer','pointer'],''),
 0x428//4:('findhier',['ostype','pointer','boolean'],'boolean'),
 0x448//4:('substitution',['string'],''),
 0x450//4:('pushstate',['pointer','longint','handle'],''),
 0x454//4:('popstate',['pointer','longint','handle'],'boolean'),
 0x458//4:('numbercondition',['string','longint'],'boolean'),
 0x464//4:('stringcondition',['string','string'],'boolean'),
}

class HierHost(c.Host):
 def __init__(self,compiled,*,missing_keys=False,fail_size=None,version=0x900,env_error=0):
  self.compiled=compiled
  r=c.package(ROOT/'cross-build/out/hier/Hier.bin')[1] if compiled else ORIGINAL
  r=dict(r)
  if missing_keys:del r[b'KEYS',0]
  super().__init__(r[b'XTRN',42].data,r,SPECS)
  self.put(c.GLOBALS,0x0100b002);self.put(c.GLOBALS+166,1,2);self.put(c.GLOBALS+172,1,2)
  self.users=[self.reserve(4096) for _ in range(2)]
  self.put(c.GLOBALS+30,self.handle(b''.join(pack('>I',self.handle_at(u)) for u in self.users)))
  modules=[]
  for name in (b'Hierarchy',b'Text Reader',b'Messages'):
   p=self.reserve(128);self.string(p+4,name);modules.append(self.handle_at(p))
  self.put(c.GLOBALS+42,self.handle(b''.join(pack('>I',h) for h in modules)))
  for i,u in enumerate(self.users):
   self.put(u+856,self.handle(bytes(40)));self.put(u+510,10,2);self.put(u+2718,0x7f000)
   self.put(u+3044,self.handle(bytes(0)));self.put(u+290,101+i)
  self.folder=self.handle(bytes(360));self.put(c.GLOBALS+138,self.folder)
  self.put(self.get(self.folder)+326,int.from_bytes(b'MESG','big'))
  self.string(self.get(self.folder)+294,b'Disk')
  for slot in SPECS:self.put(c.GLOBALS+274+4*slot,c.CALLBACK+2*slot)
  self.calls=[];self.memory=[];self.locks={};self.stack_values={};self.files=[]
  self.volumes=[];self.catalog=[];self.folder_result=False;self.found_module=2
  self.access=True;self.link_error=0;self.open_error=0;self.eof_error=0;self.read_error=0
  self.drive_error=0;self.dir_error=0;self.file_data=b'ROW {#}: {file}'
  self.cond_result=1;self.mutate=None;self.alias_folder=True;self.alias_error=0;self.make_error=0
  self.fail_size=fail_size;self.version=version;self.env_error=env_error
  self.event(1)
  for caller in (1,2):self.put(c.GLOBALS+172,caller,2);self.event(8)
  self.put(c.GLOBALS+172,1,2);self.clear()

 @property
 def user(self):return self.users[self.get(c.GLOBALS+172,2)-1]
 def state_handle(self,caller=0):return self.get(self.get(self.get(self.users[caller]+856)))
 def state(self,caller=0):return self.get(self.state_handle(caller))
 def clear(self):self.events=[];self.calls=[];self.memory=[];self.files=[]
 def event(self,n=6):self.put(c.GLOBALS+152,n,2);self.invoke()
 def trap(self,op):
  sp=self.cpu.reg_read(c.SP);a0=self.cpu.reg_read(c.A0);d0=self.cpu.reg_read(c.D0)
  if op in (0xa346,0xa746):self.cpu.reg_write(c.A0,0x70000+(d0&65535)*4);return
  if op==0xa090:
   self.put(a0+4,self.version,2);self.cpu.reg_write(c.D0,self.env_error&0xffffffff);return
  if op in (0xa029,0xa02a):self.locks[a0]=op==0xa029
  if op in (0xa023,0xa029,0xa02a,0xa064):self.memory.append((op,a0))
  if op==0xa069:self.cpu.reg_write(c.D0,128 if self.locks.get(a0) else 0);return
  if op==0xa9ab:super().trap(0xa9ad);return
  if op==0xa85d:
   bit=self.get(sp);base=self.get(sp+4);v=self.get(base+bit//8,1)&(128>>(bit%8))
   self.put(sp+8,int(bool(v)),1);self.cpu.reg_write(c.SP,sp+8);return
  if op==0xa858:
   self.put(sp+8,self.get(sp)&self.get(sp+4));self.cpu.reg_write(c.SP,sp+8);return
  if op==0xa9ee and self.get(sp,2)==1:
   try:n=int(self.pstring(a0))
   except ValueError:n=0
   self.cpu.reg_write(c.D0,n&0xffffffff);self.cpu.reg_write(c.SP,sp+2);return
  if op==0xa207: # PBHGetVInfo
   index=self.get(a0+28,2);self.files.append(('volume',index))
   status=-35
   if 1<=index<=len(self.volumes):
    name,vol=self.volumes[index-1];self.string(self.get(a0+18),name);self.put(a0+22,vol,2);status=0
   self.cpu.reg_write(c.D0,status&0xffffffff);return
  if op==0xa260: # PBGetCatInfo
   index=self.get(a0+28,2);self.files.append(('catalog',index,self.get(a0+22,2),self.get(a0+48)))
   status=-43
   if 1<=index<=len(self.catalog):
    name,isdir,flags,kind,dirid=self.catalog[index-1]
    self.string(self.get(a0+18),name);self.put(a0+30,16 if isdir else 0,1)
    self.put(a0+40,flags,2);self.cpu.mem_write(a0+32,kind);self.put(a0+48,dirid);status=0
   self.cpu.reg_write(c.D0,status&0xffffffff);return
  if op==0xa011: # GetEOF PB wrapper
   self.files.append(('eof',self.get(a0+24,2)));self.put(a0+28,len(self.file_data));self.cpu.reg_write(c.D0,self.eof_error&0xffffffff);return
  if op==0xa002: # FSRead PB wrapper
   self.files.append(('read',self.get(a0+24,2),self.get(a0+36)))
   count=min(self.get(a0+36),len(self.file_data));self.cpu.mem_write(self.get(a0+32),self.file_data[:count]);self.put(a0+40,count)
   self.cpu.reg_write(c.D0,self.read_error&0xffffffff);return
  if op==0xaa52:
   assert d0&65535==1
   spec=self.get(sp);name=self.pstring(self.get(sp+4));self.put(spec,self.get(sp+12,2),2);self.put(spec+2,self.get(sp+8));self.string(spec+6,name)
   self.files.append(('makespec',name));self.put(sp+14,self.make_error,2);self.cpu.reg_write(c.SP,sp+14);return
  if op==0xa823:
   assert d0&65535==12
   self.put(self.get(sp+4),self.alias_folder,1);self.put(self.get(sp),1,1)
   spec=self.get(sp+10);self.put(spec,-2,2);self.put(spec+2,44);self.string(spec+6,b'Target')
   self.files.append(('resolve',));self.put(sp+14,self.alias_error,2);self.cpu.reg_write(c.SP,sp+14);return
  if op&0xf0ff==0xa022 and d0==self.fail_size:
   self.cpu.reg_write(c.A0,0);self.cpu.reg_write(c.D0,0xffffff94);return
  super().trap(op)

 def callback(self,slot):
  name,types,result=SPECS[slot];sp=self.cpu.reg_read(c.SP);p=sp+4;answer=None
  if name=='pathnamefromdirid':self.string(self.get(p),b'Disk:PublicAddress:Prod:')
  elif name=='findfolderinfo':
   self.calls.append((name,self.get(p+8,2),self.get(p+4)));answer=self.folder_result
   if answer:self.put(self.get(p),self.folder)
  elif name=='findhier':
   kind=bytes(self.cpu.mem_read(p+6,4));filetype=self.get(p,1)
   self.calls.append((name,kind,filetype));answer=int(bool(self.found_module))
   if answer:self.put(self.get(p+2),self.found_module,2)
  elif name=='getfoldername':self.string(self.get(p),b'Folder');answer=0
  elif name=='getdrive':self.string(self.get(p+6),b'Disk');self.put(self.get(p+2),-1,2);answer=self.drive_error
  elif name=='getdirid':
   self.calls.append((name,self.pstring(self.get(p+12)),self.get(self.get(p+8),2),self.get(p+4)))
   self.put(self.get(p),55);answer=self.dir_error
  elif name=='openfile':self.put(self.get(p+2),99,2);answer=self.open_error
  elif name=='filetype':self.put(self.get(p+4),int.from_bytes(b'TEXT','big'));self.put(self.get(p),0)
  elif name=='hasaccess':answer=int(self.access)
  elif name=='linkbykeyword':answer=self.link_error
  elif name in ('pushstate','popstate'):
   stack=self.get(p);size=self.get(p+4);dest=self.get(p+8);values=self.stack_values.setdefault(stack,[])
   if name=='pushstate':values.append(bytes(self.cpu.mem_read(dest,size)));self.sizes[stack]+=size
   elif values:self.cpu.mem_write(dest,values.pop());self.sizes[stack]-=size;answer=1
   else:answer=0
   self.calls.append((name,size))
  elif name=='textsearch':
   needle=self.pstring(self.get(p+14));buf=bytes(self.cpu.mem_read(self.get(p+10),self.get(p+6)));ix=buf.upper().find(needle.upper());answer=int(ix>=0)
   if answer:self.put(self.get(p+2),ix)
  elif name in ('numbercondition','stringcondition'):answer=self.cond_result
  super().callback(slot)
  if answer is not None:self.put(self.cpu.reg_read(c.SP),answer,1 if result=='boolean' else 2)
  if self.mutate:self.mutate(self,name)

 def instruction(self,cpu,address,size,unused):
  if address==0x7f000:
   self.calls.append(('forward',));sp=cpu.reg_read(c.SP);cpu.reg_write(c.PC,self.get(sp));cpu.reg_write(c.SP,sp+4);return
  super().instruction(cpu,address,size,unused)

 def filter(self,text,caller=0):
  self.put(c.GLOBALS+172,caller+1,2);self.string(self.users[caller]+2788,text)
  target=self.get(self.users[caller]+2718)
  self.put(c.STACK-4,c.RETURN);self.cpu.reg_write(c.SP,c.STACK-4)
  self.cpu.emu_start(target,c.RETURN,count=400000)
  assert self.cpu.reg_read(c.PC)==c.RETURN and self.cpu.reg_read(c.SP)==c.STACK

 def snapshot(self):
  states=[];users=[];alloc=[]
  for i,u in enumerate(self.users):
   raw=bytearray(self.cpu.mem_read(u,4096))
   callback=self.get(u+2718)
   if callback!=0x7f000:
    if self.compiled:
     m=re.search(r'^HIERVARFILTER\s+Main\s+\$1,\$([0-9A-F]+)',(ROOT/'cross-build/out/hier/Hier.map').read_text(),re.M)
     expected=c.CODE+int(m[1],16)
    else:expected=c.CODE+0x1bc
    assert callback==expected,('unexpected output callback',hex(callback),hex(expected))
    raw[2718:2722]=b'CODE'
   users.append(bytes(raw).hex())
   p=self.state(i)
   if not p:states.append(None);continue
   raw=bytes(self.cpu.mem_read(p,58));states.append(raw.hex())
   for offset in (10,14,54):
    h=self.get(p+offset);alloc.append(bytes(self.cpu.mem_read(self.get(h),self.sizes[h])).hex() if h else None)
  keys=self.resource_handles.get((b'KEYS',0),0)
  return dict(events=self.events,calls=self.calls,files=self.files,memory=self.memory,states=states,users=users,alloc=alloc,keys=bytes(self.cpu.mem_read(self.get(keys),self.sizes[keys])).hex() if keys else None)

def pair(label,setup=lambda h:None,action=lambda h:h.event(),expected=None):
 result=[]
 for compiled in (False,True):
  h=HierHost(compiled);setup(h);action(h)
  if expected:expected(h)
  result.append(h.snapshot())
 if result[0]!=result[1]:
  for key in result[0]:
   if result[0][key]!=result[1][key]:print(label,key,str(result[0][key])[:1500],str(result[1][key])[:1500],sep='\n')
  raise AssertionError(label)
 return label

def main():
 passed=[]
 for phase in range(9):
  def setup(h):h.put(h.state(),phase,2)
  passed.append(pair(f'phase-{phase}',setup))
 for key_missing in (False,True):
  a,b=[HierHost(x,missing_keys=key_missing).snapshot() for x in (False,True)]
  assert a==b,('initialize',key_missing,a['keys'][:100],b['keys'][:100])
  passed.append('initialize-'+str(key_missing))
 for missing,size in ((True,1540),(False,58),(False,0)):
  a,b=[HierHost(x,missing_keys=missing,fail_size=size).snapshot() for x in (False,True)]
  assert a==b,('allocation failure',size,a,b);passed.append('allocation-failure-'+str(size))
 for phase,abort,stop,paused in itertools.product((3,4,5),(0,1),(0,1),(0,1)):
  def setup(h):
   p=h.state();h.put(p,phase,2);h.put(p+6,2);h.put(p+54,h.handle(h.file_data));h.put(h.user+2773,abort,1);h.put(h.user+3680,stop,1);h.put(h.user+3678,paused,1)
  passed.append(pair(f'listing-{phase}-{abort}-{stop}-{paused}',setup))
 for status_name,value in itertools.product(('open_error','eof_error','read_error'),(0,-43)):
  def setup(h):h.put(h.state(),3,2);h.put(h.state()+6,1);setattr(h,status_name,value)
  passed.append(pair(f'template-{status_name}-{value}',setup))
 for mode,found,access,module in itertools.product(('volumes','directory'),(False,True),(False,True),(0,2)):
  def setup(h):
   h.put(h.state(),1,2);h.folder_result=found;h.found_module=module;h.put(h.get(h.folder)+336,10 if access else 11,2)
   if mode=='volumes':h.volumes=[(b'Disk',-1),(b'Other',-2)]
   else:
    h.put(h.user+3744,2);h.put(h.user+3748,-1,2)
    h.catalog=[(b'Folder',True,0,b'    ',10),(b'Invisible',True,0x4000,b'    ',11),(b'Document',False,0,b'TEXT',12)]
  passed.append(pair(f'enumerate-{mode}-{found}-{access}-{module}',setup))
 for version,make,resolve,folder,direrr in itertools.product((0x600,0x900),(0,-43),(0,-43),(False,True),(0,-43)):
  def setup(h):
   # Reinitialize with explicit system version, as aliases require System 7.
   h.version=version;h.event(1);h.clear();h.put(h.state(),1,2);h.put(h.user+3744,2);h.put(h.user+3748,-1,2)
   h.catalog=[(b'Alias',False,0x8000,b'alis',12),(b'After',True,0,b'    ',13)]
   h.make_error=make;h.alias_error=resolve;h.alias_folder=folder;h.dir_error=direrr
  passed.append(pair(f'alias-enumeration-{version}-{make}-{resolve}-{folder}-{direrr}',setup))
 def entry_setup(h,kind=0,alias=0):
  p=h.state();h.put(p,7,2);h.put(p+6,1);h.put(p+10,h.handle(bytes(74)));e=h.get(h.get(p+10))
  h.string(e,b'Item');h.put(e+32,kind);h.put(e+36,int.from_bytes(b'TEXT','big'));h.string(e+40,b'Folder');h.put(e+72,alias,1)
  h.string(h.user+2110,b'1');h.put(h.user+3744,2);h.put(h.user+3748,-1,2)
 for text in (b'',b'-',b'<',b'0',b'2',b'WRONG'):
  def setup(h):entry_setup(h);h.string(h.user+2110,text)
  passed.append(pair('input-'+str(text),setup))
 for kind,found in itertools.product(('plain','registered','file'),(0,2)):
  def setup(h):entry_setup(h,0 if kind=='plain' else h.folder if kind=='registered' else -1);h.found_module=found
  passed.append(pair(f'select-{kind}-{found}',setup))
 for label,alias,make,resolve,isfolder,direrr,driveerr in [
  ('folder',0,0,0,True,0,0),('folder-error',0,0,0,True,-43,0),('drive-error',0,0,0,True,0,-35),
  ('alias-folder',1,0,0,True,0,0),('alias-file',1,0,0,False,0,0),('alias-make-fail',1,-43,0,True,0,0),('alias-resolve-fail',1,0,-43,True,0,0)]:
  def setup(h):
   entry_setup(h,alias=alias);h.make_error=make;h.alias_error=resolve;h.alias_folder=isfolder;h.dir_error=direrr;h.drive_error=driveerr
  passed.append(pair('selected-'+label,setup))
 for access,link,index in itertools.product((False,True),(0,-1),(0,1)):
  def setup(h):
   h.put(h.state(),6 if not index else 7,2);h.access=access;h.link_error=link;h.put(h.user+1708,index,2)
  passed.append(pair(f'command-{access}-{link}-{index}',setup))
 for text,condition,locked in itertools.product((b'directory',b'file',b'type',b'#',b'NUMBER',b'num',b'UNKNOWN',b'IF DIRECTORY=x',b'IF FILE=x',b'IF TYPE=x',b'IF #=1',b'IF NUM=1',b'IF WHATEVER'),(0,1,2,255),(False,True)):
  def setup(h):
   entry_setup(h);h.put(h.state(),0,2);h.event();h.put(h.state()+2,1);h.string(h.state()+18,b'Folder');h.cond_result=condition;h.locks[h.state_handle()]=locked;h.clear()
  passed.append(pair(f'filter-{text}-{condition}-{locked}',setup,lambda h:h.filter(text)))
 for push,linkerror in itertools.product((0,1,2),(0,-43)):
  def setup(h):
   h.event();h.put(h.state(),7,2);h.put(h.user+1708,1,2);h.link_error=linkerror
   keys=h.get(h.resource_handles[b'KEYS',0]);h.put(keys+1538,push,1);h.clear()
  passed.append(pair(f'command-push-{push}-{linkerror}',setup))
 for skip in (1,2,255):
  def setup(h):h.event();h.put(h.user+2769,skip,1);h.clear()
  passed.append(pair('filter-skipped-'+str(skip),setup,lambda h:h.filter(b'FILE')))
 def two_callers(h):
  h.volumes=[(b'Disk',-1)];h.catalog=[]
  for caller in (0,1):
   h.put(c.GLOBALS+172,caller+1,2)
   for _ in range(5):h.event()
   # Listing phase4 has one row, runs once then advances to footer.
   h.event();h.event();h.event()
   assert h.get(h.state(caller),2)==7
   h.string(h.user+2110,b'1');h.event();assert h.get(h.state(caller),2)==1
  for caller in (1,0):
   h.put(c.GLOBALS+172,caller+1,2)
   for _ in range(5):h.event()
   assert h.get(h.state(caller),2)==7
   h.string(h.user+2110,b'<');h.event()
   assert h.get(h.user+3744)==0 and h.get(h.user+3748,2)==0
   h.put(h.state(caller),7,2);h.put(h.user+1708,1,2)
   h.put(h.get(h.resource_handles[b'KEYS',0])+1538,0,1);h.event()
   assert h.get(h.user+2718)==0x7f000 and h.get(h.state(caller),2)==0
 passed.append(pair('two-callers-full-volume-return',action=two_callers))
 for event in (0,2,4,7,9,10,12,17):
  passed.append(pair('lifecycle-'+str(event),action=lambda h:h.event(event)))
 for size in (len(b'ROW {#}: {file}'),):
  def setup(h):h.put(h.state(),3,2);h.put(h.state()+6,1);h.fail_size=size
  passed.append(pair('template-allocation-failure',setup))
 out=ROOT/'cross-build/out/hier/runtime-comparison.json';out.write_text(json.dumps({'pass':True,'cases':passed},indent=2))
 print('PASS',len(passed),'Hier runtime comparisons')
if __name__=='__main__':main()
