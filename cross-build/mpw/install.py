"""Install the original Pascal tool and resolve Universal Interfaces name collisions."""
from pathlib import Path
import re
import sys

# Embedded Python uses an isolated search path by default.
sys.path.insert(0, str(Path(__file__).resolve().parent))
from resources import apple_double_fork

bundle, archive = map(Path, sys.argv[1:])
tools = bundle/'mpw/Tools'
for folder in ('RESOURCE.FRK', 'FINDER.DAT'):
    (tools/folder).mkdir(exist_ok=True)
(tools/'RESOURCE.FRK/Pascal').write_bytes(apple_double_fork(archive.read_bytes()))
(tools/'FINDER.DAT/Pascal').write_bytes(b'MPSTMPS ')
(tools/'Pascal').touch()
# These later Apple names collide with public names in the 1994 BBS SDK.
# Keep the BBS spellings and qualify the Toolbox names in this private SDK.
for path in (bundle/'mpw/Interfaces/PInterfaces').glob('*.p'):
    original = path.read_text('utf8')
    updated = re.sub(r'\b(FolderInfo|FolderInfoPtr|ResLocked|GetDrive)\b',
                     r'Toolbox\1', original, flags=re.I)
    if updated != original:
        path.write_text(updated, encoding='utf8')
