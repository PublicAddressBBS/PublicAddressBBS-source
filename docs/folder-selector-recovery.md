# Prod folder selector recovery

The shared executable in FlatMail, FlatMessages and SelectFolderByType is
recovered as `modules/ported/FolderSelectorCore.inc`, included by three Pascal
units with their original Finder names. Resource templates preserve every
original resource except XTRN, which the standard engine compiles from Pascal.

Status: implementation, 168 executable comparisons and independent source
review pass. Native public-selector acceptance and FlatMail preference save
pass after deployment and a fresh host restart; see the evidence below.

## Provenance and routines

The original forks are under
`extracted/PA-BBSv1.0b4d6/PA-BBSv1.0b4d6/Modules` (FlatMail and FlatMessages
are in `Message Base Modules`). Their 2,940-byte XTRN 42 resources are identical:
SHA-256 `6bd3113b4b555e3da6bb0895fcd7f77f64eb9ab5029c3c80fe051b00b9e67654`.

| Original XTRN offset | Restored behavior |
| --- | --- |
| `$02E0` | Preference disposal and module unlock. |
| `$031E` | Save a four-byte OSType, truncating or padding with spaces; remove dialog. |
| `$03DC` | Number formatting for list rows. |
| `$040C–$0530` | Signature/event dispatch, initialization and asynchronous preferences. |
| `$0534–$0612` | Allocate per-caller state/list; dispose both on disconnect. |
| `$0616–$086A` | Lock state, resolve folder type/destination, collect accessible matching folders. |
| `$086E–$08FE` | One-row-per-event output, host-managed pause/abort, action return. |
| `$0902–$098E` | Exact colored Select/List/Quit prompt, numeric range 1..count. |
| `$0992–$0A54` | List, blank, quit and numeric selection; save/switch user directory and push destination. |
| `$0A56–$0AB4` | Restore previous directory on child return and unlock the current module slot. |

Raw assembly and unmodified Ghidra analysis are kept locally in
`cross-build/out/folder-selector-recovery`. Ghidra treats Macintosh A-line
Toolbox traps as invalid control flow and its Pascal cleanup inference is
incomplete. `FlatMail-flow.c` is an explicitly annotated second analysis in
which those trap instructions are NOPs to continue the control-flow view;
it is not an executable or a source substitute. Every trap and callback stack
effect is resolved against the untouched assembly and executable comparisons.

## Host meanings traced

All host offsets refer to original v1.0b4d6 `Public Address (FAT)` CODE 1.

- Callback `$0410` is **StartRepeating**, host `$1A0F4`. Registration at
  `$1FE4C–$1FE60` places it in procedure table slot `$0410`. It pushes the
  current action, selects the repeating action, copies the caller's pause
  preference and clears caller byte +3680. The selector tests that byte when
  listing; it means the listing has been aborted, not a folder property.
- Callback `$0428` is **FindHierModuleByType**, host `$262EA`. Registration
  `$1FEF2–$1FF08` resolves the table slot. The host scans enabled module XINF
  records, matching the OSType at +0 and the hierarchical Boolean at +12.
  These selectors pass false, requesting a flat handler. First match wins;
  the output module index is written only when found.
- **FindFolderInfoByType** `$0188`, host `$12B9E`, scans from the supplied
  linked-list handle and matches folder type +326. It writes the found handle
  back to the reference argument; the selector advances through next +338.
- V1 folders have required flag at +334 and minimum security at +336; the
  selector compares against user security +510 and access bits starting +512.
  Directory metadata at folder +288 and user +3744 is the 38-byte SDK
  `DirLocInfoRec` (directory ID, volume reference and volume name).
- A child handler is entered by PushModule followed by a write to the user's
  current module index +902. The saved directory is restored only after that
  child returns. The destination and list remain caller-local.
- **GetMTypeRes** `$0290` is registered at `$1F3C6–$1F3DE` to host `$3B552`.
  It clears the output at `$3B566`. For index zero it calls Get1Resource on
  `MTYP` (current resource file), copies four bytes and releases the resource;
  failure leaves a zero OSType. Positive indices instead read `MTY#` entries.
  **SetMTypeRes** `$0294`, registered at `$1F3E2–$1F3FA` to `$3B604`, reads or
  creates `MTYP` for index zero, resizes to four bytes, writes the value and
  updates/releases the resource. These resource-type constants were verified
  by executing the original DATA 0 decoder at CODE 1 `$013A`: A5 offsets
  -11788, -11768 and -11762 contain `MTYP`; -11794 contains `MTY#`.
  The selector suite also executes the actual host GetMTypeRes code with each
  archived fork: results are `MAIL`, `MESG` and zero, all with OSErr zero.
  CallCode selects the invoked module's resource reference (module +36) at
  `$24FD6–$24FDA`, then restores the previous reference at `$25172`. BBSDialog
  `$4AFBE` registers through BBSWindow `$4AD8E`; the latter stores CurResFile
  in window record +4 at `$4ADEC–$4ADF2` for later asynchronous callbacks.

The three MTYP resources are `MAIL`, `MESG` and four zero bytes respectively.
The last copy therefore requires a configured type to find ordinary folders.
Preferences display and save MTYP directly; the legacy STR resource is retained
but is not the type source used by this release's code.

## Fidelity details and preserved limitations

State is exactly 86 bytes: phase at0, list handle2, count6, Str31 type name8,
destination40, current row42, unused bytes44..47, saved directory48..85.
The list contains folder handles, so catalog records may move between events.
The state handle is moved high and locked before dereferencing; the final
unlock re-resolves the caller's slot after host callbacks.

The original evaluates the access-flag lookup even when the required flag is
zero. Its logical 16-bit shift reads user+8703 before ORing with flag=0.
The Pascal preserves this observed read; it is not silently redefined as a
short-circuit test. Listing offsets also retain signed 16-bit multiplication.

Other original limitations remain: an inner list allocation/resize failure is
unchecked, disconnect leaves disposed slots for host teardown, type-resource
read errors during active selection are ignored, and preference allocation,
registration and write failures do not acquire new recovery behavior. A failed
active type read supplies zero because the host clears the output before lookup.
These are original
defects/contracts, not intentional improvements in this restoration.

## Executable validation

`cross-build/tests/check_folder_selectors.py` executes original and compiled
68K entry points with the same host fixture. It models advancing linked folder
searches, real per-caller state, changing current module context, movable state
handles and resource/dialog callbacks. The original loader's D2 setup is
repeated before every original Main call; callback bodies use their saved A4
world. Compiled callbacks are entered through their registered pointers.

Comparisons cover all three configured copies, no-match and noncanonical true
returns, folder types/security/access flags, two simultaneous callers, empty
lists, every phase and command path, listing abort, directory switch/restore,
outer/inner allocation failure at connect/disconnect, callback-driven module
changes and preference truncation/padding/write failure/reopen. Toolbox calls,
output, directory bytes, state, stack cleanup and A5 preservation are compared.
All three original non-code resource sets are checked byte for byte.
The standard engine builds each selector into 3,300 bytes of Pascal-generated
code. The independent reviewer compared the phases, callbacks and 38-byte SDK
directory record against the original assembly and reran the initial 167
comparisons. The subsequent host-resource trace corrected the missing-resource
fixture and added failed active-type lookup, giving 168 comparisons.

The comparison caught and corrected a preference repaint mismatch: original
`$A92A` is ValidRect, whereas an initial draft used InvalRect. It also enforced
the original logical 16-bit access-bit offset rather than a signed long shift.
Long-name cases cover lengths 0, 31, 127, 128, 250 and 255. Poisoned unused
module-name tails caught a Pascal fixed-string assignment copying all 32 bytes;
the corrected code copies only the length and characters, as the original does.

## Native acceptance and deployment

The parent batch deployed the standard Pascal builds and restarted the host.
The shared selector executable is 3,300 bytes, SHA-256
`086f0c94aeef247f546781ae2d80b6267f8bbce5de7498903d19787edea6e80e`.
The live public FlatMessages plus MessageBase original/rebuilt transcript
matches byte for byte across all 1,081 bytes. After the fresh restart, the
rebuilt FlatMail native preferences display `MAIL`; Command-W save and live
resource readback preserve every prior non-code resource.

An earlier original-only FlatMail dialog displayed `MESG` despite its archived
and live MTYP containing `MAIL`. This was not reproduced after restart. The
original host/resource executable check predicts `MAIL`, and the restarted
replacement displays it. The earlier observation does not establish a
reconstruction discrepancy; its transient runtime cause was not established.

Native runtime acceptance exercised the public selector. It did not exercise
MAIL or zero-type folder routing natively. Those variants share the same
implementation and are covered with their actual resource sets by the 168
original/rebuilt comparisons. Native FlatMail evidence above concerns its
preference display/save, not mail-folder runtime routing.
