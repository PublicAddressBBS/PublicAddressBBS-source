"""Execute ANSISysOpChat 68K code; --compiled compares the Pascal replacement.

The expected scroll model is deliberately independent of the recovered Pascal
notes. Host calls are deterministic stubs, so this is not a terminal/UI test.
Run with the same Python/Unicorn environment as check_chatroom.py. Internal
helpers use link-map symbols; live callbacks use host-registered pointers.
"""
import sys
import re
from pathlib import Path
from struct import pack

ROOT = Path(__file__).resolve().parents[2]
sys.path[:0] = [str(ROOT/'cross-build/tests'), str(ROOT/'cross-build/out/test-deps')]
import check_modules as c
from unicorn.m68k_const import UC_M68K_REG_A4

SOURCE = next((ROOT/'extracted/PA-BBSv1.0b4d6').rglob('ANSISysOpChat.rsrc'))
RESOURCES = c.read_fork(c.apple_double_fork(SOURCE.read_bytes()))


class Chat(c.Host):
    def __init__(self, *, backdrop_exists=True, signature=0x0100b002, compiled=False, missing_prefs=False, move_prefs=False):
        self.compiled = compiled
        self.move_prefs = move_prefs
        specs = c.specifications()[0].copy()
        specs.update({
            0x2b4//4: ('getkeyproc', ['pointer'], 'pointer'),
            0x2b0//4: ('setkeyproc', ['pointer', 'pointer'], ''),
            0x350//4: ('getcurrentansi', ['pointer'], 'integer'),
            0x358//4: ('ansidiftostring', ['integer', 'integer', 'stringptr', 'pointer'], ''),
            0x408//4: ('slot0408', [], ''),
        })
        resources = c.package(ROOT/'cross-build/out/ansisysopchat/ANSISysOpChat.bin')[1] if compiled else RESOURCES
        if missing_prefs:resources={key:value for key,value in resources.items() if key!=(b'PREF',0)}
        super().__init__(resources[b'XTRN', 42].data, resources, specs)
        self.cpu.reg_write(UC_M68K_REG_A4, 0x60000)
        self.put(c.GLOBALS, signature)
        self.put(c.GLOBALS+166, 1, 2)
        self.put(c.GLOBALS+172, 1, 2)
        self.put(c.GLOBALS+30, self.handle(pack('>I', self.handle_at(c.USER))))
        self.private = self.reserve(4)
        self.put(c.USER+856, self.handle_at(self.private))
        self.put(c.GLOBALS+42, self.handle(pack('>I', self.handle_at(c.MODULE))))
        for slot in specs:
            self.put(c.GLOBALS+274+4*slot, c.CALLBACK+slot*2)
        self.keyproc = 0x62000
        self.disposed = []
        self.released = []
        self.backdrop_exists = backdrop_exists
        self.fail_size = None
        self.fields = {}
        self.dialog_events = []
        self.written = []
        self.dialog_callbacks = {}
        self.current_resource = 7

    def callback(self, slot):
        p = self.cpu.reg_read(c.SP)+4
        if slot == 0x1f0//4:
            self.string(self.get(p), b'BBS:')
        if slot == 0x2b0//4:
            self.keyproc = self.get(p)
        # Preserve real color transitions in the trace without pretending to
        # implement the terminal. Scroll callers must pass each retained row's
        # stored attributes to this callback.
        if slot == 0x358//4:
            self.string(self.get(p+4), b'<color>')
        name = self.specs[slot][0]
        if name == 'bbsdialog':
            self.dialog_callbacks = {0xb4c:self.get(p+2),0xb9e:self.get(p+6),0xd34:self.get(p+10)}
        if name == 'seteb':
            self.fields[self.get(p+4, 2)] = self.pstring(self.get(p))
        if name == 'setebval':
            self.fields[self.get(p+4, 2)] = self.get(p)
        if name == 'geteb':
            self.string(self.get(p), self.fields[self.get(p+4, 2)])
        field = self.get(p, 2) if name == 'getebval' else None
        super().callback(slot)
        if name == 'getebval':
            self.put(self.cpu.reg_read(c.SP), self.fields[field])
        if slot == 0x2b4//4:
            self.put(self.cpu.reg_read(c.SP), self.keyproc)
        if slot == 0x374//4:
            self.put(self.cpu.reg_read(c.SP), 0x100 if self.backdrop_exists else 0, 2)
        if self.move_prefs and name in ('getebval','setebval'):
            # Host UI calls may compact an unlocked resource. Poison the old
            # location so retaining its data pointer cannot accidentally pass.
            handle=self.resource_handles[b'PREF',0]
            old=self.get(handle);size=self.sizes[handle];new=self.reserve(size)
            self.cpu.mem_write(new,bytes(self.cpu.mem_read(old,size)))
            self.put(handle,new)
            self.cpu.mem_write(old,b'\xa5'*size)

    def trap(self, op):
        sp = self.cpu.reg_read(c.SP)
        if op == 0xa998:
            self.current_resource = self.get(sp,2)
            self.cpu.reg_write(c.SP,sp+2)
            return
        if op == 0xa994:
            self.put(sp,self.current_resource,2)
            return
        if op == 0xa9ab:
            key=bytes(self.cpu.mem_read(sp+6,4)),self.get(sp+4,2)
            self.resource_handles[key]=self.get(sp+10)
            self.cpu.reg_write(c.SP,sp+14)
            return
        if op == 0xa97c:
            self.dialog_events.append('create')
            self.put(sp+10, 0x65000)
            self.cpu.reg_write(c.SP, sp+10)
            return
        if op == 0xa900:
            self.put(self.get(sp), 3, 2)
            self.cpu.reg_write(c.SP, sp+8)
            return
        if op == 0xa91a:
            self.cpu.reg_write(c.SP, sp+8)
            return
        if op in (0xa915, 0xa91f, 0xa983):
            self.dialog_events.append({0xa915: 'show', 0xa91f: 'select', 0xa983: 'dispose'}[op])
            self.cpu.reg_write(c.SP, sp+4)
            return
        if op == 0xa055:  # StripAddress; fixture addresses have no flag bits.
            return
        if op == 0xa023:
            self.disposed.append(self.cpu.reg_read(c.A0))
        if op == 0xa9a3:
            self.released.append(self.get(self.cpu.reg_read(c.SP)))
        if op == 0xa9b0:
            self.written.append(self.get(sp))
        if op == 0xa322 and self.cpu.reg_read(c.D0) == self.fail_size:
            self.cpu.reg_write(c.A0, 0)
            self.cpu.reg_write(c.D0, -108 & 0xffffffff)
            return
        super().trap(op)

    def event(self, message):
        self.put(c.GLOBALS+152, message, 2)
        self.invoke()  # Also asserts the host stack and A5 are intact.

    def routine(self, offset, arguments, *, caller_cleanup=0):
        # THINK Pascal's internal string functions leave their result-pointer
        # slot for the caller. Other arguments are removed by the callee.
        frame = pack('>I', c.RETURN)+arguments
        self.cpu.mem_write(c.STACK-len(frame), frame)
        self.cpu.reg_write(c.SP, c.STACK-len(frame))
        if not self.compiled:self.cpu.reg_write(UC_M68K_REG_A4, c.CODE+0xa0e2)
        if self.compiled and offset in self.dialog_callbacks:
            address=self.dialog_callbacks[offset]
        elif self.compiled:
            symbol={0x56:'FIXPATH',0x104:'SIMPLIFYPATH',0x21a:'SKIPFORWARD',0x2ae:'SCROLLTEXT'}[offset]
            link_map=(ROOT/'cross-build/out/ansisysopchat/ANSISysOpChat.map').read_text()
            address=c.CODE+int(re.search(r'^'+symbol+r'\s+Main\s+\$1,\$([0-9A-F]+)',link_map,re.M)[1],16)
        else:address=c.CODE+offset
        self.cpu.emu_start(address, c.RETURN, count=400000)
        assert self.cpu.reg_read(c.PC) == c.RETURN
        assert self.cpu.reg_read(c.SP) == c.STACK-caller_cleanup, (offset,hex(self.cpu.reg_read(c.SP)),caller_cleanup)
        self.cpu.reg_write(UC_M68K_REG_A4, 0x60000)

    def enter(self):
        self.event(1)
        self.event(8)
        state_handle = self.get(self.private)
        assert self.sizes[state_handle] == 0xa20
        state = self.get(state_handle)
        self.event(6)
        assert self.get(state, 2) == 1 and (self.compiled or self.keyproc == c.CODE+0x5b8)
        self.event(6)
        assert self.get(state, 2) == 2 and (self.compiled or self.keyproc == c.CODE+0x5d6)
        return state_handle, state


def paths_and_spacing(compiled=False):
    h = Chat(compiled=compiled)
    h.event(1)
    source, result = h.reserve(256), h.reserve(256)
    cases = [
        (0x56, b':Files:Chat', b'BBS:Files:Chat'),
        (0x56, b'Other:Chat', b'Other:Chat'),
        (0x56, b'', b''),
        (0x104, b'BBS:Files:Chat', b':Files:Chat'),
        (0x104, b'Other:Chat', b'Other:Chat'),
        (0x104, b'BBS:', b':'),
        (0x104, b'BB', b'BB'),
    ]
    for offset, value, expected in cases:
        # Clear the entire Str255 so the empty-path test does not inherit the
        # previous path's first character, which the original reads directly.
        h.cpu.mem_write(source, bytes(256))
        h.string(source, value)
        h.routine(offset, pack('>II', source, result), caller_cleanup=4)
        assert h.pstring(result) == expected, (offset, value, h.pstring(result))
    for columns in (-1, 0, 1, 12, 79):
        h.routine(0x21a, pack('>hI', columns, result), caller_cleanup=4)
        expected = b'\x1b['+str(columns).encode()+b'C' if columns > 0 else b''
        assert h.pstring(result) == expected
    print('ANSISysOpChat: seven path cases and five cursor-spacing cases passed.')


def scrolling(compiled=False):
    outcomes=[]
    for height in (1, 2, 3, 4, 5, 10, 11):
        h = Chat(compiled=compiled)
        h.event(1)
        rows = h.handle(bytes(height*258))
        data = h.get(rows)
        values = [b'row-'+str(n).encode() for n in range(height)]
        for n, value in enumerate(values):
            h.put(data+n*258, n+10, 2)
            h.string(data+n*258+2, value)
        h.events.clear()
        h.routine(0x2ae, pack('>IhhhI', 0x63000, height, 3, 7, rows))
        keep = height//2
        expected = values[-keep:]+values[keep:] if keep > 1 else values
        assert [h.pstring(data+n*258+2) for n in range(height)] == expected
        positions = [args for name, args in h.events if name == 'setpos']
        assert positions == [[7, 3], [7+keep, 3]], positions
        colors = [args for name, args in h.events if name == 'ansidiftostring']
        expected_colors = list(range(height-keep+10, height+10)) if keep > 1 else []
        assert [a[1] for a in colors] == expected_colors
        outcomes.append(h.events)
    print('ANSISysOpChat: seven pane heights matched retained rows, attributes and cursor placement.')
    return outcomes


def lifecycle(compiled=False):
    h = Chat(compiled=compiled)
    state_handle, state = h.enter()
    assert ('fileexists', [b'BBS:Files:ANSIChat Backdrop #2', 0, 0]) in h.events
    caller_handle, sysop_handle = h.get(state+0x720), h.get(state+0x724)
    assert h.sizes[caller_handle] == 258*10
    assert h.sizes[sysop_handle] == 258*11
    rows = h.get(caller_handle)
    h.put(c.USER+0xa56, 14, 2)
    h.put(c.USER+0xa54, 2, 2)
    h.string(c.USER+0x83e, b'HELLO')
    h.event(6)
    assert h.pstring(rows+2) == b'HELLO'
    for n in range(10):
        h.string(rows+258*n+2, ('ROW-'+str(n+1)).encode())
    h.string(c.USER+0x83e, b'LAST')
    h.put(c.USER+0xa56, 23, 2)
    h.event(6)
    assert [h.pstring(rows+258*n+2) for n in range(5)] == [b'ROW-6', b'ROW-7', b'ROW-8', b'ROW-9', b'LAST']
    h.put(c.USER+0xaa7, 1, 1)
    h.event(11)
    assert h.get(state, 2) == 0 and h.keyproc == 0x62000
    assert ('slot0408', []) in h.events
    assert [name for name, _ in h.events].count('lockmodule') == 1
    assert [name for name, _ in h.events].count('unlockmodule') == 1
    h.event(10)
    # This records an original cleanup deficiency rather than endorsing it:
    # neither the exit nor disconnect routine releases the two pane buffers.
    assert h.disposed == [state_handle]
    h.event(2)
    assert h.resource_handles[b'PREF', 0] in h.released
    print('ANSISysOpChat: staged entry, caller lines, exit/hook restoration and shutdown passed.')
    print('Legacy limitation reproduced: disconnect disposes the outer state only, leaving both pane handles.')
    return h.events


def failures(compiled=False):
    h = Chat(signature=12,compiled=compiled)
    for message in (1, 5, 6, 8, 10, 11, 2):
        h.event(message)
    assert h.events == [] and h.get(h.private) == 0
    h = Chat(backdrop_exists=False,compiled=compiled)
    h.event(1)
    assert any(name == 'logerrorstring' and b'Unable to locate' in args[0] for name, args in h.events)
    h = Chat(compiled=compiled)
    h.event(1)
    h.fail_size = 0xa20
    h.event(8)
    assert h.get(h.private) == 0
    assert any(name == 'logerrorstring' and b'Error allocating userdata' in args[0] for name, args in h.events)
    h.events.clear()
    for message in (6, 10, 11):
        h.event(message)
    assert h.events == [] and h.keyproc == 0x62000
    print('ANSISysOpChat: incompatible host, missing backdrop and failed caller allocation passed.')
    h=Chat(compiled=compiled,missing_prefs=True)
    h.event(1)
    prefs_handle=h.resource_handles[b'PREF',0]
    assert bytes(h.cpu.mem_read(h.get(prefs_handle),16))==pack('>8h',2,1,80,11,14,1,80,11)
    assert prefs_handle in h.written
    h=Chat(compiled=compiled,missing_prefs=True)
    h.fail_size=272
    h.event(1)
    for message in (5,6,8,10,11,2):h.event(message)
    assert not h.events and not h.dialog_events
    print('ANSISysOpChat: fresh defaults and failed preference allocation passed.')


def preferences(compiled=False,move_prefs=False):
    h = Chat(compiled=compiled,move_prefs=move_prefs)
    h.event(1)
    h.event(5)
    h.event(5)
    assert h.dialog_events == ['create', 'show', 'select']
    prefs_handle = h.resource_handles[b'PREF', 0]
    prefs = h.get(prefs_handle)
    assert [h.fields[n] for n in range(2, 18, 2)] == [h.get(prefs+n, 2) for n in range(0, 16, 2)]
    assert h.fields[18] == h.pstring(prefs+16)
    geometry = [3, 2, 78, 9, 15, 2, 78, 8]
    for field, value in zip(range(2, 18, 2), geometry):
        h.fields[field] = value
    h.fields[18] = b':Files:New backdrop'
    # A Pascal string occupies a fixed-size field, but the archive writes only
    # its length byte and used characters. Poison stack locals to distinguish
    # a length-sized copy from copying uninitialized trailing bytes to disk.
    expected=bytearray(h.cpu.mem_read(h.get(prefs_handle),272))
    expected[:16]=pack('>8h',*geometry)
    text=h.fields[18]
    expected[16:17+len(text)]=bytes([len(text)])+text
    h.cpu.mem_write(c.STACK-8192,b'\xa5'*8192)
    # The archived compiler's dialog trampolines are supplied by its loader.
    # Enter their real bodies here; this does not test loader trampolines.
    h.routine(0xb9e, pack('>I', 0x65000))
    prefs = h.get(prefs_handle)
    assert bytes(h.cpu.mem_read(prefs,272))==expected, 'Saving preferences changed unused string bytes'
    assert [h.get(prefs+n, 2) for n in range(0, 16, 2)] == geometry
    assert h.pstring(prefs+16) == b':Files:New backdrop'
    assert prefs_handle in h.written
    assert h.events[-1][0] == 'bbsrmvedlog'
    h.routine(0xb4c, pack('>I', 0x65000))
    assert h.events[-1][0] == 'unlockmodule'
    assert h.dialog_events[-1] == 'dispose'
    h.event(5)
    assert h.dialog_events[-2:] == ['create', 'show']
    print('ANSISysOpChat: preference reuse, all eight geometry fields, backdrop save and disposal passed.')
    return h.events


class KeyboardChat(Chat):
    """Model the host context and prompt parser the real keyboard hook calls.

    The parser is deliberately controlled by the test: it can consume none,
    part or all of a sequence, echo text, or finish a line. The module's own
    buffering, prompt swapping and screen decisions execute as 68K code.
    """
    INPUT = 0x82000

    def __init__(self, **kwargs):
        super().__init__(**kwargs)
        self.cursor = (14, 1)
        self.color = 0
        self.mode_stack = []
        self.prompt_stack = []
        self.input_calls = []
        self.consume = None
        self.echo = b''
        self.complete_line = False
        self.window = 0x63000
        self.window_record = self.handle(bytes(300))
        self.put(self.get(self.window_record)+284,1,2)
        self.put(c.USER+0xe6a,self.window)
        self.put(c.USER+0xe6e,0x64000)
        self.put(c.MODULE+36,7,2)

    def user(self):
        table = self.get(self.get(c.GLOBALS+30))
        return self.get(self.get(table+4*(self.get(c.GLOBALS+172,2)-1)))

    def instruction(self,cpu,address,size,unused):
        if address != self.INPUT:
            return super().instruction(cpu,address,size,unused)
        sp = cpu.reg_read(c.SP)
        host,echo,consumed,count,keys = [self.get(sp+n) for n in (4,8,12,16,20)]
        assert host == c.GLOBALS
        sequence = bytes(cpu.mem_read(keys,self.get(count)))
        self.input_calls.append(sequence)
        self.put(consumed,len(sequence) if self.consume is None else self.consume)
        self.string(echo,self.echo)
        if self.complete_line:
            self.put(self.user()+0xaa6,0,1)
            self.string(self.user()+0x83e,b'finished')
            self.string(self.user()+0x93e,b'overflow')
            self.put(self.user()+0xa4e,17,2)
        cpu.reg_write(c.SP,sp+24)
        cpu.reg_write(c.PC,self.get(sp))

    def callback(self,slot):
        p = self.cpu.reg_read(c.SP)+4
        if slot == 0x2e0//4:
            self.mode_stack.append((bytes(self.cpu.mem_read(c.GLOBALS+166,8)),self.current_resource))
        if slot == 0x3b0//4:self.put(c.GLOBALS+172,self.get(p,2),2)
        user = self.user()
        if slot == 0x238//4:self.prompt_stack.append(bytes(self.cpu.mem_read(user+0x38c,1810)))
        if slot == 0x23c//4:self.cpu.mem_write(user+0x38c,self.prompt_stack.pop())
        if slot == 0x98//4:self.cursor=(self.get(p+2,2),self.get(p,2))
        if slot == 0x3f0//4:
            self.put(self.get(p+4),self.cursor[0],2)
            self.put(self.get(p),self.cursor[1],2)
        if slot == 0x7c//4:self.put(user+0xa40,self.INPUT)
        if slot == 0x74//4:self.cursor=(self.cursor[0]+self.get(p,2),1)
        if slot == 0x50//4:
            output=self.pstring(self.get(p+2))
            # Only printable echo is modelled as cursor movement. ANSI output
            # is still compared verbatim in the semantic event trace.
            if output and all(32 <= value < 127 for value in output) and output != b'<color>':
                self.cursor=(self.cursor[0],self.cursor[1]+len(output))
                self.string(user+6,(self.pstring(user+6)+output)[-255:])
        super().callback(slot)
        if slot == 0x350//4:self.put(self.cpu.reg_read(c.SP),self.color,2)
        if slot == 0x2e4//4:
            context,self.current_resource=self.mode_stack.pop()
            self.cpu.mem_write(c.GLOBALS+166,context)

    def trap(self,op):
        if op == 0xa917:
            sp=self.cpu.reg_read(c.SP)
            assert self.get(sp)==self.window
            self.put(sp+4,self.window_record)
            self.cpu.reg_write(c.SP,sp+4)
            return
        super().trap(op)

    def key(self,value):
        frame=pack('>IIHH',c.RETURN,self.window,0,value)
        self.cpu.mem_write(c.STACK-len(frame),frame)
        self.cpu.reg_write(c.SP,c.STACK-len(frame))
        self.cpu.emu_start(self.keyproc,c.RETURN,count=400000)
        assert self.cpu.reg_read(c.PC)==c.RETURN and self.cpu.reg_read(c.SP)==c.STACK
        assert self.cpu.reg_read(c.A5)==0x50000
        assert not self.mode_stack and not self.prompt_stack


def keyboard(compiled=False):
    outcomes=[]
    for prior_prompt,other_caller in ((0,False),(1,False),(0,True),(1,True)):
        for complete,bottom,echo in ((False,False,b''),(False,False,b'x'),(True,False,b''),(True,True,b'')):
            h=KeyboardChat(compiled=compiled)
            _,state=h.enter()
            line_data=h.get(h.get(state+0x724))
            for row in range(11):
                h.cpu.mem_write(line_data+row*258+3,b'\xcc'*255)
            if other_caller:
                other=h.reserve(4096)
                h.cpu.mem_write(other,bytes(4096))
                h.put(c.GLOBALS+30,h.handle(pack('>II',h.handle_at(c.USER),h.handle_at(other))))
                h.put(c.GLOBALS+172,2,2)
            h.put(c.USER+0xaa6,prior_prompt,1)
            h.put(c.USER+0xaa8,1,1)
            h.string(c.USER+6,b'caller text')
            h.put(state+6+0xa56-0x38c,12 if bottom else 2,2)
            h.put(state+6+0xa5a-0x38c,5,2)
            saved_prompt=bytes(h.cpu.mem_read(c.USER+0x38c,1810))
            # A different module is active when the window delivers a key.
            h.put(c.GLOBALS+166,7,2)
            h.current_resource=99
            context=bytes(h.cpu.mem_read(c.GLOBALS+166,8))
            h.events.clear()
            h.consume=0;h.key(27)
            assert h.get(state+0x71c)==1
            h.consume=1;h.key(ord('['))
            assert h.get(state+0x71c)==1 and h.get(state+0x728,1)==ord('[')
            h.consume=None;h.echo=echo;h.complete_line=complete;h.key(ord('A'))
            assert h.input_calls==[b'\x1b',b'\x1b[',b'[A']
            assert h.get(state+0x71c)==0
            assert h.pstring(c.USER+6)==b'caller text'
            assert bytes(h.cpu.mem_read(c.USER+0x38c,1810))==saved_prompt
            assert h.get(c.USER+0xaa6,1)==prior_prompt and h.get(c.USER+0xaa8,1)==1
            assert bytes(h.cpu.mem_read(c.GLOBALS+166,8))==context and h.current_resource==99
            sysop_lines=h.get(h.get(state+0x724))
            outcomes.append((h.events,bytes(h.cpu.mem_read(sysop_lines,258*11)),h.pstring(state+0x920),h.cursor))
    print(f'ANSISysOpChat: sixteen {"rebuilt" if compiled else "original"} keyboard cases passed (partial keys, echo, completion, scrolling, cross-caller host/prompt restoration).')
    return outcomes


if __name__ == '__main__':
    paths_and_spacing()
    scrolling()
    lifecycle()
    failures()
    preferences()
    keyboard()
    if '--compiled' in sys.argv:
        built=c.package(ROOT/'cross-build/out/ansisysopchat/ANSISysOpChat.bin')[1]
        assert {key:value.data for key,value in built.items() if key!=(b'XTRN',42)}=={key:value.data for key,value in RESOURCES.items() if key!=(b'XTRN',42)}
        paths_and_spacing(True)
        assert scrolling()==scrolling(True), 'Scroll output/state differs'
        assert lifecycle()==lifecycle(True), 'Lifecycle callback traces differ'
        failures(True)
        assert preferences()==preferences(True), 'Preference callback traces differ'
        assert preferences(move_prefs=True)==preferences(True,move_prefs=True), 'Moved preference resource behavior differs'
        assert keyboard()==keyboard(True), 'Keyboard traces/state differ'
        print('Original/rebuilt lifecycle, preferences and keyboard comparisons passed; non-code resources preserved.')
