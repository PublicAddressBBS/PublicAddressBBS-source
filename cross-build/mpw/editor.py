"""Prepare the installed classic Toolbox declarations for Pascal CodeTools."""
from hashlib import sha256
from pathlib import Path
import re
import sys

ROOT = Path(__file__).resolve().parents[2]
INCLUDES = ROOT / "modules/ported/ClassicIncludes.inc"
DIRECTIVE = re.compile(r'\{\$I\s+([A-Za-z0-9_. -]+)\}', re.I)


def prepare(toolchain):
    sdk = toolchain / 'mpw/Interfaces/PInterfaces'
    identity = (toolchain / 'installed.txt').read_bytes()
    output = ROOT / 'cross-build/out/editor-sdk'
    stamp = output / 'version.txt'
    version = sha256(identity + INCLUDES.read_bytes() + Path(__file__).read_bytes()).hexdigest()
    if stamp.exists() and stamp.read_text() == version and (output / INCLUDES.name).is_file():
        return

    output.mkdir(parents=True, exist_ok=True)
    pending = [INCLUDES]
    visited = set()
    while pending:
        path = pending.pop()
        if path in visited:
            continue
        visited.add(path)
        source = path.read_text(encoding='utf8')
        pending.extend(sdk / name for name in DIRECTIVE.findall(source) if (sdk / name).is_file())
        # CodeTools reads Pascal declarations, but cannot parse Apple's 68K
        # inline bodies or MPW's C calling-convention suffix. The compiler
        # uses the unmodified toolchain files.
        source = re.sub(r'(?im)^([ \t]*)INLINE\s+\$[0-9a-f,\s$]+;', r'\1', source)
        source = re.sub(r';[ \t]+C;', ';', source, flags=re.I)
        source = re.sub(r'\bobject(?=\s*[:,])', 'theObject', source, flags=re.I)
        (output / path.name).write_text(source, encoding='utf8')
    stamp.write_text(version, encoding='ascii')


if __name__ == '__main__':
    prepare(Path(sys.argv[1]))
