"""Add the Redux credit to the stock host's QuickDraw splash resource.

Accept a raw resource fork or AppleDouble companion; emit a raw resource fork.
The original distribution archive is never modified. A version-label override
suppresses the old display literal without changing any machine instructions.
PICT opcodes follow Apple's Inside Macintosh: Imaging With QuickDraw,
https://dev.os9.ca/techpubs/mac/QuickDraw/QuickDraw-461.html
"""
import argparse
import binascii
import hashlib
import json
import sys
from pathlib import Path
from struct import pack
sys.path.insert(0, str(Path(__file__).resolve().parent))
from resources import Resource, apple_double_fork, read_fork, write_fork, macbinary

PICT = b'PICT', 128
STOCK_PICTURE_SHA256 = '1bd38d35c0d398e31d60d5201d759dfd7f70f1b4160f782f21499b1542bc2531'


def opcode(number, payload=b''):
    result = pack('>H', number) + payload
    return result + (b'\0' if len(result) % 2 else b'')


def credit_picture(picture, version_label=None, credit_year=2026):
    # The 198x224 original contains a clear band below its copyright block.
    # Keep its complete drawing stream, adding only explicit text state and
    # two LongText records before EndPic. Monaco 9 advances six pixels.
    if b'Redux by: Limping Ninja' in picture:
        if version_label is None:
            return picture
        # Our previous credit appends a fixed 88-byte drawing sequence. Recover
        # the original stream, then check its hash before replacing that overlay.
        picture = picture[:-90] + opcode(0xff)
        picture = pack('>H', len(picture) & 0xffff) + picture[2:]
    if hashlib.sha256(picture).hexdigest() != STOCK_PICTURE_SHA256:
        raise ValueError('Unrecognized splash artwork; refusing to replace custom artwork')
    if picture[2:10] != pack('>hhhh', 0, 0, 224, 198) or picture[-2:] != b'\0\xff':
        raise ValueError('Expected the stock v1.0b4d6 198x224 splash PICT')
    font = b'Monaco'
    drawing = opcode(0x2c, pack('>HHB', 3 + len(font), 4, len(font)) + font)
    drawing += opcode(3, pack('>H', 4))  # Monaco
    drawing += opcode(4, b'\0')          # plain face
    drawing += opcode(5, pack('>H', 1))  # srcOr: retain the original background
    drawing += opcode(0x0d, pack('>H', 9))
    drawing += opcode(0x1a, bytes(6))     # black foreground
    drawing += opcode(0x1b, b'\xff' * 6)
    for baseline, text in ((102, b'Redux by: Limping Ninja'), (114, str(credit_year).encode('ascii'))):
        left = (198 - 6 * len(text)) // 2
        drawing += opcode(0x28, pack('>hhB', baseline, left, len(text)) + text)
    if version_label is not None:
        label = version_label.encode('mac_roman')
        if not 1 <= len(label) <= 25:
            raise ValueError('Version label must fit the splash')
        drawing += opcode(0x28, pack('>hhB', 49, 192 - 6 * len(label), len(label)) + label)
    updated = picture[:-2] + drawing + opcode(0xff)
    return pack('>H', len(updated) & 0xffff) + updated[2:]


def brand(resources, version_label=None, credit_year=2026):
    original = resources[PICT]
    result = dict(resources)
    result[PICT] = Resource(*PICT, credit_picture(original.data, version_label, credit_year), original.name, original.attributes)
    if version_label is not None:
        # UPDATEVERSION has the sole 68k reference to this Pascal literal
        # (CODE1+$1BD66, A5-$65A8), immediately followed by DrawString ($A884).
        # Set the Pascal length byte to zero without removing any storage.
        # Execution of the host's DATA decompressor verifies only that byte
        # changes. The new label is drawn in the PICT's empty version band.
        original_data = result[b'DATA', 0]
        # Startup also draws its own copy at CODE1+$38D38 (A5-$34F6).
        # Suppress both startup and later redraw paths; neither is networking
        # or module ABI version negotiation.
        payload = blank_legacy_version(original_data.data, 6601)
        payload = blank_legacy_version(payload, 15715)
        result[b'DATA', 0] = Resource(b'DATA', 0, payload, original_data.name, original_data.attributes)
    return result


def blank_legacy_version(data, offset):
    old = b'v1.0b4d6 '
    if data[offset - 1:offset + len(old)] != bytes([len(old)]) + old:
        raise ValueError('Expected the original fixed-width splash version literal')
    return data[:offset - 1] + b'\0' + data[offset:]


def release_resources(resources, release):
    # Preserve each version resource's original country and Finder strings,
    # changing only the release identifiers and adding the Redux attribution.
    major, minor = map(int, release['version'].split('.'))
    if not 0 <= major <= 99 or not 0 <= minor <= 9:
        raise ValueError('Classic NumVersion requires a two-digit major and one-digit minor')
    numeric = bytes([(major // 10) * 16 + major % 10, minor * 16, 0x80, 0])
    def pstring(text):
        raw = text.encode('mac_roman')
        if len(raw) > 255:
            raise ValueError('Version metadata exceeds Pascal string limit')
        return bytes([len(raw)]) + raw
    result = dict(resources)
    for identifier in (1, 2):
        key = b'vers', identifier
        old = result[key]
        if old.data[:4] != b'\x01\x00\x60\x04':
            raise ValueError('Expected the original v1.0b4d6 version metadata')
        if identifier == 1:
            short = release['name']
            long = (f"{short} ({release['year']}) v{release['version']}\r"
                    "Copyright 1992-1995 Colen Garoutte-Carson\r" + release['credit'])
        else:
            short, long = release['version'], release['name']
        result[key] = Resource(*key, numeric + old.data[4:6] + pstring(short) + pstring(long), old.name, old.attributes)
    return result


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('input', type=Path)
    parser.add_argument('output', type=Path)
    parser.add_argument('--version-label')
    parser.add_argument('--release', type=Path, help='Release JSON: update splash and Finder version metadata together')
    parser.add_argument('--data-fork', type=Path)
    parser.add_argument('--output-data-fork', type=Path)
    parser.add_argument('--output-macbinary', type=Path)
    args = parser.parse_args()
    release = None
    if args.release:
        if args.version_label:
            parser.error('Choose --release or --version-label')
        release = json.loads(args.release.read_text(encoding='utf-8'))
        if release['name'] != 'Public Address' or release['baseline'] != 'v1.0b4d6' or release['credit'] != 'Redux by: Limping Ninja' or not isinstance(release['year'], int) or not 1992 <= release['year'] <= 9999:
            parser.error('Unsupported release artwork or host baseline')
        args.version_label = f"({release['year']}) v{release['version']}"
    if args.input.resolve() == args.output.resolve():
        parser.error('Use a separate output file; retain the original fork')
    if args.version_label and (not args.data_fork or not args.output_data_fork):
        parser.error('Changing the version label requires both data-fork paths')
    if args.output_macbinary and not args.version_label:
        parser.error('MacBinary release packaging requires --release or --version-label')
    if args.data_fork and args.output_data_fork and args.data_fork.resolve() == args.output_data_fork.resolve():
        parser.error('Retain the original data fork too')
    data = args.input.read_bytes()
    if data[:4] == b'\0\x05\x16\x07':
        data = apple_double_fork(data)
    original = read_fork(data)
    updated = brand(original, args.version_label, release['year'] if release else 2026)
    changed = {PICT, (b'DATA', 0)} if args.version_label else {PICT}
    if release:
        updated = release_resources(updated, release)
        changed.update({(b'vers', 1), (b'vers', 2)})
    assert {k:v for k,v in original.items() if k not in changed} == {k:v for k,v in updated.items() if k not in changed}
    if args.version_label:
        # The PPC fork contains the corresponding fixed-width display literal.
        # Both literals correspond to the startup and UPDATEVERSION draws.
        args.output_data_fork.parent.mkdir(parents=True, exist_ok=True)
        patched = blank_legacy_version(args.data_fork.read_bytes(), 1043964)
        args.output_data_fork.write_bytes(blank_legacy_version(patched, 1053729))
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_bytes(write_fork(updated))
    if args.output_macbinary:
        # Finder type/creator identify the preserved FAT host. Both forks are
        # included; a resource-only delivery would destroy the PPC executable.
        data_fork = args.output_data_fork.read_bytes()
        resource_fork = args.output.read_bytes()
        header = bytearray(macbinary('Public Address (FAT)', updated)[:128])
        header[65:73] = b'APPLPBAD'
        header[73] = 0x20  # application has a Finder bundle; let Finder initialize position
        header[83:87] = pack('>I', len(data_fork))
        header[87:91] = pack('>I', len(resource_fork))
        header[124:126] = pack('>H', binascii.crc_hqx(header[:124], 0))
        args.output_macbinary.parent.mkdir(parents=True, exist_ok=True)
        args.output_macbinary.write_bytes(bytes(header) + data_fork + bytes(-len(data_fork) % 128)
                                         + resource_fork + bytes(-len(resource_fork) % 128))
    print('Updated splash picture:', hashlib.sha256(updated[PICT].data).hexdigest())


if __name__ == '__main__':
    main()
