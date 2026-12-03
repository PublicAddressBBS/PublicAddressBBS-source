# Independent navigation review

Reviewed the seven scoped Pascal units (Quit, Disconnect, Defaults, NewUser,
Login, ModulePrefs, LogInChain), production ABI includes and runtime/preference
fixtures against the archived production ASM and Ghidra cross-check under
`.pa-local/prod-delta-audit/navigation`, plus SDK declarations.

The reviewed control-flow boundaries include Quit's single pop, Disconnect's
three phases, account questionnaire/defaults phases and password retry path,
Login's port/new-account/access tests and caller-private handle lifecycle,
NewUser's typed SNDM resolution and 130-byte SEND packet, metadata save/switch,
and chain iteration/HEY relay. The first InputNumber Boolean is `filterIt`,
the second `CRBefore` (SDK declaration at BBSHeaders.pas:1736); the local ABI
declaration now uses those names rather than p1/p2.

One concrete memory-fidelity mismatch was found: Defaults phases 5/7 and
NewUser phases 23/25 construct 514-byte autoaccept records. Original literal
copies leave byte 8 at record offset 5 and byte 152 at 261, immediately after
the two logical dimension strings. The new compiler instead left byte 32.
The existing runtime snapshot did not include pointed autoaccept records and
therefore missed this discrepancy. PNPreserveDimensionTails now explicitly
preserves the original bytes after each dimension assignment. Defaults original
$458/$466 and $50E/$51C provide the concrete copy evidence.

`check_prod_navigation_autoaccept.py` independently compares the entire prompt
configuration and allocated 514-byte record, then runs the original host
DoAutoAccept ($315C4–$3170E) against the record. All 8 comparisons pass across
both modules, both dimensions and both callers, with explicit expected CR
trigger/display/replacement results. Standard builds of both corrected modules
pass. A second agent independently confirmed the four original literal copies,
packed-byte write widths, and call placement after this correction.

`check_prod_navigation_drag.py` expands LoginChain validation beyond the older
simple list fixture. It invokes the actual registered List Manager drag callback
and compares persisted keyword order, displayed rows, selection/field effects,
scrolling and close behavior. All 14 comparisons pass: downward/upward drag,
outside/stationary release, edge autoscroll in both directions, and adding with
or without an existing selection and with empty/nonempty edit text.

These are independent source/ABI and executable checks, not native acceptance
or deployment. Runtime account/disposal/reentry tests remain separately recorded
by the implementation owner. Allocation failure follows the original error
callback contract; this review does not reinterpret continuation after a fatal
host error as a supported successful workflow.
