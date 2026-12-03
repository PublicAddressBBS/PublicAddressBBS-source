"""Execute original/rebuilt ChatRoom preference callbacks against one Toolbox ABI.

This is machine-code validation, not a live dialog test. Dialog callbacks are
obtained from BBSDialog registrations. Resource reload really replaces handles;
the list model implements Toolbox operations, never the module's row ordering.
"""
from pathlib import Path
from struct import pack
import re
import sys

ROOT = Path(__file__).resolve().parents[2]
sys.path[:0] = [str(ROOT/'cross-build/tests'), str(ROOT/'cross-build/out/test-deps')]
import check_chatroom as room
import check_modules as c
from resources import Resource, read_fork, apple_double_fork
from unicorn.m68k_const import UC_M68K_REG_A4 as A4

BASE = 0x40000
ORIGINAL = read_fork(apple_double_fork((room.ARCHIVE/'ChatRoom.rsrc').read_bytes()))


class Preferences(room.RoomHost):
    def __init__(self, compiled=False):
        self.compiled = compiled
        self.dialogs = {}
        self.fields = {}
        self.controls = {}
        self.item_handles = {}
        self.lists = {}
        self.current_port = 0x68000
        self.current_resource = 9
        self.written = []
        self.closed = []
        self.alerts = []
        self.selected = None
        self.tick = 100
        self.disk = {k: v for k, v in ORIGINAL.items()}
        self.names = {k: v.name or b'' for k, v in ORIGINAL.items()}
        self.file_data = bytearray()
        self.file_position = 0
        self.save_reply = False
        self.mouse_points=[]
        self.scroll_value=0
        self.scroll_max=20
        self.scroll_events=[]
        self.graphics=[]
        self.file_calls=[]
        self.create_error=0
        self.open_error=0
        self.file_exists=False
        self.base_path=b'untitled:PublicAddress:Prod:'
        self.chooser_calls=[]
        self.cursor_calls=[]
        self.click_modifiers=[]
        self.drive_click_loop=False
        self.dispatch=None
        self.click_returns=[]
        fork = c.package(ROOT/'cross-build/out/chatroom/ChatRoom.bin')[1]
        super().__init__(fork, fork[b'PRFS', 0].data)
        self.specs=dict(self.specs)
        self.specs[0x40c//4]=('editfile',['string','integer','longint'],'')
        self.put(c.GLOBALS+274+0x40c,c.CALLBACK+0x40c//2)
        self.resources = dict(ORIGINAL)
        # Use the actual resource handle initialized by Main, not RoomHost's
        # independent command-fixture copy.
        self.pref_handle = self.resource_handles[b'PRFS', 0]
        self.put(self.room+1348, self.pref_handle)
        if not compiled:
            self.cpu.mem_write(BASE, room.ORIGINAL_MAIN)
            self.put(BASE+0x4c0, BASE)
            self.put(BASE+514, c.GLOBALS)
            self.put(BASE+518, 1, 2)
            self.put(BASE+520, self.pref_handle)
            self.put(BASE+528, (self.sizes[self.pref_handle]-3848)//100)
        self.events.clear()

    def symbol(self, name):
        text = (ROOT/'cross-build/out/chatroom/ChatRoom.map').read_text()
        m = re.search(r'^'+name.upper()+r'\s+Main\s+\$1,\$([0-9A-F]+)', text, re.M)
        assert m, name
        return c.CODE+int(m[1], 16)

    def call(self, address, arguments=b'', cleanup=0):
        frame = pack('>I', c.RETURN)+arguments
        self.cpu.mem_write(c.STACK-len(frame), frame)
        self.cpu.reg_write(c.SP, c.STACK-len(frame))
        self.cpu.reg_write(A4, BASE if not self.compiled else 0x60000)
        self.cpu.emu_start(address, c.RETURN, count=1500000)
        assert self.cpu.reg_read(c.PC)==c.RETURN, hex(self.cpu.reg_read(c.PC))
        assert self.cpu.reg_read(c.SP)==c.STACK-cleanup, (hex(address),hex(self.cpu.reg_read(c.SP)))
        assert self.cpu.reg_read(c.A5)==0x50000

    def open(self):
        if self.compiled: self.event(5)
        else:
            # Main's XPref performs the real registration and initializes fields.
            self.put(c.GLOBALS+152, 5, 2)
            self.call(BASE, pack('>I',c.GLOBALS))
        return self.window(128)

    def window(self, resource):
        return next(d for d, state in reversed(list(self.dialogs.items())) if state['id']==resource)

    def click(self, d, item, *, point=(20,20), modifiers=0):
        state = self.dialogs[d]
        event = self.reserve(16)
        self.put(event, 1, 2)
        self.cpu.mem_write(event+10,pack('>hh',*point));self.put(event+14,modifiers,2)
        self.current_port = d
        self.current_resource = 9
        self.put(c.GLOBALS+166, 1, 2)
        self.call(state['event'], pack('>IIh',d,event,item))

    def instruction(self,cpu,address,size,unused):
        if address==0x82000:
            resume,sp=self.click_returns.pop()
            assert cpu.reg_read(c.SP)==sp-2, 'List click callback changed Pascal result frame'
            assert self.get(sp-2,1)==0,'List click loop should return false'
            cpu.reg_write(c.SP,sp);cpu.reg_write(c.PC,resume)
            return
        super().instruction(cpu,address,size,unused)
        if self.dispatch is not None:
            cpu.reg_write(c.PC,self.dispatch);self.dispatch=None

    def rows(self):
        h=self.resource_handles[b'PRFS',0]
        data=bytes(self.cpu.mem_read(self.get(h),self.sizes[h]))
        return [data[i:i+100] for i in range(3848,len(data),100)]

    def callback(self, slot):
        name=self.specs[slot][0]
        p=self.cpu.reg_read(c.SP)+4
        answer=None
        remove=None
        if name=='bbsdialog':
            d=self.get(p+14)
            self.dialogs[d].update(event=self.get(p+10),close=self.get(p+6),dispose=self.get(p+2),okcr=bool(self.get(p,1)))
            answer=(1,1)
        elif name in ('seteb','geteb'):
            d,item=self.get(p+6),self.get(p+4,2)
            if name=='seteb':self.fields[d,item]=self.pstring(self.get(p))
            else:self.string(self.get(p),self.fields.get((d,item),b''))
        elif name in ('setctl','setctlval'):
            self.controls[self.get(p+4),self.get(p+2,2)]=self.get(p,1) if name=='setctl' else self.get(p,2)
        elif name in ('getctl','getctlval'):
            value=self.controls.get((self.get(p+2),self.get(p,2)),0)
            answer=(value,1 if name=='getctl' else 2)
        elif name=='bbsrmvedlog':remove=self.get(p)
        elif name=='betteralertuser':self.alerts.append(self.pstring(self.get(p)))
        elif name=='closefile':self.file_calls.append(('close',self.get(p,2)))
        elif name=='fileexists':answer=(int(self.file_exists),1)
        elif name=='isbefore':answer=(int(self.pstring(self.get(p+4)).upper()<self.pstring(self.get(p)).upper()),1)
        if slot==0x40c//4:c.Host.callback(self,slot)
        else:super().callback(slot)
        if name=='pathnamefromdirid':self.string(self.get(p),self.base_path)
        if answer:self.put(self.cpu.reg_read(c.SP),*answer)
        if remove:
            state=self.dialogs.pop(remove)
            self.closed.append(state['id'])
            sp=self.cpu.reg_read(c.SP)
            self.put(sp-4,remove)
            self.put(sp-8,self.cpu.reg_read(c.PC))
            self.cpu.reg_write(c.SP,sp-8)
            self.cpu.reg_write(c.PC,state['dispose'])

    def resource(self,key):
        if key not in self.resources:return 0
        if key not in self.resource_handles:self.resource_handles[key]=self.handle(self.resources[key].data)
        return self.resource_handles[key]

    def key_for(self,h):
        return next(k for k,v in self.resource_handles.items() if v==h)

    def list_trap(self,sp):
        selector=self.get(sp,2); p=sp+2
        def done(n,value=None,width=2):
            self.cpu.reg_write(c.SP,p+n)
            if value is not None:self.put(p+n,value,width)
        if selector==0x44:
            view=self.get(p+22); d=self.get(p+8)
            h=self.handle(bytes(96)); data=self.get(h)
            self.cpu.mem_write(data,bytes(self.cpu.mem_read(view,8)))
            self.put(data+8,d); self.put(data+0x1c,self.reserve(32))
            self.put(data+0x4e,1,2)
            self.lists[h]={'cells':[], 'selection':None,'window':d}
            done(26,h,4);return
        h=self.get(p); state=self.lists[h]; cells=state['cells']; data=self.get(h)
        if selector==8:
            at=self.get(p+4,2); count=self.get(p+6,2); at=min(at,len(cells))
            cells[at:at]=[b'']*count; self.put(data+0x4c,len(cells),2);done(8,at)
        elif selector==0x24:
            at=self.get(p+4,2); count=self.get(p+6,2)
            if count==0:cells.clear()
            else:del cells[at:at+count]
            state['selection']=None;self.put(data+0x4c,len(cells),2);done(8)
        elif selector==0x58:
            row=self.get(p+4,2); n=self.get(p+8,2); pointer=self.get(p+10)
            assert row<len(cells),(row,len(cells))
            cells[row]=bytes(self.cpu.mem_read(pointer,n));done(14)
        elif selector==0x38:
            row=self.get(p+4,2); length=self.get(p+8); dest=self.get(p+12)
            value=cells[row] if row<len(cells) else b'';value=value[:self.get(length,2)]
            self.cpu.mem_write(dest,value) if value else None;self.put(length,len(value),2);done(16)
        elif selector==0x3c:
            dest=self.get(p+4); row=state['selection']
            start=self.get(dest,2)
            valid=row is not None and row>=start
            if valid:self.put(dest,row,2);self.put(dest+2,0,2)
            done(10,int(valid)<<8)
        elif selector==0x5c:
            state['selection']=self.get(p+4,2) if self.get(p+8,1) else None;done(10)
        elif selector==0x4c:
            row=self.get(p+4,2); dest=self.get(p+8)
            self.cpu.mem_write(dest,pack('>hhhh',10+row*12,10,22+row*12,300));done(12)
        elif selector==0x18:
            state['selection']=self.selected
            self.click_modifiers.append(self.get(p+4,2))
            done(10,0)
            callback=self.get(data+0x34)
            if self.drive_click_loop and callback:
                result_sp=self.cpu.reg_read(c.SP)
                self.click_returns.append((self.cpu.reg_read(c.PC)+2,result_sp))
                self.put(result_sp-2,0,2);self.put(result_sp-6,0x82000)
                self.cpu.reg_write(c.SP,result_sp-6);self.dispatch=callback
        elif selector in (0x28,0x10):done(4)
        elif selector in (0x2c,0):done(6)
        elif selector in (0x30,0x64):done(8)
        elif selector==0x50:
            amount=int.from_bytes(self.cpu.mem_read(p+4,2),'big',signed=True)
            self.scroll_value+=amount;self.scroll_events.append(amount);done(8)
        else:raise AssertionError(('list selector',hex(selector)))

    def trap(self,op):
        sp=self.cpu.reg_read(c.SP)
        def pop(n):self.cpu.reg_write(c.SP,sp+n)
        if op==0xa97c:
            d=self.reserve(180);self.dialogs[d]={'id':self.get(sp+8,2)}
            self.put(sp+10,d);pop(10)
        elif op==0xa91a:pop(8)
        elif op==0xa900:self.put(self.get(sp),3,2);pop(8)
        elif op==0xa8a1:self.graphics.append(('frame',bytes(self.cpu.mem_read(self.get(sp),8))));pop(4)
        elif op in (0xa915,0xa91f,0xa983,0xa981,0xa92a,0xa8a3,0xa8d5):pop(4)
        elif op==0xa874:self.put(self.get(sp),self.current_port);pop(4)
        elif op==0xa873:self.current_port=self.get(sp);pop(4)
        elif op==0xa924:self.put(sp,self.current_port)
        elif op==0xa98d:
            self.cpu.mem_write(self.get(sp),pack('>hhhh',10,10,250,340))
            key=self.get(sp+14),self.get(sp+12,2)
            h=next((h for h,k in self.item_handles.items() if k==key),None)
            if h is None:h=self.reserve(8);self.item_handles[h]=key
            self.put(self.get(sp+4),h);self.put(self.get(sp+8),0,2);pop(18)
        elif op==0xa960:
            h=self.get(sp)
            self.put(sp+4,self.controls.get(self.item_handles[h],0) if h in self.item_handles else self.scroll_value,2);pop(4)
        elif op==0xa962:self.put(sp+4,self.scroll_max,2);pop(4)
        elif op==0xa963:self.controls[self.item_handles[self.get(sp+2)]]=self.get(sp,2);pop(6)
        elif op==0xa98e:pop(18)
        elif op==0xa928:pop(2)
        elif op==0xa8a7:
            self.cpu.mem_write(self.get(sp+8),bytes(self.cpu.mem_read(sp,8)));pop(12)
        elif op==0xa880:
            self.cpu.mem_write(self.get(sp+4),bytes(self.cpu.mem_read(sp,4)));pop(8)
        elif op==0xa9e7:self.list_trap(sp)
        elif op==0xa8d8:self.put(sp,self.reserve(32))
        elif op==0xa8df:pop(8)
        elif op==0xa918:pop(4)
        elif op==0xa994:self.put(sp,self.current_resource,2)
        elif op==0xa998:self.current_resource=self.get(sp,2);pop(2)
        elif op==0xa99b:pop(2) # SetResLoad
        elif op==0xa9af:self.put(sp,0,2)
        elif op==0xa81f or op==0xa9a0:
            key=bytes(self.cpu.mem_read(sp+2,4)),self.get(sp,2)
            if key==(b'PAT#',128):h=self.handle(pack('>H',2)+b'\xaa'*8+b'\xff'*8)
            else:h=self.resource(key)
            self.put(sp+6,h);pop(6)
        elif op==0xa9a3:
            h=self.get(sp);key=self.key_for(h)
            # Release discards uncommitted changes and invalidates the handle.
            self.resource_handles.pop(key)
            self.resources[key]=self.disk[key]
            self.cpu.mem_write(self.get(h),b'\xdd'*self.sizes[h]);self.put(h,0);pop(4)
        elif op==0xa9b0:
            h=self.get(sp);key=self.key_for(h)
            value=Resource(key[0],key[1],bytes(self.cpu.mem_read(self.get(h),self.sizes[h])),self.names.get(key,b''))
            self.disk[key]=value;self.resources[key]=value;self.written.append(key);pop(4)
        elif op==0xa9aa:pop(4)
        elif op==0xa80d:
            kind=bytes(self.cpu.mem_read(sp,4));self.put(sp+4,sum(k[0]==kind for k in self.resources),2);pop(4)
        elif op in (0xa80e,0xa9a1):
            kind=bytes(self.cpu.mem_read(sp+2,4));index=self.get(sp,2)
            keys=[k for k in self.resources if k[0]==kind]
            self.put(sp+6,self.resource(keys[index-1]) if 0<index<=len(keys) else 0);pop(6)
        elif op in (0xa820,0xa9a1):
            kind=bytes(self.cpu.mem_read(sp+4,4));name=self.pstring(self.get(sp))
            key=next((k for k in self.resources if k[0]==kind and self.names[k].upper()==name.upper()),None)
            self.put(sp+8,self.resource(key) if key else 0);pop(8)
        elif op==0xa9a8:
            key=self.key_for(self.get(sp+12));self.put(self.get(sp+8),key[1],2)
            self.cpu.mem_write(self.get(sp+4),key[0]);self.string(self.get(sp),self.names[key]);pop(16)
        elif op==0xa9a9:
            h=self.get(sp+6);key=self.key_for(h);self.names[key]=self.pstring(self.get(sp));pop(10)
        elif op in (0xa861,0xa810):
            kind=bytes(self.cpu.mem_read(sp,4));self.put(sp+4,max([k[1] for k in self.resources if k[0]==kind]+[127])+1,2);pop(4)
        elif op==0xa9ab:
            h=self.get(sp+10);key=bytes(self.cpu.mem_read(sp+6,4)),self.get(sp+4,2)
            self.names[key]=self.pstring(self.get(sp));self.resource_handles[key]=h
            self.resources[key]=Resource(key[0],key[1],b'',self.names[key]);pop(14)
        elif op==0xa9ad:
            key=self.key_for(self.get(sp));self.resource_handles.pop(key);self.resources.pop(key);self.disk.pop(key);pop(4)
        elif op==0xa9e0: # Munger; module supplies null search pointer for replacement by length.
            n2,ptr2,n1,ptr1,offset,h=(self.get(sp+i) for i in (0,4,8,12,16,20))
            assert ptr1==0,'This fixture only models the no-search replacement used by ACTS edits'
            value=bytes(self.cpu.mem_read(self.get(h),self.sizes[h]))
            replacement=bytes(self.cpu.mem_read(ptr2,n2)) if ptr2 else b''
            value=value[:offset]+replacement+value[offset+n1:]
            pointer=self.reserve(len(value));self.cpu.mem_write(pointer,value);self.put(h,pointer);self.sizes[h]=len(value)
            self.put(sp+24,offset);pop(24)
        elif op==0xa975:self.tick+=1;self.put(sp,self.tick)
        elif op==0xa972:
            point=self.mouse_points.pop(0) if self.mouse_points else (20,20)
            self.cpu.mem_write(self.get(sp),pack('>hh',*point));pop(4)
        elif op in (0xa973,0xa977):self.put(sp,int(bool(self.mouse_points)),1)
        elif op==0xa9ea:
            selector=self.get(sp,2); reply=self.get(sp+2)
            assert selector in (1,2,5,6),(selector,hex(self.cpu.reg_read(c.PC)))
            self.cpu.mem_write(reply,bytes(74 if selector in (1,2) else 88));self.put(reply,int(self.save_reply),1)
            if selector in (1,2):
                self.string(reply+10,b'Actions.txt');pop(22)
                if selector==2:
                    self.chooser_calls.append((self.get(sp+14,2),bytes(self.cpu.mem_read(self.get(sp+10),4))))
                    pop(28)
            else:
                self.put(reply+6,-7,2);self.put(reply+8,1234);self.string(reply+12,b'Actions.txt');pop(14)
                if selector==6:
                    self.chooser_calls.append((self.get(sp+10,2),bytes(self.cpu.mem_read(self.get(sp+6),4))))
                    pop(16)
            self.put(0x214,7,2);self.put(0x398,1234)
        elif op in (0xa208,0xa20c,0xa20d,0xa200,0xa003,0xa044,0xa018,0xa012):
            pb=self.cpu.reg_read(c.A0); result=0
            if op in (0xa208,0xa20c,0xa20d):
                self.file_calls.append((hex(op),self.pstring(self.get(pb+18))))
                if op==0xa208:result=self.create_error
            elif op==0xa200:
                self.put(pb+24,23,2);self.file_calls.append(('open',self.pstring(self.get(pb+18))));result=self.open_error
            elif op==0xa044:self.file_position=self.get(pb+46)
            elif op==0xa003:
                n=self.get(pb+36);value=bytes(self.cpu.mem_read(self.get(pb+32),n))
                stop=self.file_position+n
                if stop>len(self.file_data):self.file_data.extend(bytes(stop-len(self.file_data)))
                self.file_data[self.file_position:stop]=value;self.file_position=stop;self.put(pb+40,n)
            elif op==0xa018:self.put(pb+46,self.file_position)
            elif op==0xa012:del self.file_data[self.get(pb+28):]
            self.put(pb+16,result,2);self.cpu.reg_write(c.D0,result&0xffffffff)
        elif op==0xa9b9:
            self.cursor_calls.append(('get',self.get(sp,2),self.current_resource))
            self.put(sp+2,self.handle(bytes(68)));pop(2)
        elif op==0xa850:self.cursor_calls.append(('init',))
        elif op==0xa851:self.cursor_calls.append(('set',));pop(4)
        elif op==0xa9c8:self.file_calls.append(('beep',self.get(sp,2)));pop(2)
        elif op==0xa89d:self.graphics.append(('pattern',bytes(self.cpu.mem_read(self.get(sp),8))));pop(4)
        elif op==0xa89c:self.graphics.append(('mode',self.get(sp,2)));pop(2)
        elif op==0xa8d9:pop(4)
        elif op==0xa8ad:
            rect=self.get(sp);v=int.from_bytes(self.cpu.mem_read(sp+4,2),'big',signed=True);x=self.get(sp+6,2)
            self.put(sp+8,int(self.get(rect,2)<=v<self.get(rect+4,2) and self.get(rect+2,2)<=x<self.get(rect+6,2)),1);pop(8)
        elif op==0xa8a8:
            v=int.from_bytes(self.cpu.mem_read(sp,2),'big',signed=True)
            x=int.from_bytes(self.cpu.mem_read(sp+2,2),'big',signed=True);rect=self.get(sp+4)
            for offset,delta in ((0,v),(2,x),(4,v),(6,x)):self.put(rect+offset,self.get(rect+offset,2)+delta,2)
            pop(8)
        elif op in (0xa870,0xa871):pop(4)
        else:super().trap(op)


def smoke(compiled):
    h=Preferences(compiled)
    main=h.open()
    assert h.fields[main,2]
    h.click(main,13)
    assert h.alerts==[b'Temporarily out of service.'],h.alerts
    h.click(main,10)
    d=h.window(135)
    h.fields[d,13]=b'JOIN {I}'
    h.fields[d,15]=b'LEAVE {I}'
    h.click(d,5);h.click(d,1)
    assert h.pstring(h.get(h.resource_handles[b'PRFS',0])+12*256)==b'JOIN {I}'
    h.click(main,12)
    d=h.window(133)
    assert len(next(iter(h.lists.values()))['cells'])==len(h.rows())
    return h


def run():
    for compiled in (False,True):
        smoke(compiled)
        print(('Rebuilt' if compiled else 'Original')+': preferences registration, defaults and command list executed.')
        transactions(compiled)
        action_validation(compiled)
        action_export(compiled)
        command_tail(compiled)
        reorder(compiled)
        drag_callback(compiled)
        file_preferences(compiled)
        command_labels(compiled)
        existing_action(compiled)


def transactions(compiled):
    for dismiss in (1,2):
        h=Preferences(compiled); main=h.open(); before=h.rows()
        old=h.resource_handles[b'PRFS',0]
        h.click(main,12); listing=h.window(133)
        h.click(listing,5); child=h.window(131)
        assert h.controls[child,6]==0 and h.controls[child,11]==0
        h.fields[child,7]=b''; h.fields[child,10]=b'MixedCase11'
        h.controls[child,5]=3
        h.click(child,6);h.click(child,11);h.click(child,1)
        row=h.rows()[-1]
        assert row[:3]==b'\0\3\1' and row[4:6]==b'\1\r',row
        assert row[86:98]==b'\x0bMixedCase11' and row[98]==1,row
        assert (b'PRFS',0) not in h.written,'Child committed parent transaction'
        h.click(listing,dismiss)
        if dismiss==2:
            assert h.rows()==before
            assert h.resource_handles[b'PRFS',0]!=old
            assert h.get(h.room+1348)==h.resource_handles[b'PRFS',0], 'Online session retained stale PRFS handle'
        else:
            assert h.rows()==before+[row]
            assert (b'PRFS',0) in h.written
    h=Preferences(compiled);main=h.open();h.click(main,12);listing=h.window(133)
    before=h.rows();h.click(listing,5);child=h.window(131);h.click(child,2)
    assert h.rows()==before
    print(('Rebuilt' if compiled else 'Original')+': command normalization, checkbox toggles, save/cancel/rebind and new-row cancellation passed.')


def action_validation(compiled):
    h=Preferences(compiled);main=h.open();h.click(main,11);listing=h.window(132)
    cells=next(iter(h.lists.values()))['cells']
    assert cells==sorted(cells,key=bytes.upper),cells
    h.click(listing,5);child=h.window(129)
    h.fields[child,5]=b'';h.click(child,1)
    assert child in h.dialogs and h.alerts[-1]==b'You must specify an action name.'
    h.fields[child,5]=cells[0].lower();h.click(child,1)
    assert child in h.dialogs and h.alerts[-1]==b'There is already an action of that name.'
    h.fields[child,5]=b'newtest'
    for i in range(1,9):h.fields[child,5+2*i]=b'text'+str(i).encode()
    h.click(child,1)
    assert child not in h.dialogs
    key=next(k for k,v in h.names.items() if v==b'NEWTEST')
    assert h.disk[key].data==pack('>H',8)+b''.join(bytes([5])+b'text'+str(i).encode() for i in range(1,9))
    print(('Rebuilt' if compiled else 'Original')+': sorted action list, empty/duplicate rejection and eight-string save passed.')


def action_export(compiled):
    h=Preferences(compiled);main=h.open();h.click(main,11);listing=h.window(132)
    h.save_reply=True;h.file_data=bytearray(b'old trailing content'*200)
    names=next(iter(h.lists.values()))['cells'][:]
    expected=b''
    for i,name in enumerate(names,1):
        expected+=name+b'\r\n' if i%4==0 else name.ljust(20) if i<len(names) else name
    expected+=(b'\r\n' if len(names)%4 else b'')+b'\r\nTotal Actions : '+str(len(names)).encode()+b'\r\n\n'
    h.click(listing,8)
    assert bytes(h.file_data)==expected,(bytes(h.file_data),expected)
    assert h.file_calls[-1]==('close',23)
    assert h.cursor_calls==[('get',4,0),('set',),('init',)],h.cursor_calls
    h=Preferences(compiled);main=h.open();h.click(main,11);listing=h.window(132)
    h.save_reply=True;h.open_error=-43;h.click(listing,8)
    assert h.cursor_calls==[('get',4,0),('set',),('init',)]
    assert any(name=='checkerr' and args[:2]==[65493,b'Build Action List'] for name,args in h.events),h.events[-6:]
    print(('Rebuilt' if compiled else 'Original')+': action-list export output and overwrite truncation passed.')


def command_tail(compiled):
    h=Preferences(compiled);main=h.open();h.click(main,12);listing=h.window(133)
    pointer=h.get(h.resource_handles[b'PRFS',0])+3848
    h.cpu.mem_write(pointer+4,b'\x01X'+b'\xa5'*80)
    h.cpu.mem_write(pointer+86,b'\x01Y'+b'\xb6'*10)
    before=bytes(h.cpu.mem_read(pointer,100))
    h.call(h.symbol('EDITLINK') if compiled else BASE+0x1fee,pack('>h',1))
    child=h.window(131);h.fields[child,7]=b'Z';h.fields[child,10]=b'Q'
    h.click(child,1)
    after=h.rows()[0]
    assert after[6:86]==before[6:86] and after[88:98]==before[88:98],(before,after)
    assert after[4:6]==b'\x01Z' and after[86:88]==b'\x01Q'
    print(('Rebuilt' if compiled else 'Original')+': command edit preserves unused string storage bytes.')


def reorder(compiled):
    for source,after in ((1,4),(4,0),(4,1),(1,33),(33,0)):
        h=Preferences(compiled);main=h.open();h.click(main,12)
        before=h.rows();expected=before[:]
        if source!=after and source!=after+1:
            row=expected.pop(source-1);expected.insert(after-1 if source<after else after,row)
        # Both implementations declare source then destination, so the Pascal
        # stack contains destination first. The original C decompiler reverses it.
        h.call(h.symbol('MOVEAFTER') if compiled else BASE+0x350a,pack('>hh',after,source))
        assert h.rows()==expected,(source,after)
    print(('Rebuilt' if compiled else 'Original')+': five whole-record reorder boundaries passed.')


def drag_callback(compiled):
    for label,source,points,scroll in (
        ('down',0,[(47,20)],0),
        ('up',4,[(22,20)],0),
        ('outside',0,[(300,20)],0),
        ('stationary',2,[(35,20)],0),
        ('autoscroll-down',0,[(248,20)]*8,0),
        ('autoscroll-up',4,[(11,20)]*8,3),
    ):
        h=Preferences(compiled);main=h.open();h.click(main,12);listing=h.window(133)
        handle=next(iter(h.lists)); data=h.get(handle);before=h.rows()
        h.current_port=listing;h.scroll_value=scroll;h.tick=100
        h.cpu.mem_write(data+0x30,pack('>hh',11+source*12,20))
        h.mouse_points=points[:]
        callback=h.get(data+0x34)
        assert callback, 'Command list did not install lClickLoop'
        h.drive_click_loop=True
        h.click(listing,4,point=(11+source*12,20),modifiers=0x100)
        assert h.click_modifiers==[0],'Original list deliberately ignores keyboard modifiers'
        # Compare complete records as well as selection and scroll effects.
        outcome=(h.rows(),h.lists[handle]['selection'],h.scroll_events,h.graphics)
        if compiled:
            assert outcome==DRAG_ORACLE[label],(label,outcome[1:],DRAG_ORACLE[label][1:])
        else:DRAG_ORACLE[label]=outcome
        if label in ('outside','stationary'):assert h.rows()==before,label
        if label.startswith('autoscroll'):assert h.scroll_events,label
    print(('Rebuilt' if compiled else 'Original')+': six installed drag callback/drop/autoscroll scenarios executed.')


DRAG_ORACLE={}


def file_preferences(compiled):
    for accepted in (False,True):
        h=Preferences(compiled);main=h.open();before=h.fields[main,4];h.save_reply=accepted
        h.click(main,5)
        assert h.chooser_calls==[(1,b'TEXT')],h.chooser_calls
        assert h.fields[main,4]==(b':Actions.txt' if accepted else before)
    for label in ('empty','existing','new','create-fails'):
        h=Preferences(compiled);main=h.open()
        h.fields[main,4]=b'' if label=='empty' else b':Info'
        h.file_exists=label=='existing';h.create_error=-48 if label=='create-fails' else 0
        h.click(main,6)
        edits=[args for name,args in h.events if name=='editfile']
        if label in ('existing','new'):assert edits==[[b'untitled:PublicAddress:Prod:Info',0,0]],edits
        else:assert not edits and h.file_calls[-1]==('beep',5)
    print(('Rebuilt' if compiled else 'Original')+': TEXT picker accept/cancel and file-edit create/error paths passed.')


def command_labels(compiled):
    h=Preferences(compiled);main=h.open();pointer=h.get(h.resource_handles[b'PRFS',0])+3848
    expected=[]
    for mode in range(1,5):
        for sensitive in (0,1):
            for returns in (0,1):
                row=bytearray(100);row[:3]=pack('>hB',mode,sensitive)
                row[4:8]=b'\x03XYZ';row[86:90]=b'\x03AbC';row[98]=returns
                h.cpu.mem_write(pointer+len(expected)*100,bytes(row))
                prefix={1:b'if str = ',2:b'if str starts with ',3:b'if str ends with ',4:b'unconditionally '}[mode]
                if mode!=4:prefix+=b'(case '+(b'sensitive' if sensitive else b'insensitive')+b') "XYZ", '
                expected.append(prefix+b'link to "AbC"'+(b' (return when done)' if returns else b''))
    h.click(main,12)
    cells=next(iter(h.lists.values()))['cells'][:16]
    assert cells==expected,(cells,expected)
    print(('Rebuilt' if compiled else 'Original')+': all 16 command mode/case/return label combinations match exact text.')


def existing_action(compiled):
    h=Preferences(compiled)
    key=next(k for k in h.resources if k[0]==b'ACTS' and h.names[k]==b'GRIN')
    fields=[b'original '+str(i).encode() for i in range(1,11)]
    resource=Resource(b'ACTS',key[1],pack('>H',10)+b''.join(bytes([len(s)])+s for s in fields),b'GRIN')
    h.resources[key]=h.disk[key]=resource
    main=h.open();h.click(main,11);listing=h.window(132)
    h.selected=0;h.click(listing,4);h.click(listing,6);child=h.window(129)
    assert h.fields[child,5]==b'GRIN'
    for i in range(1,9):h.fields[child,5+2*i]=b'revised '+str(i).encode()
    h.click(child,1)
    expected=[b'revised '+str(i).encode() for i in range(1,9)]+fields[8:]
    assert h.disk[key].data==pack('>H',10)+b''.join(bytes([len(s)])+s for s in expected)
    print(('Rebuilt' if compiled else 'Original')+': editing eight ACTS strings preserves extra stored entries.')


if __name__=='__main__':run()
