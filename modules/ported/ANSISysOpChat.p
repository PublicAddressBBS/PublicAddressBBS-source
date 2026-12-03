unit PAANSISysOpChat;
{PA filename: ANSISysOpChat}
{PA keyword: ANSICHAT}
{PA host: v1.0b4d6}
{Recovered from the v1.0b4d6 XTRN 42. The host's v1 record and terminal
 callbacks differ from the older public SDK; those differences are explicit.}
interface
uses ClassicSDK, BBSHeaders;
type
    ChatHost = record
        signature: LongInt;
        beforeUsers: packed array[4..29] of Byte;
        users: Handle;
        beforeModules: packed array[34..41] of Byte;
        modules: Handle;
        beforeVolume: packed array[46..75] of Byte;
        volume: Integer;
        beforeDirectory: packed array[78..99] of Byte;
        directory: LongInt;
        beforeMessage: packed array[104..151] of Byte;
        message: Integer;
        beforeModule: packed array[154..165] of Byte;
        moduleID: Integer;
        beforeEntry: packed array[168..171] of Byte;
        entry: Integer;
        beforeProcs: packed array[174..273] of Byte;
        procs: ProcArray;
    end;
    ChatHostPtr = ^ChatHost;
procedure Main(host: ChatHostPtr);
implementation
type
    ChatWord = ^Integer;
    ChatLong = ^LongInt;
    ChatPointer = ^Ptr;
    ChatHandle = ^Handle;
    Pane = record topRow,leftColumn,width,height: Integer end;
    Preferences = record sysop,caller: Pane; backdrop: Str255 end;
    PrefPtr = ^Preferences;
    PrefHandle = ^PrefPtr;
    ScreenLine = record attributes: Integer; text: Str255 end;
    LinePtr = ^ScreenLine;
var
    savedHost: ChatHostPtr;
    savedModuleID: Integer;
    prefs: PrefHandle;
    prefsDialog: DialogPtr;
    prefsOpen: Boolean;

function Offset(p: Ptr; n: LongInt): Ptr;
begin Offset := Ptr(LongInt(p)+n) end;
function WordAt(p: Ptr; n: LongInt): ChatWord;
begin WordAt := ChatWord(Offset(p,n)) end;
function LongAt(p: Ptr; n: LongInt): ChatLong;
begin LongAt := ChatLong(Offset(p,n)) end;
function PointerAt(p: Ptr; n: LongInt): Ptr;
begin PointerAt := ChatPointer(Offset(p,n))^ end;
function HandleAt(p: Ptr; n: LongInt): Handle;
begin HandleAt := ChatHandle(Offset(p,n))^ end;
function TextAt(p: Ptr; n: LongInt): Str255;
begin TextAt := StringPtr(Offset(p,n))^ end;
procedure PutText(p: Ptr; n: LongInt; text: Str255);
begin BlockMove(@text,Offset(p,n),Length(text)+1) end;
function UserFor(host: ChatHostPtr): Ptr;
begin UserFor := HandleAt(host^.users^,LongInt(host^.entry-1)*4)^ end;
function SessionFor(host: ChatHostPtr; user: Ptr): Handle;
begin SessionFor := HandleAt(HandleAt(user,$358)^,LongInt(host^.moduleID-1)*4) end;
function UserTerminal(user: Ptr): Ptr;
begin UserTerminal := PointerAt(user,$E6E) end;
function WindowFor(user: Ptr): WindowPtr;
begin WindowFor := WindowPtr(PointerAt(user,$E6A)) end;

{The v1 terminal routines take an explicit terminal pointer. Calling the
 older declarations would leave arguments on the stack and corrupt returns.}
function CurrentANSI(term: Ptr; procs: ProcArray): Integer;
inline $205F,$2068,$0350,$4E90;
procedure ANSIDifference(current,wanted: Integer; text: StringPtr; term: Ptr; procs: ProcArray);
inline $205F,$2068,$0358,$4E90;
function GetKeyProc(window: WindowPtr; procs: ProcArray): ProcPtr;
inline $205F,$2068,$02B4,$4E90;
procedure SetKeyProc(window: WindowPtr; callback: ProcPtr; procs: ProcArray);
inline $205F,$2068,$02B0,$4E90;
procedure FinishChat(procs: ProcArray);
inline $205F,$2068,$0408,$4E90;
procedure EditBackdrop(path: Str255; volume: Integer; directory: LongInt; procs: ProcArray);
inline $205F,$2068,$040C,$4E90;
procedure ReadKey(buffer: Ptr; count,consumed: ChatLong; echo: StringPtr;
                  host: ChatHostPtr; callback: ProcPtr);
inline $205F,$4E90;

{Original $0056/$0104. Keep the separating colon when shortening paths.}
function FixPath(path: Str255): Str255;
var base: Str255;
begin
    if path[1]=':' then begin
        PathNameFromDirID(savedHost^.directory,savedHost^.volume,@base,savedHost^.procs);
        if Length(base)>0 then Delete(base,Length(base),1);
        FixPath := concat(base,path)
    end else FixPath := path
end;
function SimplifyPath(path: Str255): Str255;
var base: Str255;
begin
    PathNameFromDirID(savedHost^.directory,savedHost^.volume,@base,savedHost^.procs);
    if Length(path)>=Length(base) then begin
        if copy(path,1,Length(base))=base then begin
            SimplifyPath := copy(path,Length(base),Length(path)-Length(base)+1);
            exit(SimplifyPath)
        end
    end;
    SimplifyPath := path
end;
function SkipForward(columns: Integer): Str255;
var number: Str255;
begin
    SkipForward := '';
    if columns>0 then begin NumToString(columns,number); SkipForward := concat(chr(27),'[',number,'C') end
end;
function Spaces(count: Integer): Str255;
var s: Str255; i: Integer;
begin
    {The original changes the length of an 81-space local seed. Above 81 it
     sends uninitialized stack bytes instead of erasing the line. Initialize
     every requested character here: this deliberately fixes that defect,
     while retaining its exact output throughout the initialized range.}
    s := '';
    if count>255 then count := 255;
    for i := 1 to count do s := concat(s,' ');
    Spaces := s
end;
function LineAt(lines: Handle; index: Integer): LinePtr;
begin LineAt := LinePtr(Offset(lines^,LongInt(index)*258)) end;

{Original $02AE. Redraw each pane independently; do not set a terminal scroll
 region shared by both panes. Erased rows retain their saved buffer contents.}
procedure ScrollText(lines: Handle; top,left,height: Integer; term: Ptr);
var keep,row,oldLength: Integer; color,text,prefix: Str255;
begin
    SetPos(top,left,savedHost^.procs); keep := height div 2;
    if keep>1 then
        for row := 0 to keep-1 do begin
            oldLength := Length(LineAt(lines,row)^.text);
            LineAt(lines,row)^ := LineAt(lines,height-keep+row)^;
            ANSIDifference(CurrentANSI(term,savedHost^.procs),LineAt(lines,row)^.attributes,
                           @color,term,savedHost^.procs);
            prefix := '';
            if row>0 then prefix := concat(chr(13),chr(10),SkipForward(left-1));
            text := concat(prefix,color,LineAt(lines,row)^.text,
                           Spaces(oldLength-Length(LineAt(lines,row)^.text)));
            SendANSIString(text,true,savedHost^.procs)
        end;
    for row := keep to height-1 do
        SendANSIString(concat(chr(13),chr(10),SkipForward(left-1),
                       Spaces(Length(LineAt(lines,row)^.text))),true,savedHost^.procs);
    SetPos(top+keep,left,savedHost^.procs)
end;

procedure RestoreCursor(user: Ptr; restoreColor: Boolean);
var row,column,attributes: Integer; color: Str255;
begin
    GetPos(row,column,savedHost^.procs);
    if (row<>WordAt(user,$A56)^) or (column<>WordAt(user,$A54)^) then
        SetPos(WordAt(user,$A56)^,WordAt(user,$A54)^,savedHost^.procs);
    if restoreColor then begin
        attributes := CurrentANSI(UserTerminal(user),savedHost^.procs);
        if attributes<>WordAt(user,$A5A)^ then begin
            ANSIDifference(attributes,WordAt(user,$A5A)^,@color,UserTerminal(user),savedHost^.procs);
            if color<>'' then SendANSIString(color,true,savedHost^.procs)
        end
    end
end;
procedure CompleteLine(user: Ptr; lines: Handle; pane: Pane; sysop: Boolean);
var index: Integer;
begin
    HLock(lines);
    index := WordAt(user,$A56)^-pane.topRow;
    {The original SysOp path subtracts two, regardless of configured top row.}
    if sysop then index := WordAt(user,$A56)^-2;
    {The original stores length+1 bytes, preserving the old row's unused tail.}
    PutText(Ptr(LineAt(lines,index)),2,TextAt(user,$83E));
    LineAt(lines,index)^.attributes := WordAt(user,$A4E)^;
    if WordAt(user,$A56)^=pane.topRow+pane.height-1 then
        ScrollText(lines,pane.topRow,pane.leftColumn,pane.height,UserTerminal(user))
    else begin
        RestoreCursor(user,sysop);
        DoCR(1,savedHost^.procs);
        SendANSIString(SkipForward(pane.leftColumn-1),true,savedHost^.procs)
    end;
    HUnlock(lines);
    PutText(user,$83E,TextAt(user,$93E)); PutText(user,$93E,'');
    Offset(user,$A50)^ := 1; ReprintPrompt(savedHost^.procs)
end;

procedure LockoutKeyProc(keyCode,modifiers: Integer; window: WindowPtr);
begin end;

{Original $05D6. A local key may arrive while another caller is active. Save
 the host mode, select the window's owner, and swap only that user's prompt.
 The key callback's two words precede WindowPtr in Pascal declaration order.}
procedure MyKeyProc(keyCode,modifiers: Integer; window: WindowPtr);
var user,state: Ptr; session: Handle; oldPrompting,oldAborted: Byte;
    oldRow,oldColumn: Integer; savedString,echo: Str255; consumed: LongInt;
begin
    pushMode(savedHost^.procs);
    Offset(Ptr(savedHost),$AA)^ := 1;
    SwitchToEntry(WordAt(Handle(GetWRefCon(window))^,$11C)^,savedHost^.procs);
    savedHost^.moduleID := savedModuleID;
    UseResFile(WordAt(HandleAt(savedHost^.modules^,LongInt(savedModuleID-1)*4)^,$24)^);
    pushPrompt(savedHost^.procs);
    user := UserFor(savedHost); oldPrompting := Offset(user,$AA6)^;
    if oldPrompting=0 then GetPos(oldRow,oldColumn,savedHost^.procs);
    Offset(user,$AA6)^ := 1; oldAborted := Offset(user,$AA8)^;
    session := SessionFor(savedHost,user); HLock(session); state := session^;
    savedString := TextAt(user,6); PutText(user,6,'');
    BlockMove(Offset(state,6),Offset(user,$38C),1810);
    echo := ''; consumed := 0;
    Offset(state,$728+LongAt(state,$71C)^)^ := keyCode mod 256;
    LongAt(state,$71C)^ := LongAt(state,$71C)^+1;
    ReadKey(Offset(state,$728),LongAt(state,$71C),@consumed,@echo,savedHost,
            ProcPtr(PointerAt(user,$A40)));
    if consumed<LongAt(state,$71C)^ then begin
        BlockMove(Offset(state,$728+consumed),Offset(state,$728),LongAt(state,$71C)^-consumed);
        LongAt(state,$71C)^ := LongAt(state,$71C)^-consumed
    end else LongAt(state,$71C)^ := 0;
    if echo<>'' then begin
        RestoreCursor(user,true); PutText(user,6,TextAt(state,$920));
        SendANSIString(echo,true,savedHost^.procs); PutText(state,$920,TextAt(user,6));
        GetPos(WordAt(user,$A56)^,WordAt(user,$A54)^,savedHost^.procs);
        WordAt(user,$A5A)^ := CurrentANSI(UserTerminal(user),savedHost^.procs)
    end;
    if Offset(user,$AA6)^=0 then CompleteLine(user,HandleAt(state,$724),prefs^^.sysop,true);
    BlockMove(Offset(user,$38C),Offset(state,6),1810);
    PutText(user,6,savedString); HUnlock(session);
    Offset(user,$AA6)^ := oldPrompting;
    if oldPrompting=0 then SetPos(oldRow,oldColumn,savedHost^.procs);
    Offset(user,$AA8)^ := oldAborted;
    popPrompt(savedHost^.procs); popMode(savedHost^.procs)
end;

{$I ANSISysOpChatPrefs.inc}

procedure Main(host: ChatHostPtr);
var user,state: Ptr; session: Handle;
begin
    if host^.signature<>$0100B002 then exit(Main);
    case host^.message of
        XInitialize: begin
            savedHost := host; savedModuleID := host^.moduleID;
            prefs := PrefHandle(GetResource('PREF',0));
            if prefs=nil then begin
                prefs := PrefHandle(NewHandleClear(272));
                if prefs=nil then exit(Main);
                AddResource(Handle(prefs),'PREF',0,'');
                prefs^^.sysop.topRow := 2; prefs^^.sysop.leftColumn := 1;
                prefs^^.sysop.width := 80; prefs^^.sysop.height := 11;
                prefs^^.caller.topRow := 14; prefs^^.caller.leftColumn := 1;
                prefs^^.caller.width := 80; prefs^^.caller.height := 11;
                ChangedResource(Handle(prefs)); WriteResource(Handle(prefs))
            end;
            HLock(Handle(prefs));
            if not FileExists(FixPath(prefs^^.backdrop),0,0,host^.procs) then
                LogErrorString('Unable to locate ANSIChat backdrop screen.','ANSIChat',host^.procs);
            HUnlock(Handle(prefs))
        end;
        XShutdown: if prefs<>nil then ReleaseResource(Handle(prefs));
        XPref: if prefs<>nil then ShowPreferences;
        XConnect: if prefs<>nil then begin
            user := UserFor(host); session := NewHandleClear($A20);
            ChatHandle(Offset(HandleAt(user,$358)^,LongInt(host^.moduleID-1)*4))^ := session;
            if session=nil then LogErrorString('Error allocating userdata','ANSISysOpChat:1',host^.procs)
            else MoveHHi(session)
        end;
        XDisconnect: if prefs<>nil then begin
            session := SessionFor(host,UserFor(host));
            {Preserve the archived ownership behavior for comparison: its
             disconnect frees only the outer record, not the pane buffers.}
            if session<>nil then DisposeHandle(session)
        end;
        XUserActive: if prefs<>nil then begin
            user := UserFor(host); session := SessionFor(host,user);
            if session=nil then exit(Main);
            HLock(session); state := session^;
            case WordAt(state,0)^ of
                0: begin
                    PutText(state,$920,''); LongAt(state,$71C)^ := 0;
                    LockModule(host^.procs);
                    LongAt(state,2)^ := LongInt(GetKeyProc(WindowFor(user),host^.procs));
                    SetKeyProc(WindowFor(user),@LockoutKeyProc,host^.procs);
                    SendANSIString(concat(chr(26),'P'),true,host^.procs); ClearScreen(host^.procs);
                    ListTextFile(FixPath(prefs^^.backdrop),0,0,false,host^.procs);
                    Offset(user,$AD4)^ := 0; Offset(user,$AD3)^ := 0;
                    WordAt(state,0)^ := 1
                end;
                1: begin
                    SetKeyProc(WindowFor(user),@MyKeyProc,host^.procs);
                    SetPos(prefs^^.caller.topRow,prefs^^.caller.leftColumn,host^.procs);
                    InputString('','',prefs^^.caller.width-1,AtWord,false,false,false,false,false,chr(0),host^.procs);
                    PutText(user,$58E,chr(12)); Offset(user,$A3E)^ := 1; Offset(user,$A58)^ := 1;
                    GetPos(WordAt(user,$A56)^,WordAt(user,$A54)^,host^.procs);
                    Offset(user,$A5C)^ := 1; WordAt(user,$A5A)^ := CurrentANSI(UserTerminal(user),host^.procs);
                    BlockMove(Offset(user,$38C),Offset(state,6),1810);
                    WordAt(state,$106)^ := prefs^^.sysop.width-1;
                    WordAt(state,$6D0)^ := prefs^^.sysop.topRow;
                    WordAt(state,$6CE)^ := prefs^^.sysop.leftColumn;
                    ChatHandle(Offset(state,$720))^ := NewHandleClear(LongInt(prefs^^.caller.height)*258);
                    ChatHandle(Offset(state,$724))^ := NewHandleClear(LongInt(prefs^^.sysop.height)*258);
                    WordAt(state,0)^ := 2
                end;
                2: CompleteLine(user,HandleAt(state,$720),prefs^^.caller,false)
            end;
            HUnlock(session)
        end;
        XExitSysOpChat: if prefs<>nil then begin
            user := UserFor(host); session := SessionFor(host,user);
            if session=nil then exit(Main);
            SetKeyProc(WindowFor(user),ProcPtr(PointerAt(session^,2)),host^.procs);
            UnlockModule(host^.procs); WordAt(session^,0)^ := 0;
            if Offset(user,$AA7)^<>0 then begin
                SendANSIString(concat(chr(26),'P'),true,host^.procs); ClearScreen(host^.procs);
                SendANSIString(concat('Exiting ',chr(26),'B','SysOp',chr(26),'P',
                    ' chat...',chr(13),chr(10),chr(10)),true,host^.procs);
                FinishChat(host^.procs)
            end
        end
    end
end;
end.
