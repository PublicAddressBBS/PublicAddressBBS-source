"""Source invariants for the native receiver; does not contact a running guest.

Native compilation/acceptance validates AppleScript execution separately.
"""
from pathlib import Path

root = Path(__file__).resolve().parents[2]
source = (root / 'cross-build/guest/PA Module Receiver.applescript').read_text()
run = source.split('on run\n', 1)[1].split('end run', 1)[0]
assert 'set inventoryEntries to missing value' in run
poll = source.split('on pollJob()\n', 1)[1].split('end pollJob', 1)[0]
check = poll.index('if jobKind is "CHECK" then')
cached = poll.index('my inventoryModuleFolders(')
fresh = poll.index('set matches to my moduleFolders(')
assert check < cached < poll.index('return', cached) < fresh
assert fresh < poll.index('my installModule(')
lookup = source.split('on inventoryModuleFolders(', 1)[1].split('end inventoryModuleFolders', 1)[0]
assert 'if inventoryEntries is missing value then set inventoryEntries to my collectInventory(modulesFolder)' in lookup
assert 'set end of matches to item 2 of inventoryEntry' in lookup
collect = source.split('on collectInventory(', 1)[1].split('end collectInventory', 1)[0]
assert 'set end of entries to {fileName as string, parentFolder}' in collect
assert 'entries & my collectInventory(child as alias)' in collect
install = source.split('on installModule(', 1)[1].split('end installModule', 1)[0]
assert install.index('my downloadTo(') < install.index('my requireStopped(targetPath)') < install.index('move file (modulesPath')
print('PASS: inventory reset, first-CHECK snapshot, duplicate preservation, fresh INSTALL walk and post-download guard invariants')
