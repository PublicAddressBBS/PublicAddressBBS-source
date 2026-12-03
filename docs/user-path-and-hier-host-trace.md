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
