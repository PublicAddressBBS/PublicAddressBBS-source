"""Classic resource forks and MacBinary II, using only the Python standard library."""
from binascii import crc_hqx
from dataclasses import dataclass
from struct import pack, unpack_from


@dataclass(frozen=True)
class Resource:
    kind: bytes
    number: int
    data: bytes
    name: bytes | None = None
    attributes: int = 0


def apple_double_fork(blob):
    if blob[:4] != b'\x00\x05\x16\x07':
        raise ValueError("Expected an AppleDouble resource companion")
    count, = unpack_from(">H", blob, 24)
    for index in range(count):
        kind, offset, size = unpack_from(">III", blob, 26 + 12 * index)
        if kind == 2 and offset + size <= len(blob):
            return blob[offset:offset + size]
    raise ValueError("Missing resource fork")


def read_fork(blob):
    data, rmap, data_size, map_size = unpack_from(">4I", blob)
    if data + data_size > len(blob) or rmap + map_size > len(blob):
        raise ValueError("Truncated resource fork")
    types, names = unpack_from(">HH", blob, rmap + 24)
    types += rmap
    names += rmap
    count, = unpack_from(">h", blob, types)
    resources = {}
    for i in range(count + 1):
        kind, last, offset = unpack_from(">4sHH", blob, types + 2 + i * 8)
        for j in range(last + 1):
            number, name_offset, packed = unpack_from(">hhI", blob, types + offset + j * 12)
            pos = data + (packed & 0xffffff)
            size, = unpack_from(">I", blob, pos)
            if pos + 4 + size > data + data_size:
                raise ValueError("Resource length exceeds data area")
            name = None
            if name_offset != -1:
                pos_name = names + (name_offset & 0xffff)
                name = blob[pos_name + 1:pos_name + 1 + blob[pos_name]]
            key = kind, number
            if key in resources:
                raise ValueError(f"Duplicate resource {key}")
            resources[key] = Resource(kind, number, blob[pos + 4:pos + 4 + size], name, packed >> 24)
    return resources


def write_fork(resources):
    kinds = sorted({k for k, n in resources})
    data, refs, names = bytearray(), bytearray(), bytearray()
    types = bytearray(pack(">h", len(kinds) - 1))
    for kind in kinds:
        members = sorted(n for k, n in resources if k == kind)
        types.extend(pack(">4sHH", kind, len(members) - 1, 2 + 8 * len(kinds) + len(refs)))
        for number in members:
            r = resources[kind, number]
            name_pos = 65535
            if r.name is not None:
                name_pos = len(names)
                names.extend(bytes([len(r.name)]) + r.name)
            if len(data) >= 1 << 24:
                raise ValueError("Resource data exceeds classic 24-bit offset limit")
            refs.extend(pack(">hHII", number, name_pos, r.attributes << 24 | len(data), 0))
            data.extend(pack(">I", len(r.data)) + r.data)
    name_offset = 28 + len(types) + len(refs)
    header = pack(">4I", 256, 256 + len(data), len(data), name_offset + len(names))
    rmap = header + bytes(8) + pack(">HH", 28, name_offset) + types + refs + names
    return header.ljust(256, b'\0') + data + rmap


def macbinary(name, resources):
    fork = write_fork(resources)
    if read_fork(fork) != resources:
        raise ValueError("Resource fork did not round-trip")
    header = bytearray(128)
    encoded = name.encode('mac_roman')
    if not 1 <= len(encoded) <= 31:
        raise ValueError(f"Invalid Finder name {name!r}")
    header[1] = len(encoded)
    header[2:2 + len(encoded)] = encoded
    header[65:73] = b'MODUPBAD'
    header[87:91] = pack(">I", len(fork))
    header[122:124] = bytes([129, 129])
    header[124:126] = pack(">H", crc_hqx(header[:124], 0))
    return bytes(header) + fork + bytes(-len(fork) % 128)
