"""Run the WelcomeText executable against a changing HFS catalog and two callers.

Uses the WelcomeText MacBinary emitted by the normal build. The original
v1.0b4d6 XTRN supplies the reference for sites with only an unnumbered file.
"""
import argparse
from pathlib import Path
from struct import pack
import sys

ROOT = Path(__file__).resolve().parents[2]
sys.path[:0] = [str(ROOT / 'cross-build/out/test-deps'), str(Path(__file__).parent)]
import check_modules as c
from resources import Resource
from unicorn.m68k_const import UC_M68K_REG_A2 as A2


ANSI = b'ANSI Welcome'
TEXT = b'ASCII Welcome'
APP = b'Disk:BBS:'
FILES = APP + b'Files:'
SECOND = b'Art:Screens:'
CURRENT = b'Disk:Working:'
DIRS = {FILES: (7, 120), SECOND: (8, 941), CURRENT: (7, 525)}
SPECS = c.specifications()[0]
SOURCE_TREE = ROOT / 'extracted/PA-BBSv1.0b4d6'


def archived(name):
    source = next(SOURCE_TREE.rglob(name + '.rsrc'))
    return c.read_fork(c.apple_double_fork(source.read_bytes()))


class WelcomeHost(c.Host):
    def __init__(self, resources, host_code):
        super().__init__(resources[b'XTRN', 42].data, resources.copy(), SPECS)
        self.users = [self.reserve(4096), self.reserve(4096)]
        self.user_handles = [self.handle_at(u) for u in self.users]
        self.put(c.GLOBALS, 0x0100B002)
        self.put(c.GLOBALS + 28, len(self.users), 2)
        self.put(c.GLOBALS + 30, self.handle(b''.join(pack('>I', h) for h in self.user_handles)))
        self.put(c.GLOBALS + 76, 7, 2)
        self.put(c.GLOBALS + 80, DIRS[FILES][1])
        self.put(c.GLOBALS + 100, 74)
        self.put(c.GLOBALS + 166, 1, 2)
        for slot in SPECS:
            self.put(c.GLOBALS + 274 + slot * 4, c.CALLBACK + slot * 2)
        # Invoke CODE1's actual RandomNumber callback and arithmetic helpers.
        # Only QuickDraw's final entropy word is supplied by the test.
        self.put(c.GLOBALS + 274 + 0xb4, 0x19b32)
        for start, end in ((0x56c, 0x5e0), (0x19b32, 0x19b74),
                           (0x5439e, 0x543a6), (0x6b61c, 0x6b638)):
            self.cpu.mem_write(start, host_code[start:end])
        self.catalog = {location: [] for location in DIRS.values()}
        self.listed = []
        self.draws = []
        self.error_at = None
        self.lookup_error = None
        self.probes = 0
        self.open_ok = True
        self.move_caller = False
        self.event(1)  # XInitialize

    def preferences(self, ascii_path, ansi_path):
        for i, path in enumerate((ascii_path, ansi_path)):
            key = b'STR ', i
            self.resource_handles.pop(key, None)
            self.resources[key] = Resource(*key, bytes([len(path)]) + path)

    def event(self, which):
        self.put(c.GLOBALS + 152, which, 2)
        self.invoke()

    def call(self, user, ansi):
        self.events.clear()
        self.listed.clear()
        self.put(c.GLOBALS + 172, user, 2)
        self.put(self.users[user - 1] + 523, int(ansi), 1)
        self.event(6)  # XUserActive
        names = [name for name, _ in self.events]
        assert names.count('popmodule') == 1 and names[-1] == 'popmodule', names
        assert len(self.listed) <= 1, self.listed
        return self.listed[0] if self.listed else None

    def callback(self, slot):
        name = SPECS[slot][0]
        sp = self.cpu.reg_read(c.SP)
        if name == 'pathnamefromdirid':
            assert self.get(sp + 8, 2) == 7 and self.get(sp + 10) == 74
            self.string(self.get(sp + 4), APP)
        elif name == 'listtextfile':
            path = self.pstring(self.get(sp + 12))
            vol, parent = self.get(sp + 10, 2), self.get(sp + 6)
            if b':' not in path and (vol, parent) in DIRS.values():
                path = next(prefix for prefix, ids in DIRS.items() if ids == (vol, parent)) + path
            assert self.get(sp + 4, 1) == 0
            self.listed.append(path)
            entry = self.get(c.GLOBALS + 172, 2) - 1
            u = self.users[entry]
            if self.open_ok:
                # These byte writes belong to CODE1's asynchronous listing,
                # after its open/read succeeds ($1A02E, $1A034, $1A094).
                self.put(u + 2772, 1, 1)
                self.put(u + 2771, self.get(u + 528, 1), 1)
                self.put(u + 2728, 1, 1)
            if self.move_caller:
                moved = self.reserve(4096)
                self.cpu.mem_write(moved, bytes(self.cpu.mem_read(u, 4096)))
                self.put(self.user_handles[entry], moved)
                self.users[entry] = moved
                self.put(c.GLOBALS + 172, 2 if entry == 0 else 1, 2)
                self.put(u + 2771, 0xff, 1)
        super().callback(slot)

    def make_spec(self, sp):
        # FSMakeFSSpec returns the resolved parent/name even for fnfErr when
        # only the final component is missing. A missing directory is dirNFErr.
        assert self.cpu.reg_read(c.D0) & 65535 == 1
        spec = self.get(sp)
        path = self.pstring(self.get(sp + 4))
        vol, parent = self.get(sp + 12, 2), self.get(sp + 8)
        if b':' in path:
            prefix, _, leaf = path.rpartition(b':')
            location = DIRS.get(prefix + b':')
        else:
            location = DIRS[CURRENT] if (vol, parent) == (0, 0) else (vol, parent)
            leaf = path
        status = self.lookup_error
        if status is None:
            if location not in self.catalog:
                status = -120  # dirNFErr
            else:
                self.put(spec, location[0], 2)
                self.put(spec + 2, location[1])
                self.string(spec + 6, leaf)
                found = any(n.lower() == leaf.lower() for n, _ in self.catalog[location])
                status = 0 if found else -43
        self.put(sp + 14, status, 2)
        self.cpu.reg_write(c.SP, sp + 14)

    def catalog_info(self):
        assert self.cpu.reg_read(c.D0) & 65535 == 9  # synchronous PBGetCatInfo
        pb = self.cpu.reg_read(c.A0)
        index = self.get(pb + 28, 2)
        location = self.get(pb + 22, 2), self.get(pb + 48)
        rows = self.catalog.get(location, ())
        self.probes += 1
        if self.error_at == index:
            status = -36  # ioErr
        elif 1 <= index <= len(rows):
            name, kind = rows[index - 1]
            self.string(self.get(pb + 18), name)
            self.put(pb + 30, 0x10 if kind == 'dir' else 0, 1)
            self.put(pb + 40, 0x8000 if kind == 'alias' else 0, 2)
            # HFileInfo returns the file number in the input directory's slot.
            # The next indexed call must restore the parent in the PB.
            self.put(pb + 48, 5000 + index)
            status = 0
        else:
            status = -43  # end of directory
        self.put(pb + 16, status, 2)
        self.cpu.reg_write(c.D0, status & 0xffffffff)

    def trap(self, op):
        sp = self.cpu.reg_read(c.SP)
        if op == 0xaa52:
            self.make_spec(sp)
        elif op == 0xa260:
            self.catalog_info()
        elif op == 0xa858:  # BitAnd on the catalog/Finder flags
            self.put(sp + 8, self.get(sp) & self.get(sp + 4))
            self.cpu.reg_write(c.SP, sp + 8)
        elif op == 0xa861:  # QuickDraw Random returns a signed word on the Pascal stack
            assert self.draws, 'Unexpected random draw'
            self.put(sp, self.draws.pop(0), 2)
        elif op == 0xa03c:  # EqualString(case sensitive = false, diacritic sensitive = true)
            sizes = self.cpu.reg_read(c.D0)
            a = bytes(self.cpu.mem_read(self.cpu.reg_read(c.A0), sizes >> 16))
            b = bytes(self.cpu.mem_read(self.cpu.reg_read(c.A1), sizes & 65535))
            different = a.decode('mac_roman').lower() != b.decode('mac_roman').lower()
            self.cpu.reg_write(c.D0, int(different))
        else:
            super().trap(op)

    def will_page(self, caller):
        # Run the real list consumer's decision after the module returned.
        self.cpu.reg_write(A2, self.users[caller - 1])
        self.cpu.emu_start(0x5439e, c.RETURN, count=2)
        dest = self.cpu.reg_read(c.PC)
        assert dest in (0x543a6, 0x544fe)
        return dest == 0x543a6


def check_numbered(h):
    h.preferences(b':Files:' + TEXT, b':Files:' + ANSI)
    ansi_files = [ANSI + b' 2', b'ansi welcome 15', ANSI + b' 9999999999']
    text_files = [TEXT + b' 1', TEXT + b' 007', TEXT + b' 22']
    # fnfErr for the missing unnumbered files still supplies valid parent IDs.
    h.catalog[DIRS[FILES]] = [
        (ANSI + b' 3', 'dir'), (TEXT + b' 5', 'alias'), (ANSI + b' 0', 'file'),
        (ANSI + b' 1.txt', 'file'), (TEXT + b' -3', 'file'), (ANSI + b'  2', 'file'),
        (b'\xe7NSI Welcome 7', 'file'),  # accented first letter, different on HFS
        (TEXT + b' 000', 'file'), (ANSI + b' 7 copy', 'file'),
    ]
    for a, t in zip(ansi_files, text_files):
        h.catalog[DIRS[FILES]].extend(((a, 'file'), (t, 'file')))
    # RandomNumber(2,1), RandomNumber(3,1) run for each caller. Use the
    # three deterministic choices to force every eligible ID on both routes.
    for i, draws in enumerate(([1, 1], [0, 1], [-1, 0])):
        for entry, ansi, expected in ((1, False, text_files[i]), (2, True, ansi_files[i])):
            h.draws = list(draws)
            assert h.call(entry, ansi) == FILES + expected
            assert not h.draws

    h.catalog[DIRS[FILES]] = [(text_files[1], 'file')]
    assert h.call(2, True) == FILES + ANSI  # a populated ASCII set is independent
    assert h.call(1, False) == FILES + text_files[1]
    h.preferences(b':Files:' + TEXT, b'')
    assert h.call(2, True) == FILES + text_files[1]  # configured ASCII substitute

    for path, location in ((b'Greeting', CURRENT), (SECOND + b'Greeting', SECOND)):
        h.preferences(path, path)
        h.catalog[DIRS[location]] = [(b'Greeting 14', 'file'), (b'Greeting', 'file')]
        assert h.call(1, False) == location + b'Greeting 14'
        # A catalog error after a candidate must not publish a partial set.
        h.error_at = 2
        assert h.call(1, False) == path
        h.error_at = None
        h.lookup_error = -120
        assert h.call(2, True) == path
        h.lookup_error = None

    # HFS may supply an absolute path near the 255-byte Pascal limit.
    # Passing a selected leaf with its resolved parent avoids truncating it.
    prefix = b'Disk:' + (b'LongFolderName:' * 16)
    base = b'Greeting'
    assert len(prefix + base) <= 255 < len(prefix + base + b' 17')
    DIRS[prefix] = 7, 702
    try:
        h.catalog[DIRS[prefix]] = [(base + b' 17', 'file')]
        h.preferences(prefix + base, prefix + base)
        assert h.call(1, False) == prefix + base + b' 17'
    finally:
        del DIRS[prefix]


def check_paging(h):
    h.preferences(b':Files:' + TEXT, b':Files:' + ANSI)
    for caller in h.users:
        h.put(caller + 528, 1, 1)  # the user's persistent pause preference
        h.put(caller + 2771, 1, 1)
    h.catalog[DIRS[FILES]] = [(ANSI + b' 1', 'file')]
    h.move_caller = True
    assert h.call(1, True) == FILES + ANSI + b' 1'
    assert not h.will_page(1) and h.will_page(2)
    h.move_caller = False
    assert h.get(h.users[0] + 528, 1) == h.get(h.users[0] + 2772, 1) == 1
    # A fallback on the same caller must resume the user's normal paging.
    assert h.call(1, False) == FILES + TEXT
    assert h.will_page(1)
    h.open_ok = False
    h.put(h.users[0] + 2728, 3, 1)  # None: a failed open scheduled no listing
    assert h.call(1, True) == FILES + ANSI + b' 1'
    assert h.will_page(1)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('compiled', nargs='?', type=Path,
                        default=ROOT / 'cross-build/out/welcometext/WelcomeText.bin')
    args = parser.parse_args()
    actual = c.package(args.compiled)[1]
    stock = archived('WelcomeText')
    host_code = archived('Public Address (FAT)')[b'CODE', 1].data
    original, rebuilt = WelcomeHost(stock, host_code), WelcomeHost(actual, host_code)
    # With no matching siblings, the original and the rebuilt must present the
    # same selected file, including empty ANSI and configured cross-volume paths.
    fallbacks = (
        (b':Files:' + TEXT, b':Files:' + ANSI),
        (SECOND + TEXT, SECOND + ANSI),
        (TEXT, ANSI),
        (b':Files:' + TEXT, b''),
        (b'', b':Files:Missing'),
        (b'', b''),
    )
    for text_path, ansi_path in fallbacks:
        for h in (original, rebuilt):
            h.preferences(text_path, ansi_path)
        for caller, ansi in ((1, False), (2, True)):
            assert rebuilt.call(caller, ansi) == original.call(caller, ansi)
    print('PASS original and rebuilt WelcomeText fallback routing on twelve caller/pref combinations')
    check_numbered(rebuilt)
    print('PASS both callers select all three numbered screens; sparse, invalid, mixed-case, '
          'cross-volume, long and bare paths, absent defaults, changed directory and I/O error cases')
    check_paging(rebuilt)
    print('PASS actual host paging gate after return, caller movement/reentry, persistent '
          'preference, other caller, abortability, failed open and subsequent fallback')


if __name__ == '__main__':
    main()
