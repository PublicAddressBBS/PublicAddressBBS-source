# Thread picker and message deletion recovery

Conversion pass, 2026-12-02. Sources are `modules/ported/PickThread.p`,
`DeleteMsg.p`, and `ThreadDeleteABI.inc`. Original v1.0b4d6 AppleDouble forks
are in `extracted/PA-BBSv1.0b4d6/PA-BBSv1.0b4d6/Modules/Message Base Modules`.
Resource templates preserve XINF 0 exactly and exclude original XTRN 42 code.
Original code sizes: PickThread 4,098 bytes; DeleteMsg 1,026 bytes.

## Evidence and analysis

`cross-build/out/thread-delete-recovery` holds unmodified raw code and complete
objdump listings, plus Ghidra C exports. Ghidra cannot decode Macintosh traps;
its first PickThread export stops at those instructions. The separate
`*-analysis.raw` files substitute NOP for unsupported A-line trap instructions
only, allowing `*-flow.c` to cross-check every state branch. Those copies are
analysis inputs only; neither builds nor execution baselines use them. Memory
traps, caller cleanup and Pascal string concatenation are read from the
unmodified assembly. Decompiled stack temporaries are not authoritative ABI.
Surviving older `Msg.p` thread operations independently corroborate names,
security tests, prompt tokens and the 96-byte ThreadInfoRec SDK layout.

The original concatenator at $001C traverses its stack pointers using
predecrement (`$2461`), so strings are concatenated in push order. Literal
bytes, including spelling errors and CR/LF ordering, were read from the raw
resources rather than rewritten from recollection.

## Routine and state map

| Module/range | Recovered responsibility |
| --- | --- |
| PickThread $0102-$0128 | LongInt to decimal Pascal string |
| PickThread $0132-$01AA | Pad or truncate a string to exactly the requested width |
| PickThread $01B4-$01CA | Host signature and event dispatch |
| PickThread $01D2-$02A4 | Connect: allocate ten cleared bytes; disconnect: dispose index then state |
| PickThread $02A8-$0330 | Resolve and lock caller state; borrow and lock shared context if present |
| PickThread $0334-$03C2 / stage 0 | Refuse scan-owned changes; request rebuild; replace thread index |
| PickThread $03C6-$04DC / stage 1 | Empty list/add prompt, or enter repeating listing action |
| PickThread $04E0-$0686 / stage 2 | One numbered row per call, nonpurge annotation, abort and listing finish |
| PickThread $068A-$08E2 / stage 3 | Permission-specific numeric/letter command prompt |
| PickThread $08E6-$09BE / stage 4 | Quit, relist, add, delete, nonpurge, numeric selection |
| PickThread $09C2-$09DA / stage 5 | Empty-base add confirmation: only N rejects |
| PickThread $09DE-$0A36 / stage 6 | Background-color thread-name input |
| PickThread $0A3A-$0AF0 / stage 7 | Create thread; select returned ID/name or report failure |
| PickThread $0AF4-$0B2C / stage 8 | Prompt for deletion row |
| PickThread $0B30-$0BF2 / stage 9 | Save selected thread ID and ask destructive confirmation |
| PickThread $0BF6-$0C24 / stage 10 | Delete on exact Y; otherwise relist |
| PickThread $0C28-$0C60 / stage 11 | Prompt for nonpurge row |
| PickThread $0C64-$0CC8 / stage 12 | Toggle nonpurge, then reload index |
| PickThread $0CCC-$0CEC / stage 6666 | Dispose index, pop command, reset phase |
| PickThread $0D40-$0D7C | Unlock borrowed context and dynamically resolved private handle |
| DeleteMsg $0064-$00C8 | Signature/event gate, lock shared context, dispatch scalar private phase |
| DeleteMsg $00CC-$022C / phase 0 | Rebuild; check selection and owner/sysop/poster permission; confirm or report |
| DeleteMsg $0230-$02F6 / phase 1 | Rebuild again; exact Y toggles deletion and backs selection up; reset/pop |
| DeleteMsg $0302-$031E | Resolve shared handle after host calls and unlock |

No preferences or dialog resources exist in these originals. Other events and
unknown phases do nothing. There is no replacement-original packaging fallback.

## Host and ownership trace

Host evidence is original v1.0b4d6 CODE1 in
`cross-build/out/host-terminal/host.raw` and `host.asm`. The registered table
starts at A5+$199C. SDK names were checked against registration destinations
and trailing host symbols, not inferred from slot values alone.

- **IndexThreadInfo**, slot $01B4, registered $1EDE8, routine $24BB8-$24C58:
  switches to the conference thread resource file, counts thread resources,
  writes the signed word count, allocates a cleared count*96 handle and copies
  each indexed resource into that caller-owned snapshot. Zero count returns
  nil. It restores the previous resource file. The picker owns/disposes the
  snapshot, never the conference handle or the shared reader context.
- **NewThread**, slot $00FC, registered $1E8BE, routine $20EDA-$20F4A:
  increments conference highest ID (+42) and thread count (+40), assigns the
  new thread ID, zeroes QPointer (+82) and message count (+86), supplies current
  time (+90), then saves through SaveThreadInfo $20E38. It returns that save's
  Boolean and marks the conference folder dirty. Thus the picker intentionally
  supplies only name and noPurge; no uninitialized counters are consumed.
  Failure does not roll back conference counters in the original host.
- **DeleteThread**, slot $0170, registered $1EC06, routine $24658-$247FE:
  removes the thread resource and decrements conference thread count, walks
  26-byte message index entries, marks matching thread words with bit15 and
  decrements conference message count. It writes/updates the resource file
  and restores the previous file. Errors are logged by the host; this API
  returns no result. The picker reloads its snapshot afterward.
- **ToggleNoPurgeThread**, slot $0198, registered $1ED24, routine
  $23932-$23994: loads the named thread resource, logically negates byte94,
  marks it changed, updates the resource file, releases the resource and
  returns true; a missing resource returns false. The picker ignores that
  return and reloads its list. This flag controls automatic old-thread purge:
  $24826 tests byte94 before comparing last-post time and calling DeleteThread.
- **ToggleDeleteMsg**, slot $013C, routine $23734-$2391E: flips bit15 of the
  thread word at `(physicalOrdinal-1)*26+4`, adjusts counts, and returns write
  success. See `message-base-host-trace.md` for the full trace. DeleteMsg
  ignores this result exactly as its original $0266 does.

User+522 is the SDK SysOp byte; conference+66 is ConfOp user number. Conference
+80/+82 are MakeThreadSec/MakeThreadFlag. User+510 is security level and +512
is the user flag bitset. The required flag is one-based. Original code eagerly
reads the bit even when required flag is zero, using unsigned word arithmetic;
the no-required-flag disjunction then overrides it. The Pascal preserves that
read and arithmetic. Nonpurge annotation uses the original raw byte AND of
moderator bits and noPurge, rather than normalizing arbitrary Boolean bytes.

Context+611 means a reader owned by MsgNewScan. That module sets it at $02FE;
its control flow, traced in `message-navigation-recovery.md`, prohibits switching
threads while a multi-area scan owns the context. Context+610 requests the
reader's index rebuild. +618 is signed thread ID and +622 its display name.
The reader owns context+592 (physical index), +596 (visible selection), +600
(physical ordinal), +609 (reload request), and the Pascal rebuild callback
at +614. These borrowed values are not picker-owned allocations.

DeleteMsg calls the rebuild callback before both prompting and confirming.
Another caller may have changed the base during the prompt. The original
uses the refreshed physical selection after the second rebuild, not a saved
message identifier, and does not repeat the authorization check. Its private
slot is a scalar phase, unlike PickThread's ten-byte state handle.

## Retained original behavior

- Deletion failure still prints `Message deleted...`, decrements visible
  selection, selects the preceding physical entry and requests reload.
- Permission denial retains the typo `You did not post this mesage.`.
- Thread command prompting retains `onPuragable` and allowed string ` LNQAD `.
- PickThread stage 5 accepts everything except exact N; destructive confirmation
  accepts only exact Y. Permission checks happen in prompt construction; the
  returned command is not independently authorized again in dispatch.
- Numeric selection and deletion use the signed low 16 bits of the parsed
  number; nonpurge selection uses the full LongInt. Bounds are delegated to
  the host's numeric prompt, whose production ABI uses LongInt bounds (the
  archived older SDK declaration uses Integer, so an explicit override is used).
- Listing abort advances phase without PopAction; normal last-row completion
  calls PopAction. The host abort mechanism already owns action cancellation.
- Disconnect disposes state without clearing the host slot. Missing picker
  state is a no-op; missing shared context merely skips work and unlocks state.
  DeleteMsg requires a valid reader context and adds no new nil guard.
- Each active call retains its captured caller/context pointers. PickThread
  unlocks the saved context handle, but re-resolves its private slot using the
  current moduleID after callbacks; DeleteMsg re-resolves the saved caller's
  context handle after PopModule. These are the original reentry contracts.

## Validation status and next pass

Complete Pascal conversion and instruction/Ghidra/SDK passes are implemented.
Independent review and standard compilation are coordinated by the parent.
The user's revised order defers original/rebuilt machine execution, native
baseline/acceptance and deployment until the entire seven-module conversion
pass is complete. No deferred test or deployment is claimed here.

The next executable comparison must cover all phases and invalid phases,
connect/disconnect and absent state/context, every permission combination,
empty/index listing and abort, selection/add/delete/toggle failure, exact prompt
bytes, repeat action ownership, multiple callers with distinct states, callback
mutation/reentry, allocation/handle ownership, and all ignored-result quirks.
Live acceptance must then exercise the commands on real message bases.

Independent DeleteMsg review by the navigation restoration agent completed:
all original $0064-$0316 paths, authorization byte semantics, exact strings,
rebuild callback ownership, SDK deletion ABI, ignored failure, prior-row
selection and final handle relookup match the Pascal source. No source finding
remained. Executable and live validation remain deferred, not passed.

Independent PickThread review by the posting restoration agent completed:
all phases 0..12/6666, allocation/disposal, ACL flag-zero arithmetic, moderator
AND raw noPurge, exact prompt bytes and accepted-letter strings, exact-one
NewThread result, signed-lowword versus LongInt indexing, production input ABI
and cleanup/reentry match the original source mapping. No concrete source
mismatch remained. The reviewer requested a compiled check that `Ord(noPurge)`
preserves the raw byte. The static instruction inspection below resolves that
question; runtime comparison remains deferred.

StartRepeating is slot $0410, registered at host $1FE4C to routine $1A0F4.
Its host trace is also recorded in `folder-selector-recovery.md`: push caller
action, enable automatic pauses, clear abort, enter repeating mode. PickThread
uses this same contract, without introducing its own polling loop or extra
PopAction on the host-aborted path.

Standard BuildOnly compilation of all seven command modules passed via the
single build engine (root coordinator). No original/rebuilt execution was run.
The coordinator inspected compiled PickThread at $0864: a raw `moveb` from
`index*96-2` (record byte94), sign extension, BitAnd trap $A858 and `tstl` retain
the moderator/noPurge bit intersection without Boolean canonicalization.
That resolves the source review's compiler-lowering question statically;
executed parity remains part of the deferred validation pass.

## Executable comparison pass (2026-12-02)

The user subsequently authorized the runtime pass. `check_delete_msg.py`
executed 978 original/rebuilt scenarios successfully: phases0/1 and invalid
phases, zero/positive/negative physical selection, every combination of author
and conference-owner permission, SysOp bytes0/1/128/255, empty/Y/N/YES/lowercase-y
confirmation, host deletion returns0/1/2/255, first/middle/last selection,
rebuild callbacks changing selected physical records, host entry/context changes
across callbacks and PopModule, independent caller confirmation state, invalid
signature and unrelated events. Exact call/output sequences, shared-context
bytes, private slots, allocation/lock/disposal events and stack/A5 return were
compared. Explicit assertions verify preceding-row selection and reload even
when the host returns failure. Callbacks are actually invoked by machine code;
the fixture mutates real context fields through those callback boundaries.

PickThread's initial 331-case original/rebuilt pass also succeeded: all
phases0..12/6666 and invalid phases, moderator and noPurge raw bytes, creation
permissions and flag positions, empty/index lists, abort behavior, creation
results0/1/2/255, scan-owned refusal, allocation failure, absent state/context,
disconnect disposal, separate callers, and module/entry changes during pop.
Additional complete command journeys and exact non-code resource identity
checks are included in the final rerun. No Pascal correction was needed in
these two modules during the executable pass. Native acceptance and deployment
are separately coordinated by the parent and are not claimed by these tests.

The final PickThread run passed 336 scenarios, adding complete selection,
creation, deletion, nonpurge and quit journeys plus exact non-code resource
identity. Independent fixture review by the navigation agent confirmed callback
return widths/locations, thread-record fields and Toolbox arithmetic ABI.
Review also requested retaining initial contexts after handle replacement and
using the real reader rebuild callback. Both were added: the fixture snapshots
all initially allocated contexts, and sixteen DeleteMsg scenarios execute the
actual original Message Base callback at XTRN $2224 with dirty flag610 and
varying populated/missing/empty indexes, in both confirmation phases. These
sixteen original/rebuilt comparisons passed independently; the combined suite
completed successfully; its final total is recorded below.

Combined DeleteMsg suite final result: **994 original/rebuilt scenarios PASS**,
including the sixteen actual-reader callback scenarios. Every invocation returns
with the host stack and A5 intact. Original non-code resources match both rebuilt
packages. These results establish the recorded executable comparisons; native
terminal acceptance and installation are recorded separately by the parent.

Final stronger-snapshot rerun: **PickThread 336 original/rebuilt scenarios PASS**.
No outstanding source or fixture review finding remains for these two modules.

Fixture follow-up: the host's empty BuildMsgNumIndex result is nil, so the real
reader callback fixture was corrected from an allocated zero-byte handle to
nil. All sixteen affected original/rebuilt DeleteMsg callback scenarios were
rerun and passed; this changes no Pascal implementation or test-case count.

## Native acceptance and deployment

The completed seven-module native pass, normal Prod deployment, installed
resource verification and desktop cleanup are recorded in
[native acceptance](message-command-native-acceptance.md). Original and rebuilt
reader/picker workflows passed with two simultaneous callers. No identified
fidelity gap remains in this batch. See dev-newmodules.md for current build
identities and the accepted inventory.
