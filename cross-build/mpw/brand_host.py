"""Add the Redux credit to the stock host's QuickDraw splash resource.

Accept a raw resource fork or AppleDouble companion; emit a raw resource fork.
The original distribution archive is never modified. No executable is changed.
PICT opcodes follow Apple's Inside Macintosh: Imaging With QuickDraw,
https://dev.os9.ca/techpubs/mac/QuickDraw/QuickDraw-461.html
"""
import argparse
import hashlib
import sys
from pathlib import Path
from struct import pack
sys.path.insert(0, str(Path(__file__).resolve().parent))
from resources import Resource, apple_double_fork, read_fork, write_fork

PICT = b'PICT', 128
STOCK_PICTURE_SHA256 = '1bd38d35c0d398e31d60d5201d759dfd7f70f1b4160f782f21499b1542bc2531'


def opcode(number, payload=b''):
    result = pack('>H', number) + payload
    return result + (b'\0' if len(result) % 2 else b'')


def credit_picture(picture):
    # The 198x224 original contains a clear band below its copyright block.
    # Keep its complete drawing stream, adding only explicit text state and
    # two LongText records before EndPic. Monaco 9 advances six pixels.
    if b'Redux by: Limping Ninja' in picture:
        return picture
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
    for baseline, text in ((102, b'Redux by: Limping Ninja'), (114, b'2026')):
        left = (198 - 6 * len(text)) // 2
        drawing += opcode(0x28, pack('>hhB', baseline, left, len(text)) + text)
    updated = picture[:-2] + drawing + opcode(0xff)
    return pack('>H', len(updated) & 0xffff) + updated[2:]


def brand(resources):
    original = resources[PICT]
    result = dict(resources)
    result[PICT] = Resource(*PICT, credit_picture(original.data), original.name, original.attributes)
    return result


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('input', type=Path)
    parser.add_argument('output', type=Path)
    args = parser.parse_args()
    if args.input.resolve() == args.output.resolve():
        parser.error('Use a separate output file; retain the original fork')
    data = args.input.read_bytes()
    if data[:4] == b'\0\x05\x16\x07':
        data = apple_double_fork(data)
    original = read_fork(data)
    updated = brand(original)
    assert {k:v for k,v in original.items() if k != PICT} == {k:v for k,v in updated.items() if k != PICT}
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_bytes(write_fork(updated))
    print('Updated splash only:', hashlib.sha256(updated[PICT].data).hexdigest())


if __name__ == '__main__':
    main()
