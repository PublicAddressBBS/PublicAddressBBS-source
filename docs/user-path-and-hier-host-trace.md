# Production user-path and Hier host callbacks

All offsets refer to original Public Address v1.0b4d6 CODE1, captured in
`cross-build/out/host-terminal/host.raw`. These are host consumer traces, not
names guessed from numeric ABI positions.

## Directory resolution and caller fields

Slot$036C registers GetDirID $1640C at $1F9C4, storing the proc at A5+$1D08;
the procedure-array base is A5+$199C. The production ABI is
`(path:Str255; var volume:Integer; parent:LongInt; var directory:LongInt):OSErr`.
The older SDK's by-value volume declaration is unsuitable here.

The host reads the volume pointer at $16494. If zero, it extracts the absolute
path's volume prefix and calls GetDrive $16648 to resolve and write it. If
nonzero, that inference is skipped. It builds a catalog-info request from the
path, resulting volume and parent, then PBGetCatInfo at $1650A. On success it
checks the directory attribute and writes the result directory ID; a nondirectory
returns -37, an empty path returns -43. On failure it leaves the directory output
untouched. `check_user_path_host.py` executes this actual routine13 times with
zero/nonzero volumes, successful/failed OS lookups and directory/nondirectory
results. Thus the setters' uninitialized-volume defects have an observable
consumer; they are not harmless padding.

Caller3744/3748/3750 form the38-byte directory-location record, consumed by
Hier, file listing and folder selectors. Caller3786 is the current Str31 filename,
consumed by Text File's ListTextFile call. Caller2773 is output-aborted:
ListText $54068 examines input at $54090 onward; space or control-C sets the
byte to1 at $540C6. $54114 checks it before continuing output. Text File preserves
its exact-equals1 check while Hier tests nonzero.

## Finder type and creator

Slot$041C registers GetTypeCreator $174FA at $1FEA0, stored A5+$1DB8. Its
arguments are filename, volume word, parent directory long, VAR type and VAR
creator. $17532–$17548 construct the PBHGetFInfo fields. On success $17562/$17566
copy fdType/fdCreator to the outputs. On error $1756C/$17570 copy the defaults at
A5-$6C90/-$6C8A: both four spaces, verified from actual initialized DATA0.
There is no returned OSErr for Hier to branch on. Alias-file handling therefore
uses those returned type bytes to find an applicable file module.

## String conditional handling

Slot$0464 registers HandleStringIfVar $547D4 at $20088, stored A5+$1E00.
It takes the condition text and string value, then returns a Boolean indicating
whether the syntax was recognized. It also sets active caller2769, the conditional
output-suppression byte, when the comparison fails. Recognized syntax returns1
even when output is suppressed; unknown syntax returns0. This distinction makes
Hier's pop-and-forward fallback necessary when a condition is unrecognized.

The actual DATA0 literals decode to `!=`, `=`, and `<>`, with single- and
double-quote variants. The parser first checks `!=` ($54806), then `=` ($54900),
then `<>` ($549EA), searching the provided value after the operator. Inequality
sets the suppression byte on a matching value; equality sets it when none of the
bare/quoted alternatives matches. The actual return byte is written at $54ADC.
Hier requires exactly1; the restoration now preserves this even for noncanonical
callback results2/255.

`check_hier_host_callbacks.py` runs the host's own DATA decompressor $013A to
initialize its A5 data from the archived DATA0, then executes the actual string
parser, search and concatenation routines. Nineteen condition cases cover all
three operators, bare/single/double quoting, match/mismatch and unknown syntax.
Three actual GetTypeCreator cases cover success and two File Manager errors.
All22 pass. Only the OS metadata boundary is simulated; the host parser and its
conditional side effect are executed directly.

## Runtime keyword normalization and the temporary read command

The archived Text File XINF contains the twelve-character Pascal string
`HIERSHOWTEXT` at offset 24. Preserve that original resource. The v1.0b4d6
host deliberately shortens the loaded keyword in MODULEFILEPROC: $2597C reads
the length byte at ModuleSpecs+24, $25980 compares it with 10, $25984 skips the
change when the length is at most 10, and $25992 writes 10 otherwise. The live
keyword is therefore `HIERSHOWTE`.

GetModuleByKeyword $26390 compares the requested string with the loaded
ModuleSpecs+24 string at $26410–$2641A. LinkByKeyword $2645C uses that lookup;
HasAccess $2654E also uses it and returns false for a missing keyword at
$26590–$26598. For a found module, HasAccess compares the configured security
level with caller+510 at $265CE, then checks an optional configured flag against
caller+512 at $265EE–$2662A. Text File's captured and live flag/security values
are zero. The failed temporary Hier `R` command used all twelve characters;
lookup therefore failed and Hier excluded it from accepted commands. This was
an invalid test route against the original host, not a restored-module fidelity
gap. The full archived keyword remains unchanged; no Pascal correction follows
from this finding. The temporary command was removed during final resource restoration.

## Native basename observation without changing the guest

Private physical RAM snapshots were taken immediately before and after the
original SetUserFile command, with no intervening Hier numeric selection.
Identity mapping was explicitly rejected: classic application pointers did not
refer to the same physical RAM addresses. The offline parser instead uses the
captured PPC SDR1 value `1f80003f`, valid primary/secondary hashed page-table
entries, and corroborated segment 1 VSID `100000`. Page translation follows
QEMU's [PowerPC hash32 implementation](https://raw.githubusercontent.com/qemu/qemu/master/target/ppc/mmu-hash32.c).
Every cross-page read is translated separately.

The parser discovers candidate host globals from CompatRef `0100B002`, verifies
the page-table mapping, and follows host+30 through the OnlineUsers handle and
array to each caller's handle and record. Independently, host+42 leads through
the module table to 62 named module records and their metadata. Caller identity,
module ID, and module-private handle corroborate the selected live record;
searching for a username alone is not accepted because stale copies exist.
No record writes, injected code, debugger breakpoints, or guest UI input are
used. Dumps and account data remain private workstation evidence.

The original caller remained at Main Menu across the captured command. Its
filename at caller+3786 changed from empty to `Read Me`. Directory+3744 changed
from 7884 to 12461; volume+3748 changed from -1 to 12; the volume-name string changed
from `untitled` to empty. This agrees with the preserved original uninitialized
volume input and observed invalid-directory behavior, while proving that the
basename was set before any Hier selection could overwrite it. Numeric volume
residue is recorded as an observation, not promised to repeat across builds.
The same live module-table chain showed Text File's ten-character runtime
keyword, independently corroborating the loader disassembly.

The private offline tools are `inspect_runtime_ram.py` and
`compare_setfile_ram.py` under `.pa-local/remaining-prod`. The latter compares
the intended empty-to-filename transition and Main Menu return using paired
original/rebuilt captures, and records directory/volume separately rather than
asserting equality of undefined stack residue. Paired native comparison now
passes: both original and rebuilt callers remained at Main Menu and changed
from an empty basename to `Read Me` immediately after SetUserFile. Both produced
directory 12461 and an empty volume-name string; the original volume was 12 and
the rebuilt volume was -7872. Those distinct numeric residues are recorded, not
normalized or claimed equal. The preserved uninitialized input explains why
the native folder-error behavior can match without identical volume bits.
Independent review confirmed the captured SDR1/VSID translation, handle chains,
and cross-page reads; broader page-table configurations are outside this parser's
validated scope. These bounded observations are evidence, not a mathematical
claim of exhaustive parity.
