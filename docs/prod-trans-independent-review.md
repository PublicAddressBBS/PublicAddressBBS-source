# Trans independent source review

Source review completed, 2026-12-02. This is an independent source/ABI review, not a
claim of deployment or live acceptance. The implementer owns fixes and executable
comparisons. Original authority: `.pa-local/prod-restoration/Trans-prod-68000.asm`.

## Concrete findings sent to the implementer

- Listing stages 12, 40, 45, 48, 51 and 53 require description byte 88
  (Validated) or caller byte 522 (SysOp). Original gates are at $1E12, $40E4,
  $442C, $45F2, $4798 and $48FA. A rejected description returns without
  disposing it; preserve this original ownership defect. Stage 53 updates its
  new-scan watermark only after passing the gate. Stage 3001 has the same gate;
  the implementer found that instance independently.
- Every size-to-K conversion uses 1024, not the surviving Dev source's 1000:
  MakeList $6B8; batch limits $1EF4/$1F80; local-upload accounting
  $30CC/$30EC/$3132; download accounting $6262/$6294/$62F8; upload accounting
  $67A6/$67C6/$67F4.
- MakeList's OpenFile call includes permissions word 1 at $5BC before the
  procedure-table call at $5C6. The old five-argument SDK call is incompatible.
- Each listing temporarily sets captured caller byte 3735 and restores it
  afterward, including across callback changes to ActiveEntry. Host tracing
  identifies it as output word wrapping; see host-output-word-wrap-trace.md.
  Source review confirmed the capture/restore structure of the wrapper.
- Completed-transfer loops decrement their index even when FileGood is false
  ($6446 and $681E). The surviving source decremented inside the good-file
  branch and could loop indefinitely.
- Both completion loops iterate **NumFiles**, not NumGoodFiles: $6152 and
  $65B0 read word 284, which is also the queue length used by listing $4F00,
  removal $518A/$58E0, cleanup $6836 and disconnect $6E1C.
- Production ProtoInf has NumFiles at 284 and Files starting at 320. The
  original filename address is `234 + 86 * index` and FileGood address is
  `318 + 86 * index`; for one-based indices these are row offsets 0 and 84.
  The old SDK's NumFiles 280 and Files 316 cannot be reused. The corrected
  scoped record exposes only the required production count/array fields;
  transfer failure is read explicitly at byte 152.
- Successful local uploads and completed uploads increment system preference
  word 90 ($308A..$309C and $6764..$6776). Download description updates increment
  word 92 ($63B2..$63C4). The SDK names are upldsToday/dnldsToday;
  BBSHeaders.pas documents these totals as logged/reset during maintenance.
- Completion upload filenames are bounded logical copies of at most 31
  characters ($66B2..$66C2), not full-record copies of unused string tails.

## Confirmed original behavior

The stage 33 delete permission test is uploader number equality or SysOp
($3AEA..$3B02). Stage 10's K-ratio comparison really uses total upload count
(caller 576), despite the apparent dimensional inconsistency ($1C30).
Stage 53 saves its watermark unconditionally on exhaustion ($48C4); stage
3001 saves only when changed. Listing rejection and the two different queue
clear ownership paths should not be silently redesigned.

Initialization builds the choice records; the dispatcher has no preference
event implementation. Connect allocates 544 private bytes and an empty folder
handle ($6D58 onward). Active-event final unlock uses the captured caller's
current private handle and current ModuleID ($6D3A..$6D52).

MakeList failure behavior includes an original uninitialized CharsPos when
opening/allocating the template fails before $670. The final resize at $AB4
still uses that value. A zero-filled fixture cannot establish a deterministic
historical value for this undefined stack/register state.

## Cross-module impact

Editor reads only ProtoInf.TransFailed byte 152 ($21FC), and passes complete
86-byte file records to AddFileToQue. It does not read the changed queue count
or array offsets. Its fixture likewise records queued file bytes rather than
inventing the old NumFiles offset. Mail's owner was notified to check its
transfer-info accesses.

The implementer rebuilt the corrections. Independent source reinspection
confirmed the scoped layout, unconditional loop advancement, 1024-byte
accounting and daily counter placement. Reported executable results are 32
mixed good/bad completion queue comparisons and 37 positive description,
template and directory comparisons, alongside the 360 phase/input and 64
protocol/countdown cases. These close the identified source findings within
that executed scope. Further host-callback integration and native acceptance
remain tracked in prod-trans-restoration.md; no deployment is claimed here.

## Readability pass

Trans.p, ProdTransTypes.inc and ProdTransABI.inc now use consistent block
indentation and separate declarations/statements. Added comments describe
per-caller ownership, asynchronous stage returns, queue FileRefCon ownership,
template expansion, host archive-description import and completion cleanup.
All non-comment Pascal tokens were compared before/after and are unchanged.
The standard build still produces 34,406 XTRN bytes with identical SHA-256:
`e74032e51c21abef42711fa05253807290c1215728b2a6e607a3590505b757b0`.
Machine-readable evidence is
`.pa-local/prod-restoration/trans-format-code-hashes.json`.


## Independent bounded-copy and storage-dialog follow-up

Reviewed the final scoped changes against original production Trans XTRN42
and its compiled-code tests independently. No additional Pascal mismatch found.

Original bounded string helper $498 writes a clipped length and exactly that
many characters. Filename corrections therefore use PTCopyString(...,31),
preserving defined destination tails. Checked $2536/$2632 (download selection),
$29CC/$29E0 (upload prompt to file/description), $2DC6/$2F78/$2FC2 (local chooser
and storage decisions), $35E4/$3702 (upload protocol), and the existing bounded
queue-completion copy $66C2. Five SearchMask copies match $1DBE/$3AA6/$43B6/
$457A/$4722 with limit255 and original empty-input guards. Keywords match
$2B04, limit45, including the original prior prompt-length truncation.

The strings fixture initializes destination to0xAA, poisons input storage with
0xCC, writes lengths0/1/44/45/46/255, executes each event for both callers and
asserts exact expected length/text plus untouched tails. Full caller/private
state is compared to original machine execution. Filename sentinel cases also
poison source and destination differently and execute real selected-transfer
branches; full544-byte state comparison detects tail overwrites.

Storage dialogs match original $2E00 (cross-volume135), $2EAA (delete original
after successful duplicate133), and $2F0A (same-volume134). Each saves CurResFile,
selects host AppRes word66, calls Alert with nil filter, then restores the saved
resource file. PTHost exposes66 correctly. Original move/copy/reference decisions
and success/error behavior remain unchanged by the helper extraction.

Strengthened check_prod_trans_local.py with distinct AppRes23/currentRes10,
assertions that every Alert executes in23 with nil filter, exact expected IDs
and resource switching/restoration pairs, and explicit movefile/duplicatefile/
deletefile counts. The move path uses File Manager A260 selector5 and observes
file/volume/directories. All27 local comparisons pass with these assertions.
Independently reran all68 protocol/countdown/filename comparisons against the
latest34,586-byte build; all pass. The owner runs the72 string-tail cases
separately to avoid duplicate parallel execution. Native acceptance and
deployment remain separate work.
