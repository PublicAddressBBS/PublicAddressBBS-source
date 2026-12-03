unit PAUseModem;
{PA filename: UseModem}
{PA keyword: USEMODEM}
{PA host: v1.0b4d6}
interface
uses ClassicSDK, BBSHeaders;
procedure Main(globals: Ptr);
implementation
type
    ModemState = record
        owner, phase: Integer;
        terminal: Handle;
        reservedText: Str255;
    end;
    ModemStatePtr = ^ModemState;
    ModemStateHandle = ^ModemStatePtr;
    ModemHost = record
        signature: LongInt;
        gap04: packed array[4..7] of Byte;
        portCount: Integer;
        ports: Handle;
        terminalCount: Integer;
        terminals: Handle;
        gap14: packed array[20..29] of Byte;
        users: Handle;
        gap22: packed array[34..41] of Byte;
        modules: Handle;
        gap2E: packed array[46..151] of Byte;
        event: Integer;
        gap9A: packed array[154..165] of Byte;
        moduleID: Integer;
        gapA8: packed array[168..169] of Byte;
        processMode: packed array[0..1] of Byte;
        activeEntry: Integer;
        gapAE: packed array[174..273] of Byte;
        procs: ProcArray;
    end;
    ModemHostPtr = ^ModemHost;
    ModemLongPtr = ^LongInt;
    ModemWordPtr = ^Integer;
    ModemHandlePtr = ^Handle;
    ModemStringPtr = ^Str255;

var savedHost: ModemHostPtr; prefsVisible: Boolean; prefsDialog: DialogPtr;

function At(p: Ptr; offset: LongInt): Ptr;
begin At := Ptr(LongInt(p)+offset) end;
function Item(table: Handle; index: Integer): Handle;
begin Item := ModemHandlePtr(At(table^,LongInt(index-1)*4))^ end;
function Caller(host: ModemHostPtr): Ptr;
begin Caller := Item(host^.users,host^.activeEntry)^ end;
function PrivateState(user: Ptr; moduleID: Integer): ModemStateHandle;
begin PrivateState := ModemStateHandle(Item(ModemHandlePtr(At(user,856))^,moduleID)) end;

{Original GetStr $0280 leaves the resource owned by the Resource Manager.
 Only the occupied Pascal string is copied; missing STR 0 means an empty
 preference, which StringToNum subsequently treats as an invalid port.}
procedure GetPortPreference(var text: Str255);
var h: Handle;
begin
    h := GetResource('STR ',0);
    if h=nil then text[0] := Chr(0)
    else BlockMove(h^,@text,Length(ModemStringPtr(h^)^)+1)
end;

{Original SetStr $02C6 writes a variable-sized STR resource, including its
 length byte. Preserve the original create/resize, mark, write, release order.}
procedure SavePortPreference(text: Str255);
var h: Handle;
begin
    h := GetResource('STR ',0);
    if h=nil then begin
        h := NewHandle(Length(text)+1); AddResource(h,'STR ',0,'')
    end else SetHandleSize(h,Length(text)+1);
    BlockMove(@text,h^,Length(text)+1);
    ChangedResource(h); WriteResource(h); ReleaseResource(h)
end;

procedure DisposePreferences(dialog: DialogPtr);
begin
    if dialog=prefsDialog then begin
        prefsVisible := false; UnlockModule(savedHost^.procs)
    end;
    DisposeDialog(dialog)
end;

procedure ClosePreferences(dialog: DialogPtr);
var text: Str255;
begin
    GetEB(prefsDialog,2,@text,savedHost^.procs);
    SavePortPreference(text);
    BBSRmveDlog(dialog,savedHost^.procs)
end;

procedure ShowPreferences(host: ModemHostPtr);
var text: Str255; dummy: Boolean; font: Integer; module: Ptr;
begin
    if prefsVisible then begin SelectWindow(prefsDialog); exit(ShowPreferences) end;
    prefsVisible := true;
    prefsDialog := GetNewDialog(128,nil,Pointer(-1));
    module := Item(host^.modules,host^.moduleID)^;
    SetWTitle(prefsDialog,ModemStringPtr(At(module,4))^);
    LockModule(host^.procs);
    {There is no custom event callback or Return-as-OK behavior. The host
     owns the edit field and invokes these close/disposal callbacks.}
    dummy := BBSDialog(prefsDialog,nil,@ClosePreferences,@DisposePreferences,false,host^.procs);
    GetFNum('Geneva',font); SetDlgFont(font,9,host^.procs);
    GetPortPreference(text); SetEB(prefsDialog,2,text,host^.procs);
    ShowWindow(prefsDialog); DrawDialog(prefsDialog); ValidRect(prefsDialog^.portRect)
end;

procedure PortError(text: Str255; host: ModemHostPtr);
begin
    SendANSIString(concat(Chr(13),Chr(10),Chr(10),text,Chr(13),Chr(10),Chr(10)),true,host^.procs);
    PopModule(host^.procs)
end;

{Main $03EC. The module borrows an idle serial port through the host's
 NewTerminal callback; it does not open a serial driver or dial a number.
 The three false arguments disable HasWindow, WindowOnTop and UserTerm.
 This legacy constructor also sends the modem driver's Terminal init string;
 the newer NewSerialTerminal constructor would omit that initialization.
 The 264-byte caller state is retained exactly, including its unused Str255.}
procedure Main(globals: Ptr);
var host: ModemHostPtr; user,terminal,port: Ptr; state: ModemStateHandle;
    data: ModemStatePtr; number: LongInt; text: Str255;
begin
    host := ModemHostPtr(globals);
    if host^.signature<>$0100B002 then exit(Main);
    case host^.event of
        1: savedHost := host;
        5: ShowPreferences(host);
        8: begin
            user := Caller(host);
            ModemHandlePtr(At(ModemHandlePtr(At(user,856))^^,LongInt(host^.moduleID-1)*4))^ := NewHandleClear(264)
        end;
        10: begin
            user := Caller(host); state := PrivateState(user,host^.moduleID);
            if state<>nil then begin
                if state^^.terminal<>nil then begin
                    {Detach the callback owner before closing: terminal teardown
                     may reenter the module. The host then owns terminal disposal.}
                    ModemHandlePtr(At(state^^.terminal^,98))^ := nil;
                    EndTerminal(TerminalHand(state^^.terminal),false,host^.procs)
                end;
                DisposeHandle(Handle(PrivateState(user,host^.moduleID)))
            end
        end;
        6: begin
            user := Caller(host); state := PrivateState(user,host^.moduleID);
            if state=nil then exit(Main);
            HLock(Handle(state)); data := state^;
            case data^.phase of
                0: begin
                    GetPortPreference(text); StringToNum(text,number);
                    if (number<1) or (number>host^.portCount) then PortError('Invalid port!',host)
                    else begin
                        port := Item(host^.ports,Integer(number))^;
                        {PortPrefs kind is a packed byte; the original accepts
                         only Serial=1, and only PortData Waiting=6.}
                        if At(ModemHandlePtr(At(port,6))^^,256)^<>1 then
                            PortError('Not a serial port!',host)
                        else if At(port,23)^<>6 then PortError('That port is busy...',host)
                        else if Ord(NewTerminal(PortDataHand(Item(host^.ports,Integer(number))),false,false,false,host^.procs))<>1 then
                            PortError('Unable to open port...',host)
                        else begin
                            SendANSIString(concat(Chr(13),Chr(10),Chr(10),'Modem ready : ',Chr(13),Chr(10)),true,host^.procs);
                            {The constructor appends a terminal. Resolve the last
                             slot after the host returns, not from the port index.}
                            data^.terminal := Item(host^.terminals,host^.terminalCount);
                            ModemHandlePtr(At(data^.terminal^,98))^ := Handle(PrivateState(user,host^.moduleID));
                            data^.owner := host^.activeEntry; data^.phase := 1
                        end
                    end
                end;
                1: if data^.terminal<>nil then
                    if ModemLongPtr(At(user,864))^>0 then
                        if At(data^.terminal^,43)^=0 then begin
                            {Switching mode changes the meaning of ActiveEntry.
                             Preserve the caller pointer across this host reentry.}
                            PushMode(host^.procs); host^.processMode[0] := 2;
                            SwitchToEntry(ModemWordPtr(At(data^.terminal^,38))^,host^.procs);
                            SendTextPtr(CharsPtr(ModemHandlePtr(At(user,860))^^),0,ModemWordPtr(At(user,866))^,'TEXT',host^.procs);
                            ModemLongPtr(At(user,868))^ := ModemLongPtr(At(user,864))^;
                            PopMode(host^.procs)
                        end
            end;
            HUnlock(Handle(PrivateState(user,host^.moduleID)))
        end;
        14: begin
            terminal := Item(host^.terminals,host^.activeEntry)^;
            if ModemLongPtr(At(terminal,4))^>0 then begin
                state := ModemStateHandle(ModemHandlePtr(At(terminal,98))^);
                HLock(Handle(state)); data := state^;
                PushMode(host^.procs); host^.processMode[0] := 1;
                SwitchToEntry(data^.owner,host^.procs);
                { Keep modem output intact: false bypasses FilterOutANSI in the
                  host SendANSIPtr implementation. }
                SendANSIPtr(CharsPtr(ModemHandlePtr(At(terminal,8))^^),0,ModemWordPtr(At(terminal,6))^,false,host^.procs);
                ModemLongPtr(At(terminal,12))^ := ModemLongPtr(At(terminal,4))^;
                PopMode(host^.procs); HUnlock(ModemHandlePtr(At(terminal,98))^)
            end
        end;
        15: begin
            terminal := Item(host^.terminals,host^.activeEntry)^;
            state := ModemStateHandle(ModemHandlePtr(At(terminal,98))^);
            if state<>nil then begin
                HLock(Handle(state)); data := state^;
                PushMode(host^.procs); host^.processMode[0] := 1;
                SwitchToEntry(data^.owner,host^.procs);
                SendANSIString(concat(Chr(13),Chr(10),Chr(10),Chr(26),'P',Chr(26),'2',Chr(26),'B',
                    'Connection Lost...',Chr(26),'P',Chr(13),Chr(10),Chr(10)),true,host^.procs);
                data^.phase := 0; data^.terminal := nil; PopModule(host^.procs);
                PopMode(host^.procs); HUnlock(ModemHandlePtr(At(terminal,98))^)
            end
        end
    end
end;
end.
