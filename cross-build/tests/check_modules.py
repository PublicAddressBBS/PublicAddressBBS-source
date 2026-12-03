"""Shared 68K executor and SDK callback decoder for current module fixtures."""
from binascii import crc_hqx
from pathlib import Path
import re
from struct import pack, unpack, unpack_from
import sys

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
