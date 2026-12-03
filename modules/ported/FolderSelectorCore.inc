{Recovered from the shared v1.0b4d6 FlatMail/FlatMessages/SelectFolderByType
 XTRN. The MTYP resource supplies the selected folder type for each copy.}
interface
uses ClassicSDK, BBSHeaders;
procedure Main(globals: Ptr);
implementation
type
    WordPtr = ^Integer;
    LongPtr = ^LongInt;
    HandlePtr = ^Handle;
    SelectorStringPtr = ^Str255;
    NamePtr = ^Str31;
    SelectorHost = record
        signature: LongInt;
        gap04: packed array[4..29] of Byte;
        users: Handle;
        gap22: packed array[34..41] of Byte;
        modules: Handle;
        gap2E: packed array[46..137] of Byte;
        firstFolder: FolderInfoHand;
        gap8E: packed array[142..151] of Byte;
        event: Integer;
        gap9A: packed array[154..165] of Byte;
        moduleID: Integer;
        gapA8: packed array[168..171] of Byte;
        entry: Integer;
        gapAE: packed array[174..273] of Byte;
        procs: ProcArray;
    end;
    SelectorHostPtr = ^SelectorHost;
    SelectorState = record
        phase: Integer;
        choices: Handle;
        count: Integer;
        typeName: Str31;
        destination: Integer;
        row: Integer;
        reserved: LongInt;
        previousDirectory: DirLocInfoRec;
    end;
    SelectorPtr = ^SelectorState;
    SelectorHandle = ^SelectorPtr;
var
    savedHost: SelectorHostPtr;
    preferencesOpen: Boolean;
    preferences: DialogPtr;

function At(p: Ptr; offset: LongInt): Ptr;
begin At := Ptr(LongInt(p)+offset) end;
function Slot(user: Ptr; moduleID: Integer): HandlePtr;
begin Slot := HandlePtr(At(HandlePtr(At(user,856))^^,LongInt(moduleID-1)*4)) end;
function Entry(table: Handle; index: Integer): Ptr;
begin Entry := HandlePtr(At(table^,LongInt(index-1)*4))^^ end;

{Production API additions, traced through host CODE 1. StartRepeating pushes
 the caller action, enables automatic pauses and clears the listing-abort byte.
 FindHierModuleByType selects the first enabled module whose XINF folder type
 and hierarchical flag match. These flat selectors deliberately pass false.}
procedure StartRepeating(procs: ProcArray);
inline $205F,$2068,$0410,$4E90;
function FindHierModuleByType(kind: OSType; var moduleID: Integer;
                              hierarchical: Boolean; procs: ProcArray): Boolean;
inline $205F,$2068,$0428,$4E90;
procedure InputSelection(prompt,allowed: Str255; minimum,maximum: LongInt;
                         blank,echo: Boolean; procs: ProcArray);
inline $205F,$2068,$00A4,$4E90;

{Original $02E0: the host owns the preference dialog until this callback.}
procedure DisposePreferences(dialog: DialogPtr);
begin
    if dialog=preferences then begin
        preferencesOpen := false;
        UnlockModule(savedHost^.procs)
    end;
    DisposeDialog(dialog)
end;

{Original $031E: an OSType is exactly four bytes. Short entries are padded
 with spaces and long entries truncated, without changing case. Save errors
 are ignored by the release; removal still runs and disposal happens later.}
procedure SavePreferences(dialog: DialogPtr);
var text: Str255; kind: OSType; status: OSErr;
begin
    GetEB(preferences,2,@text,savedHost^.procs);
    if length(text)>4 then text[0] := chr(4);
    while length(text)<4 do text := concat(text,' ');
    BlockMove(@text[1],@kind,4);
    status := SetMTypeRes(0,0,kind,savedHost^.procs);
    BBSRmveDlog(dialog,savedHost^.procs)
end;

procedure ShowPreferences(host: SelectorHostPtr);
var kind: OSType; text: Str255; font: Integer; status: OSErr; registered: Boolean;
begin
    if preferencesOpen then begin SelectWindow(preferences); exit(ShowPreferences) end;
    preferencesOpen := true;
    preferences := GetNewDialog(128,nil,Pointer(-1));
    SetWTitle(preferences,NamePtr(At(Entry(host^.modules,host^.moduleID),4))^);
    LockModule(host^.procs);
    registered := BBSDialog(preferences,nil,@SavePreferences,@DisposePreferences,false,host^.procs);
    GetFNum('Geneva',font); SetDlgFont(font,9,host^.procs);
    kind := '    ';
    status := GetMTypeRes(0,0,kind,host^.procs);
    text[0] := chr(4); BlockMove(@kind,@text[1],4);
    SetEB(preferences,2,text,host^.procs);
    ShowWindow(preferences);
    DrawDialog(preferences);
    ValidRect(GrafPtr(preferences)^.portRect)
end;

function Choice(state: SelectorPtr; number: Integer): Ptr;
begin
    {The original uses a signed 16-bit byte offset into this handle.}
    Choice := HandlePtr(At(state^.choices^,Integer(number*4)-4))^^
end;

procedure Active(host: SelectorHostPtr; user: Ptr);
var state: SelectorPtr; folder: FolderInfoHand; kind: OSType; status: OSErr;
    labelText,numberText,prompt: Str255; selected,flagIndex: LongInt; requiredFlag: Integer;
    allowed: Boolean; moduleName: Ptr; nameLength: Integer;
begin
    if Slot(user,host^.moduleID)^=nil then exit(Active);
    MoveHHi(Slot(user,host^.moduleID)^); HLock(Slot(user,host^.moduleID)^);
    state := SelectorPtr(Slot(user,host^.moduleID)^^);
    case state^.phase of
        1: begin
            {Original $069A: filter the host's linked folder catalog once and
             retain handles, not movable folder pointers, for later selection.}
            status := GetMTypeRes(0,0,kind,savedHost^.procs);
            if FindHierModuleByType(kind,state^.destination,false,host^.procs) then begin
                moduleName := At(Entry(host^.modules,state^.destination),4);
                nameLength := moduleName^;
                if nameLength<0 then nameLength := nameLength+256;
                if nameLength>31 then nameLength := 31;
                {Copy the live string only; MPW's equal-size Str31 assignment
                 also copies unused source bytes, unlike original $06E6.}
                state^.typeName[0] := chr(nameLength);
                BlockMove(At(moduleName,1),@state^.typeName[1],nameLength)
            end
            else begin
                labelText[0] := chr(4); BlockMove(@kind,@labelText[1],4);
                state^.typeName := concat('''',labelText,'''',' folder');
                state^.destination := 0
            end;
            SetHandleSize(state^.choices,0); state^.count := 0;
            folder := host^.firstFolder;
            while FindFolderInfoByType(kind,folder,host^.procs) do begin
                if WordPtr(At(Ptr(folder^),336))^<=WordPtr(At(user,510))^ then begin
                    requiredFlag := WordPtr(At(Ptr(folder^),334))^;
                    {The BBS stores access flags least-significant bit first.}
                    flagIndex := Integer(requiredFlag-1);
                    if flagIndex<0 then flagIndex := flagIndex+65536;
                    allowed := (requiredFlag=0) or
                        (BitAnd(At(user,512+BitShift(flagIndex,-3))^,
                                BitShift(1,BitAnd(flagIndex,7)))<>0);
                    if allowed then begin
                        state^.count := state^.count+1;
                        SetHandleSize(state^.choices,Integer(state^.count*4));
                        HandlePtr(At(state^.choices^,Integer(state^.count*4)-4))^ := Handle(folder)
                    end
                end;
                folder := FolderInfoHand(HandlePtr(At(Ptr(folder^),338))^)
            end;
            if state^.count=0 then begin
                SendANSIString(concat(chr(13),chr(10),chr(10),'Sorry, no ',
                    state^.typeName,'s available...',chr(13),chr(10)),true,host^.procs);
                PopModule(host^.procs)
            end else begin
                DoCR(2,host^.procs); state^.row := 1;
                StartRepeating(host^.procs); state^.phase := 2
            end
        end;
        2: begin
            {A listing emits one row per idle event, allowing pause/abort and
             other callers to run. Abort was handled by the host's action.}
            if At(user,3680)^<>0 then state^.phase := 3
            else begin
                NumToString(state^.row,numberText);
                SendANSIString(concat(numberText,'. ',SelectorStringPtr(Choice(state,state^.row))^,
                    chr(13),chr(10)),true,host^.procs);
                state^.row := state^.row+1;
                if state^.row>state^.count then begin PopAction(host^.procs); state^.phase := 3 end
            end
        end;
        3: begin
            prompt := concat('Select ',state^.typeName,' [',chr(26),'3',chr(26),'B',
                'L',chr(26),'P',')',chr(26),'3','ist',chr(26),'P','/',
                chr(26),'3',chr(26),'B','Q',chr(26),'P',')',chr(26),'3','uit',chr(26),'P','] : ');
            InputSelection(prompt,'QL',1,state^.count,false,true,host^.procs);
            state^.phase := 4
        end;
        4: begin
            if WordPtr(At(user,2110))^=$014C then state^.phase := 1
            else if At(user,2110)^=0 then state^.phase := 3
            else if WordPtr(At(user,2110))^=$0151 then begin
                PopModule(host^.procs); state^.phase := 1
            end else begin
                if state^.destination=0 then PopModule(host^.procs)
                else begin
                    StringToNum(SelectorStringPtr(At(user,2110))^,selected);
                    BlockMove(At(user,3744),@state^.previousDirectory,38);
                    BlockMove(At(Choice(state,selected),288),At(user,3744),38);
                    PushModule(host^.procs);
                    WordPtr(At(user,902))^ := state^.destination
                end;
                state^.phase := 5
            end
        end;
        5: begin
            BlockMove(@state^.previousDirectory,At(user,3744),38);
            state^.phase := 1; PopModule(host^.procs)
        end;
        otherwise
    end;
    {The callback may change current module context. The release re-resolves
     this slot at unlock, rather than retaining the earlier handle.}
    HUnlock(Slot(user,host^.moduleID)^)
end;

procedure Main(globals: Ptr);
var host: SelectorHostPtr; user: Ptr;
begin
    host := SelectorHostPtr(globals);
    if host^.signature<>$0100B002 then exit(Main);
    case host^.event of
        XInitialize: savedHost := host;
        XPref: ShowPreferences(host);
        XConnect: begin
            user := Entry(host^.users,host^.entry);
            Slot(user,host^.moduleID)^ := NewHandleClear(86);
            if Slot(user,host^.moduleID)^<>nil then begin
                SelectorHandle(Slot(user,host^.moduleID)^)^^.phase := 1;
                SelectorHandle(Slot(user,host^.moduleID)^)^^.choices := NewHandle(0)
            end
        end;
        XDisconnect: begin
            user := Entry(host^.users,host^.entry);
            if Slot(user,host^.moduleID)^<>nil then begin
                DisposeHandle(SelectorHandle(Slot(user,host^.moduleID)^)^^.choices);
                DisposeHandle(Slot(user,host^.moduleID)^)
            end
        end;
        XUserActive: Active(host,Entry(host^.users,host^.entry));
        otherwise
    end
end;
end.
