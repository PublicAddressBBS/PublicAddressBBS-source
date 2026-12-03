# Message navigation recovery

Conversion pass, 2026-12-02. This document covers `NextMsg`, `PrevMsg` and
`NextNewMsg` from Public Address v1.0b4d6. Pascal implementations are in
`modules/ported`, sharing `MessageNavigation.inc`. The resource templates in
`modules/resources` preserve original XINF 0 and omit original executable code.

## Evidence and source mapping

Original AppleDouble resource forks are under
`extracted/PA-BBSv1.0b4d6/PA-BBSv1.0b4d6/Modules/Message Base Modules`.
Analysis artifacts are under `cross-build/out/message-navigation`: original
XTRN 42 `.raw` files, full `.asm` listings, raw Ghidra `.c` exports and
`.analysis.c` exports. XTRN sizes are 560, 496 and 804 bytes respectively.

Original XTRN SHA-256 identifiers:

- NextMsg: `538a88d137cfa40cb5d02457d32e6e1a4eb748551b3ece6d7b860a09a2daecda`
- PrevMsg: `c0513c60995829d2a70c213dd87e1511a06eed38d764dd63882ee6a3a46f22fa`
- NextNewMsg: `41f53149b81984ae73ec67fc1ead6f03ccfd3404baf37e97630d384aa9a47979`

Parsed resource comparison confirms every template equals its original resource
map with only XTRN 42 removed, including resource data, name and attributes.

All three Main routines start at $0064; the signature check accepts $0100B002
and only XUserActive (6) dispatches. The $001C routine is the Pascal string
concatenator, not module behavior. Its argument traversal establishes that
all navigation notices have `CR LF LF + text + CR LF`, with SendANSIString's
Boolean argument true. Neither module-global state nor preference UI exists.

| Module | Original range | Recovered behavior |
| --- | --- | --- |
| All | $0084-$00BA | Resolve caller, lock shared context, invoke owner's rebuild callback |
| NextMsg | $00BC-$00F2 | Signed bound check, increment visible selection, map physical ordinal, request display/reload |
| NextMsg | $00F6-$0132 | Save scan cursor, set scan continuation flag, additional pop |
| NextMsg | $0136-$01B0 | Empty/no-more notices |
| NextMsg | $01B2-$01C8 | Pop then reload caller's context handle and unlock |
| PrevMsg | $00BC-$013E | Empty and first-position notices |
| PrevMsg | $0142-$016C | Decrement selection, map physical ordinal, set reload then display |
| PrevMsg | $016E-$0184 | Pop and unlock |
| NextNewMsg | $00BC-$00E8 | Signed bound check and host HasNextNewMsg call |
| NextNewMsg | $00EA-$013E | Search visible index for returned physical ordinal; reset both selections on missing match |
| NextNewMsg | $0142-$01BC | Failed search: finish scan or no-more-new notice |
| NextNewMsg | $01C0-$027A | Already at end: finish scan, empty notice, or no-more notice |
| NextNewMsg | $027C-$0292 | Pop and unlock |

Ghidra's unmodified exports stop at the unsupported HLock trap. The separately
named `.analysis.raw` files replace only HLock/HUnlock opcodes with NOPs so
Ghidra can recover the remaining branches; they are never build inputs. These
exports independently show the selection comparisons, index walk, reset and
scan branches. Ghidra cannot infer the Pascal callee-cleanup callback signatures:
its stack temporaries and inferred argument/result locations are artifacts.
Call ordering and ABI are resolved against the original instructions and SDK.
Lock/unlock behavior is recovered from the unmodified originals, not the
analysis copies. No execution comparison is claimed by this C cross-check.

## Shared state and host semantics

The user pointer is captured once from host users+30 and entry+172. User+3736
holds the borrowed shared context handle. Its pointer is captured after HLock;
the context+614 Pascal callback receives the original globals pointer. It is
the owner Message Base's MBRebuild callback, installed by the container and
responsible for refreshing stale selection/header/index state. Navigation
does not allocate, dispose, reset or replace the context or index.

After host calls, the originals keep using the captured caller/context pointers.
The final HUnlock re-reads the handle from that captured caller's +3736 field,
even after PopModule. The port mirrors this instead of consulting a potentially
changed host entry or caching the initial handle for unlock.

The include documents every used context offset. The selected visible index
at596 and physical disk ordinal at600 are different quantities. The array at592
maps one to the other; index count is604. Context+0 is the display selection.
Bytes608/609 request display/reload; these commands do not clear other flags.
The low word620 of the signed thread field618 is passed to host calls.

### Scan-owned navigation

Original MsgNewScan, also extracted/disassembled in the analysis directory,
establishes the previously uncertain flags:

- $02FE sets context611 when entering scan-owned reader mode.
- $0544 clears context612 immediately before pushing the reader ($0558), then
  stores scan phase666 at $0548.
- $0656 tests context612 on phase666 reentry. A nonzero byte resumes scan phase1;
  a zero byte ends the reader's scan interaction. $067C/$06AA clear context611.

Thus611 is `scanOwnedReader`, and612 is `advanceScanArea`. On exhaustion,
NextMsg and NextNewMsg save the quick-scan cursor, set612 and pop twice: once
inside the scan branch and once at their common epilogue. Save failure does not
prevent continuation. The two calls are intentional recovered behavior.
MsgNewScan itself is a contract source, not a restored module in this batch.

### Host search

The v1.0b4d6 host raw/assembly in `cross-build/out/host-terminal` contains
HasNextNewMsg at $23FC8, named by the trailing HASNEXTNEWMSG symbol at $24085;
registration is $1EAE4. SDK slot $0148 declares conference handle, thread word,
VAR physical ordinal, quick-scan cursor, Boolean result. The host validates the
conference through $58F6, compares the cursor with conference+52, seeks to
`26 * physicalOrdinal` in the index file (+132), then increments the VAR ordinal
before each 26-byte read. A record is selected when its thread word matches and
its serial exceeds the cursor. Read failure ends the scan with false; the VAR
ordinal can still have advanced. The port passes the actual context field by
reference and does not roll it back on failure.

SaveMsgQScan is host $2174C, registered at $1E9A8, SDK slot $011C. Navigation
passes conference, captured caller's user number (+290), low thread word and
context cursor588 unchanged; its Boolean result is deliberately ignored.

## Preserved edge behavior

PrevMsg checks selectedIndex=1, not <=1. It retains the original unchecked
decrement for other values, including zero. NextNewMsg searches from index one
and selects the first duplicate match. A successful host search whose physical
ordinal is absent from the visible index resets both selections to zero and
still requests display/reload. A failed search says "no more new messages";
an already-last selection says "no more messages". End-of-scan handling takes
precedence over the empty-base notice. These are preserved, not redesigned.

## Validation status

Instruction/source and Ghidra cross-check passes completed for these conversion
sources. Independent source review passed after the framing correction below.
After the user authorized executable validation, comparison exposed a concrete
compiler-layout mismatch: MPW allocates an unpacked `Byte` subrange as a word,
so the original NavContextRecord declaration moved the callback from614 to620
and generated word stores for byte flags. Changing it to `packed record`
preserves every declared offset. The thread/deletion reviewer independently
confirmed the correction and that earlier fields remain unaffected. The standard
engine rebuilt all three Pascal modules.

`cross-build/tests/check_message_navigation.py` passes **408 original versus
rebuilt machine-code scenarios**. Every active call executes the actual original
Message Base callback at XTRN+$2224, loaded separately, including index
disposal/rebuild, disappearing selections, reorderings and duplicate physical
ordinals. It is not replaced by a no-op callback.

Comparisons cover full 882-byte contexts and both 4096-byte caller records,
output bytes, SDK call order/arguments, lock/unlock/disposal and entry stack/A5
preservation. Cases include ignored events/signatures, empty/first/last/outside
selections, negative and zero positions, scan flags0/1/128/255, successful and
failed cursor saves, host search result0/1/128/255, failed searches that mutate
the physical ordinal, missing search results, alternating callers, and routing
or shared-handle changes during search/pop. Explicit assertions check expected
output framing, movement, two pops on scan exhaustion and final unlock of the
captured caller's current handle. Non-code resources match the originals exactly.

Independent fixture review corrected empty BuildMsgNumIndex results to nil,
matching host $24872, and expanded snapshots to include replacement contexts
and index contents. The complete 408-scenario rerun still passes.

Validated XTRN SHA-256 and sizes:

- NextMsg, 904 bytes: `0840839a0ae23437502c0525ae04d386f50f6f889daf7b1c20ed4a27bb81b2ec`
- PrevMsg, 724 bytes: `a22afa93ead952de47d8f028864cde0962d5d8057bc6c080e1d99928a9083aeb`
- NextNewMsg, 1,076 bytes: `1b943932e315758a8b2dff2d4d6525384c568024e74f3355227dc8534aeff521`

Host index creation/search/save and module-stack transitions are controlled
through ABI-faithful fixture callbacks; the comparison does not itself execute
host file I/O or constitute native acceptance. Live acceptance and deployment
are coordinated separately by the parent task, not claimed by this machine-test
result.

### Independent source review

The thread/deletion restoration agent independently reviewed NextMsg, PrevMsg,
NextNewMsg and MessageNavigation.inc against each original instruction path,
SDK signatures and the recorded host/shared-context contracts. One concrete
finding was corrected: the shared notice helper initially reversed its CR/LF
framing; the original predecrement concat traversal establishes
`CR LF LF + message + CR LF`. The corrected source was re-read against the
literal references. No further source mismatch was found in signed selection
bounds, first-match index search, missing-match reset, failed-search mutation,
scan cursor saves, two-pop continuation, callbacks or post-pop handle lookup.
This is an independent source review, not an executable or live test result.

## Native acceptance and deployment

The completed seven-module native pass, normal Prod deployment, installed
resource verification and desktop cleanup are recorded in
[native acceptance](message-command-native-acceptance.md). Original and rebuilt
reader/picker workflows passed with two simultaneous callers. No identified
fidelity gap remains in this batch. See dev-newmodules.md for current build
identities and the accepted inventory.
