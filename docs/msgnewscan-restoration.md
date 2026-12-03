# MsgNewScan restoration

The production `MsgNewScan` module is being recovered as
`modules/ported/MsgNewScan.p`. Its original is the v1.0b4d6 `XTRN` 42 resource
in `extracted/PA-BBSv1.0b4d6/PA-BBSv1.0b4d6/Modules/Message Base Modules/MsgNewScan.rsrc`.
The 2,006-byte original code is retained at
`cross-build/out/message-navigation/MsgNewScan.raw`; the adjacent `.asm` is
the instruction-level reference. `cross-build/out/msgnewscan/original.c`
is an independent Ghidra cross-check, not a deliverable implementation.
Ghidra's unsupported Macintosh traps were replaced with NOPs in its separate
analysis input only. Pascal callee cleanup and trap effects are resolved from
the unmodified original disassembly and executable comparisons.

The normal build engine discovers the Pascal unit and packages its own
compiled code with the unchanged `STR ` 0 (`MSGBASE`) and `XINF` 0 resources.
No original executable is included in the passive resource template.

## Control flow and ownership

| Original XTRN offset | Recovered behavior |
| --- | --- |
| `$00D2` | Read and release the configured reader keyword string. |
| `$010A` | Validate host `$0100B002`; dispatch only events 6 and 12. |
| `$0128` | Event 12, `NEWM`: push module, resolve current caller after the push, select this module. |
| `$0190` | First active invocation: locate reader by keyword, require its existing private state, alias that state into the scanner's module slot, then return. Missing reader and missing state print distinct errors and pop. |
| `$02AE` | Lock the shared outer state and inner reader context. Only the inner context is unlocked at the common return. |
| `$02F6` | Phase 0 saves caller context/filter, starts at the host's root folder, marks scan-owned reading and prints the scanning notice. |
| `$0384` | Phase 1 resumes a thread snapshot, or searches `MESG` folders and checks minimum security plus required access flag. The linked-list cursor always advances after a found folder, including denied folders. |
| `$048C` | Phase 2 loads this user's quick-scan serial for the selected thread, clears selected/visible/physical ordinals and advances. |
| `$04DA` | Phase 3 searches from physical ordinal zero. A match sets reader reload/display/rebuild flags and stage 4, clears advance-area, saves scanner phase 666, pushes and selects the reader. A miss resumes area scanning. |
| `$0572` | Phase 100 obtains the conference's thread snapshot. Nonpositive count disposes a nonnil snapshot immediately. |
| `$05C2` | Phase 101 copies a signed thread ID and name from each 96-byte record. Exhaustion disposes the snapshot and resumes folders. |
| `$0652` | Phase 666 resumes scanning when reader context byte 612 is nonzero. Otherwise it disposes the thread list, clears scan-owned mode and pops, deliberately retaining the reader's current context/filter. |
| `$0694` | Phase 999 completes an exhausted scan: dispose snapshot, reset scanner/reader stages, restore caller context and prior text filter, then pop. |

The 38-byte outer state belongs to Message Base. The scanner borrows the same
handle rather than allocating a new state. Offsets 22, 24, 28, 32, 34 and 36
are scanner phase, next folder, thread snapshot, thread count, next thread and
whether a new message has been found. The packed Pascal record preserves the
byte at 36 and existing reader fields at 0–20. The inner 882-byte context is
the already restored Message Base ABI. The scanner does not dispose either
shared handle. Its only owned allocation is the host-returned thread snapshot.

User/context pointers are captured for active processing, matching the
original. The event-12 entry intentionally resolves the user after PushModule;
the phase-3 nested reader selection intentionally uses the captured user.
These are separately tested with host callbacks changing the active caller.

## Host semantics

The original host is v1.0b4d6 CODE 1 in
`cross-build/out/host-terminal/host.raw` and `host.asm`.

- FindFolderInfoByType, slot `$0188`, host `$12B9E`, searches starting at the
  supplied handle and writes the matching handle back. `MESG` is the folder
  type, distinct from the module's `MSGS` category. Folder +334 is required
  access flag, +336 minimum security, +338 next linked folder and +346 its
  conference. User +510 is security and +512 begins flag bits. See the
  [folder selector trace](folder-selector-recovery.md).
- LoadMsgQScan, `$0118` → `$2169E`, reads the caller/thread's saved serial,
  not a visible message number. Missing data yields zero. HasNextNewMsg,
  `$0148` → `$23FC8`, advances a VAR physical ordinal and checks thread plus
  newer serial. This scanner supplies a local zero ordinal on each search;
  unlike NextNewMsg, it copies that ordinal to the context only on success.
  See [host scan semantics](message-navigation-recovery.md).
- IndexThreadInfo, `$01B4` → `$24BB8`, returns a caller-owned snapshot of
  96-byte thread records. ID is a signed word at 0 and name a Pascal string
  at 2. The saved LongInt thread at context 618 is sign-extended, with its
  low word 620 passed to host quick-scan calls. See
  [thread index trace](message-thread-delete-recovery.md).
- PushUserDirVars/PopUserDirVars, `$043C/$0440` → `$18BD2/$18C18`, save/restore
  the context handle at user +3736 on user +3740. They do not save output
  callbacks; the scanner saves/restores user +2718 itself. See
  [context ownership trace](message-base-host-trace.md).
- Reader context byte 611 marks scan-owned reading; byte 612 tells this
  scanner to advance areas after reader exhaustion. Original reader and
  NextMsg/NextNewMsg consumers establish both meanings, documented in
  [scan-owned navigation](message-navigation-recovery.md).

## Output and preserved behavior

The complete original byte strings are preserved, including unequal line
spacing: scanning is `CR LF LF text CR LF`; no-new is
`CR LF text CR LF LF`; the two errors use `CR LF LF text CR LF LF`.
The `$12` bytes visible after text literals in the raw image are outside the
Pascal string lengths and are not sent. Output comparisons reject ANSI,
whitespace or control-byte differences rather than normalizing them.

The original suppresses the no-new notice only when byte 36 is exactly 1.
Other condition bytes use nonzero truth. Reader-stop and scan-exhaustion
cleanup intentionally differ. Unknown phases and unrelated host events are
no-ops. No preferences editor or startup allocation exists in this module.

## Validation status

The normal Pascal build passes with 3,254 bytes of compiled code. The
`cross-build/tests/check_msgnewscan.py` suite passes **661 original/rebuilt
machine-code comparisons**, including every continuation, exact output,
callback order/arguments, full outer/context/user memory, lock/disposal
operations, failed searches, thread enumeration, malformed flag words,
reentrant module pushes and complete interleaved two-caller exits. The
independent reviewer corrected the fixture's original shared context stack to
use a separate stack for each caller, matching the traced host.

Execution caught and corrected two restoration errors before acceptance:
literal alignment bytes and unequal notice line spacing were mistaken for
output; MPW's same-sized `Str255` assignment overwrote the unused context tail
when copying a thread name. The corrected implementation copies only the
Pascal string length plus its length byte, matching original `$0630`.

Independent source/SDK review finds no outstanding discrepancy. A separate
`cross-build/tests/check_msgnewscan_independent.py` adds **18 passing
comparisons** for relocated code across all eight phases/two callers and
negative thread IDs passed unchanged as signed low words to host calls.
Results are in `cross-build/out/msgnewscan/comparison.json` and
`independent-controls.json`.

Actual BBS original/rebuilt acceptance and deployment pass. The paired native
scan covers unread public messages, threaded and unthreaded areas, early Quit,
resume, reader continuation/exhaustion, repeated no-new output and two callers
with independent cursors. Final installed readback preserves original passive
resources. See [native acceptance](remaining-prod-native-acceptance.md).
