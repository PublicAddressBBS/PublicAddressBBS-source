"""Execute archived/rebuilt Message Base preference callbacks and Toolbox paths."""
from pathlib import Path
from struct import pack
import sys,re
ROOT=Path(__file__).resolve().parents[2]
sys.path[:0]=[str(ROOT/'cross-build/tests'),str(ROOT/'cross-build/out/test-deps')]
import check_chatroom_prefs as ui
import check_modules as c
from resources import read_fork,apple_double_fork
from unicorn.m68k_const import UC_M68K_REG_A4 as A4

ORIGINAL=read_fork(apple_double_fork((ROOT/'extracted/PA-BBSv1.0b4d6/PA-BBSv1.0b4d6/Modules/Message Base Modules/Message Base.rsrc').read_bytes()))

class Preferences(ui.Preferences):
    def __init__(self,compiled=False,missing=False):
        self.repaint=[]
        super().__init__(False)
        self.compiled=compiled
        fork=c.package(ROOT/'cross-build/out/messagebase/MessageBase.bin')[1] if compiled else ORIGINAL
        self.cpu.mem_write(c.CODE,bytes(40000));self.cpu.mem_write(c.CODE,fork[b'XTRN',42].data);self.cpu.ctl_remove_cache(c.CODE,c.CODE+40000)
        self.address=c.CODE;self.resources=dict(ORIGINAL);self.resource_handles={}
        self.disk=dict(ORIGINAL);self.names={k:v.name or b'' for k,v in ORIGINAL.items()}
        self.dialogs={};self.fields={};self.controls={};self.events=[]
        self.put(c.GLOBALS+42,self.handle(pack('>I',self.handle_at(c.MODULE))))
        self.string(c.MODULE+4,b'Message Base')
        if missing:self.resources.pop((b'MPRF',0));self.disk.pop((b'MPRF',0))
        self.event(1)
        self.events.clear()

    def trap(self,op):
        if op in (0xa928,0xa92a):self.repaint.append(op)
        super().trap(op)

    def symbol(self,name):
        text=(ROOT/'cross-build/out/messagebase/MessageBase.map').read_text()
        m=re.search(r'^'+name.upper()+r'\s+Main\s+\$1,\$([0-9A-F]+)',text,re.M)
        assert m,name
        return c.CODE+int(m[1],16)

    def call(self,address,arguments=b'',cleanup=0):
        frame=pack('>I',c.RETURN)+arguments
        self.cpu.mem_write(c.STACK-len(frame),frame);self.cpu.reg_write(c.SP,c.STACK-len(frame))
        self.cpu.reg_write(A4,c.CODE if not self.compiled else 0x60000)
        self.cpu.emu_start(address,c.RETURN,count=1500000)
        assert self.cpu.reg_read(c.PC)==c.RETURN,hex(self.cpu.reg_read(c.PC))
        assert self.cpu.reg_read(c.SP)==c.STACK-cleanup,(hex(address),hex(self.cpu.reg_read(c.SP)))
        assert self.cpu.reg_read(c.A5)==0x50000

    def open(self):self.event(5);return self.window(128)
    def data(self):
        h=self.resource_handles[b'MPRF',0]
        return bytes(self.cpu.mem_read(self.get(h),self.sizes[h]))
    def rows(self):
        data=self.data();return [data[i:i+518] for i in range(280,len(data),518)]
    def list(self):return next(iter(self.lists.values()))
    def commands(self):
        d=self.open();self.click(d,3);return self.window(133)
    def edit(self,index):
        self.selected=index;d=self.window(133);self.click(d,4);self.click(d,6)
        return self.window(132)

def compare(run,label):
    left,right=(run(Preferences(compiled)) for compiled in (False,True))
    assert left==right,(label,left,right)
    print('PASS',label)

def smoke(h):
    d=h.open();before=dict(h.fields);h.event(5);assert len(h.dialogs)==1
    h.click(d,3)
    assert len(h.list()['cells'])==15
    return sorted((item,value) for (dialog,item),value in before.items()),h.list()['cells'],h.repaint

def edit(h,index,key,text,keyword,flags):
    d=h.commands();child=h.edit(index)
    h.fields[child,5]=key;h.fields[child,7]=text;h.fields[child,9]=keyword
    for item,flag in zip((10,11,12),flags):h.controls[child,item]=flag
    h.click(child,1)
    return h.data(),h.list()['cells'],h.closed,h.repaint

def cancel(h):
    before=h.data();d=h.commands();child=h.edit(1)
    h.fields[child,7]=b'changed';h.click(child,1)
    assert h.data()!=before
    h.click(d,2);assert h.data()==before
    return h.data(),h.written,h.closed

def add(h,accept):
    before=h.data();d=h.commands();h.click(d,5);child=h.window(132)
    h.fields[child,5]=b'z';h.fields[child,7]=b'New Command';h.fields[child,9]=b'MSGHELP'
    h.click(child,1 if accept else 2)
    if not accept:assert h.data()==before
    return h.data(),h.list()['cells'],h.closed,h.repaint

def remove(h,index,accept):
    before=h.data();d=h.commands();h.selected=index;h.click(d,4);h.click(d,7)
    h.click(d,1 if accept else 2)
    if not accept:assert h.data()==before
    return h.data(),h.written,h.closed

def closemain(h):
    d=h.open();h.fields[d,2]=b'123456789012345';h.fields[d,5]=b'abcdEFGHIJKL';h.fields[d,7]=b'Custom prompt'
    h.call(h.dialogs[d]['close'],pack('>I',d))
    return h.data(),h.written,h.closed

def move(h,source,after):
    h.commands()
    target=h.symbol('MBMoveCommandAfter') if h.compiled else c.CODE+0x11fe
    h.call(target,pack('>hh',after,source))
    return h.data(),h.list()['cells']

def drag(h,source,points,scroll):
    listing=h.commands();handle=next(iter(h.lists));data=h.get(handle)
    h.current_port=listing;h.scroll_value=scroll;h.tick=100
    h.cpu.mem_write(data+0x30,pack('>hh',11+source*12,20))
    h.mouse_points=points[:]
    assert h.get(data+0x34),'Missing installed lClickLoop'
    h.drive_click_loop=True
    h.click(listing,4,point=(11+source*12,20),modifiers=0x100)
    assert h.click_modifiers==[0]
    return h.rows(),h.lists[handle]['selection'],h.scroll_events,h.graphics

def poisoned_edit(h):
    address=h.get(h.resource_handles[b'MPRF',0])+280+518
    h.cpu.mem_write(address,bytes([0xA5])*518)
    h.cpu.mem_write(address,pack('>H',255)+bytes([3])+b'old')
    h.cpu.mem_write(address+258,bytes([3])+b'OLD')
    h.cpu.mem_write(address+514,bytes([1,0,1]))
    return edit(h,1,bytes([255]),b'x',b'Y',(1,0,1))

def raw_flags(h):
    p=h.get(h.resource_handles[b'MPRF',0])+280+518
    h.cpu.mem_write(p+514,bytes([128,255,2]))
    h.commands();child=h.edit(1)
    return [h.controls[child,i] for i in (10,11,12)]

def overflow_editor(h,index):
    h.commands()
    handle=h.resource_handles[b'MPRF',0]
    base=0x160000
    h.cpu.mem_write(base-65536,bytes(131072));h.put(handle,base)
    wrap=lambda n:((n+32768)%65536)-32768
    h.cpu.mem_write(base+wrap(index*518-238),pack('>H',ord('k')))
    h.string(base+wrap(index*518-236),b'Label')
    h.string(base+wrap(index*518)+20,b'KEYWORD')
    for field,value in ((276,1),(277,0),(278,1)):
        h.put(base+wrap(index*518+field),value,1)
    address=h.symbol('MBEditCommand') if h.compiled else c.CODE+0x9fc
    h.call(address,pack('>h',index));d=h.window(132)
    return [h.fields[d,i] for i in (5,7,9)],[h.controls[d,i] for i in (10,11,12)]

def run():
    for label,source,points,scroll in (('down',0,[(47,20)],0),('up',4,[(22,20)],0),('outside',0,[(300,20)],0),('stationary',2,[(35,20)],0),('autoscroll-down',0,[(248,20)]*8,0),('autoscroll-up',4,[(11,20)]*8,3)):
        compare(lambda h:drag(h,source,points,scroll),'registered drag '+label)
    for index in (62,63,64,126,127):
        compare(lambda h:overflow_editor(h,index),'signed word editor field offsets '+str(index))
    compare(raw_flags,'raw stored flag bytes reach SetCtl unchanged')
    compare(poisoned_edit,'short edits retain poisoned unused storage; high-byte trigger')
    compare(smoke,'preferences registration, fields and 15 command labels')
    for flags in ((0,0,0),(1,0,0),(0,1,0),(0,0,1),(1,1,1)):
        compare(lambda h:edit(h,1,b'',b'New label',b'mixedCaseKeyword',flags),'command fields/flags '+str(flags))
    compare(cancel,'list cancellation reloads the original resource')
    for accept in (False,True):compare(lambda h:add(h,accept),'new-command '+str(accept))
    for index in (0,7,14):
        for accept in (False,True):compare(lambda h:remove(h,index,accept),'remove '+str((index,accept)))
    compare(closemain,'main preferences save truncates keywords')
    for source,after in ((1,15),(15,0),(5,8),(8,3),(4,4)):
        compare(lambda h:move(h,source,after),'whole-row move '+str((source,after)))
    left,right=(Preferences(v,missing=True).data() for v in (False,True))
    assert left==right,'default resource bytes differ'
    print('PASS fresh default resource including literal-copy tails')

if __name__=='__main__':run()
