unit PATelnetOut;
{PA filename: TelnetOut}
{PA keyword: TELNETOUT}
{PA host: v1.0b4d6}
{PA code name: TelnetOut}
interface
uses ClassicSDK, BBSHeaders;
procedure Main(globals: Ptr);
implementation
type
    {The terminal's private handle points back to the owning caller. The host
     delivers terminal events with ActiveEntry indexing terminals, not users.}
    OutState = record
        owner, phase: Integer;
        terminal: Handle;
        address: Str255;
    end;
    OutStatePtr = ^OutState;
    OutStateHandle = ^OutStatePtr;
    HostRecord = record
        signature: LongInt;
        gap04: packed array[4..13] of Byte;
        terminalCount: Integer;
        terminals: Handle;
        gap14: packed array[20..29] of Byte;
        users: Handle;
        gap22: packed array[34..151] of Byte;
        event: Integer;
        gap9A: packed array[154..165] of Byte;
        moduleID: Integer;
        gapA8: packed array[168..169] of Byte;
        processMode: packed array[0..1] of Byte;
        activeEntry: Integer;
        gapAE: packed array[174..273] of Byte;
        procs: ProcArray;
    end;
    HostPtr = ^HostRecord;
    LongPtr = ^LongInt;
    WordPtr = ^Integer;
    PointerPtr = ^Ptr;
    HandlePtr = ^Handle;

function At(p: Ptr; offset: LongInt): Ptr;
begin At := Ptr(LongInt(p)+offset) end;
function Item(table: Handle; index: Integer): Handle;
begin Item := HandlePtr(At(table^,LongInt(index-1)*4))^ end;
function Caller(host: HostPtr): Ptr;
begin Caller := Item(host^.users,host^.activeEntry)^ end;
function PrivateState(user: Ptr; moduleID: Integer): OutStateHandle;
begin PrivateState := OutStateHandle(Item(HandlePtr(At(user,856))^,moduleID)) end;
function UserText(user: Ptr): Str255;
var s: Str255; count: Integer;
begin
    count := At(user,2110)^; if count<0 then count := count+256;
    BlockMove(At(user,2110),@s,count+1); UserText := s
end;

{V1 widened numeric bounds and added an argument to NewTCPTerminal. Do not
 call the older SDK declarations: their shorter stack frames corrupt return
 values. The first Boolean enables Telnet protocol handling: host CODE 1
 $45030 stores it at terminal+108; $46A4C gates ParseTelnet and $14F40 gates
 PrepareToSendTelnet on that byte. The original module enables it at $033A.
 See docs/NewTCPTerminal-flag-trace.md for the host and dialog cross-check.}
procedure InputSocket(prompt,allowed: Str255; minimum,maximum: LongInt;
                      blank,echo: Boolean; procs: ProcArray);
inline $205F,$2068,$00A4,$4E90;
function OpenTCP(address: Str255; socket: Integer; useTelnetProtocol,hasWindow,onTop,userTerm: Boolean;
                 procs: ProcArray): Boolean;
inline $205F,$2068,$03D0,$4E90;

{Original Main $00C2. Each call resolves its own host context; nothing global
 is shared between callers. Phase0 asks for a host,1 saves it,2 opens the TCP
 terminal,3 forwards caller input while the terminal is ready.}
procedure Main(globals: Ptr);
var host: HostPtr; user,terminal: Ptr; state: OutStateHandle;
    data: OutStatePtr; socket: LongInt; text: Str255; terminalHandle: Handle;
begin
    host := HostPtr(globals);
    if host^.signature<>$0100B002 then exit(Main);
    case host^.event of
        8: begin
            user := Caller(host);
            HandlePtr(At(HandlePtr(At(user,856))^^,LongInt(host^.moduleID-1)*4))^ := NewHandleClear(264)
        end;
        10: begin
            user := Caller(host); state := PrivateState(user,host^.moduleID);
            if state<>nil then begin
                if state^^.terminal<>nil then begin
                    HandlePtr(At(state^^.terminal^,98))^ := nil;
                    EndTerminal(TerminalHand(state^^.terminal),false,host^.procs)
                end;
                {The release leaves the disposed private slot unchanged; the
                 host owns removal of the caller/module slot after this event.}
                DisposeHandle(Handle(PrivateState(user,host^.moduleID)))
            end
        end;
        6: begin
            user := Caller(host); state := PrivateState(user,host^.moduleID);
            if state=nil then exit(Main);
            HLock(Handle(state)); data := state^;
            case data^.phase of
                0: begin
                    DoCR(2,host^.procs);
                    InputString('Enter IP Address : ','',60,WrapType(2),false,false,false,true,true,chr(0),host^.procs);
                    data^.phase := 1
                end;
                1: begin
                    text := UserText(user);
                    if text='' then begin
                        DoCR(1,host^.procs); data^.phase := 0; PopModule(host^.procs)
                    end else begin
                        {Copy occupied bytes only, as original $02BC does.}
                        BlockMove(@text,@data^.address,length(text)+1);
                        DoCR(1,host^.procs);
                        InputSocket('Enter socket number (23 = default) : ','0123456789',0,32766,true,true,host^.procs);
                        data^.phase := 2
                    end
                end;
                2: begin
                    text := UserText(user);
                    if text='' then socket := 23 else StringToNum(text,socket);
                    if ord(OpenTCP(data^.address,Integer(socket),true,false,false,false,host^.procs))<>1 then begin
                        SendANSIString(concat(chr(13),chr(10),chr(10),'Unable to open telnet terminal!',chr(13),chr(10)),true,host^.procs);
                        data^.phase := 0; PopModule(host^.procs)
                    end else begin
                        SendANSIString(concat(chr(13),chr(10),chr(10),'Resolving host address...',chr(13),chr(10)),true,host^.procs);
                        data^.terminal := Item(host^.terminals,host^.terminalCount);
                        HandlePtr(At(data^.terminal^,98))^ := Handle(PrivateState(user,host^.moduleID));
                        data^.owner := host^.activeEntry; data^.phase := 3
                    end
                end;
                3: if data^.terminal<>nil then
                    if LongPtr(At(user,864))^>0 then
                        if At(data^.terminal^,43)^=0 then begin
                            PushMode(host^.procs); host^.processMode[0] := 2;
                            SwitchToEntry(WordPtr(At(data^.terminal^,38))^,host^.procs);
                            SendTextPtr(CharsPtr(HandlePtr(At(user,860))^^),0,WordPtr(At(user,866))^,'TEXT',host^.procs);
                            LongPtr(At(user,868))^ := LongPtr(At(user,864))^;
                            PopMode(host^.procs)
                        end
            end;
            HUnlock(Handle(PrivateState(user,host^.moduleID)))
        end;
        14: begin
            terminal := Item(host^.terminals,host^.activeEntry)^;
            if LongPtr(At(terminal,4))^>0 then begin
                state := OutStateHandle(HandlePtr(At(terminal,98))^);
                HLock(Handle(state)); data := state^;
                PushMode(host^.procs); host^.processMode[0] := 1;
                SwitchToEntry(data^.owner,host^.procs);
                SendANSIPtr(CharsPtr(HandlePtr(At(terminal,8))^^),0,WordPtr(At(terminal,6))^,false,host^.procs);
                LongPtr(At(terminal,12))^ := LongPtr(At(terminal,4))^;
                PopMode(host^.procs); HUnlock(HandlePtr(At(terminal,98))^)
            end
        end;
        15: begin
            terminal := Item(host^.terminals,host^.activeEntry)^;
            state := OutStateHandle(HandlePtr(At(terminal,98))^);
            if state<>nil then begin
                HLock(Handle(state)); data := state^;
                PushMode(host^.procs); host^.processMode[0] := 1;
                SwitchToEntry(data^.owner,host^.procs);
                SendANSIString(concat(chr(13),chr(10),chr(10),chr(26),'P',chr(26),'2',chr(26),'B',
                    'Connection Lost...',chr(26),'P',chr(13),chr(10),chr(10)),true,host^.procs);
                data^.phase := 0; data^.terminal := nil; PopModule(host^.procs);
                PopMode(host^.procs); HUnlock(HandlePtr(At(terminal,98))^)
            end
        end
    end
end;
end.
