unit PASenseANSI;
{PA filename: SenseANSI}
{PA keyword: SENSEANSI}
{PA host: v1.0b4d6}
{PA code name: SenseANSI}
interface
uses ClassicSDK, BBSHeaders;
procedure Main(globals: Ptr);
implementation
type
    LongPtr = ^LongInt;
    WordPtr = ^Integer;
    PointerPtr = ^Ptr;
    HandlePtr = ^Handle;
    SenseState = packed record
        phase: Integer;
        started: LongInt;
    end;
    SensePtr = ^SenseState;
    SenseHandle = ^SensePtr;
    {The production host layout differs from the archived v0.9 SDK. Only
     fields used by this module are declared; their offsets match Main $006E.}
    SenseHost = record
        signature: LongInt;
        gap04: packed array[4..29] of Byte;
        users: Handle;
        gap22: packed array[34..151] of Byte;
        event: Integer;
        gap9A: packed array[154..165] of Byte;
        moduleID: Integer;
        gapA8: packed array[168..171] of Byte;
        entry: Integer;
        gapAE: packed array[174..273] of Byte;
        procs: ProcArray;
    end;
    SenseHostPtr = ^SenseHost;

function At(p: Ptr; offset: LongInt): Ptr;
begin At := Ptr(LongInt(p)+offset) end;

function PrivateSlot(user: Ptr; moduleID: Integer): HandlePtr;
var slots: Handle;
begin
    slots := HandlePtr(At(user,$358))^;
    PrivateSlot := HandlePtr(At(slots^,LongInt(moduleID-1)*4))
end;

{These three production callbacks occupy slots left unused in the older SDK.
 The terminal owns the report parser. This module feeds input and asks whether
 both coordinates have arrived; it does not set the ANSI flag on success.}
procedure FeedReport(buffer: Ptr; count: LongInt; terminal: Ptr; procs: ProcArray);
inline $205F,$2068,$02A4,$4E90;
procedure ResetReport(terminal: Ptr; procs: ProcArray);
inline $205F,$2068,$02A8,$4E90;
procedure ReportPosition(terminal: Ptr; var row,column: Integer; procs: ProcArray);
inline $205F,$2068,$02AC,$4E90;

procedure Main(globals: Ptr);
var host: SenseHostPtr; user: Ptr; state: SenseHandle;
    row,column: Integer; buffer: Handle;
begin
    host := SenseHostPtr(globals);
    if host^.signature<>$0100B002 then exit(Main);
    if (host^.event<>XConnect) and (host^.event<>XDisconnect) and
       (host^.event<>XUserActive) then exit(Main);
    user := HandlePtr(At(host^.users^,LongInt(host^.entry-1)*4))^^;
    case host^.event of
        XConnect: begin
            PrivateSlot(user,host^.moduleID)^ := NewHandleClear(6);
            if PrivateSlot(user,host^.moduleID)^=nil then
                LogErrorString('memory allocation failed','SenseANSI',host^.procs)
        end;
        XDisconnect: begin
            state := SenseHandle(PrivateSlot(user,host^.moduleID)^);
            {Original $00EA disposes without clearing the host's slot. The
             host owns disconnect teardown; retain that lifecycle contract.}
            if state<>nil then DisposeHandle(Handle(state))
        end;
        XUserActive: begin
            state := SenseHandle(PrivateSlot(user,host^.moduleID)^);
            if state=nil then begin PopModule(host^.procs); exit(Main) end;
            HLock(Handle(state));
            case state^^.phase of
                0: if At(user,$356)^<>0 then PopModule(host^.procs)
                   else begin
                       {Finish the status line after the cursor query and its cleanup,
                        so a welcome screen can draw from the left margin.}
                       SendANSIString(concat(chr(12),'Auto-sensing ANSI...   ',chr(27),'[6n',
                           chr(8),chr(8),chr(8),'   ',chr(8),chr(8),chr(8),CR,LF),true,host^.procs);
                       state^^.started := TickCount;
                       ResetReport(PointerPtr(At(user,$E6E))^,host^.procs);
                       state^^.phase := 1
                   end;
                1: begin
                    if LongPtr(At(user,$360))^>0 then begin
                        buffer := HandlePtr(At(user,$35C))^;
                        FeedReport(buffer^,LongPtr(At(user,$360))^,
                            PointerPtr(At(user,$E6E))^,host^.procs);
                        LongPtr(At(user,$364))^ := LongPtr(At(user,$360))^
                    end else if TickCount-300>state^^.started then begin
                        At(user,$20B)^ := 0; PopModule(host^.procs)
                    end;
                    {The release still queries after timing out. If a complete
                     report is present then, it calls PopModule a second time.}
                    ReportPosition(PointerPtr(At(user,$E6E))^,row,column,host^.procs);
                    if (row<>-1) and (column<>-1) then PopModule(host^.procs)
                end
            end;
            HUnlock(PrivateSlot(user,host^.moduleID)^)
        end
    end
end;
end.
