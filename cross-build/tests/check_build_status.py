"""Check offline status against changed source; restore the exact input bytes."""
import json
import pathlib
import shutil
import subprocess

ROOT = pathlib.Path(__file__).resolve().parents[2]
SOURCE = ROOT / 'modules/ported/TextFile.p'


def status():
    command = "$rows = & './build.ps1' Status -Target prod -Module TextFile 6>$null; $rows | ConvertTo-Json -Compress"
    result = subprocess.run([shutil.which('pwsh'), '-NoProfile', '-Command', command],
                            cwd=ROOT, capture_output=True, text=True, timeout=15)
    assert result.returncode == 0, result.stdout + result.stderr
    return json.loads(result.stdout)


before = status()
assert before['Build'] == 'current', 'Build TextFile normally before running this status test'
original = SOURCE.read_bytes()
try:
    SOURCE.write_bytes(original + b'\r\n{ Offline status regression probe. }\r\n')
    changed = status()
    assert changed['Build'] == 'stale', changed
    assert changed['ArtifactSHA256'] == before['ArtifactSHA256']
    assert changed['Deployment'] != 'current artifact acknowledged (history only)'
finally:
    SOURCE.write_bytes(original)
assert status() == before

# Guard the placement of the native recheck, not merely its existence somewhere
# before a potentially long URL Access download.
receiver = (ROOT / 'cross-build/guest/PA Module Receiver.applescript').read_text()
install = receiver.split('on installModule(', 1)[1].split('end installModule', 1)[0]
assert install.index('my downloadTo(') < install.index('my requireStopped(targetPath)') < install.index('move file (modulesPath')
assert 'property pollSeconds : 1\n' in receiver
print('PASS: offline status detects changed source without compiling; source restored; receiver rechecks immediately before replacement')
