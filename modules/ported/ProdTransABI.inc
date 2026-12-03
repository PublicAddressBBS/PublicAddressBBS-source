procedure PTInputNumber(theString, accepted: string; low, high: LongInt; filterIt, CRBefore: boolean; theProcs: ProcArray);
inline $205F, $2068, InputNumberP, $4E90;

function PTLoadFileNewScan(Trans: PTTransHand; UserNum: longint; theProcs: ProcArray): longint;
inline $205F, $2068, LoadFileNewScanP, $4E90;

procedure PTSaveFileNewScan(Trans: PTTransHand; UserNum: longint; NewScan: longint; theProcs: ProcArray);
inline $205F, $2068, SaveFileNewScanP, $4E90;

function PTLoadNextNewDesc(Trans: PTTransHand; ListMode: integer; var index: longint; NewScan: longint; var ReturnNewScan: longint; theProcs: ProcArray): DescHand;
inline $205F, $2068, LoadNextNewDescP, $4E90;

function PTFindFolderInfoByType(TheType: OSType; var TheFolder: PTFolderHand; theProcs: ProcArray): boolean;
inline $205F, $2068, FindFolderInfoByTypeP, $4E90;

function PTLoadNextDescByKeyword(Trans: PTTransHand; ListMode: integer; var index: longint; Keyword: string; theProcs: ProcArray): DescHand;
inline $205F, $2068, LoadNextDescByKeywordP, $4E90;

function PTLoadNextDesc(Trans: PTTransHand; ListMode: integer; var index: longint; theProcs: ProcArray): DescHand;
inline $205F, $2068, LoadNextDescP, $4E90;

function PTSaveDescByIndex(Trans: PTTransHand; ListMode: integer; index: longint; var Description: DescRec; DescText: charsPtr; DescSize: longint; JustUpdateInfo: boolean; theProcs: ProcArray): boolean;
inline $205F, $2068, SaveDescByIndexP, $4E90;

function PTRemoveDescByIndex(Trans: PTTransHand; ListMode: integer; index: longint; theProcs: ProcArray): boolean;
inline $205F, $2068, RemoveDescByIndexP, $4E90;

function PTLoadNextDescByFileMask(Trans: PTTransHand; ListMode: integer; var index: longint; FileMask: string; ExactMatchOnly: boolean; theProcs: ProcArray): DescHand;
inline $205F, $2068, LoadNextDescByFileMaskP, $4E90;

function PTLoadNextDescByDescMask(Trans: PTTransHand; ListMode: integer; var index: longint; DescMask: string; theProcs: ProcArray): DescHand;
inline $205F, $2068, LoadNextDescByDescMaskP, $4E90;

function PTSaveNewDesc(Trans: PTTransHand; var Description: DescRec; theDescText: charsPtr; DescSize: longint; theProcs: ProcArray): boolean;
inline $205F, $2068, SaveNewDescP, $4E90;

function PTGetProtos(Uploading: boolean; Batch: boolean; var count: integer; theProcs: ProcArray): PTProtoHand;
inline $205F, $2068, GetProtosP, $4E90;

function PTage(Born: longint; theProcs: ProcArray): Integer;
inline $205F, $2068, ageP, $4E90;

function PTWordWrap(Raw: charsPtr; BufSize: longint; wide: Integer; theProcs: ProcArray): charsPtr;
inline $205F, $2068, WordWrapP, $4E90;

procedure PTStartRepeating(procs: ProcArray);
inline $205F, $2068, $0410, $4E90;

procedure PTPreserve(prompt: Ptr);
var
  flag: Ptr;
begin
  flag := Ptr(LongInt(prompt) + 2622);
  flag^ := 1
end;

{Only logical Pascal-string bytes are copied. Unused destination tails remain
 intact, matching the original bounded-copy helper and host prompt snapshots.}
procedure PTCopyString(source, dest: Ptr; maximum: Integer);
var
  n: Integer;
begin
  n := source^;
  if n < 0 then
    n := n + 256;
  if n > maximum then
    n := maximum;
  BlockMove(Ptr(LongInt(source) + 1), Ptr(LongInt(dest) + 1), n);
  dest^ := n
end;

procedure PTAllowTail(caller: PTUserPtr; offset, value: Integer);
var
  p: Ptr;
begin
  p := Ptr(LongInt(caller) + 1166 + offset);
  p^ := value
end;

function PTAborted(caller: PTUserPtr): Boolean;
var
  p: Ptr;
begin
  p := Ptr(LongInt(caller) + 3680);
  PTAborted := p^<> 0
end;

{Original listing calls temporarily select the host word wrapping at caller+3735.
Restore the captured caller even if an output callback changes ActiveEntry.}

procedure PTSendListing(caller: PTUserPtr; text: charsHandle; procs: ProcArray);
var
  outputWordWrap: Ptr;
  saved: Integer;
begin
  outputWordWrap := Ptr(LongInt(caller) + 3735);
  saved := outputWordWrap^;
  outputWordWrap^ := 1;
  SendANSIHandle(text, 0, GetHandleSize(Handle(text)), true, procs);
  outputWordWrap^ := saved
end;

function PTOpenFile(name: Str255; volume: Integer; directory: LongInt; var refNum: Integer; permission: Integer; procs: ProcArray): OSErr;
inline $205F, $2068, $03E8, $4E90;
{THINK copied whole longwords for static choice literals. Keep their trailing
bytes because prompt push/copy operations retain the complete records.}

procedure PTChoiceTail(choice: PTAcceptHand; offset, value: Integer);
var
  p: Ptr;
begin
  p := Ptr(LongInt(choice^) + offset);
  p^ := value
end;

procedure PTClearProtoInfo(info: PTInfoHand; procs: ProcArray);
inline $205F, $2068, ClearProtoInfoP, $4E90;

procedure PTAddFileToQue(var fileInfo: FilesRec; info: PTInfoHand; suppressDuplicates: Boolean; procs: ProcArray);
inline $205F, $2068, AddFileToQueP, $4E90;

{Production protocols publish completion failure in byte 152. The older SDK
 record has a different tail layout, so do not read it through ProtoInfRec.}
function PTTransferFailed(info: PTInfoHand): Boolean;
var
  p: Ptr;
begin
  p := Ptr(LongInt(info^) + 152);
  PTTransferFailed := p^<> 0
end;

{These dialogs belong to the host application resource fork. Preserve the
 caller's resource chain, matching the original local-import dialog calls.}
function PTStorageAlert(host: PTHostPtr; resourceID: Integer): Integer;
var savedFile, answer: Integer;
begin
  savedFile := CurResFile;
  UseResFile(host^.AppRes);
  answer := Alert(resourceID, nil);
  UseResFile(savedFile);
  PTStorageAlert := answer
end;
