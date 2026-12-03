# Post and Post Reply recovery

Recovery pass, 2026-12-02. Source review and compilation were completed
before executable comparison, in the user's requested order. The subsequent
authorized executable comparison pass is recorded below; native acceptance
and deployment are tracked by the coordinating agent separately.

## Provenance and source map

Originals: PA-BBSv1.0b4d6 Modules, extracted AppleDouble resource forks.
Post XTRN 42 is 2,592 bytes; Post Reply XTRN 42 is 1,166 bytes (resource name
`Post` in both). Original non-code resources are retained as templates in
`modules/resources/Post.rsrc` and `PostReply.rsrc`. Reply's KEYW 0 is `POST`.
Neither module has a preferences editor or installs any editor callback.
The host's configured editor owns editing and returns its text handle.

Original XTRN SHA256: Post
`c45bda724df8971c5ae5112df88602f58675d976f42ce7003506df975942ba54`;
Post Reply
`2cd107c55bf5e50a4cb3fb9a12b433e3b2978dd7ca2e17d74715b1843c63e8d4`.
The build templates were compared as resource dictionaries against the
originals: all non-code data, names, IDs and attributes match exactly.

`modules/ported/Post.p`, `PostReply.p`, and `PostingABI.inc` implement the
complete active-entry flows. Other events are intentionally no-ops as in
the originals. There is no executable passthrough or assembly replacement.

| Original XTRN offset | Recovered behavior |
| --- | --- |
| Post $0204, $0222 | Signature/event guard; resolve caller and lock shared context |
| $025E | Posting access check, recipient prompt or preselected recipient lookup |
| $03F4 | Resolve recipient, correct echoed spelling, All/unowned destinations |
| $05B8 / $064A | Title prompt and empty-title cancellation |
| $0694 | Save editor start time; enter configured editor |
| $06C2 | Editor cancellation, posting-credit compensation, anonymity gate |
| $07F2 | Exact single `Y` sets anonymous byte |
| $081C | Complete sender/thread fields; count post; write and dispose editor text |
| $08B0 | Restore selected-number scratch, clear 286-byte draft, reset phase/pop |
| $0912 | Reload saved caller's context handle and unlock |
| Reply $0290 / $02BE | Guard, lock, owner rebuild callback |
| $02F6 / $030C | Selection bounds; resolve KEYW 0 with Link(0,0) |
| $0324 | Copy author, anonymity and title to reply draft |
| $0350–$03CA | International comparison of RE: and RE(; bounded Re: prefix |
| $03CC / $03DA | Failed link or no-selection pop; latter emits original error |
| $0428 | Unlock saved caller's context after host routing |

Disassembly/raw binaries and Ghidra C are retained in
`cross-build/out/posting-recovery`. Ghidra cannot decode Macintosh A-line traps.
Separate `*-analysis.raw` copies replace only Main's trap instructions with
NOPs so the C cross-check covers all nine Post cases and Reply branches.
The untouched raw/assembly remain authoritative for memory manager calls and
stack cleanup. C has expected fictitious stack temporaries because it does not
understand Pascal callee cleanup; it is a control-flow cross-check, not source.

## Host and SDK meanings

Host is Public Address (FAT) v1.0b4d6, CODE 1 in
`cross-build/out/host-terminal/host.raw`. Registration table base is A5+$199C.

* Link slot $0070 registers $264E0 at $1E504–$1E51A. It resolves KEYW through
  $3B106, resolves the resulting keyword through $26390, and on success writes
  the destination module number to the current caller's +902. Thus Reply sets
  its draft after scheduling Post; it does not call Post synchronously.
* EnterEditor slot $00B0 registers $3141E. It resolves the configured editor
  keyword at system preferences +14, pushes module action via $24EDA, sets
  caller+902, saves input through $18C62, and puts caller+2728 into editor mode
  4. Post resumes phase 5 when that editor returns. Text at caller+2738 is owned
  by Post after return; WriteMsg borrows it and Post disposes it.
* GetSecurity slot $0334 registers $1B3E8. It saves the resource file, selects
  the security file, gets the resource for the requested security level, then
  restores the prior file. The returned resource handle is released, never
  disposed by Post. SDK SecLevRec documents +3 canPostAnony, +42
  enforcePostCreditSystem, +44 CreditsPerMinPost. Source uses explicit offsets
  and nonzero-byte tests to preserve the original ABI and Boolean behavior.
* GiveCredits slot $03A0 registers $18A2A. The first LongInt is credit amount;
  second is user number. For an online user it increments caller+518 credits
  and, unless caller+896 suppresses it, +874 session credit accounting, then
  persists the user with $1B102. Offline it looks up the user and writes their
  updated credits. Post's elapsed seconds multiplied by signed credits/minute
  and divided by 60 is therefore posting compensation, not a time refund.
* InputBGColorString slot $0178 registers $3124A. It stores the final word at
  caller+1702 and enables background input coloring at +1701. Post passes 5.
  That word is background color, not input history or a command identifier.
* FindUser $00A0 registers $1A608; FindUserByNum $01FC registers $1A51C. SDK
  UserRec starts with long user number and Pascal handle at +4; Post uses only
  those fields in the returned 554-byte record. Caller+523 is useANSI.
* WriteMsg $00B8 registers $2319E. Its SDK arguments are conference handle,
  borrowed charsHandle, var 286-byte MsgHeaderRec. Post ignores its Boolean
  result and disposes the text on either result. System preferences+86 is
  postsToday and increments before the call, including a failed write.
* Conference+38 is AllowAnon and +128 IsECHO in SDK ConfRec. Post only offers
  anonymity when AllowAnon is nonzero, IsECHO is zero, and security permits it.
  The shared Message Base draft starts at +298; selected visible number is
  +596; selected thread LongInt is +618 (low word +620). See the container's
  host trace for the context owner and rebuild callback.

## Retained original behavior

The access denial is `(AccessSec > caller SecLev) AND (AccessFlag=0 OR flag set)`.
It reads conference+70/+72, not the separate PostSec/PostFlag at+74/+76.
This surprising expression is confirmed by both instructions and C and is
preserved. The original eagerly evaluates flag bits even for flag zero, using
unsigned word shift arithmetic. No ACL redesign is included.

Recipient-name correction is exact, case-sensitive before canonical output;
it erases with backspaces plus canonical spelling, and uses ESC[K only for
more than two spare columns on an ANSI caller. Original output bytes, color
controls, prompt defaults, lengths and background color are retained.
String writes preserve unused tail bytes. Reply comparison uses the original
International Utilities IUMagString selector $000A, not ASCII folding.

Post stores its phase directly in the caller's private four-byte slot. It
temporarily uses context+0 as an editor start timestamp, then restores +596
on submission or exit. Anonymous `N` does not clear an already-set draft byte.
Empty recipient means All; unresolved nonempty recipient gets user number -1.
Post has no preferences resources or preference-event behavior to recreate.

## Validation boundary

Assembly mapping, Ghidra control-flow cross-check, SDK and host tracing are
complete for this conversion. Root and a separate subagent reviewed source
independently. The review caught the distinction between the original
out-of-line comparison helper's ADED autoPop trap and the correct A9ED inline
declaration; the source now follows official StringCompare.p. It also
corrected the semantic names for conference+70/+72 to AccessSec/AccessFlag.
All nine Post phases and Reply's complete flow passed the resulting source
review with no remaining concrete finding. Root additionally checked the
phase and ownership transitions and independently extracted all five original
output strings for comparison. The combined standard-engine BuildOnly pass
completed all seven message command modules, including Post and a rebuilt
PostReply with the corrected inline trap; packaged non-code resources match
the original templates.

## Original/rebuilt execution, 2026-12-02

`cross-build/tests/check_message_posting.py` passes **368 paired scenarios**.
Each runs the original archived 68K code and the newly compiled Pascal code
under equivalent host state, comparing calls and exact output bytes, both
callers' complete shared contexts and private slots, draft headers and written
message text, credits and post counts, disposal/release/lock behavior, and
international comparison arguments. Entry checks require preserved stack/A5.

Coverage includes inert lifecycle events and signature rejection; all nine
Post stages; access security/flag combinations including eager flag-zero and
high-bit cases; preset/missing/unowned/All recipients and canonical name erase
behavior; blank, normal and bounded titles; editor entry, abort and return;
missing security resources, credit/anonymity/echo combinations and noncanonical
Boolean bytes; signed credit rates, minute rounding and 32-bit arithmetic;
exact Y recognition; successful and failed writes with disposal and counter
overflow; draft cleanup and unexpected phases; Reply selection bounds, failed
links, changing rebuild selection, preserved author anonymity, international
prefixes and short/long titles. Two complete interleaved-caller journeys run
the editor and submit both messages, with and without anonymity. Host callbacks
also mutate active entry/module and the popped shared handle to verify that
the original saved caller and dynamic routing rules remain intact.

Execution exposed and fixed a second compiler compatibility issue: MPW
`Copy(s,1,3)` returns empty for a shorter string, while the original compiler's
helper at Reply $01D2–$020E clamps the requested length. `SamePrefix` now leaves
strings of length 0–3 intact and truncates only longer strings. A separate
agent reviewed the correction against the original helper, then the rebuilt
PostReply passed the entire suite. This preserves original behavior; it is
not a feature change. No remaining executable comparison mismatch was found.

The fixture models the International Utilities call with Roman case/accent
folding and compares exact bytes/lengths supplied by both binaries; it does
not substitute for running every language's system collation tables. The
original out-of-line ADED autoPop helper and rebuilt inline A9ED have separately
modeled stack frames. Bitwise Toolbox traps were checked against ToolUtils.p
(A858 AND, A85B OR, A85C shift), avoiding an initially incorrect fixture map.

Validated MacBinary SHA256:

* Post: `3f91ccd99c33b5cdfa2d2103e1b72636fe646ad1f599141100320701a0626ccf`
* PostReply: `31a37cfdb46814b68554de4d625e17823e5894aac6df5d2e3fd5e82121ba7397`

Native BBS acceptance and installed resource readback are not asserted by
these machine comparisons. This agent did not deploy or manipulate the guest.

### Independent fixture review and reader integration

The thread/deletion restoration agent reviewed host callback argument/result
locations against SDK declarations (FindUser, FindUserByNum, WriteMsg,
GiveCredits and the editor handoff), all nine Post phases and the complete
interleaved two-caller journeys. The IUMagString trap handles the original
ADED auto-pop helper's stacked return address separately from the inline A9ED
call; result placement and Pascal argument removal are correct. Exact comparison
input bytes are captured, so replacing the original international call with
ASCII logic cannot silently pass these fixtures. Roman folding remains a
controlled host model, not proof of every localized system collation table.

Two concrete fixture coverage findings were addressed: initial context snapshots
are now retained even when user+3736 is replaced, and Reply now additionally
executes the actual original Message Base rebuild callback at XTRN $2224,
with dirty610 and populated, changed and empty indexes. Raw conference,
callback and editor handles are compared rather than reduced to booleans or
zeroed out. The complete strengthened suite passed **376 original/rebuilt
scenarios**. Empty BuildMsgNumIndex now returns nil as the original host does;
a focused rerun of all eight real-reader Reply cases passed after that fixture
correction. No remaining concrete fixture-review finding was identified.

## Native acceptance and deployment

The completed seven-module native pass, normal Prod deployment, installed
resource verification and desktop cleanup are recorded in
[native acceptance](message-command-native-acceptance.md). Original and rebuilt
reader/picker workflows passed with two simultaneous callers. No identified
fidelity gap remains in this batch. See dev-newmodules.md for current build
identities and the accepted inventory.
