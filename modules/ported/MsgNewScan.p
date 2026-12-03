unit PAMsgNewScan;
{PA filename: MsgNewScan}
{PA keyword: MSGNEWSCAN}
{PA host: v1.0b4d6}
{Recovered from production XTRN 42. The scan borrows the message reader's
 private state; it must not allocate, dispose or reset that shared state.}
interface
uses ClassicSDK, BBSHeaders;
procedure Main(globals: Ptr);
implementation
type
    ScanWordPtr = ^Integer;
    ScanLongPtr = ^LongInt;
    ScanHandlePtr = ^Handle;
    ScanStringPtr = ^Str255;
    ScanHost = record
        signature: LongInt;
        gap04: packed array[4..29] of Byte;
        users: Handle;
        gap22: packed array[34..137] of Byte;
        rootFolder: FolderInfoHand;
        gap8E: packed array[142..151] of Byte;
        event: Integer;
        gap9A: packed array[154..161] of Byte;
        messageKind: OSType;
        moduleID: Integer;
        gapA8: packed array[168..171] of Byte;
        entry: Integer;
        gapAE: packed array[174..273] of Byte;
        procs: ProcArray;
    end;
    ScanHostPtr = ^ScanHost;
    ScanState = packed record
        context: Handle;                    {0: reader-owned message context}
        textFilter: ProcPtr;                {4: reader's substitution callback}
        readerStage: Integer;               {8: reader continuation}
        previousFilter: ProcPtr;            {10: saved caller callback}
        previousThread: LongInt;            {14: reader detects thread changes}
        readerModule: LongInt;              {18: low word at 20 is module ID}
        phase: Integer;                     {22: scanner continuation}
        nextFolder: FolderInfoHand;         {24: next folder to examine}
        threads: ThreadIndexHand;           {28: scanner-owned thread index}
        threadCount: Integer;               {32}
        nextThread: Integer;                {34: one-based index}
        foundNew: Byte;                     {36: exactly 1 suppresses notice}
        reserved37: Byte;
    end;
    ScanStatePtr = ^ScanState;
    ScanStateHandle = ^ScanStatePtr;

function At(p:Ptr; offset:LongInt):Ptr;
begin At:=Ptr(LongInt(p)+offset) end;
function WordAt(p:Ptr; offset:LongInt):ScanWordPtr;
begin WordAt:=ScanWordPtr(At(p,offset)) end;
function LongAt(p:Ptr; offset:LongInt):ScanLongPtr;
begin LongAt:=ScanLongPtr(At(p,offset)) end;
function HandleAt(p:Ptr; offset:LongInt):ScanHandlePtr;
begin HandleAt:=ScanHandlePtr(At(p,offset)) end;
function PrivateSlot(user:Ptr; moduleID:Integer):ScanHandlePtr;
begin PrivateSlot:=HandleAt(HandleAt(user,856)^^,LongInt(moduleID-1)*4) end;
function ActiveUser(host:ScanHostPtr):Ptr;
begin ActiveUser:=HandleAt(host^.users^,LongInt(host^.entry-1)*4)^^ end;
procedure PushReaderContext(p:ProcArray); inline $205F,$2068,$043C,$4E90;
procedure PopReaderContext(p:ProcArray); inline $205F,$2068,$0440,$4E90;

procedure Notice(host:ScanHostPtr; text:Str255; extraLine:Boolean);
var message:Str255;
begin
    message:=concat(chr(13),chr(10),chr(10),text,chr(13),chr(10));
    if extraLine then message:=concat(message,chr(10));
    SendANSIString(message,true,host^.procs)
end;

procedure Main(globals:Ptr);
var host:ScanHostPtr; user,context,folder,thread:Ptr;
    outer:ScanStateHandle; state:ScanStatePtr;
    resource:StringHandle; keyword:Str255; reader:Integer;
    physical,flagIndex:LongInt; requiredFlag:Integer; allowed:Boolean;
begin
    host:=ScanHostPtr(globals);
    if host^.signature<>$0100B002 then exit(Main);
    case host^.event of
    12: if host^.messageKind='NEWM' then begin
        {Push first: host reentry can select a different active caller.}
        PushModule(host^.procs);
        WordAt(ActiveUser(host),902)^:=host^.moduleID
    end;
    6: begin
        user:=ActiveUser(host);
        outer:=ScanStateHandle(PrivateSlot(user,host^.moduleID)^);
        if outer=nil then begin
            {First activation attaches the reader state and returns. The next
             host tick starts the scan; the original does not fall through.}
            resource:=GetString(0); keyword:=resource^^;
            ReleaseResource(Handle(resource));
            reader:=GetModuleByKeyword(keyword,host^.procs);
            if reader=0 then begin
                Notice(host,'Message base module not found.',true);
                PopModule(host^.procs); exit(Main)
            end;
            if PrivateSlot(user,reader)^=nil then begin
                Notice(host,'Error accessing message base module.',true);
                PopModule(host^.procs); exit(Main)
            end;
            PrivateSlot(user,host^.moduleID)^:=PrivateSlot(user,reader)^;
            exit(Main)
        end;
        {Like the reader, the outer state stays locked. Only the inner
         context is unlocked on return; this asymmetry is intentional.}
        HLock(Handle(outer)); state:=outer^;
        HLock(state^.context); context:=state^.context^;
        case state^.phase of
        0: begin
            state^.foundNew:=0;
            At(context,611)^:=1; At(context,610)^:=1;
            PushReaderContext(host^.procs);
            HandleAt(user,3736)^:=state^.context;
            state^.previousFilter:=ProcPtr(LongAt(user,2718)^);
            LongAt(user,2718)^:=LongInt(state^.textFilter);
            state^.nextFolder:=host^.rootFolder;
            state^.threads:=nil;
            Notice(host,'Scanning for new messages...',false);
            state^.phase:=1
        end;
        1: begin
            if state^.threads<>nil then state^.phase:=101
            else if FindFolderInfoByType('MESG',state^.nextFolder,host^.procs) then begin
                folder:=Ptr(state^.nextFolder^);
                allowed:=WordAt(folder,336)^<=WordAt(user,510)^;
                if allowed then begin
                    requiredFlag:=WordAt(folder,334)^;
                    if requiredFlag<>0 then begin
                        {The original subtracts in a word then shifts unsigned.
                         Keep that wrap behavior even for malformed flag IDs.}
                        flagIndex:=BitAnd(LongInt(requiredFlag)-1,65535);
                        allowed:=BitAnd(Ord(At(user,512+flagIndex div 8)^),
                                        BitShift(1,flagIndex mod 8))<>0
                    end
                end;
                if allowed then begin
                    state^.previousThread:=0; LongAt(context,618)^:=0;
                    HandleAt(context,4)^:=HandleAt(folder,346)^;
                    if At(HandleAt(context,4)^^,39)^<>0 then state^.phase:=100
                    else state^.phase:=2
                end;
                state^.nextFolder:=FolderInfoHand(HandleAt(folder,338)^)
            end else begin
                if state^.foundNew<>1 then
                    SendANSIString(concat(chr(13),chr(10),'No new messages...',
                        chr(13),chr(10),chr(10)),true,host^.procs);
                state^.phase:=999
            end
        end;
        2: begin
            LongAt(context,588)^:=LoadMsgQScan(ConfHand(HandleAt(context,4)^),
                LongAt(user,290)^,WordAt(context,620)^,host^.procs);
            LongAt(context,596)^:=0; LongAt(context,600)^:=0;
            LongAt(context,0)^:=0; state^.phase:=3
        end;
        3: begin
            physical:=0;
            if HasNextNewMsg(ConfHand(HandleAt(context,4)^),WordAt(context,620)^,
                physical,LongAt(context,588)^,host^.procs) then begin
                state^.foundNew:=1; LongAt(context,600)^:=physical;
                At(context,608)^:=1; At(context,609)^:=1; At(context,610)^:=1;
                state^.readerStage:=4; At(context,612)^:=0; state^.phase:=666;
                PushModule(host^.procs);
                WordAt(user,902)^:=WordAt(Ptr(state),20)^
            end else state^.phase:=1
        end;
        100: begin
            state^.threads:=IndexThreadInfo(ConfHand(HandleAt(context,4)^),
                                            state^.threadCount,host^.procs);
            if state^.threadCount>0 then begin
                state^.phase:=101; state^.nextThread:=1
            end else begin
                if state^.threads<>nil then begin
                    DisposHandle(Handle(state^.threads)); state^.threads:=nil
                end;
                state^.phase:=1
            end
        end;
        101: begin
            if state^.nextThread>state^.threadCount then begin
                DisposHandle(Handle(state^.threads)); state^.threads:=nil;
                state^.phase:=1
            end else begin
                thread:=At(Ptr(state^.threads^),LongInt(state^.nextThread-1)*96);
                LongAt(context,618)^:=WordAt(thread,0)^;
                {MPW same-sized string assignment copies all 256 bytes. The
                 archived string helper copies only length+1, retaining the
                 unused context tail rather than leaking adjacent thread rows.}
                BlockMove(At(thread,2),At(context,622),
                          Length(ScanStringPtr(At(thread,2))^)+1);
                state^.previousThread:=LongAt(context,618)^;
                state^.nextThread:=state^.nextThread+1; state^.phase:=2
            end
        end;
        666: begin
            if At(context,612)^<>0 then state^.phase:=1
            else begin
                if state^.threads<>nil then begin
                    DisposHandle(Handle(state^.threads)); state^.threads:=nil
                end;
                At(context,611)^:=0; state^.phase:=0;
                {Stopping inside the reader retains its current context and
                 filter. Exhausting the entire scan uses the other exit below.}
                PopModule(host^.procs)
            end
        end;
        999: begin
            if state^.threads<>nil then begin
                DisposHandle(Handle(state^.threads)); state^.threads:=nil
            end;
            At(context,611)^:=0; state^.phase:=0; state^.readerStage:=0;
            PopReaderContext(host^.procs);
            LongAt(user,2718)^:=LongInt(state^.previousFilter);
            PopModule(host^.procs)
        end
        end;
        HUnlock(state^.context)
    end
    end
end;
end.
