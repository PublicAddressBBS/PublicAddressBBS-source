# Production Message Base recovery

The public `Message Base` and `Message Base (MAIL)` share the same 13,914-byte
archived executable, named `Messages`. Their independent XINF/MPRF resources
select `MSGBASE` and `MAILBASE` and retain different command lists. The Pascal
units `MessageBase.p` and `MessageBaseMail.p` compile the shared
`MessageBaseCore.inc` and `MessageBasePrefs.inc` through the standard engine.
All twelve non-code resources are preserved per instance.

## Routine map

| Original XTRN offset | Recovered routine |
| --- | --- |
| `$042C–$18DD` | Native preferences, command editor, list dragging and callbacks; see the preferences recovery record. |
| `$18DE` | Handle-lock test used by the output callback. |
| `$190C` | `MBFilterText`: message substitutions, conditional sections and forwarding to the enclosing host filter. |
| `$2224` | `MBRebuild`: recreate visible record-number index and retain the selected physical record number. |
| `$22EA`, `$2318`, `$243C` | Main dispatch, preferences open and initialization/defaults. |
| `$2906`, `$2922`, `$2A54` | Shutdown, caller allocation and caller teardown. |
| `$2B2E–$335E` | Active state machine: folder selection, thread selection, read/display, prompt, child command, return and exit. |
| `$3362` | Maintenance marks every caller's index for rebuilding. |

Assembly and Ghidra C are in the ignored
`cross-build/out/messagebase-recovery/` directory. Ghidra identifies the broad
dispatch and field accesses, but unknown Macintosh trap instructions truncate
parts of its control flow and Pascal callee cleanup confuses stack variables.
Instruction flow and original/rebuilt execution are authoritative for these
parts; C is a cross-check, not an implementation substitute.

## Host and shared-state semantics

The module uses the Prod host layout, including users at30, modules at42,
folder tree at138, event152, module166, entry172 and procedure table274.
Each caller owns a 38-byte private state and an 882-byte message context.
Entering sets the host's shared context handle at user3736, and replaces the
current output-filter callback at user2718 while preserving the enclosing
callback. Child modules operate through that context; they do not share one
global message selection across callers.

The context stores the conference handle, message header/text, quick-scan
cursor, visible physical-record index, current visible index/physical record number, reload/display/
rebuild requests, a callable rebuild entry, current thread and a pointer to
the parent preferences handle. The key offsets are annotated beside the
Pascal state declaration. The original code's uses distinguish these fields:
`BuildMsgNumIndex` writes the record-number index/count, `ReadMessageByNum` writes the
header/text, and Load/SaveMsgQScan manage the persisted cursor. A rebuilt
index relocates the selected physical record number; if it no longer exists, selection
is cleared. This preserves selection by physical index record across index rebuilds.

The native output-filter services are:
string/raw-byte substitution at `$0448/$044C`,
conditional-state push/pop at `$0450/$0454`, numeric comparison at `$0458`.
The module handles MESSAGEBASE, THREAD, NUMMESSAGES, NUMBER/#, SUBJECT,
FROM/FROMNUM, TO/TONUM, MESSAGE and DATE. IF THREAD/THREADING and their negated
forms use conference AllowThreads; numeric conditions use the corresponding
message values. Unrecognized expressions restore the pushed condition state
before invoking the saved enclosing filter. A caller already skipping a
conditional section forwards immediately. The numeric callback must return
exactly byte1 to count as handled, as established by `$1E2E–$1E32` and its
repeated branches; independent review caught and tests reproduce this detail.

Preferences command rows contain a complete 514-byte host AcceptRec plus
return-to-parent, requires-threading and may-change-messages flags (518-byte
stride). The original copies the whole AcceptRec into each prompt allocation,
including unused string storage. The command destination is also an access
check: inaccessible commands are omitted from the caller's autoaccept list.
Returning child commands request reload/reindex only when their resource flag
says they may add or remove messages. These flags are not inferred from the
command's name.

## Preserved original limitations

No deliberate behavioral changes are introduced. Prompt AcceptRec allocation
is unchecked, as in the archive. Caller disconnect disposes the visible index,
scratch, context and outer state, but does not independently dispose the
context's current message text or clear the caller's private slot; the usual
module exit path releases the text first. This preserves observed ownership
behavior rather than adding unrequested maintenance fixes. Preference defaults
also retain the original block-copy tail bytes and list-removal resource-size
behavior documented by the preference tests.

Independent review also identified the original's signed 16-bit command-field
displacements. With sufficiently long edited lists, individual fields wrap
before the resource base (first visible at row63's flags). The Pascal retains
the exact per-field effective addresses, including the keyword instruction's
fixed +20 outside its signed indexed displacement. Boundary comparisons use
distinct surrounding bytes so accidentally widened addressing cannot pass.
The stock public/mail lists contain only15/14 commands. Repairing the original
overflow would be a separate, explicit behavior change.

## Validation

`cross-build/tests/check_message_base.py` compares both executable variants
with the archive under equivalent host calls and state. It covers all configured
public/mail commands, valid/invalid folders, threaded/nonthreaded bases, failed
links, numeric selections, read/display/rebuild combinations, every substitution
and condition family, noncanonical numeric callback returns, missing allocations,
two callers, maintenance, callback lock preservation and changed host module IDs.
It invokes the actual installed text-filter and rebuild callbacks, including
when a child module is current. It also verifies exact non-code resources.
`check_message_base_prefs.py` covers the native editor's executable callbacks,
defaults and resource writes. The parent restoration record reports independent
review and native acceptance separately from these executable comparisons.

## Original host traces

These offsets refer to the original Prod host CODE 1, recorded in
`cross-build/out/host-terminal/host.raw` and `host.asm`.

* `$18BD2` PushUserDirVars (slot `$43C`) pushes the four-byte context handle
  at user+3736 onto the stack handle at user+3740. `$18C18` PopUserDirVars
  (slot `$440`) restores it through PushData `$3BAD8`/PopData `$3BB34`.
  These services save shared directory context, not the output callback.
  The Pascal names now reflect that distinction; two-caller exit tests assert
  restoration of separate enclosing contexts and separately saved filters.
* `$24872` BuildMsgNumIndex loads the conference through `$58F6`, scans its
  26-byte index records using the file refnum at conference+132, and selects
  records whose thread word at +4 matches. It returns an array of **one-based
  physical index-record ordinals** and writes its count, returning nil when
  empty. The values are neither visible list positions nor persistent IDs.
* `$20A54` ReadMessageByNum seeks `(recordNumber-1)*26`, reads that record,
  and loads text from its +0 reference. At `$20AF6�$20B00` it advances the
  caller's quick-scan cursor to the maximum of its previous value and the
  record's +6 sequence, also copied to MsgHeader.QScan at header+198.
  Thus context+588 is the highest-read sequence; +596 is visible selection;
  +600 is physical record number. These are three distinct quantities.
* `$2169E` LoadMsgQScan obtains the cached file ref through `$215E4`, seeks
  `(userNumber-1)*4` and reads the cursor, returning zero on missing/error.
  `$2174C` SaveMsgQScan creates a missing file, zero-fills through the selected
  user slot and writes its four-byte cursor, returning success as a Boolean.
* `$5394C` AddStringToListText (slot `$448`) and `$53AFC` (slot `$44C`) append
  string/raw output synchronously with formatting. `$450/$454` are generic
  PushData/PopData used here for suppression byte user+2769 on stack+3044.
  `$54B00` HandleNumericIfVar (`$458`) returns whether it recognized the
  condition and separately sets suppression when the comparison is false.
  Its return is **not the condition's truth value**. `$54E08`
  StandardVarFilter handles forwarded tokens and nested IF state. The token
  lives at user+2788 and the current no-argument filter at user+2718.
