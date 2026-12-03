{Shared production ABI for NextMsg, PrevMsg and NextNewMsg. The message reader
 owns this context and its index; navigation borrows both without allocating.
 Offsets follow the v1.0b4d6 executables, not the older archived SDK records.}
type
    NavLongPtr = ^LongInt;
    NavHandlePtr = ^Handle;
    NavHostRecord = record
        signature: LongInt;
        gap04: packed array[4..29] of Byte;
        users: Handle;
        gap22: packed array[34..151] of Byte;
        event: Integer;
        gap9A: packed array[154..171] of Byte;
        entry: Integer;
        gapAE: packed array[174..273] of Byte;
        procs: ProcArray;
    end;
    NavHostPtr = ^NavHostRecord;
    {MPW stores an unpacked Byte subrange in a word. Packing is essential:
     the six adjacent fields at 608..613 are actual bytes in the shared ABI.}
    NavContextRecord = packed record
        visibleNumber: LongInt;              {0: number shown by the reader}
        conference: ConfHand;                {4: borrowed conference handle}
        gap08: packed array[8..587] of Byte;
        quickScanCursor: LongInt;            {588: last-read message serial}
        physicalIndex: Handle;              {592: array of physical ordinals}
        selectedIndex: LongInt;             {596: one-based visible index}
        physicalNumber: LongInt;            {600: one-based on-disk ordinal}
        messageCount: LongInt;              {604: visible index length}
        displayRequested: Byte;             {608}
        reloadRequested: Byte;              {609}
        rebuildRequested: Byte;             {610}
        scanOwnedReader: Byte;              {611: reader entered by MsgNewScan}
        advanceScanArea: Byte;              {612: exhausted reader, resume scan}
        alignment613: Byte;
        rebuild: ProcPtr;                   {614: reader's rebuild callback}
        threadNumber: LongInt;              {618: signed thread identifier}
    end;
    NavContextPtr = ^NavContextRecord;

function NavAt(p: Ptr; offset: LongInt): Ptr;
begin NavAt := Ptr(LongInt(p)+offset) end;

function NavContextSlot(user: Ptr): NavHandlePtr;
begin NavContextSlot := NavHandlePtr(NavAt(user,3736)) end;

function NavThread(context: NavContextPtr): Integer;
{Only the low word at 620 is passed to the host, as in the originals.}
type WordPtr = ^Integer;
begin NavThread := WordPtr(NavAt(Ptr(context),620))^ end;

procedure NavRebuild(globals: Ptr; routine: ProcPtr);
inline $205F,$4E90;

function NavPhysicalAt(context: NavContextPtr; selected: LongInt): LongInt;
begin
    NavPhysicalAt := NavLongPtr(NavAt(context^.physicalIndex^,
                                    (selected-1)*4))^
end;

procedure NavNotice(host: NavHostPtr; message: Str255);
{The original concatenator consumes pushed arguments in push order: CR, LF,
 LF, message, CR, LF. Literal addresses alone appear in the opposite order.}
begin
    SendANSIString(concat(chr(13),chr(10),chr(10),message,chr(13),chr(10)),
                   true,host^.procs)
end;

procedure NavFinishScan(host: NavHostPtr; user: Ptr; context: NavContextPtr);
var saved: Boolean;
begin
    {The original ignores save failure and still signals the scan controller.
     MsgNewScan clears 612 before pushing its reader, then tests it at $0656:
     true resumes area scanning, false means the caller chose to stop scanning.}
    saved := SaveMsgQScan(context^.conference,NavLongPtr(NavAt(user,290))^,
                         NavThread(context),context^.quickScanCursor,host^.procs);
    context^.advanceScanArea := 1;
    {This extra pop leaves the nested reader. Main's final pop is also required;
     collapsing the two calls changes the MsgNewScan continuation.}
    PopModule(host^.procs)
end;
