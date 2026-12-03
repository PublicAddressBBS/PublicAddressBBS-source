# Prod mail and news restoration

The six mail/news Pascal modules are restored, independently reviewed, built
with the normal engine and installed in Prod. Original/rebuilt executable
comparisons, paired native acceptance and stopped-disk durability checks pass.
Installed code and original passive resources pass readback. No identified
fidelity gap remains in these six modules; the evidence and retained original
defects below bound that conclusion.

The baseline is the original PA-BBSv1.0b4d6 executable, with surviving v0.9b9 Pascal used as a readable starting point. `ProdMailABI.inc` scopes the v1 host/user layout and procedure changes without altering the old SDK. Each converted module carries its v1 host annotation and original passive resource template.

## Check EMail

Source: `modules/ported/CheckEMail.p`. Original phases at$00AC,$01EE,$0240. The v1 negative answer pops immediately; affirmative answer proceeds to phase2. Full user response string must equal Y. No-mail path does not fabricate a state transition. User/private array addresses and long compatibility word follow Prod.

## System News

Source: `modules/ported/SystemNews.p`. Original default block$0250–027C sets MaxMsgs10 and MessageLife60 only. Access levels are inherited from the linked folder. ConfOp remains at66; host dialog211 confirms PostSec70/PostFlag72 and lifetime76. Display completion$04A4–04B4 disposes and clears editorText before pausing; this was missing from surviving Dev source and is now restored. Disconnect while displaying only unlocks that text; private state is disposed independently.

## Write News

Source: `modules/ported/WriteNews.p`. Original$01EA combines successful directory lookup and nonnil editor handle; either failure prints No News Saved. Prod$023E clears ToFido. Only original initialized header fields are written. PMCopyString preserves unused author-name tail bytes, unlike MPW direct record-string assignment. Write failure still disposes the editor text, matching original.

## Feedback

Source: `modules/ported/Feedback.p`. Original preference editor remains in readable Pascal. Both sends now call FindModuleByType(SNDM) then SendToModuleByID with exact130-byte packet, only when lookup succeeds. Host CODE1$26260 selects the first enabled matching XINF type and leaves the output ID untouched on failure. Prompt allows the original recipient selection, SysOp/default and quit; dynamically created accepts belong to host prompting. Record uses byte-exact prompt flags; MPW packed Boolean bit fields must not substitute for byte flags.

Large-user preference comparisons found that THINK's dynamic set test accepts only candidate low words1–255, while MPW optimized the surviving expression to a full LongInt range. `FeedbackUserInSet` now follows original helpers$02A8/$0316 and call$0762–077A: candidate and upper bound are low words; the upper bound is treated unsigned by the set constructor. Subsequent account-list indexing still uses the complete user number. The helper preserves membership while not reproducing the original constructor's compiler-local scratch-buffer overrun for upper bounds above255. Tests explicitly cover user numbers-1,0,4,5,255,256,300,500,501 against500 accounts; all42 preference scenarios pass. The original's full-ID indexing after a wrapped low-word membership test remains unchanged.

## EMail

Source: `modules/ported/Email.p`. Prod adds a saved286-byte message header at private308, shifts conference to600, and passes QUOT a294-byte packet containing saved header/body handle/long length. Reply asks about deleting first, then quotes and sends through phases24/25/26/265. New-account event17 removes stale mail for the account number assigned by host MakeNewUserAcct; host$1AD4E–1B0E2 confirms new or reused ID, writes the554-byte user record, then broadcasts. Protocol selection is by configured character at264-byte protocol-record offset262, not a decimal array index. StartRepeating/PopAction replace direct action field assignments. Empty-mail reporting has its own phase999.

## Validation record

`cross-build/tests/check_prod_mail_news.py`: 38 original/rebuilt scenarios now use real XConnect8 and XDisconnect10, assert nonnil allocation and reached EnterEditor/WriteMsg/ListTextHandle/SaveMsgQScan paths, compare output/calls/private bytes/news conference defaults/editor ownership. Two callers are exercised. An earlier fixture incorrectly used events4/8; that initial PASS claim was withdrawn, the fixture corrected, and the genuine run exposed the missing SystemNews disposal and WriteNews bounded-copy differences, both fixed before rerun.

`cross-build/tests/check_prod_mail_feedback.py`: 68 original/rebuilt runtime scenarios with two callers,0/1/3/8/9 configured addresses,0/4 user accounts, default/select/quit and absent/present SNDM destination. Preference callback comparisons additionally pass42 scenarios in `check_prod_mail_feedback_prefs.py`: open/repeat/redraw/double-click/add/edit/delete/save/cancel/close/dispose, asserting actual dialogs, writes and module locks. Original local-record unused string tails are uninitialized; the fixture compares every defined record byte while excluding only that compiler-specific stack garbage. Independent review is complete; actual BBS Feedback title/abort matches the original.

`cross-build/tests/check_prod_mail_email.py`: 267 state/session comparisons passed, covering all active phases and two callers, saved-header quote/send reentry, anonymity/Fido/attachment fields and protocol selection. The passing cases include duplicate protocol selectors and event17 account cleanup. The protocol index is a packed264-byte record: selector262; MPW unpacked Char fields occupied words and caused an executable mismatch. The recovered WhichProtocol routine scans every record and selects the last duplicate, as original$04B4–04F8. The additional42 independent callback/attachment/error/ownership/lifecycle comparisons pass; details follow below.

## SendMail

The complete Pascal implementation is compiled and installed through normal packaging. `SendMailSMTP.inc` recovers the original terminal callbacks$237E–2A46 and ParseSMTPText$0674. Terminal private98 points to the initiating caller's654-byte context; during callbacks ActiveEntry selects a terminal, while savedCaller386 selects the caller whose editor contains the outgoing body. The13-state SMTP exchange uses only the first two response digits, preserves its7200-tick timeout and waits for terminal-close event15 to clear active383. The original framing helper duplicates periods immediately before CR/LF rather than conventional SMTP line-start dot escaping, and appends the final dot only if the body already ends CRLF. These observed quirks are preserved. The helper writes terminator bytes after shrinking its handle and before its final resize; this original ownership/memory quirk is retained explicitly and covered by comparisons.

Prod upload success$2074–20C4 copies the uploaded filename and attachment directory, resolves its volume and reports GetDriveName2 errors; this was missing from surviving Dev source. Prod$2110–2122 increments SystemPrefs word88 before local/Fido WriteMsg; this is emailToday in the surviving SDK, confirmed by Prod host maintenance$1D090-1D0B8 clearing the six daily words86-96 through the globalSystemPrefs handle atA5+6286 and saving through$599F8. Transfers and Editor have separate restoration documents.

The final `check_prod_mail_sendmail.py` passes251 comparisons. It includes complete interleaved SMTP exchanges for two callers, asserting the actual HELO, per-caller MAIL FROM, RCPT TO, DATA and QUIT output, transfer of body handles, terminal close, caller completion, disconnect and shutdown. Additional cases cover relay preference/domain extraction, the original one-character-domain failure, native file chooser accept/cancel, empty/one-byte/binary/period-bearing bodies, partial/malformed/overlong replies, permission bytes0/1/255, protocol-list generation and last-duplicate selection. Prompt buffers and every514-byte autoaccept, queued86-byte file records, the daily mail count, terminal records, calls, output, private bytes and disposals are compared. Independent SendMail source/fixture review and10 additional callback-context comparisons pass. Paired actual SMTP success/rejection, local mail and attachment acceptance pass; SMTP evidence is in `.pa-local/prod-restoration/native/transfer-mail-acceptance.md`.

SendMail retains the distinction between transport byte382 and message-header ToFido: interactive Fido parsing changes only the latter, while SMTP parsing sets byte382=2. Permission checks at$0F7E and$1592 test any nonzero transport byte, so SMTP also requires the existing netmail permission. SEND's AllowAnon byte supplies both AskAnon and AskFile as in the original. Both EMail and SendMail read the Prod transfer completion flag at protocol-info byte152 through `PMTransferFailed`, rather than the older SDK record layout.

Normal engine builds, independent reviews, deployment and installed readback
completed for Check EMail, System News, Write News, Feedback, EMail and SendMail.
The small-three review adds eight executable cases; see
[independent mail/news review](prod-mail-news-independent-review.md).


## Independent Email and Feedback review

Latest validation: Email12554-byte captured-caller rebuild passed the267-case
base suite and42 independent cases. SendMail10652-byte captured-caller rebuild
passed251 base cases and10 independent cases; see
`prod-sendmail-independent-review.md`. Feedback7024-byte rebuild passed68
runtime cases and42 preference/large-ID cases. Source/executable results are
recorded separately from the completed native acceptance below.

A separate reviewer checked production ASM/decompiled C, the scoped SDK ABI,
Email phase dispatch/ownership and Feedback runtime/preference callbacks.
The review strengthened execution beyond injected stage numbers: the existing
Email fixture's two-caller session really reaches list/read/reply/quoter-return,
and the added check_prod_mail_email_review.py checks explicit callbacks and
state outcomes in 42 original/rebuilt comparisons.

Concrete corrections resolved during this review:

- Email stage304 original $25CA-$25D0 reads transfer-result byte152. The old SDK
  ProtoInfHand field layout read another offset and incorrectly reported success
  on aborted transfers. The scoped PMTransferFailed helper now reads byte152;
  original/rebuilt output matches for raw flag0/1/2/255.
- Original Email initialization $5C8/$608 copies two longwords for Quit/List
  display literals. Known trailing bytes from those copies are retained. These
  bytes are beyond live Pascal text but are deterministic writes, unlike local
  stack garbage. Two Quit bytes beyond the archived executable are unspecified.
- Stage302 prompt and growing allowed-character text now use bounded copies.
  Full snapshots originally caught MPW copying temporary Str255 tails over
  existing caller bytes. The corrected prompt, all514-byte accept records and
  actual archived host DoAutoAccept output/replacement/index now match for
  zero, one and three protocols, including Quit/List and every selector.
- Feedback's original set constructor/test uses low words, a256-element set and
  unsigned upper-bound construction. Its recovered predicate preserves those
  logical semantics rather than MPW's different dynamic-range optimization.
  Independent review checked $766/$772 argument loads, $316 constructor and
  $2A8 membership helper. Original out-of-range constructor stack corruption is
  documented separately; it is not a defined display-field value to reproduce.
- PMInputNumber Boolean names now use the surviving SDK meanings filterIt and
  CRBefore instead of misleading blank/echo names.

The 42 independent Email comparisons include anonymous-security0/1/2/nil;
read-body nil and receipt notification; empty/nonempty reindexed mail lists;
transfer abort status; maintenance logged flags0/1/2; both attachment deletion
sites with drive errors and matching/mismatching volumes; new-account load
failure; disconnect/shutdown ownership; and six callbacks that change both
active caller and ModuleID (quoter/SEND, protocol prompt, ClearPrompt, ClearProtoInfo and PopModule).
Snapshots include editor length/body, original retained context, calls,
locks/disposals and native file-delete PB fields. The added prompt tests invoke
original DoAutoAccept at $315C4, not a substitute selector implementation.

Feedback preferences execute actual registered event/close/dispose callbacks,
resource writes and lock/unlock ownership. The owner expanded42 preference
comparisons to include negative/large user numbers and the corrected membership
rule. Its record snapshot omits only uninitialized local Notes storage beyond
length: both originals copy an entire local46-byte record, and unused local
stack bytes are compiler-dependent. Defined number/string bytes and record
count remain compared. No discovered mismatch remains in this bounded review;
this paragraph records source/executable review, not deployment or live testing.

## Subsequent installed native acceptance

After root verified all34 installed Pascal artifacts/resources, paired native
mail/editor/news acceptance passed67 saved phase comparisons, seven complete
message/filename/help comparisons and three real transfer completion/output
comparisons. Fresh sessions reproduced empty editor drafts; original fixtures
remained intact. Reply, forward, deletion cancellation/confirmation, Feedback
abort, actual remote imported text, news write/read/per-caller quickscan and
attachment upload/download were exercised. Exact output policies and evidence
are recorded in `.pa-local/prod-restoration/native/mail-rebuilt-acceptance.md`.
The baseline editor/reader17 steps match byte for byte without normalization;
new-fixture timestamps and explicit mailbox ordinal/attachment filename
substitutions are listed separately. Downloaded attachment128 bytes equal the
original and input payload. Both callers logged out and BBS quit normally;
the subsequent stopped-disk check passed for seven newly appended mail records,
one new news record, both callers' quickscans and the stored attachment bytes.
All prior mail records/text remain unchanged, and all34 installed code/passive
resources pass readback including restored MainMenu. See
`.pa-local/prod-restoration/native/mail-rebuilt-durability.json` for physical
record offsets and full-header comparison policy. Fixture cleanup remains
with root after the remaining batch acceptance.

WriteNews preserves an original uninitialized-header defect. The differing
stored bytes include real network/address/FileDir fields as well as unused
Pascal string tails and padding; they are not universally meaningless bytes.
All initialized fields match. The actual News conference captured in Folder
Info has IsECHO128=0, while both headers have ToFido190=0 and FileAttach216=0.
Host tracing proves those gates bypass network and attachment-directory
consumers; SystemNews uses the defined date/body and quickscan fields.
See [complete news header/host trace](prod-news-header-storage-trace.md) and
[captured conference flag](../.pa-local/prod-restoration/native/news-conference-flag.json).
The comment-only WriteNews clarification was rebuilt through the normal
engine; its1138-byte executable hash remained unchanged. No invented defaults
or clearing of the original undefined fields was introduced.
