"""Run the ANSI chat preferences file branches against original/rebuilt 68K.

The fixture provides deterministic Classic File/Resource Manager responses;
the actual module executes the chooser, path, creation and embedding logic.
Use --compiled to compare the current standard build with the archive.
"""
from struct import pack
import sys
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parent))
from check_ansisysopchat import Chat, c


class FileChat(Chat):
    def __init__(self, *, compiled=False, accepted=True, opens=(9,), embedded=True,
                 create_error=0, info_error=0, set_error=0, **kwargs):
        super().__init__(compiled=compiled, **kwargs)
        self.specs[0x40c//4] = ('editfile', ['string', 'integer', 'longint'], '')
        self.put(c.GLOBALS+274+0x40c,c.CALLBACK+0x40c//2)
        self.accepted = accepted
        self.opens = iter(opens)
        self.file_calls = []
        self.pb_errors = {0xa208:create_error,0xa20c:info_error,0xa20d:set_error}
        self.embedded = self.handle(pack('>8h',4,3,70,7,16,3,70,6)+bytes(256)) if embedded else 0
        self.added = []
        self.event(1)
        self.event(5)
        self.events.clear()
        self.file_calls.clear()

    def trap(self, op):
        sp = self.cpu.reg_read(c.SP)
        if op == 0xa9ea:  # SFGetFile: Pack3 selector 2, old SFReply layout.
            assert self.get(sp,2)==2
            reply = self.get(sp+2)
            assert self.get(sp+14,2)==1
            assert bytes(self.cpu.mem_read(self.get(sp+10),4))==b'TEXT'
            self.file_calls.append(('choose',self.get(sp+24),self.pstring(self.get(sp+20))))
            self.cpu.mem_write(reply,bytes(74))
            self.put(reply,int(self.accepted),1)
            self.string(reply+10,b'Backdrop')
            self.put(0x214,7,2)
            self.put(0x398,1234)
            self.cpu.reg_write(c.SP,sp+28)
            return
        if op == 0xa81a:  # HOpenResFile(vRefNum,dirID,name,permission)
            self.file_calls.append(('hopen',self.get(sp+10,2),self.get(sp+6),self.pstring(self.get(sp+2)),self.get(sp,2)>>8))
            self.put(sp+12,next(self.opens)&0xffff,2)
            self.cpu.reg_write(c.SP,sp+12)
            return
        if op == 0xa997:  # OpenResFile
            self.file_calls.append(('open',self.pstring(self.get(sp))))
            self.put(sp+4,next(self.opens)&0xffff,2)
            self.cpu.reg_write(c.SP,sp+4)
            return
        if op == 0xa9b1:  # CreateResFile
            self.file_calls.append(('createfork',self.pstring(self.get(sp))))
            self.cpu.reg_write(c.SP,sp+4)
            return
        if op == 0xa99a:
            self.file_calls.append(('close',self.get(sp,2)))
            self.cpu.reg_write(c.SP,sp+2)
            return
        if op == 0xa9a0 and bytes(self.cpu.mem_read(sp+2,4))==b'CHAT':
            self.file_calls.append(('getchat',self.get(sp,2)))
            self.put(sp+6,self.embedded)
            self.cpu.reg_write(c.SP,sp+6)
            return
        if op == 0xa9ab:  # AddResource
            kind=bytes(self.cpu.mem_read(sp+6,4))
            assert kind==b'CHAT'
            self.embedded=self.get(sp+10)
            self.added.append((kind,self.get(sp+4,2)))
            self.file_calls.append(('addchat',self.get(sp+4,2)))
            self.cpu.reg_write(c.SP,sp+14)
            return
        if op == 0xa9c8:
            self.file_calls.append(('beep',self.get(sp,2)))
            self.cpu.reg_write(c.SP,sp+2)
            return
        if op in self.pb_errors:
            pb=self.cpu.reg_read(c.A0)
            data=('create' if op==0xa208 else 'getinfo' if op==0xa20c else 'setinfo',
                  self.pstring(self.get(pb+18)),self.get(pb+22,2),self.get(pb+48))
            if op==0xa20d:
                data+= (bytes(self.cpu.mem_read(pb+32,4)),bytes(self.cpu.mem_read(pb+36,4)))
            self.file_calls.append(data)
            result=self.pb_errors[op]
            self.put(pb+16,result&0xffff,2)
            self.cpu.reg_write(c.D0,result&0xffffffff)
            return
        super().trap(op)

    def select(self,item):
        event=self.reserve(16)
        self.routine(0xd34,pack('>IIh',0x65000,event,item))

    def snapshot(self):
        geometry=bytes(self.cpu.mem_read(self.get(self.embedded),16)) if self.embedded else None
        # Resource pointers differ between builds. Record only their semantic
        # identities for the resource write/release checks.
        return (self.events,self.file_calls,self.fields,geometry,self.added,
                self.embedded in self.written if self.embedded else False,
                self.embedded in self.released if self.embedded else False,
                self.current_resource)


def scenario(compiled,label):
    if label=='chooser-cancel':
        h=FileChat(compiled=compiled,accepted=False);before=h.fields.copy();h.select(19)
        assert h.fields==before and len(h.file_calls)==1
    elif label.startswith('chooser-'):
        h=FileChat(compiled=compiled,opens=(-1,) if label=='chooser-open-fails' else (9,),
                   embedded=label!='chooser-no-settings')
        initial_geometry=[h.fields[n] for n in range(2,18,2)]
        h.select(19)
        assert h.fields[18]==b':Backdrop'
        assert ('hopen',65529,1234,b'Backdrop',4) in h.file_calls
        if label=='chooser-settings':
            assert [h.fields[n] for n in range(2,18,2)]==[4,3,70,7,16,3,70,6]
        else:
            assert [h.fields[n] for n in range(2,18,2)]==initial_geometry
        assert (('close',9) in h.file_calls)==(label!='chooser-open-fails')
        assert h.current_resource==7
    elif label.startswith('open-'):
        options={}
        if label=='open-create-fails':options['create_error']=-48
        if label=='open-info-fails':options['info_error']=-43
        if label=='open-setinfo-fails':options['set_error']=-54
        h=FileChat(compiled=compiled,backdrop_exists=label=='open-existing',**options)
        h.fields[18]=b'' if label=='open-empty' else b':Files:Backdrop'
        h.select(20)
        edited=any(name=='editfile' for name,args in h.events)
        assert edited==(label in ('open-existing','open-created'))
        if label=='open-created':
            assert h.file_calls[-1]==('setinfo',b'BBS:Files:Backdrop',0,0,b'TEXT',b'PBAD')
        if label in ('open-empty','open-create-fails','open-info-fails','open-setinfo-fails'):
            assert h.file_calls[-1]==('beep',5)
    else:
        h=FileChat(compiled=compiled,embedded=label=='embed-existing',
                   opens=(-1,-1) if label=='embed-open-fails' else (-1,9) if label=='embed-createfork' else (9,))
        h.fields[18]=b':Files:Backdrop'
        geometry=[3,2,78,9,15,2,78,8]
        for n,value in zip(range(2,18,2),geometry):h.fields[n]=value
        if label=='embed-allocation-fails':h.fail_size=272
        h.select(21)
        assert h.current_resource==7
        if label not in ('embed-open-fails','embed-allocation-fails'):
            assert [h.get(h.get(h.embedded)+n,2) for n in range(0,16,2)]==geometry
            assert h.embedded in h.written and h.embedded in h.released
            if label!='embed-existing':assert h.added==[(b'CHAT',0)] # original ID mismatch
        else:
            assert not h.added and not h.embedded
    return h.snapshot()


if __name__=='__main__':
    cases=('chooser-cancel','chooser-settings','chooser-no-settings','chooser-open-fails',
           'open-empty','open-existing','open-created','open-create-fails','open-info-fails','open-setinfo-fails',
           'embed-existing','embed-new','embed-createfork','embed-open-fails','embed-allocation-fails')
    for label in cases:
        archived=scenario(False,label)
        if '--compiled' in sys.argv:
            rebuilt=scenario(True,label)
            assert archived==rebuilt,(label,archived,rebuilt)
    print(f'ANSISysOpChat file preferences: {len(cases)} '+('original/rebuilt comparisons' if '--compiled' in sys.argv else 'archived scenarios')+' passed.')
