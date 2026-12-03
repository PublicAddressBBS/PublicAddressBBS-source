"""Prove ScrollText padding fidelity and the original's uninitialized tail.

Execute both real 68K routines with controlled prior stack contents. Comparing
only zero-filled emulated memory would hide the original defect above 81
characters. The replacement intentionally emits spaces for that whole range.
"""
from struct import pack
from pathlib import Path
import sys

sys.path.insert(0, str(Path(__file__).resolve().parent))

from check_ansisysopchat import Chat, RESOURCES, c


def run_scroll(length, marker, compiled, redraw):
    h = Chat(compiled=compiled)
    h.event(1)
    height = 4 if redraw else 1
    rows = h.handle(bytes(height * 258))
    data = h.get(rows)
    h.string(data + 2, b'X' * length)
    # A four-row pane replaces row 0 with the empty row 2, exercising padding
    # after a shorter retained line. A one-row pane exercises bottom erasure.
    before = bytes(h.cpu.mem_read(data, height * 258))
    h.cpu.mem_write(c.STACK - 16384, bytes([marker]) * 16384)
    h.events.clear()
    h.routine(0x2ae, pack('>IhhhI', 0x63000, height, 1, 7, rows))
    messages = [args[0] for name, args in h.events if name == 'sendansistring']
    after = bytes(h.cpu.mem_read(data, height * 258))
    expected_rows = before[2 * 258:] + before[2 * 258:] if redraw else before
    assert after == expected_rows, 'Scrolling must preserve full row records'
    assert [args for name, args in h.events if name == 'setpos'] == [[7, 1], [7 + height // 2, 1]]
    return messages[0], after


def main():
    original = RESOURCES[b'XTRN', 42].data
    assert original[0x21c8:0x221a] == bytes([81]) + b' ' * 81
    exact = 0
    corrected = 0
    lengths = tuple(range(82)) + (82, 83, 127, 253, 254, 255)
    for redraw in (False, True):
        prefix = b'<color>' if redraw else b'\r\n'
        for length in lengths:
            originals = []
            replacements = []
            for marker in (0x55, 0xa5):
                old, old_rows = run_scroll(length, marker, False, redraw)
                new, new_rows = run_scroll(length, marker, True, redraw)
                # The original writes only its 81-byte seed; extending the
                # length publishes whatever bytes previously occupied its stack.
                expected_old = (prefix + b' ' * min(length, 81)
                                + bytes([marker]) * max(0, length - 81))[:255]
                expected_new = (prefix + b' ' * length)[:255]
                assert old == expected_old, (redraw, length, marker, old)
                assert new == expected_new, (redraw, length, marker, new)
                assert old_rows == new_rows
                originals.append(old)
                replacements.append(new)
            assert replacements[0] == replacements[1], 'Rebuilt output depends on stale stack bytes'
            if length <= 81:
                assert originals == replacements
                exact += 2
            else:
                assert originals[0] != originals[1], 'Expected to reproduce original stale-byte exposure'
                assert originals != replacements
                corrected += 2
    print(f'ANSISysOpChat padding: {exact} original/rebuilt cases match within 0..81 bytes.')
    print(f'ANSISysOpChat padding: {corrected} cases prove original stack-byte exposure above 81; rebuilt output is initialized spaces.')
    print('Both redraw/erase paths preserve row records and cursor placement; concatenation keeps the original 255-byte limit.')


if __name__ == '__main__':
    main()
