"""Keep a destination's captured BBS settings when rebuilding its modules."""
import argparse
import base64
import json
from pathlib import Path
from struct import unpack_from
import sys
import tempfile

sys.path.insert(0, str(Path(__file__).resolve().parent))
from resources import Resource, apple_double_fork, macbinary, read_fork

CODE = b'XTRN', 42


def unpack_module(path):
    data = path.read_bytes()
    if len(data) >= 128 and data[65:73] == b'MODUPBAD':
        data_size, fork_size = unpack_from('>II', data, 83)
        offset = 128 + ((data_size + 127) // 128) * 128
        return data[2:2 + data[1]].decode('mac_roman'), read_fork(data[offset:offset + fork_size])
    if data[:4] == b'\0\5\x16\7':
        data = apple_double_fork(data)
    return None, read_fork(data)


def atomic_write(path, data):
    path.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.NamedTemporaryFile(dir=path.parent, delete=False) as tmp:
        temporary = Path(tmp.name)
    try:
        temporary.write_bytes(data)
        temporary.replace(path)
    finally:
        temporary.unlink(missing_ok=True)


def capture(module, guest_file, override):
    name, pristine = unpack_module(module)
    if name is None:
        raise ValueError('The baseline must be a compiled MacBinary module')
    guest_name, live = unpack_module(guest_file)
    if guest_name is not None and guest_name != name:
        raise ValueError(f'Expected {name!r}, got {guest_name!r}')
    if CODE not in live or (b'XINF', 0) not in live:
        raise ValueError('The guest file is missing its Public Address module resources')
    changes = []
    for kind, number in sorted(pristine.keys() | live.keys()):
        # Transfers has an original executable helper in XTRN 2. Never capture
        # any executable segment as destination preferences.
        if kind == b'XTRN':
            continue
        key = kind, number
        r = live.get(key)
        if r == pristine.get(key):
            continue
        change = {'type': kind.hex(), 'id': number}
        if r is not None:
            change.update(data=base64.b64encode(r.data).decode('ascii'),
                          name=r.name.hex() if r.name is not None else None, attributes=r.attributes)
        changes.append(change)
    atomic_write(override, json.dumps({'module': name, 'resources': changes}, indent=2).encode())
    print(f"{name}: captured {len(changes)} site resource changes")


def apply(module, override, output):
    name, resources = unpack_module(module)
    patch = json.loads(override.read_text('utf8'))
    if name is None or patch['module'] != name:
        raise ValueError('The saved settings belong to a different module')
    for change in patch['resources']:
        key = bytes.fromhex(change['type']), change['id']
        if len(key[0]) != 4 or key[0] == b'XTRN':
            raise ValueError('Invalid site resource type or attempt to override module code')
        if 'data' in change:
            label = bytes.fromhex(change['name']) if change['name'] is not None else None
            resources[key] = Resource(*key, base64.b64decode(change['data'], validate=True),
                                      label, change['attributes'])
        else:
            resources.pop(key, None)
    atomic_write(output, macbinary(name, resources))


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    sub = parser.add_subparsers(dest='command', required=True)
    capture_args = sub.add_parser('capture')
    capture_args.add_argument('module', type=Path, help='Built MacBinary')
    capture_args.add_argument('guest_file', type=Path, help='Guest MacBinary or exported resource fork')
    capture_args.add_argument('override', type=Path, help='Destination settings file to write')
    apply_args = sub.add_parser('apply')
    apply_args.add_argument('module', type=Path)
    apply_args.add_argument('override', type=Path)
    apply_args.add_argument('output', type=Path)
    args = parser.parse_args()
    if args.command == 'capture':
        capture(args.module, args.guest_file, args.override)
    else:
        apply(args.module, args.override, args.output)
