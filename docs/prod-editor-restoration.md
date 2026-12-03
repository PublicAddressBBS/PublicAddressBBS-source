# Production Editor restoration

The surviving Pascal line editor is merged with the v1.0b4d6 production
upload/import continuation. `modules/ported/Editor.p` and `ProdEditorTypes.inc`,
`ProdEditorABI.inc` compile through the standard engine. The passive resource
fork comes from the original Prod module, including TEXT 0 (405 bytes), TEXT 1
(399 bytes), and XINF 0; executable bytes are compiled Pascal.
The final11,962-byte implementation is independently reviewed, deployed and
verified by installed code/passive-resource readback. Original/rebuilt machine
comparisons, paired native commands/imports and durable saved-body checks pass.
No identified fidelity gap remains; the evidence below describes what was tested.

## Source map and ABI

Original module is 11,838 bytes. Main is $55A; GrowHandle $4D0; last-matching
protocol selector $4FE. The production private record is 414 bytes: stage0,
CountChars line-break result2, line count4 LONG, position8 LONG, lines12 HANDLE,
replacement index16 LONG, colors20 HANDLE, append24 BYTE, filename26 STR255,
directory282 LONG, volume286 WORD, volume name288 STR31, protocol count320 WORD,
protocol list322 HANDLE, transfer file326 (86 bytes), wrap412 BYTE. There are
independent private records and prompts for each caller.

Host layout is globals users30/procs274; caller private856, timeout890,
input2110/excess2366, preserve-ANSI2622, mid-input ANSI2638, use-current2640,
editor handle2738/length2742 WORD, terminal3694, upload information3722.
The original holds the caller pointer for an active invocation, but re-resolves
the captured caller's private handle and current ModuleID for its final unlock
($2846–285E), even if a callback changed ActiveEntry.

Production ANSI callbacks require terminal pointer: GetCurrentANSI $350,
ANSIDifToString $358, FixColor $35C. WordWrap $3DC takes width WORD; OpenFile
$3E8 takes permissions WORD (1). CountChars $C8 writes the private byte2.
The original SetPromptType callback $250 must run before protocol prompting;
a direct prompt-type assignment would omit its host effects.

## Recovered production additions

Stages200–203 ($1ADE–1CBE) ask append/wrap and branch local versus remote.
Local Standard File selection uses TEXT filter and original low-memory directory
and volume selection. Stage204 names remote scratch text `EditorTemp @` plus
ActiveEntry. Stages205–208 enumerate protocol selectors, allocate host-owned
514-byte autoaccept records, queue a file, and enter upload. The final selector
match wins. Stage209 reads the transfer aborted flag152. Stage210 ($2286–2660)
opens and imports text, optionally wrapping it and prefixing existing editor
lines with ANSI differences. Stage222 cancels and restores line input.

## Original quirks deliberately retained

- Shutdown releases TEXT0 twice, then disposes the two autoaccept templates.
- Abort60 leaves working line/color allocations; disconnect disposes private only.
- Import replacement clears prior lines before opening, including on failures.
- The read CheckErr receives MemError rather than the FSRead error.
- Import reports `Text included.` even when earlier file operations failed.
- Import deletes the remote scratch filename even after a local selection.
- Successful import proceeds to999/save completion, not back to editing.
- Cancellation222 does not free the protocol list.
- String helper writes only the bounded logical length plus length byte;
  unused tails are preserved, rather than copying MPW fixed-capacity strings.

## Executed comparisons

`cross-build/tests/check_prod_editor.py` executes original and rebuilt code.
The initial160 state/command comparisons passed. The expanded102-case
pass covers all command aliases, both callers, full edit/replace/upload success
and abort journeys, protocol enumeration and prompt records, local chooser,
append values0/1/2, wrapping, drive/open/GetEOF/read failures, seeded text ingestion,
and cleanup, complete514-byte autoaccept records, duplicate selectors,
allocation/wrap-nil failures, shutdown/ignored events, and callback changes to
ActiveEntry/ModuleID. Transfer stubs clear completion state and queue contents,
copy the queued file and publish completion on EnterTransfer. The complete262-case
rerun passed. Independent source/fixture review and12 additional full-prompt,
actual-host-autoaccept and changing-caller callback comparisons pass; see
[independent Editor review](prod-editor-independent-review.md).
These results are evidence of
specific exercised behavior, not a claim of exhaustive mathematical parity.

Independent review subsequently found that stage207 still assigned the complete
MPW PromptLine/AllowChars storage instead of preserving unused string tails.
The original bounded copies at $1F1A/$2016 and four-byte literal at $1F2C are now
mirrored: bounded prompt writes plus the literal's trailing $98 byte, overwritten
only when protocol selectors extend the live string. The standard build is now
11,962 code bytes. The chooser fixture also now pops the complete 28-byte
SFGetFile stack frame, including the dispatch selector. The fresh262-case
rerun and12 independent full-prompt/real-host-autoaccept comparisons pass.

## Installed native and durable acceptance

The installed Pascal editor's13 baseline compose/list/number/replace/invalid/
delete/save steps match every original terminal byte, using a fresh session
with the same empty draft. Remote /U append/wrap/protocol-help/cancel also
matches. A real CRC upload of128 bytes appends to Prefix CRLF and completes
SendMail exactly as the original, producing136 stored body bytes.

With Test User connected remotely, disposable FidelityOriginal used native
Local Logon and Editor's Standard File chooser to import the same
OriginalFixture.txt. The remote mailbox received the exact128-byte body and
matching notification. A second local chooser was cancelled, returning
Continuing from last line; /ABT discarded that unsaved draft. Screenshots and
complete paired readbacks are retained in the
[native acceptance record](../.pa-local/prod-restoration/native/mail-rebuilt-acceptance.md).

The encompassing mail/editor/news run passes67 phase-step comparisons,
seven complete readback/filename/help comparisons and three real transfer
completion/output comparisons. These totals span cooperating modules, not
67 Editor-only tests. Baseline outputs are strict; new-message date/ordinal
and attachment filename substitutions are explicitly listed in each report.

Stopped QMP/NBD capture verifies newly appended physical mail records9–15,
including editor-import record13 at text offset3965 with136 body bytes and
local-import record14 at4387 with128 body bytes. Original mail records/text
remain byte-identical. See
[durability evidence](../.pa-local/prod-restoration/native/mail-rebuilt-durability.json).
All34 installed code/passive-resource checks pass after the native run,
including restoration of the temporary menu route. The normal compiled build
and resource packaging remain the deployment source.
