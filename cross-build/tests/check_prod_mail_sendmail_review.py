"""Independent SendMail asynchronous-context comparisons."""
import sys
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parent))
import check_prod_mail_sendmail as m

def main():
 for phase,hook in ((10,'sendansistring'),(14,'clearprompt'),(15,'clearprotoinfo')):
  def scenario(h):
   h.put(m.c.GLOBALS+172,1,2);h.put(h.state(),phase,2)
   if phase==10:h.put(h.user()+854,1,1)
   if phase==15:
    row=bytearray(264);row[:5]=b'\x04Test';row[256:260]=m.pack('>HH',20,30);row[262]=ord('Z')
    h.put(h.state()+288,h.handle(bytes(row)));h.put(h.state()+292,1,2);h.string(h.user()+2110,b'Z')
   seen=[]
   def mutate(host):seen.append(1);host.put(m.c.GLOBALS+172,2,2)
   h.reentry[hook]=mutate;h.event(6,1);assert seen
   if phase==14:
    assert h.get(h.users[0]+908,1)>0 and h.get(h.users[1]+908,1)==0
  m.compare(('review captured caller',phase,hook),scenario)
 for phase,hook in ((0,'endterminal'),(1,'gethostaddress'),(3,'gethostaddress'),(5,'sendstring'),(9,'senddatahandle')):
  def scenario(h):
   h.put(m.c.GLOBALS+172,1,2)
   initial=h.state();terminal=h.get(h.terminals[0]);replacement=h.handle(bytes(654))
   h.put(initial+384,phase,2)
   response=b'500 rejected\r\n' if phase==0 else b''
   h.put(terminal+4,len(response));h.put(terminal+8,h.handle(response));h.put(terminal+12,0)
   seen=[]
   def mutate(host):
    seen.append(hook)
    # Callback reentry changes the selected terminal and replaces the private
    # handle. The module must finish its captured state, then unlock the new
    # handle belonging to the original terminal, as original $2A16 does.
    host.put(m.c.GLOBALS+172,2,2);host.put(terminal+98,replacement)
   h.reentry[hook]=mutate
   h.event(14,1)
   assert seen,[phase,hook]
   assert h.locks[-1]==(0xa02a,replacement),h.locks
   assert h.get(initial+384,2)==(0 if phase==0 else phase+1)
  m.compare(('review terminal reentry',phase,hook),scenario)
 for change_module in (False,True):
  def scenario(h):
   h.put(m.c.GLOBALS+172,1,2);initial=h.state();caller=h.user()
   alternate=h.handle(bytes(654));h.put(h.get(h.get(caller+856))+4,alternate)
   h.answers['newtcpterminal']=1
   h.string(h.get(h.resource_handles[b'PREF',0]),b'relay.example')
   h.put(initial,21,2);seen=[]
   def mutate(host):
    seen.append(1);host.put(m.c.GLOBALS+172,2,2);host.put(m.c.GLOBALS+14,2,2)
    if change_module:host.put(m.c.GLOBALS+166,2,2)
   h.reentry['newtcpterminal']=mutate
   h.event(6,1)
   assert seen and h.get(initial,2)==22 and h.get(initial+386)==2
   expected=alternate if change_module else h.get(h.get(h.get(caller+856)))
   assert h.get(h.get(h.terminals[1])+98)==expected
   assert h.locks[-1]==(0xa02a,expected)
  m.compare(('review connect reentry',change_module),scenario)
 print('PASS',m.COUNT,'independent SendMail callback-context comparisons')

if __name__=='__main__':main()
