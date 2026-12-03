# Hier restoration

`modules/ported/Hier.p` and its `HierPrefsTypes.inc`, `HierPrefs.inc` and
`HierDrag.inc` recover the production hierarchy browser. Its original 15,322
bytes are in XTRN 42 of
`extracted/PA-BBSv1.0b4d6/PA-BBSv1.0b4d6/Modules/Hier.rsrc`.
Unmodified assembly and the separate Ghidra C analysis are under
`cross-build/out/file-hier-recovery`. Trap substitutions occur only in the C
analysis input; the executed baseline always uses the unmodified resource.

The normal build discovers Hier.p and packages its newly compiled XTRN with
the original passive resources. None of the archived executable is retained
in `modules/resources/Hier.rsrc`.

## Runtime map

| Original offset | Behavior |
| --- | --- |
| `$079A`, `$07FE` | Push/pop the user's 38-byte directory value on this caller's hierarchy history handle. |
| `$0866`–`$1E8A` | Native command-list editing, drag/reordering, file chooser/create/edit and main preferences; FixPath/SimplifyPath are also used by runtime output. |
| `$1E8C` | Inspect a handle's lock flag without changing its state. |
| `$1EBA` | DIRECTORY/FILE/TYPE/number substitutions and IF conditions, with fallback to the previous output callback. |
| `$2548` | Open/read/close the listing template, preserving original allocation and read-error outcomes. |
| `$25FE` | Enumerate mounted volumes and apply registered-folder access checks. |
| `$27DE` | Enumerate HFS children; exclude invisible entries; resolve System7 aliases; select folder or file handlers. |
| `$2BC4` | Lifecycle, preference entry and resumable user state machine. |

Each caller owns a 58-byte state handle: phase word0, row long2, count long6,
74-byte-entry list handle10, directory-history handle14, Str31 directory name18,
previous filter pointer50 and template handle54. Entries contain Str31 name0,
registered folder handle32 (nil for ordinary directories, -1 for files), file
type36, Str31 label40 and alias byte72. Padding and fields not written by the
original are not assigned invented defaults.

The nine phases are install filter; rebuild entries; display header; start
listing; display each entry; display footer; prompt; dispatch selected command
or item; and restore the directory after a folder handler returns. File handlers
receive the selected filename through user+3786. Registered folders copy their
38-byte directory value into user+3744 before the matching module is pushed.
The output callback uses the saved parent module ID because it may execute
under a nested child. It preserves an existing lock and restores an originally
unlocked handle after substitution. Unknown variables and unhandled conditions
delegate to the prior callback rather than disappearing.

Host slots `$0450/$0454` push/pop arbitrary byte values on a handle stack.
Hier uses them for its directory history and the host's one-byte conditional
output state. Slots `$0448`, `$0458`, `$0464` substitute strings and evaluate
numeric/string conditions. A condition is handled only when its returned byte
is exactly1; other values restore conditional state and delegate. Slot `$0428`
finds a handler with the requested XINF type and file/folder category; `$036C`
returns a directory ID and can update its VAR volume. The latter is not the
older SDK's by-value volume declaration.

The original enumerates in File Manager order, without sorting. Each child
resets the original volume, directory and alias marker. Resolving an alias
therefore cannot contaminate a later sibling. Registered-folder restrictions
compare user security and access flags; ordinary unregistered directories
remain browseable. The original folder/file distinctions and error messages
are preserved, including command push-byte tests that differ between nonzero
and exactly1.

## Validation status

The current runtime suite passes 242 original/rebuilt executable comparisons;
the preference suite passes 44. Independent review of runtime and host
semantics is recorded separately. `cross-build/tests/check_hier_runtime.py` executes original and
rebuilt entry points, actual output callback and host ABI. It compares complete
user/state/entry bytes, passive KEYS bytes, call/output sequence, file operations
and memory-manager effects. Only the verified address of the Hier output
callback is normalized; any other unexpected callback is rejected. Coverage
includes missing-resource creation, allocation failures, listing interruption,
template errors, security, volume/directory enumeration, aliases, all input
branches, exact Boolean-result gates, nested returns and simultaneous callers.
`cross-build/tests/check_hier_prefs.py` covers native callback registration,
command add/edit/remove/cancel, reorder/drag and file interactions.

The first comparison pass corrected output line-ending order. Independent
instruction review corrected the per-entry alias reset and exact Boolean
condition gate. These were implementation discrepancies, not changes to the
original behavior. Current result JSONs and independent review findings are
the evidence. Subsequent native original/rebuilt terminal and preference
acceptance, deployment and final original-resource readback also pass;
see [native acceptance](remaining-prod-native-acceptance.md).
