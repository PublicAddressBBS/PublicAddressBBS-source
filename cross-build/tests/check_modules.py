"""Execute packaged 68K modules against a deterministic v0.9b9 host fixture."""
import argparse
from binascii import crc_hqx
from collections import Counter
from contextlib import redirect_stderr
from io import StringIO
from pathlib import Path
import re
import shutil
from struct import pack, unpack, unpack_from
import sys
import tempfile

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT/'cross-build/mpw'))
import build
from resources import apple_double_fork, read_fork
from unicorn import Uc, UC_ARCH_M68K, UC_MODE_BIG_ENDIAN, UC_HOOK_CODE, UcError
from unicorn.m68k_const import (UC_CPU_M68K_M68020, UC_M68K_REG_PC as PC,
                                UC_M68K_REG_A0 as A0, UC_M68K_REG_A1 as A1,
                                UC_M68K_REG_A5 as A5, UC_M68K_REG_A7 as SP,
                                UC_M68K_REG_D0 as D0)

CODE, CALLBACK, GLOBALS, USER, MODULE = 0x10000, 0x80000, 0x90000, 0xa0000, 0xb0000
STACK, RETURN = 0x3f0000, 0x3ff000


def package(path):
    b = path.read_bytes()
    assert b[65:73] == b'MODUPBAD' and b[83:87] == bytes(4)
    assert crc_hqx(b[:124], 0) == int.from_bytes(b[124:126], 'big')
    fork = read_fork(b[128:128 + int.from_bytes(b[87:91], 'big')])
    return b[2:2 + b[1]].decode('mac_roman'), fork


def specifications():
    source = (ROOT/'modules/original/Module Headers.p').read_bytes().decode('mac_roman').replace('\r', '\n')
    header = (build.SOURCES/'BBSHeaders.pas').read_text('utf8')
    def tokens(s):
        return re.sub(r'\s+', '', re.sub(r'\{[^}]*\}', '', s)).lower()
    # Only the host unit import and spelling of character literals differ.
    assert tokens(source.replace('char($', 'chr($')) == tokens(header.replace('uses ClassicSDK;', ''))
    clean = re.sub(r'\{[^}]*\}', '', source)
    offsets = {k.lower(): int(v, 16) for k, v in re.findall(r'(\w+)\s*=\s*\$([\dA-F]+);', clean, re.I)}
    signatures = {}
    calls = re.findall(r'(procedure|function)\s+(\w+)\s*\(([^)]+)\)(?::\s*(\w+))?;\s*inline\s*([^;]+);', clean, re.I)
    assert len(calls) == 269
    for _, name, params, result, inline in calls[:calls.index(next(c for c in calls if c[1] == 'IsMacBinary'))]:
        slot = 0 if '$2050' in inline else offsets[inline.split(',')[2].strip().lower()] // 4
        args = []
        for group in params.split(';')[:-1]:
            names, typ = group.strip().lower().split(':')
            typ = typ.strip().removeprefix('univ ')
            for _ in names.split(','):
                args.append('pointer' if names.startswith('var ') else typ)
        signatures[slot] = name.lower(), args, result.lower()
    return signatures, calls, offsets


class Host:
    def __init__(self, code, resources, specs, layout=None):
        self.cpu = Uc(UC_ARCH_M68K, UC_MODE_BIG_ENDIAN)
        self.cpu.ctl_set_cpu_model(UC_CPU_M68K_M68020)
        self.cpu.mem_map(0, 0x400000)
        self.cpu.mem_write(CODE, code)
        self.cpu.reg_write(A5, 0x50000)
        self.code_size = len(code)
        self.address = CODE
        self.next = 0x100000
        self.sizes = {}
        self.events = []
        self.specs = specs
        self.resources = resources
        self.resource_handles = {}
        self.layout = layout
        self.cpu.hook_add(UC_HOOK_CODE, self.instruction)
        if layout:
            self.put(GLOBALS, 12, 2)
            for field, value in ((1, self.handle(pack('>I', self.handle_at(USER)))),
                                 (5, self.handle(pack('>I', self.handle_at(MODULE)))),
                                 (6, self.handle(bytes(2048))),
                                 (19, self.handle(bytes(64)))):
                self.put(GLOBALS + layout[field], value)
            self.put(GLOBALS + layout[3], 1, 2)
            self.put(GLOBALS + layout[4], 1, 2)
            self.put(GLOBALS + layout[7], 1, 2)
            self.privates = self.reserve(16)
            self.put(USER + layout[8], self.handle_at(self.privates))
            self.put(USER + layout[9], 1, 1)
            self.put(USER + layout[10], 80, 2)
            self.put(USER + layout[23], 24, 2)
            self.put(USER + layout[22], 1)
            self.string(USER + layout[21], b'Tester')
            self.string(MODULE + layout[12], b'Test')
            self.put(MODULE + layout[20], self.handle(bytes(64)))
            for slot in specs:
                self.put(GLOBALS + layout[0] + 4 * slot, CALLBACK + slot * 2)
        self.put(0x16a, 100)
        self.put(0x20c, 3000000000)

    def put(self, address, value, size=4):
        self.cpu.mem_write(address, (value % (1 << (8*size))).to_bytes(size, 'big'))

    def get(self, address, size=4):
        return int.from_bytes(self.cpu.mem_read(address, size), 'big')

    def reserve(self, size):
        p = self.next
        self.next += (max(size, 16) + 15) & ~15
        if self.next > STACK - 0x10000:
            raise ValueError(f"Fixture heap exhausted requesting {size} bytes")
        return p

    def handle_at(self, data):
        h = self.reserve(4)
        self.put(h, data)
        return h

    def handle(self, data):
        p = self.reserve(len(data))
        if data:
            self.cpu.mem_write(p, bytes(data))
        h = self.handle_at(p)
        self.sizes[h] = len(data)
        return h

    def string(self, address, data):
        self.cpu.mem_write(address, bytes([len(data)]) + data)

    def pstring(self, address):
        return bytes(self.cpu.mem_read(address + 1, self.get(address, 1)))

    def instruction(self, cpu, address, size, _):
        if CALLBACK <= address < CALLBACK + 1024:
            self.callback((address - CALLBACK) // 2)
            return
        op = self.get(address, 2)
        if op >> 12 == 0xa:
            self.trap(op)
            cpu.reg_write(PC, address + 2)

    def callback(self, slot):
        name, types, result = self.specs[slot]
        sp = self.cpu.reg_read(SP)
        pos = sp + 4
        args = []
        for typ in reversed(types):
            small = typ in ('integer','oserr','boolean','byte','char','wraptype','ansichar','mytimerec','traptype')
            width = 2 if small else 4
            raw = self.get(pos, width)
            args.insert(0, self.pstring(raw) if typ == 'string' else raw)
            pos += width
        # Compare pointer presence and semantic values across different stack
        # frames. SEND messages carry a pointer to a sized packet as a long.
        scalars = {'integer','oserr','ostype','restype','ansichar','mytimerec','byte','longint'}
        observed = []
        for typ, value in zip(types, args):
            if typ == 'string' or typ in scalars:
                observed.append(value)
            elif typ in ('boolean','char','wraptype','traptype'):
                observed.append(value >> 8)
            else:
                observed.append(bool(value))
        if name == 'sendtomodule' and args[0] == int.from_bytes(b'SEND','big') and args[1]:
            observed[1] = bytes(self.cpu.mem_read(args[1], args[2]))
        self.events.append((name, observed))
        if name == 'loadconf':
            self.put(args[-1], self.handle(bytes(512)))
        if name in ('getsecurity',):
            answer = self.handle(bytes(1024))
        else:
            answer = 0
        if result:
            width = 2 if result in ('integer','oserr','boolean','byte','ansichar') else 4
            self.put(pos, answer, width)
        self.cpu.reg_write(SP, pos)
        self.cpu.reg_write(PC, self.get(sp))

    def trap(self, op):
        cpu = self.cpu
        sp, a0, d0 = cpu.reg_read(SP), cpu.reg_read(A0), cpu.reg_read(D0)
        if op in (0xa0bd, 0xa029, 0xa02a, 0xa064, 0xa04a, 0xa049, 0xa023, 0xa01f):
            return
        if (op & 0xf0ff) in (0xa022, 0xa01e):
            val = self.handle(bytes(d0)) if op & 255 == 0x22 else self.reserve(d0)
            cpu.reg_write(A0, val)
            cpu.reg_write(D0, 0)
        elif op == 0xa025:
            cpu.reg_write(D0, self.sizes.get(a0, 0))
        elif op == 0xa024:
            old_size = self.sizes.get(a0, 0)
            data = bytes(cpu.mem_read(self.get(a0), min(old_size,d0))) if old_size and d0 else b''
            p = self.reserve(d0)
            if data: cpu.mem_write(p, data)
            self.put(a0, p)
            self.sizes[a0] = d0
            cpu.reg_write(D0, 0)
        elif op in (0xa02e,0xa22e):
            if d0: cpu.mem_write(cpu.reg_read(A1),bytes(cpu.mem_read(a0,d0)))
            cpu.reg_write(D0, 0)
        elif op in (0xa9a0,0xa81f):  # GetResource, Get1Resource
            key = bytes(cpu.mem_read(sp+2,4)), int.from_bytes(cpu.mem_read(sp,2),'big',signed=True)
            if key in self.resources and key not in self.resource_handles:
                self.resource_handles[key] = self.handle(self.resources[key].data)
            self.put(sp+6,self.resource_handles.get(key,0))
            cpu.reg_write(SP,sp+6)
        elif op in (0xa9a3, 0xa9aa, 0xa9b0):  # release, mark changed, write
            cpu.reg_write(SP,sp+4)
        elif op == 0xa950:  # CountMItems on the fixture's empty menu
            self.put(sp+4,0,2)
            cpu.reg_write(SP,sp+4)
        elif op == 0xa9ee and self.get(sp,2) == 0:  # NumToString
            signed = d0 if d0 < 0x80000000 else d0 - 0x100000000
            self.string(a0,str(signed).encode())
            cpu.reg_write(SP,sp+2)
        elif op == 0xa9ed and self.get(sp,2) in (0,2):  # fixed date/time for this fixture
            self.string(self.get(sp+2), b'1/1/00' if self.get(sp,2)==0 else b'12:00')
            cpu.reg_write(SP,sp+12)
        elif op == 0xa9ad:  # AddResource
            h = self.get(sp+10)
            key = bytes(cpu.mem_read(sp+6,4)), self.get(sp+4,2)
            self.resource_handles[key] = h
            cpu.reg_write(SP,sp+14)
        elif op == 0xa975:  # TickCount
            self.put(sp,100)
        elif op == 0xa039:  # ReadDateTime
            self.put(a0,3000000000)
            cpu.reg_write(D0,0)
        else:
            raise RuntimeError(f"Unhandled Toolbox trap {op:04x} at {cpu.reg_read(PC):x}")

    def move_resource(self):
        moved = 0x30000
        self.cpu.mem_write(moved, bytes(self.cpu.mem_read(self.address, self.code_size)))
        self.cpu.mem_write(self.address, bytes(self.code_size))
        self.address = moved

    def invoke(self, message=0):
        if self.layout: self.put(GLOBALS+self.layout[2],message,2)
        self.put(STACK-8,RETURN)
        self.put(STACK-4,GLOBALS)
        self.cpu.reg_write(SP,STACK-8)
        self.cpu.emu_start(self.address, RETURN, timeout=4_000_000, count=400000)
        if self.cpu.reg_read(PC)!=RETURN or self.cpu.reg_read(SP)!=STACK or self.cpu.reg_read(A5)!=0x50000:
            raise AssertionError("Entry failed to return with the host's stack and A5 intact")


class ShowTextDialog(Host):
    """Drive the actual preferences close and disposal callbacks with new filenames."""
    dialog = 0x65000
    sentinel = bytes.fromhex('dcba') * 16

    def __init__(self, *args):
        self.guards = []
        super().__init__(*args)

    def reserve(self, size):
        address = super().reserve(size)
        self.next += len(self.sentinel)
        self.cpu.mem_write(address + size, self.sentinel)
        self.guards.append(address + size)
        return address

    def trap(self, op):
        sp = self.cpu.reg_read(SP)
        if op == 0xa97c:  # GetNewDialog
            self.put(sp + 10, self.dialog)
            self.cpu.reg_write(SP, sp + 10)
        elif op in (0xa91a, 0xa900):  # SetWTitle, GetFNum
            if op == 0xa900:
                self.put(self.get(sp), 3, 2)
            self.cpu.reg_write(SP, sp + 8)
        elif op in (0xa91f, 0xa915, 0xa983):  # SelectWindow, ShowWindow, DisposeDialog
            self.cpu.reg_write(SP, sp + 4)
        else:
            super().trap(op)

    def callback(self, slot):
        name = self.specs[slot][0]
        args = self.cpu.reg_read(SP) + 4
        if name == 'bbsdialog':
            self.close = self.get(args + 6)
            self.dispose = self.get(args + 2)
        elif name == 'geteb':
            field = self.get(args + 4, 2)
            self.string(self.get(args), {3: b'New File', 4: b'New ANSI File'}[field])
        super().callback(slot)

    def verify(self):
        self.invoke(1)
        self.invoke(5)
        for address in (self.close, self.dispose):
            self.put(STACK - 8, RETURN)
            self.put(STACK - 4, self.dialog)
            self.cpu.reg_write(SP, STACK - 8)
            self.cpu.emu_start(address, RETURN, count=20000)
            assert self.cpu.reg_read(PC) == RETURN and self.cpu.reg_read(SP) == STACK
            assert self.cpu.reg_read(A5) == 0x50000
        for index, expected in enumerate((b'New File', b'New ANSI File')):
            ptr = self.get(self.resource_handles[b'STR ', index])
            assert self.pstring(ptr) == expected
        for address in self.guards:
            assert bytes(self.cpu.mem_read(address, len(self.sentinel))) == self.sentinel, (
                f"ShowText wrote beyond its allocation at {address:#x}")


def compile_probe(name, source, toolchain):
    with tempfile.TemporaryDirectory() as temp:
        directory = Path(temp)
        previous = build.SOURCES
        try:
            for p in [*previous.glob('*.pas'), *previous.glob('*.inc')]:
                shutil.copyfile(p, directory / p.name)
            (directory / (name + '.p')).write_text(source, 'utf8')
            build.SOURCES = directory
            build.build(name, name, directory / 'out', toolchain)
        finally:
            build.SOURCES = previous
        _, fork = package(directory / 'out' / (name + '.bin'))
        return fork[b'XTRN', 42].data


def verify_callback_code(calls, offsets, toolchain):
    """Compile one use of every API, including the alternate protocol table."""
    variables = set()
    statements = []
    expected = Counter()
    for _, name, params, result, inline in calls:
        arguments = []
        for group in params.split(';'):
            names, decl = group.split(':')
            typ = decl.strip().lower().removeprefix('univ ')
            if typ == 'procarray':
                arguments.append('g^.Procs')
                continue
            variables.add(typ)
            arguments.extend(['v' + typ] * len(names.split(',')))
        call = name + '(' + ', '.join(arguments) + ')'
        if result:
            variables.add(result.lower())
            call = 'v' + result.lower() + ' := ' + call
        statements.append(call + ';')
        words = [w.strip().lower() for w in inline.split(',')]
        slots = [int(w[1:], 16) if w.startswith('$') else offsets[w] for w in words]
        expected[b''.join(pack('>H', w) for w in slots)] += 1
    source = '\n'.join(['unit CallProbe;', 'interface', 'uses ClassicSDK, BBSHeaders;',
                        'procedure MAIN(g: AllGlobalsPtr);', 'implementation', 'var',
                        *(f'  v{typ}: {typ};' for typ in sorted(variables)),
                        'procedure MAIN(g: AllGlobalsPtr);', 'begin', *statements, 'end;', 'end.'])
    code = compile_probe('CallProbe', source, toolchain)
    for opcodes, count in expected.items():
        actual = code.count(opcodes)
        assert actual == count, (opcodes.hex(), count, actual)
    print(f"Verified compiled dispatch instructions for {len(calls)} original callbacks")


def layout_probe(toolchain):
    source = Path(__file__).with_name('LayoutProbe.p').read_text('utf8')
    code = compile_probe('LayoutProbe', source, toolchain)
    host = Host(code, {}, {})
    host.invoke()
    values = unpack('>24I',host.cpu.mem_read(GLOBALS,24*4))
    assert values[:4] == (270,28,148,168) and values[11] == 2940, values
    assert values[13:19] == (554,2,6,128,36,18), values
    mask = bytes(host.cpu.mem_read(GLOBALS + 24*4 + 18, 4))
    color = bytes(host.cpu.mem_read(GLOBALS + 33*4, 2))
    assert mask == b'\x20\0\0\0', mask.hex()
    assert color == b'\x02\x81', color.hex()
    # Toolbox invokes an installed procedure later, with the host's A5.
    # An incorrect near-code address for ListClickLoop crashed the OS 9 BBS.
    for move in (False, True):
        if move:
            host.move_resource()
            host.invoke()
        callback = host.get(GLOBALS + 36*4)
        assert host.address <= callback < host.address + host.code_size
        host.put(GLOBALS + 38*4, 0)
        host.put(STACK - 4, RETURN)
        host.cpu.reg_write(SP, STACK - 4)
        host.cpu.emu_start(callback, RETURN, count=1000)
        assert host.get(GLOBALS + 38*4) == 0x50414242
        assert host.cpu.reg_read(SP) == STACK and host.cpu.reg_read(A5) == 0x50000
    return values


def verify_record_sizes(toolchain):
    header = (build.ORIGINAL/'Module Headers.p').read_bytes().decode('mac_roman').replace('\r', '\n')
    expected = {}
    for record in re.finditer(r'^\s*(\w+)\s*=\s*(?:packed\s+)?record\b', header, re.I | re.M):
        end = re.search(r'^\s*end;([^\n]*)', header[record.end():], re.I | re.M)
        size = re.fullmatch(r'\s*\{(\d+) bytes\}\s*', end[1])
        if size:
            expected[record[1]] = int(size[1])
    assert len(expected) == 41
    # These five prose comments predate the actual fields in the kit.
    # Independently checked against the original C structs with 68K GCC.
    # The Pascal SystemPrefsRec adds four trailing booleans to C's 222 bytes.
    expected.update(NetLinkRec=50, SearchUserRec=104, ConfRec=152, TransRec=88, SystemPrefsRec=226)
    assignments = [f'  p(g)^[{i}] := SizeOf({name});' for i, name in enumerate(expected)]
    source = '\n'.join(['unit Sizes; interface uses ClassicSDK, BBSHeaders;',
                        'procedure MAIN(g: AllGlobalsPtr); implementation',
                        'type result = array[0..63] of longint; p = ^result;',
                        'procedure MAIN(g: AllGlobalsPtr); begin', *assignments, 'end; end.'])
    cpu = Host(compile_probe('Sizes', source, toolchain), {}, {})
    cpu.invoke()
    for i, (name, size) in enumerate(expected.items()):
        actual = cpu.get(GLOBALS + i*4)
        assert actual == size, (name, size, actual)
    print(f"Verified the sizes of {len(expected)} records")


def verify_shared_unit(toolchain):
    """Exercise a new source, shared implementation, diagnostic and atomic output."""
    with tempfile.TemporaryDirectory() as temp:
        directory = Path(temp)
        previous = build.SOURCES
        try:
            for p in [*previous.glob('*.pas'), *previous.glob('*.inc')]:
                shutil.copyfile(p, directory / p.name)
            build.SOURCES = directory
            (directory / 'NewHelper.pas').write_text(
                "unit NewHelper; interface uses ClassicSDK, BBSHeaders;\n"
                "procedure Greet(g: AllGlobalsPtr); implementation\n"
                "procedure Greet(g: AllGlobalsPtr); begin SendANSIString('hello',true,g^.Procs); end; end.\n")
            source = directory / 'Proof.p'
            text = ("unit PAProof;\n{PA events: XInitialize, XUserActive, XDisconnect}\n"
                    "interface uses ClassicSDK, BBSHeaders, NewHelper;\n"
                    "procedure MAIN(g: AllGlobalsPtr); implementation\n"
                    "procedure MAIN(g: AllGlobalsPtr); begin Greet(g); end; end.\n")
            source.write_text(text)
            output = directory / 'out'
            build.build('Proof', None, output, toolchain)
            binary = output / 'Proof.bin'
            good = binary.read_bytes()
            _, resources = package(binary)
            assert resources[b'XINF', 0].data[18:22] == bytes.fromhex('21020000')
            source.write_text(text.replace('begin Greet(g);', 'begin InvalidProcedure(g);'))
            log = StringIO()
            try:
                with redirect_stderr(log):
                    build.build('Proof', None, output, toolchain)
            except RuntimeError:
                assert f"{source.resolve()}(5): error:" in log.getvalue(), log.getvalue()
                assert 'Identifier not declared' in log.getvalue()
            else:
                raise AssertionError("Invalid Pascal compiled successfully")
            assert binary.read_bytes() == good
        finally:
            build.SOURCES = previous
    print("New shared unit, source-defined events and failed-build recovery OK")


def main():
    parser=argparse.ArgumentParser()
    parser.add_argument('toolchain',type=Path)
    parser.add_argument('--staging',type=Path,default=ROOT/'cross-build/out/staging')
    parser.add_argument('--stock',type=Path,help='Recovered v0.9b9 Modules directory for differential execution')
    args=parser.parse_args()
    specs, calls, offsets = specifications()
    verify_callback_code(calls, offsets, args.toolchain)
    layout=layout_probe(args.toolchain)
    verify_record_sizes(args.toolchain)
    verify_shared_unit(args.toolchain)
    failures=[]
    sources = sorted(p for p in build.SOURCES.glob('*.p')
                     if '{PA host: v1.0b4d6}' not in p.read_text('utf8'))
    recovered = {build.companion(s.stem) for s in sources} - {None}
    archived = set(build.ORIGINAL.glob('*.\u03c0.rsrc.rsrc'))
    assert len(recovered) == 28 and recovered == archived, archived - recovered
    for src in sources:
        text=src.read_text('utf8')
        name=re.search(r'^\{PA filename: (.+)\}$',text,re.M)
        name=name[1] if name else src.stem
        actual, resources=package(args.staging/(name+'.bin'))
        assert actual == name
        original=build.companion(src.stem)
        if original:
            stock=read_fork(apple_double_fork(original.read_bytes()))
            assert {k:v for k,v in resources.items() if k!=(b'XTRN',42)}==stock, name
        host=Host(resources[b'XTRN',42].data,resources,specs,layout)
        if src.stem == 'ShowFile':
            ShowTextDialog(resources[b'XTRN',42].data, resources, specs, layout).verify()
        reference = None
        if args.stock and original:
            stock = read_fork(apple_double_fork((args.stock/(name+'.rsrc')).read_bytes()))
            reference = Host(stock[b'XTRN',42].data,stock,specs,layout)
            if src.stem == 'ShowFile':
                ShowTextDialog(stock[b'XTRN',42].data, stock, specs, layout).verify()
        try:
            for step, message in enumerate((1,8,6,6,10,2)):
                if step == 3:
                    host.move_resource()
                host.invoke(message)
                if reference:
                    reference.invoke(message)
                    assert reference.events == host.events, f"Stock callback trace differs on event {message}"
            print(name, 'OK', len(host.events), 'BBS callbacks')
        except (UcError,RuntimeError,AssertionError,ValueError) as error:
            failures.append(name)
            print(name,'FAIL',message,error,hex(host.cpu.reg_read(PC)),[e[0] for e in host.events[-3:]])
    if failures: raise SystemExit(f"{len(failures)} modules failed their runtime fixture")


if __name__ == '__main__':
    main()
