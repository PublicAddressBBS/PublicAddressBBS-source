"""Turn one MPW far-model segment into a movable Public Address XTRN."""
import re
from struct import pack, pack_into, unpack_from


def relocation_sites(segment, table, code_end):
    if not table:
        return []
    cursor, site, result = table, 0, []
    while cursor < len(segment):
        first = segment[cursor]
        cursor += 1
        if first == 0:
            if segment[cursor] == 0:
                return result
            encoded, = unpack_from(">I", segment, cursor)
            if encoded < 0x80000000:
                raise ValueError("Invalid MPW long relocation")
            distance = encoded & 0x7fffffff
            cursor += 4
        elif first & 0x80:
            distance = ((first & 127) << 8) | segment[cursor]
            cursor += 1
        else:
            distance = first
        site += 2 * distance
        if site < 40 or site + 4 > code_end or (result and site < result[-1] + 4):
            raise ValueError("Invalid MPW relocation site")
        result.append(site)
    raise ValueError("Unterminated MPW relocations")


def read_segments(dump):
    segments = {}
    for match in re.finditer(r"""^data 'CODE' \(\d+, "([^"]*)".*?\) \{\s*$(.*?)^\};""", dump, re.M | re.S):
        name, body = match.groups()
        if name in segments:
            raise ValueError(f"Duplicate code segment {name}")
        lines = re.findall(r'^\s*\$"([0-9A-Fa-f ]*)"', body, re.M)
        segments[name] = bytes.fromhex("".join(lines))
    return segments


def standalone(dump, link_map):
    segments = read_segments(dump)
    if set(segments) != {"", "Main", "%A5Init", "32-bit bootstrap"}:
        raise ValueError(f"Unexpected MPW segments {list(segments)}")
    code = segments['Main']
    if code[:4] != bytes.fromhex('ffff0000') or code[40:54] != b'\x60\x0c' + bytes(12):
        raise ValueError("Missing far segment header or module entry")
    data_table, previous_a5, text_table, previous_pc = unpack_from(">4I", code, 20)
    if previous_pc or previous_a5:
        raise ValueError("Linker output already relocated")
    size = int(re.search(r'^ size Main \$([0-9a-f]+)$', link_map, re.M | re.I)[1], 16)
    entry = re.search(r'^MAIN\s+Main\s+\$1,\$([0-9a-f]+)\s', link_map, re.M | re.I)
    if not entry or not re.search(r'^PAENTRY\s+Main\s+\$1,\$0\s', link_map, re.M):
        raise ValueError("Missing module entry in link map")
    main = int(entry[1], 16)
    end = 40 + size
    if main >= size or end > len(code) or any(t and t < end for t in (data_table, text_table)):
        raise ValueError("Invalid segment layout")

    # Pascal unit variables start zeroed. Verify the linker's own MPW data
    # initialization stream before using zero-fill for the module data area.
    init = segments['%A5Init']
    if init[-4:] != b'mpwd':
        raise ValueError("Missing MPW data initialization record")
    start, = unpack_from(">I", init, len(init) - 8)
    data_size, = unpack_from(">I", init, start)
    zero_stream = bytes.fromhex('0001000000000014000000160000000010000000')
    if init[start + 4:-8] != zero_stream:
        raise ValueError("Module needs initialized global data beyond Pascal zero-fill")
    if data_size != int.from_bytes(segments[''][4:8], 'big') and (
            (data_size + 3) & ~3) != int.from_bytes(segments[''][4:8], 'big'):
        raise ValueError("Global-data size disagrees with CODE 0")
    payload = bytearray(code[40:end])
    a5 = len(payload) + data_size
    payload.extend(bytes(data_size))
    fixups = []
    for table, relative_to_data in ((data_table, True), (text_table, False)):
        for site in relocation_sites(code, table, end):
            value, = unpack_from(">i", code, site)
            # Table *sites* include the 40-byte segment header. The code
            # address stored at each site already starts at PAENTRY, exactly
            # like a symbol address in the link map.
            target = a5 + value if relative_to_data else value
            if relative_to_data and not len(payload) - data_size <= target < len(payload):
                raise ValueError(f"Reference outside module globals at {site:#x}: {value}")
            if not relative_to_data and not 0 <= target < size:
                raise ValueError(f"Reference outside module code at {site:#x}: {value}")
            pack_into(">I", payload, site - 40, target)
            fixups.append(site - 40)
    if len(fixups) != len(set(fixups)):
        raise ValueError("Duplicate load-time relocation")
    pack_into(">II", payload, 6, len(payload), main)
    for offset in sorted(fixups):
        payload.extend(pack(">I", offset))
    payload.extend(bytes(4))
    return bytes(payload)
