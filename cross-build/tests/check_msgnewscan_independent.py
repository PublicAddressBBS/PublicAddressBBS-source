"""Independent executable controls: relocated code and negative thread IDs."""
from pathlib import Path
import sys,json
sys.path.insert(0,str(Path(__file__).parent))
import check_msgnewscan as m
def main():
 cases=[]
 for phase in (0,1,2,3,100,101,666,999):
  for caller in (0,1):
   def setup(h):
    h.put(m.c.GLOBALS+172,caller+1,2);h.put(h.states[caller]+22,phase,2)
    h.put(h.states[caller]+28,h.threads);h.put(h.states[caller]+32,3,2);h.put(h.states[caller]+34,2,2)
    h.put(h.contexts[caller]+618,-32768);h.move_resource()
   cases.append(m.pair(f'relocated-{phase}-{caller}',setup))
 # Thread index includes a signed -2 entry, copied into a LongInt then read
 # as its low word by LoadMsgQScan. Drive both original operations in sequence.
 for caller in (0,1):
  def setup(h):
   h.put(m.c.GLOBALS+172,caller+1,2);h.put(h.states[caller]+22,101,2)
   h.put(h.states[caller]+28,h.threads);h.put(h.states[caller]+32,3,2);h.put(h.states[caller]+34,2,2)
  def action(h):
   h.run();assert h.get(h.contexts[caller]+618)==0xfffffffe;h.run()
   assert ('qscan-input',h.conf,101+caller,65534) in h.details
  cases.append(m.pair(f'signed-thread-{caller}',setup,action))
 out=m.ROOT/'cross-build/out/msgnewscan/independent-controls.json'
 out.write_text(json.dumps({'pass':True,'cases':cases},indent=2))
 print('PASS',len(cases),'independent MsgNewScan controls')
if __name__=='__main__':main()
