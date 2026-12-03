# FileScan restoration

`modules/ported/FileScan.p` is the complete Pascal implementation of production
v1.0b4d6 FileScan. The original 140-byte XTRN 42 is extracted from
`extracted/PA-BBSv1.0b4d6/PA-BBSv1.0b4d6/Modules/FileScan.rsrc`.
Disassembly and an independent Ghidra C view are preserved in
`cross-build/out/file-hier-recovery/FileScan.asm` and `.c`.

The module validates host signature `$0100B002` and handles only event 6.
Original `$0034` pops the command from the caller's module stack, `$0040`
finds the first enabled `TRNS` module, and `$005C` sends `NEWF` with nil data
and zero size to that module ID. A failed lookup simply returns after the pop.
It has no state allocation, preferences or other event handlers.

The production lookup slot `$0414` points to CODE 1 `$26260`: it walks enabled
module records, compares the XINF type, and writes the ID only on success.
The recovered code therefore never reads the uninitialized destination on
failure. The existing `SendToModuleByID` SDK signature matches slot `$0344`.
The pop happens before lookup/send; this sequencing is observable if the host
changes active module or caller.

The normal build engine produces `cross-build/out/filescan/FileScan.bin` from
Pascal, preserving the original XINF resource. The source resource template
contains no original executable code. `cross-build/tests/check_file_scan.py`
passes 552 original/rebuilt machine-code comparisons: all events -1 through21,
three host signatures, found/missing destination, four module IDs, host context
changes on pop, call ordering, packet values and complete passive resources.
Independent source review, native before/after acceptance and deployment are
tracked by the batch report; executable comparison alone does not establish
live acceptance.

Paired native acceptance and final deployment/readback now pass. See the
[native record](remaining-prod-native-acceptance.md) for terminal comparisons,
preference checks, direct filename observation and preserved original defects.
