"""Check rebuilt v1 ChatRoom packages against the release and exercise their 68K entry points."""
from pathlib import Path
from struct import pack
import sys
import re

ROOT = Path(__file__).resolve().parents[2]
sys.path[:0] = [str(ROOT / "cross-build/out/test-deps"), str(Path(__file__).resolve().parent)]
import check_modules as fixture
from resources import apple_double_fork, read_fork

MODULES = ("ChatRoom", "ChatRoom-Action", "ChatRoom-Forget", "ChatRoom-Invite",
           "ChatRoom-Join", "ChatRoom-Page", "ChatRoom-Whisper")
CODE_KEY = b"XTRN", 42
ARCHIVE = ROOT / 'extracted/PA-BBSv1.0b4d6/PA-BBSv1.0b4d6/Modules/ChatRoom Modules'
# Read the release itself rather than an untracked disassembly scratch file.
ORIGINAL_MAIN = read_fork(apple_double_fork((ARCHIVE/'ChatRoom.rsrc').read_bytes()))[CODE_KEY].data
SPECS = fixture.specifications()[0] | {
    0x45c // 4: ("expandtext", ["string", "pointer"], ""),
    0x400 // 4: ("readdefaults", ["longint", "longint", "pointer"], ""),
    0x43c // 4: ("startfilter", [], ""),
    0x448 // 4: ("substitution", ["string"], ""),
    0x460 // 4: ("handledmessage", [], ""),
    0x440 // 4: ("host0440", [], ""),
    0x450 // 4: ("pushfilter", ["pointer", "longint", "pointer"], ""),
    0x454 // 4: ("popfilter", ["pointer", "longint", "pointer"], "boolean"),
    0x458 // 4: ("numericcondition", ["string", "longint"], "boolean"),
}
G, U = fixture.GLOBALS, fixture.USER


class RoomHost(fixture.Host):
    def __init__(self, fork, prefs):
        self.expansions = []
        self.conditions = []
        super().__init__(fork[CODE_KEY].data, fork, SPECS)
        self.put(G, 0x0100b002)
        self.put(G + 28, 1, 2)
        self.put(G + 30, self.handle(pack(">I", self.handle_at(U))))
        self.put(G + 166, 1, 2)
        self.put(G + 172, 1, 2)
        self.put(G+20,12)
        index=bytearray(12*104)
        for num,name in ((11,b'Kim'),(12,b'Alex')):
            index[(num-1)*104+4:(num-1)*104+5+len(name)]=bytes([len(name)])+name
        self.put(G+24,self.handle(index))
        self.room = self.reserve(1372)
        self.string(self.room + 4, b"Main")
        self.string(self.room + 562, b"Main")
        handle = self.handle_at(self.room)
        self.put(U + 856, self.handle(pack(">I", handle)))
        self.put(U + 3736, handle)
        self.put(U + 524, 80, 2)
        self.put(self.room + 536, self.handle(b""))
        self.pref_handle = self.handle(prefs)
        self.put(self.room + 1348, self.pref_handle)
        for slot in SPECS:
            self.put(G + 274 + 4 * slot, fixture.CALLBACK + 2 * slot)
        if fork[CODE_KEY].name == b"ChatRoom":
            self.event(1)
            self.events.clear()

    def trap(self, op):
        sp = self.cpu.reg_read(fixture.SP)
        if op == 0xa9ef:  # PtrAndHand
            handle=self.cpu.reg_read(fixture.A1); size=self.cpu.reg_read(fixture.D0)
            data=bytes(self.cpu.mem_read(self.get(handle),self.sizes[handle]))
            data+=bytes(self.cpu.mem_read(self.cpu.reg_read(fixture.A0),size))
            pointer=self.reserve(len(data)); self.cpu.mem_write(pointer,data)
            self.put(handle,pointer); self.sizes[handle]=len(data)
            self.cpu.reg_write(fixture.D0,0)
            return
        if op == 0xa9a4:  # HomeResFile
            self.put(sp + 4, 9, 2)
            self.cpu.reg_write(fixture.SP, sp + 4)
        else:
            super().trap(op)

    def callback(self, slot):
        name = SPECS[slot][0]
        sp = self.cpu.reg_read(fixture.SP)
        args = sp + 4
        if name == "expandtext":
            user = self.current_user()
            callback = self.get(user + 2718)
            if callback:
                self.expansions.append(dict(sp=sp, dest=self.get(args), user=user,
                    parts=iter(re.split(rb'(\{[^}]*\})', self.pstring(self.get(args+4)))), out=b''))
                self.expand_next()
                return
            self.string(self.get(args), self.pstring(self.get(args+4)))
        elif name == 'substitution' and self.expansions:
            self.expansions[-1]['out'] += self.pstring(self.get(args))
        elif name == 'pushfilter':
            self.conditions.append(self.get(self.get(args+8),1))
        elif name == 'popfilter':
            self.put(self.get(args+8),self.conditions.pop(),1)
        elif name == 'numericcondition':
            value=self.get(args)
            key=self.pstring(self.get(args+4)).decode('ascii')
            m=re.search(r'(<>|!=|>=|<=|=|>|<)\s*(-?\d+)\s*$',key)
            if m:
                op,number=m[1],int(m[2])
                passed={'=':value==number,'<>':value!=number,'!=':value!=number,
                        '>':value>number,'<':value<number,'>=':value>=number,'<=':value<=number}[op]
                self.put(self.current_user()+2769,int(not passed),1)
            super().callback(slot)
            self.put(self.cpu.reg_read(fixture.SP),int(m is not None),1)
            return
        elif name == 'finduserbynum':
            valid=0<self.get(args+4)<=self.get(G+20)
            self.put(self.get(args)+218,getattr(self,'target_sex',0),1)
            super().callback(slot)
            self.put(self.cpu.reg_read(fixture.SP),int(valid),1)
            return
        elif name == 'textsearch':
            needle = self.pstring(self.get(args+14))
            data = bytes(self.cpu.mem_read(self.get(args+10),self.get(args+6)))
            offset = data.upper().find(needle.upper())
            self.put(self.get(args+2), max(offset,0))
            super().callback(slot)
            self.put(self.cpu.reg_read(fixture.SP), int(offset>=0),1)
            return
        elif name == 'countchars':
            size = self.get(args+4,2)
            super().callback(slot)
            self.put(self.cpu.reg_read(fixture.SP),size,2)
            return
        elif name == 'pathnamefromdirid':
            self.string(self.get(args),b'untitled:PublicAddress:Prod:')
        super().callback(slot)
        if name == "hasaccess":
            self.put(self.cpu.reg_read(fixture.SP), 1, 1)

    def current_user(self):
        return self.get(self.get(self.get(self.get(G+30)) + (self.get(G+172,2)-1)*4))

    def expand_next(self):
        state = self.expansions[-1]
        for part in state['parts']:
            if part.startswith(b'{'):
                key = part[1:-1]
                if key.upper() == b'ENDIF':
                    assert self.conditions, self.events[-20:]
                    self.put(state['user']+2769,self.conditions.pop(),1)
                    continue
                self.string(state['user']+2788,key)
                self.put(state['sp']-4,0x81000)
                self.cpu.reg_write(fixture.SP,state['sp']-4)
                self.cpu.reg_write(fixture.PC,self.get(state['user']+2718))
                return
            if not self.get(state['user']+2769,1): state['out'] += part
        self.string(state['dest'],state['out'][:255])
        self.cpu.reg_write(fixture.SP,state['sp'])
        self.expansions.pop()
        fixture.Host.callback(self,0x45c//4)

    def instruction(self,cpu,address,size,unused):
        if address == 0x81000:
            self.expand_next()
        elif address == 0x81002:
            user = self.current_user()
            key = self.pstring(user+2788).upper()
            if key.startswith(b'IF '):
                self.conditions.append(self.get(user+2769,1))
                if key in (b'IF SEX=FEMALE',b'IF SEX=F'):
                    self.put(user+2769,1,1)
            sp = self.cpu.reg_read(fixture.SP)
            self.cpu.reg_write(fixture.PC,self.get(sp))
            self.cpu.reg_write(fixture.SP,sp+4)
        else:
            super().instruction(cpu,address,size,unused)

    def event(self, number):
        self.put(G + 152, number, 2)
        self.invoke()

    def enter_line(self, line):
        self.put(self.room, 4, 2)
        self.string(U + 2110, line)
        self.event(6)


class TwoCallerRoom(RoomHost):
    """Keep both callers and the seven code resources in one 68K address space."""
    def __init__(self, packages, prefs):
        super().__init__(packages["ChatRoom"], prefs)
        self.entries = {}
        for index, name in enumerate(MODULES[1:]):
            address = 0x20000 + 0x2000 * index
            self.entries[name.partition("-")[2].upper().encode()] = address
            self.cpu.mem_write(address, packages[name][CODE_KEY].data)
        guest = self.reserve(4096)
        self.put(G + 28, 2, 2)
        self.put(G + 30, self.handle(pack(">II", self.handle_at(U), self.handle_at(guest))))
        for entry, (user, number, name) in enumerate(((U, 11, b"Kim"), (guest, 12, b"Alex")), 1):
            self.put(G + 172, entry, 2)
            self.put(user + 290, number)
            self.string(user + 294, name)
            self.put(user + 856, self.handle(bytes(4*7)))
            self.put(user + 524,80,2)
            self.put(user + 2718,0x81002)
            self.event(8)
            self.event(9)
            self.event(6)
            room = self.get(self.get(user + 3736))
            assert self.get(room + 2, 1) == 1 and self.pstring(room + 4) == b"Main"
            assert all(self.get(room + field) for field in (520, 524, 528, 532))
            if entry == 1:
                self.room = room
        self.put(G + 172, 1, 2)

    def trap(self, op):
        sp = self.cpu.reg_read(fixture.SP)
        if op == 0xa024 and getattr(self,'fail_resize',False):
            self.put(0x220,-108,2)
            self.cpu.reg_write(fixture.D0,0xffffff94)
            return
        if op == 0xa9ee and self.get(sp,2)==1:
            self.cpu.reg_write(fixture.D0,int(self.pstring(self.cpu.reg_read(fixture.A0))))
            self.cpu.reg_write(fixture.SP,sp+2)
            return
        if op == 0xa994:  # CurResFile
            self.put(sp, 9, 2)
        elif op == 0xa998:  # UseResFile
            self.cpu.reg_write(fixture.SP, sp + 2)
        elif op in (0xa820, 0xa9a1):  # Get1NamedResource, GetNamedResource
            kind = bytes(self.cpu.mem_read(sp + 4, 4))
            name = self.pstring(self.get(sp)).upper()
            match = next((r for (k, _), r in self.resources.items()
                          if k == kind and r.name == name), None)
            self.put(sp + 8, self.handle(match.data) if match else 0)
            self.cpu.reg_write(fixture.SP, sp + 8)
        else:
            super().trap(op)

    def command(self, text):
        self.put(G+166,1,2)
        self.address = getattr(self,'main_address',fixture.CODE)
        self.events.clear()
        self.enter_line(text)
        links = [args[0] for name, args in self.events if name == "linkbykeyword"]
        if links and links[0] in self.entries:
            self.address = self.entries[links[0]]
            self.put(G+166,list(self.entries).index(links[0])+2,2)
            self.event(6)
        return [(args[0], args[1]) for name, args in self.events if name == "sendstringtouser"]


def check_two_callers(packages, prefs):
    h = TwoCallerRoom(packages, prefs)
    assert h.command(b"/help") == []
    for command, expected in ((b"@grin", b"grinning"), (b"@kick", b"martial arts"),
                              (b"@laugh", b"laughing"), (b"@scream", b"screaming"),
                              (b"!Alex", b"paging you"), (b"!Alex Hi", b"From Kim"),
                              (b"/Alex Hi", b"whispered")):
        deliveries = h.command(command)
        assert len(deliveries) == 1 and deliveries[0][1] == 2 and expected in deliveries[0][0], (command,deliveries)
    h.put(h.room+1364,11)  # Explicit moderator setup only for invitation tests.
    for command, reply in ((b"/forget Alex", b"Forgotten."), (b"/ignore Alex", b"Un-Forgotten."),
                           (b"/invite Alex", b"Invited."), (b"/uninvite Alex", b"Uninvited.")):
        h.command(command)
        assert ("sendansistring", [reply + b"\r\n", 1]) in h.events, command
    h.command(b"/join Office")
    assert h.pstring(h.room + 4).upper() == b"OFFICE"
    print("Two callers exercised all four actions, both page forms, whisper, forget, invite and join.")


def check_original_callbacks(packages,prefs):
    """Execute original release routines and rebuilt callbacks against identical state."""
    hosts = [TwoCallerRoom(packages,prefs),TwoCallerRoom(packages,prefs)]
    rebuilt, original = hosts
    base = 0x40000
    original.cpu.mem_write(base,ORIGINAL_MAIN)
    original.put(base+0x4c0,base)
    original.put(base+514,G)
    original.put(base+518,1,2)
    original.put(base+520,original.pref_handle)
    filters = [rebuilt.get(U+2718),base+0xdaa]
    prompts = [rebuilt.get(rebuilt.room+528),base+0x4ccc]
    def call(h,address,result=False):
        sp=fixture.STACK-(6 if result else 4)
        h.put(sp,fixture.RETURN)
        h.cpu.reg_write(fixture.SP,sp)
        h.events.clear()
        h.cpu.emu_start(address,fixture.RETURN,count=200000)
        assert h.cpu.reg_read(fixture.PC)==fixture.RETURN
        assert h.cpu.reg_read(fixture.SP)==fixture.STACK-(2 if result else 0)
        return h.get(fixture.STACK-2,1) if result else None
    for key in (b'I',b'MESSAGE',b'CHANNEL',b'TARGET',b'MODERATOR',b'IF MODERATOR',
                b'IF TARGETNUM=0',b'IF TARGETNUM<>0',b'IF #=11',b'IF MODERATOR=11',
                b'IF TARGETSEX=MALE',b'IF TARGETSEX=FEMALE',b'IF TARGETGENDER!=FEMALE',
                b'IF TARGETGENDER<>MALE',b'UNKNOWN'):
        results=[]
        for h,addr in zip(hosts,filters):
            h.put(G+166,6,2)  # Page module is current during filter invocation.
            h.string(U+2788,key)
            h.string(h.room+264,b'Test message')
            h.put(U+2769,0,1)
            h.conditions.clear()
            call(h,addr)
            results.append((h.events,h.get(U+2769,1),h.conditions[:]))
        assert results[0]==results[1],(key,results)
    for ansi in (0,1):
      for interrupt in (0,1):
       for erase in (0,1):
        for text in (b'',b'typing',b'x'*90):
         results=[]
         for h,addr in zip(hosts,prompts):
            h.put(U+2769,0,1)
            h.put(U+2726,1,1)
            h.put(U+523,ansi,1)
            h.put(h.room+1333,interrupt,1)
            h.put(h.room+1335,erase,1)
            h.string(U+2110,text)
            results.append((call(h,addr,True),h.events))
         assert results[0]==results[1],((ansi,interrupt,erase,text),results)
    print('Original/rebuilt callback differential: filters under helper ID and 24 prompt cases matched.')

def check_original_commands(packages,prefs):
    archive = ROOT/'extracted/PA-BBSv1.0b4d6/PA-BBSv1.0b4d6/Modules/ChatRoom Modules'
    commands=(b'@grin',b'@grin self',b'@grin all',b'@grin Alex',b'@grin nonsense',
              b'@wrong',b'!Alex',b'!Alex hi',b'!wrong hi',b'/Alex hi',b'/wrong hi',
              b'/forget Alex',b'/forget wrong',b'/join Office',b'/join Main',
              b'/invite Alex',b'/invite all',b'/invite wrong',b'/invite Kim',
              b'!Kim',b'!12 hello there',b'@grin 12',b'!012 hello')
    for command in commands:
        results=[]
        for old in (False,True):
            h=TwoCallerRoom(packages,prefs)
            if command.startswith(b'/invite'): h.put(h.room+1364,11)
            if old:
                for name in MODULES[1:]:
                    fork=read_fork(apple_double_fork((archive/(name+'.rsrc')).read_bytes()))
                    h.cpu.mem_write(h.entries[name.partition('-')[2].upper().encode()],fork[CODE_KEY].data)
            h.command(command)
            results.append([(name,args) for name,args in h.events if name in
                            ('sendstringtouser','sendansistring','popmodule')])
        if command==b'/Alex hi':
            # Release Whisper $0340 reads helper ModuleID, unlike Action's parent ID.
            assert b'Alex' in results[1][0][1][0] and b'not in this channel' in results[1][0][1][0]
            assert any(n=='sendstringtouser' and b'hi' in a[0] for n,a in results[0])
        else:
            assert results[0]==results[1],(command,results)
    print('Companion differential: 22 matched; archived Whisper helper-ID defect reproduced separately.')

def check_original_main(packages,prefs):
    commands=(b'hi',b'/wrong hi',b'@grin',b'grin',b'grin Alex',b'/join Office',b'/quit',b'')
    for command in commands:
        results=[]
        for old in (False,True):
            h=TwoCallerRoom(packages,prefs)
            if old:
                base=0x40000
                h.cpu.mem_write(base,ORIGINAL_MAIN)
                h.put(base+0x4c0,base)
                h.put(base+514,G); h.put(base+518,1,2)
                h.put(base+520,h.pref_handle); h.put(base+528,(len(prefs)-3848)//100)
                h.main_address=base
            h.command(command)
            results.append(([(n,a) for n,a in h.events if n in
                ('sendstringtouser','sendansistring','linkbykeyword','pushmodule','popmodule')],
                h.get(h.room,2),h.pstring(h.room+264)))
        assert results[0]==results[1],(command,results)
    print('Original/rebuilt main: eight command-flow and state results matched.')
    for phase in (1,2,3):
        results=[]
        for old in (False,True):
            h=TwoCallerRoom(packages,prefs)
            if old:
                base=0x40000
                h.cpu.mem_write(base,ORIGINAL_MAIN)
                h.put(base+0x4c0,base); h.put(base+514,G); h.put(base+518,1,2)
                h.put(base+520,h.pref_handle); h.put(base+528,(len(prefs)-3848)//100)
                h.address=base
            h.put(h.room,phase,2); h.events.clear(); h.event(6)
            results.append((h.events,h.get(h.room,2)))
        assert results[0]==results[1],(phase,results)
    print('Original/rebuilt main: introduction, roster and prompt stages matched.')
    for event,prompt,typing,allow in ((12,1,b'',1),(12,1,b'hello',0),(12,0,b'',1),
                                    (7,1,b'',1)):
        results=[]
        for old in (False,True):
            h=TwoCallerRoom(packages,prefs)
            if old:
                base=0x40000
                h.cpu.mem_write(base,ORIGINAL_MAIN)
                h.put(base+0x4c0,base); h.put(base+514,G); h.put(base+518,1,2)
                h.put(base+520,h.pref_handle); h.address=base
            h.put(U+2726,prompt,1); h.string(U+2110,typing); h.put(h.room+1333,allow,1)
            message=h.reserve(5); h.cpu.mem_write(message,b'Hello')
            h.put(G+154,message); h.put(G+158,5); h.put(G+162,int.from_bytes(b'HEY!','big'))
            h.events.clear(); h.event(event)
            pending=h.get(h.room+536)
            results.append((h.events,bytes(h.cpu.mem_read(h.get(pending),h.sizes[pending]))))
        assert results[0]==results[1],((event,prompt,typing,allow),results)
    print('Original/rebuilt receive: immediate delivery, deferred queue and idle matched.')

def check_failed_connection(packages,prefs):
    h=TwoCallerRoom(packages,prefs)
    old_table=h.get(h.get(G+30))
    users=[h.get(old_table+4*i) for i in range(2)]
    third=h.reserve(4096)
    slots=h.handle(bytes(28)); h.put(third+856,slots)
    h.put(third+290,13); h.string(third+294,b'Taylor')
    h.put(G+28,3,2); h.put(G+30,h.handle(pack('>III',*users,h.handle_at(third))))
    h.put(G+172,3,2); h.fail_resize=True; h.event(8)
    assert h.get(h.get(slots))==0, 'Failed connection published session'
    h.fail_resize=False; h.put(0x220,0,2); h.put(G+172,1,2)
    guard=[]
    for field in (540,544):
        address=h.get(h.get(h.room+field))+2
        h.cpu.mem_write(address,b'guard!'); guard.append(address)
    h.put(h.room+1364,11)
    for command in (b'/forget Taylor',b'/invite Taylor',b'/invite all'):
        h.command(command)
        assert all(bytes(h.cpu.mem_read(p,6))==b'guard!' for p in guard),command
    print('Allocation failure rejects session and flag commands stay inside existing arrays.')


def run():
    archive = ROOT / "extracted/PA-BBSv1.0b4d6/PA-BBSv1.0b4d6/Modules/ChatRoom Modules"
    output = ROOT / "cross-build/out"
    packages = {}
    for name in MODULES:
        unit = name.replace("-", "")
        installed_name, updated = fixture.package(output / unit.lower() / (unit + ".bin"))
        template = read_fork((ROOT / "modules/resources" / (unit + ".rsrc")).read_bytes())
        assert installed_name == name and updated[CODE_KEY].data.startswith(b"\x60\x0c"), name
        assert {key: value for key, value in updated.items() if key != CODE_KEY} == template
        if archive.exists():
            original = read_fork(apple_double_fork((archive / (name + ".rsrc")).read_bytes()))
            assert {k: v for k, v in original.items() if k != CODE_KEY} == template
        packages[name] = updated
    prefs = packages["ChatRoom"][b"PRFS", 0].data
    print("All seven Pascal builds contain their release metadata and non-code resources.")

    for spelling in (b"/help", b"/HELP", b"/HeLp   "):
        h = RoomHost(packages["ChatRoom"], prefs)
        h.enter_line(spelling)
        assert h.get(h.room, 2) == 3
        assert all(name == "sendansistring" and args[1] == 0 for name, args in h.events), h.events
        lines = [args[0] for _, args in h.events]
        assert lines and all(line.endswith(b"\r\n") and len(line) <= 80 for line in lines)
        screen = b"".join(lines)
        for word in (b"/help", b"@action", b"/forget", b"/invite", b"/join", b"/page",
                     b"/whisper", b"!user", b"/user", b"/quit", b"/exit"):
            assert word in screen, word
        for key, resource in packages["ChatRoom"].items():
            if key[0] == b"ACTS":
                assert resource.name in screen
        h.events.clear()
        h.event(6)
        assert h.get(h.room, 2) == 4 and "inputstring" in [name for name, _ in h.events]
    print("Exact /help, mixed case and trailing spaces return private help and accept another line.")

    cases = [(b"/helpful", b"WHISPER", b"helpful"), (b"/help Alex", b"WHISPER", b"help Alex"),
             (b"/Alex hi", b"WHISPER", b"Alex hi"), (b"@grin self", b"ACTION", b"grin self"),
             (b"!Alex Hi", b"PAGE", b"Alex Hi"), (b"/page 2", b"PAGE", b"2"),
             (b"/forget 2", b"FORGET", b"2"), (b"/ignore 2", b"FORGET", b"2"),
             (b"/invite all", b"INVITE", b"all"), (b"/uninvite Alex", b"INVITE", b"Alex"),
             (b"/join Main", b"JOIN", b"Main"), (b"/w 2 hello", b"WHISPER", b"2 hello"),
             (b"ordinary /help text", None, None), (b"", None, None), (b"q", b"QUIT", b"")]
    for line, keyword, argument in cases:
        h = RoomHost(packages["ChatRoom"], prefs)
        h.enter_line(line)
        links = [args[0] for name, args in h.events if name == "linkbykeyword"]
        assert links == ([keyword] if keyword else []), (line, links)
        if argument is not None:
            assert h.pstring(h.room + 264) == argument, line
    print(f"{len(cases)} routing cases matched the release bindings and arguments.")

    for name in MODULES[1:]:
        keyword = name.partition("-")[2].upper().encode()
        row = next(index for index, pos in enumerate(range(3848, len(prefs), 100), 1)
                   if prefs[pos+87:pos+87+prefs[pos+86]] == keyword)
        h = RoomHost(packages[name], prefs)
        h.put(h.room + 1360, row)
        h.event(6)
        output_lines = [args[0].lower() for op, args in h.events if op == "sendansistring"]
        assert any(b"format of " + keyword.lower() + b" command" in line for line in output_lines), name
        assert h.events[-1][0] == "popmodule"
        h.events.clear()
        h.put(G + 162, int.from_bytes(b"HEY!", "big"))
        h.event(12)
        assert [op for op, _ in h.events] == ["popmodule", "pushmodule", "sendtomodulebyid"], name
    print("All six companion entries execute their usage and HEY! forwarding paths.")
    check_two_callers(packages, prefs)
    check_original_callbacks(packages,prefs)
    check_original_commands(packages,prefs)
    check_original_main(packages,prefs)
    check_failed_connection(packages,prefs)


if __name__ == "__main__":
    run()
