"""Independent preservation controls for path setters and Text File."""
import json,sys
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parent))
from check_user_path_setters import PathHost,pair,preference,Resource,c

def run():
    count=0
    for unit in ('SetUserDirectory','SetUserFile'):
        for tail in (b':',b'X',b'\xff'):
            def action(h):
                # Bytes beyond a Pascal length are not logical path input.
                # Original GetStr leaves the return-buffer tail untouched.
                h.resources[b'STR ',0]=Resource(b'STR ',0,b'\0'+tail+b'Q'*254)
                h.event(6)
                assert h.native_calls[0]==('resolvedirectory',b'',0),h.native_calls
            pair(unit,action);count+=1
        for callback in ('pathnamefromdirid','resolvedirectory','getdrive'):
            for error in (0,-43):
                def action(h):
                    preference(h,b':Directory:File');h.resolve_error=error
                    h.switch_at=callback;h.switch_entry=3;h.switch_module=1
                    h.event(6)
                pair(unit,action);count+=1
        for length in (1,30,31,32,33,128,250):
            text=bytes(65+i%26 for i in range(length))
            def action(h):
                preference(h,b'Disk:'+text);h.resolve_error=-43;h.event(6)
                if h.unit=='SetUserFile':
                    assert h.pstring(h.users[0]+3786)==text[:31]
                    assert h.get(h.users[0]+3744)==321
                    assert h.get(h.users[0]+3748,2)==3
            pair(unit,action);count+=1
    for flag in (0,1,2,127,128,255):
        def action(h):
            h.put(h.slot,0);h.event(6);assert h.get(h.slot)==1
            h.put(h.user+2773,flag,1);h.event(6);assert h.get(h.slot)==0
            pause=[x for x in h.events if x[0]=='pauseprompt']
            assert len(pause)==int(flag!=1)
            if pause:assert pause[0][1][0]==b'\x1aP\x1a2[End of file]\x1aP'
        pair('TextFile',action);count+=1
    for unit in ('SetUserDirectory','SetUserFile'):
        for root in (b'',b':',b'Disk:BBS:'):
            for path in (b'',b'Disk:BBS:',b'Disk:BBS:File',b'Disk:BBS2:File',b'disk:BBS:File',b'X'*255):
                def action(h):
                    h.pathroot=root;h.event(5);h.fields[2]=path;h.close()
                pair(unit,action);count+=1
    for unit in ('TextFile','SetUserDirectory','SetUserFile'):
        def action(h):
            h.move_resource()
            if unit!='TextFile':preference(h,b'Disk:Folder:Filename')
            h.event(6)
            if unit=='TextFile':h.event(6)
        pair(unit,action);count+=1
    result={'pass':True,'independent_cases':count}
    (Path(__file__).resolve().parents[2]/'cross-build/out/remaining-selectors/independent-review.json').write_text(json.dumps(result,indent=2))
    print('PASS',count,'independent path-setter/Text File comparisons')

if __name__=='__main__':run()
