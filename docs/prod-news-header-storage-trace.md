# News header storage: defined fields and original stack residue

The durable news headers do **not** differ only in padding. Some differing
bytes occupy real network/address fields which the original WriteNews leaves
uninitialized. They are not read by the ordinary SystemNews display path.
Calling them universally meaningless would be incorrect.

Original Prod WriteNews XTRN42 `$01FA–$023E` initializes only title length,
sender ID/name, recipient ID/name, anonymous flags, noPurge, threadID,
ReturnRcpt, FileAttach length and ToFido. The header starts at frame-1384.
It does not clear the286-byte local record. This matches surviving Pascal and
the independently reviewed restoration; see prod-mail-news-independent-review.md.
The executable fixture compares the whole submitted header with identical
seeded stack bytes, not just selected initialized fields. Native stacks contain
different transient addresses/data, so uninitialized stored bytes differ.

## Complete classification of the differing non-clock bytes

Offsets are relative to MsgHeaderRec, whose SDK declaration is in
modules/ported/BBSHeaders.pas. The exact changed offsets and byte values remain
in the stopped snapshots; mail-rebuilt-durability.json lists each changed offset.

| Byte interval | Field | Why it does not affect this news operation |
|---|---|---|
|1–50|Empty title's unused character storage|Length0 at0; Pascal string consumers use no characters.|
|51|Alignment padding before sender number|Not a declared field.|
|66–115|Sender string tail after length9 `Test User`|Actual name is bytes57–65; tail is outside the declared length.|
|116–117|FromFidoZone|Uninitialized real network field, not read by SystemNews or local host text storage/read path.|
|118|FromFido Boolean|Uninitialized real network flag: original stored168, rebuilt0. SystemNews never branches on it. It must not be described as padding.|
|119|Alignment padding|Not a declared field.|
|120–123|FromFidoI/FromFidoII|Real address words; same consumer restriction as FromFidoZone.|
|140–187|Recipient string tail after `System News`|Length11 at128, characters129–139; remaining bytes excluded by Pascal length.|
|188–189|ToFidoZone|Real network word; ToFido190 is explicitly false.|
|191|Alignment padding|Not a declared field.|
|192–195|ToFidoI/ToFidoII|Real address words; host's network branch is gated as described below.|
|211|Alignment padding before MsgSize|Not a declared field.|
|217–247|Empty FileAttach string tail|Length216 explicitly0.|
|248–285|FileDir record: directory248–251, volume252–253, drive Pascal string254–285|Whole record is irrelevant when FileAttach length216 is0; host guards its access on that length.|

Every observed non-clock difference lies in these intervals. All actual string
lengths/characters, sender/recipient IDs, ToFido190, anonymity, deletion/noPurge,
thread, receipt, MsgSize and FileAttach length match. Sequence198–201 and
timestamp202–205 differ intentionally for newly appended news.

## Original host consumers

Host is archived Public Address FAT v1.0b4d6 CODE1,
cross-build/out/host-terminal/host.raw. Focused disassemblies are saved under
.pa-local/prod-restoration/native/news-host-*.asm.

- WriteMsg `$2319E` calls the storage helper `$22984`. The helper sets size212
  at `$22A82`, timestamp202 at `$22A94–22A9A`, checks ToFido190 at `$22AB4`,
  and writes the whole286-byte header at `$22B46–22B5E`. This last action
  explains why unused stack content is visible in the durable file.
- Attachment directory conversion at `$22B1C–22B28` is reached only when
  filename length216 is positive (`$22B10–22B18`). News length0 bypasses it.
- Outgoing network work is gated by external-mailer enable at `$22BC4–22BCE`
  and `(folderType=MAIL AND ToFido190) OR conference.IsECHO128` at
  `$22BD2–22BF4`. Normal local news has ToFido false and is not an echo.
  ToFidoI/II are read only in the non-echo netmail address formatting branch
  `$22F18–22F50`, beyond that gate. This is a conditional guarantee, not a
  claim that address fields have no semantics in other uses.
- LoadMsgAt `$20720` reads the header, updates sequence state using198, checks
  filename length216 at `$207BA–207C2`, and only then resolves FileDir
  (`$207C4–207D4`). It allocates/reads the body using size212 at
  `$207EA–20822`. No FromFido/address bytes influence body loading.
- ReadMessageByNum `$20A54` selects the26-byte index record and calls
  LoadMsgAt. `$20AF6–20B1C` restores sequence/deletion/noPurge/receipt from
  index fields; `$20B22–20B2C` passes recipient124 for read-receipt handling.
  News recipient0/receiptfalse are defined and equal.
- Original SystemNews stage5 uses the header's date202 (private+212) at
  XTRN `$0392/$03A2`, then ReadMessageByNum and ListTextHandle. It does not
  display title/author/address/attachment metadata. The rebuilt module uses
  the same calls; both callers' date/body/pause and persisted quickscans match.

## Actual News conference flag: closed from captured configuration

Root captured the exact Prod:Files:Folder Info data fork through stopped NBD.
It is retained as native/folder-info-news-trace.data (2390 bytes).
verify-news-conference.py parses its342-byte fixed records followed by the
variable-data length stored at fixed+338. The News record begins at file490,
type `MAIL`, with path `untitled:Desktop Folder:PublicAddress:Prod:Files:News:`.
Its148-byte conference starts at832. **File byte960 = conference+128 =0**.
The same record contains MaxMsgs56=10 and MessageLife76=60, matching the
original news defaults. Full hash/decoded records: news-conference-flag.json.

This is the actual flag consumed by the host, not an inferred default:
procedure slotE0 registration `$1E7FA–1E810` points to LoadConf `$20666`.
LoadConf `$20696–2069C` returns the matching FolderInfo+346 ConfHandle.
Startup's folder loader calls InternalLoadConf `$2698` at `$1296E`, then sets
the conference's owner handle124. InternalLoadConf resizes the record to148
and initializes resource-ref140/state146; it preserves128. Fresh AddFolder
instead allocates148 cleared bytes at `$12C88–12C9C`, likewise initially0.
Folder serialization at `$13040–130AA` writes the extra length at fixed338
then the exact handle data. Thus the persisted captured0 reaches the runtime
IsECHO branch unchanged. Combined with initialized ToFido190=0, the actual
network-export gate is false regardless of ExternalMailer setting.

## Preservation boundary

These fields can matter elsewhere: Email reply, for example, copies FromFido
and its address into a reply destination (Email.p lines621–624). Reusing a
malformed historical news header as Email or network mail could therefore
expose the original uninitialized-field defect. No such reinterpretation is
part of SystemNews's flow, and no claim of deterministic arbitrary stack
residue is made. Clearing the entire header would be a deliberate correction
to the original, not like-for-like restoration; it has not been done.

Conclusion: no initialized-field mismatch or ordinary news-consumer behavior
mismatch was found. The original undefined initialization is retained and
documented explicitly, rather than hidden by blanket byte masking.
