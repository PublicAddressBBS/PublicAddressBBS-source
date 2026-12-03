"""Independent mail/news callback-context and nil-text edge comparisons."""
import sys
from pathlib import Path
sys.path.insert(0,str(Path(__file__).parent))
from check_prod_mail_news import *

def run():
 count=0
 for unit in ('SystemNews','WriteNews'):
  for callback in (('listtexthandle','pauseprompt','popmodule') if unit=='SystemNews' else ('entereditor','writemsg','popmodule')):
   def scenario(h):
    h.answers.update(getdirid=0,loadconf=1,loadmsgqscan=4,hasnextnewmsg=1,readnextnewmsghead=[1,0,1,0],writemsg=1)
    h.event(1)
    h.event(8,1);h.event(8,2)
    h.reentry[callback]=lambda host:host.put(c.GLOBALS+172,2,2)
    for _ in range(9 if unit=='SystemNews' else 3):
     if unit=='WriteNews' and h.get(h.state(),2)==2:h.put(h.users[0]+2738,h.handle(b'news'))
     h.event(6,1)
    assert any(name==callback for name,args in h.events),(unit,callback,h.events)
   pair(unit,scenario);count+=1
 for interrupted in (False,True):
  def nil_text(h):
   h.answers.update(getdirid=0,loadconf=1,hasnextnewmsg=1,readnextnewmsghead=1)
   h.event(1);h.event(8)
   h.reentry['readmessagebynum']=lambda host:host.put(host.cpu.reg_read(c.SP),0)
   for _ in range(5):h.event()
   assert h.get(h.user()+2738)==0
   assert h.get(h.state(),2)==6
   h.event(10 if interrupted else 6)
   assert (0xa02a,0)in h.locks
  pair('SystemNews',nil_text);count+=1
 print('PASS',count,'independent mail/news edge comparisons')
if __name__=='__main__':run()
