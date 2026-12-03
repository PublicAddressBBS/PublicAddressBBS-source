"""Independent boundary cases for Hier preferences, derived from original ABI."""
import json
import sys
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parent))
from struct import pack
from check_hier_prefs import Preferences,compare,ROOT,c

def run():
    count=0
    # Both strings can fill a record. This catches differing concatenation
    # saturation and same-sized assignment clobbering the unused string tails.
    for length in (0,1,31,127,254,255):
        for flag in (0,1,2,128,255):
            def action(h):
                d=h.listing();child=h.edit(0)
                h.fields[child,5]=b'Zignored';h.fields[child,7]=b'D'*length
                h.fields[child,9]=b'K'*length;h.controls[child,10]=flag
                h.click(child,1);h.click(d,1)
                raw=h.data();assert raw[1024:1026]==b'\0Z'
                assert raw[1026]==length and raw[1282]==length
                assert raw[1538]==flag
                return h.snapshot()
            compare(action,('review long strings',length,flag));count+=1
    # Empty lists and no selection must remain no-ops (with the old beep),
    # including after deleting every row and then adding a replacement.
    for save in (False,True):
        def action(h):
            d=h.listing();h.click(d,6);h.click(d,7)
            assert h.file_calls[-2:]==[('beep',5),('beep',5)]
            for _ in range(2):h.selected=0;h.click(d,4);h.click(d,7)
            assert list(h.lists.values())[0]['cells']==[]
            h.click(d,6);h.click(d,7);h.click(d,5);child=h.window(132)
            h.fields[child,7]=b'Replacement';h.click(child,1)
            h.click(d,1 if save else 2);return h.snapshot(),h.file_calls
        compare(action,('review empty list',save));count+=1
    # Actual drag boundaries, including leaving and re-entering the view,
    # exercise erase/frame order and cancellation rather than only MoveAfter.
    for source,points,scroll in ((0,[(10,500)],0),(1,[(250,-500)],0),
        (0,[(300,20),(35,20)],0),(1,[(0,20),(10,20)],2),
        (0,[(16,20)]*8,0),(1,[(244,20)]*8,999)):
        def action(h):
            d=h.listing();handle=next(iter(h.lists));data=h.get(handle)
            h.current_port=d;h.scroll_value=scroll;h.tick=100
            h.cpu.mem_write(data+0x30,pack('>hh',11+source*12,20))
            h.mouse_points=list(points);h.drive_click_loop=True
            h.click(d,4,point=(11+source*12,20),modifiers=0x100)
            return h.snapshot(),h.scroll_events
        compare(action,('review drag boundary',source,points,scroll));count+=1
    for path in (b':',b':Info',b'Disk:Elsewhere:Info',b'X'*255):
        for exists in (0,1,2,255):
            def action(h):
                d=h.open();h.fields[d,2]=path;h.file_exists=exists
                h.click(d,4)
                return h.snapshot(),h.file_calls,h.file_details,[x for x in h.events if x[0]=='editfile']
            compare(action,('review path/fileexists',path,exists));count+=1
    for delay in (0,9,10,11,100):
        def action(h):
            h.put(0x2f0,10);d=h.listing();h.selected=0;h.click(d,4)
            before=h.tick;h.tick=before+delay-1;h.click(d,4)
            editors=[v for v in h.dialogs.values() if v['id']==132]
            assert len(editors)==int(delay<=10)
            return h.snapshot(),[v['id'] for v in h.dialogs.values()]
        compare(action,('review double click',delay));count+=1
    def reopen(h):
        d=h.open();h.call(h.dialogs[d]['close'],pack('>I',d));h.open()
        locks=[name for name,args in h.events if name in ('lockmodule','unlockmodule')]
        assert locks==['lockmodule','unlockmodule','lockmodule'],locks
        return h.snapshot(),locks
    compare(reopen,'review dispose/reopen module locks');count+=1
    result={'pass':True,'independent_cases':count}
    (ROOT/'cross-build/out/hier/preferences-independent-review.json').write_text(json.dumps(result,indent=2))
    print('PASS',count,'independent Hier preference comparisons')

if __name__=='__main__':run()
